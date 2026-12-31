from rest_framework import serializers, status
from rest_framework.decorators import api_view, permission_classes
from rest_framework.permissions import IsAuthenticated
from rest_framework.response import Response

from django.utils import timezone

from .models import Announcement, DeviceToken, Notification


class TokenSerializer(serializers.Serializer):
    token = serializers.CharField(max_length=300)
    platform = serializers.ChoiceField(choices=['android', 'ios', 'web'], required=False, allow_blank=True)


@api_view(['POST', 'DELETE'])
@permission_classes([IsAuthenticated])
def devices(request):
    """Register this phone for push (POST), or stop pushing to it (DELETE), e.g. on sign-out."""
    serializer = TokenSerializer(data=request.data)
    serializer.is_valid(raise_exception=True)
    token = serializer.validated_data['token']
    if request.method == 'DELETE':
        DeviceToken.objects.filter(user=request.user, token=token).delete()
        return Response(status=status.HTTP_204_NO_CONTENT)
    # A token belongs to one account: signing in as someone else on the same phone moves it.
    DeviceToken.objects.update_or_create(
        token=token, defaults={'user': request.user, 'platform': serializer.validated_data.get('platform', '')})
    return Response({'registered': True}, status=status.HTTP_201_CREATED)


def _json(n):
    return {'id': n.pk, 'kind': n.kind, 'title': n.title, 'body': n.body, 'data': n.data,
            'created_at': n.created_at, 'read': n.read_at is not None}


@api_view(['GET'])
@permission_classes([IsAuthenticated])
def inbox(request):
    """GET /notifications/?unread=1&limit=50 -> {unread_count, results}. Only your own."""
    mine = Notification.objects.filter(user=request.user)
    unread = mine.filter(read_at__isnull=True).count()
    if request.query_params.get('unread') in ('1', 'true'):
        mine = mine.filter(read_at__isnull=True)
    try:
        limit = max(1, min(100, int(request.query_params.get('limit', 50))))
    except ValueError:
        limit = 50
    return Response({'unread_count': unread, 'results': [_json(n) for n in mine[:limit]]})


@api_view(['POST'])
@permission_classes([IsAuthenticated])
def mark_read(request):
    """POST /notifications/read/ {"ids": [1,2]} or {"all": true}."""
    mine = Notification.objects.filter(user=request.user, read_at__isnull=True)
    if request.data.get('all') is not True:
        ids = request.data.get('ids')
        if not isinstance(ids, list) or not all(isinstance(i, int) for i in ids):
            return Response({'detail': 'Send ids as a list of numbers, or all: true.'}, status=400)
        mine = mine.filter(pk__in=ids)
    updated = mine.update(read_at=timezone.now())
    return Response({'marked': updated})


@api_view(['DELETE'])
@permission_classes([IsAuthenticated])
def remove(request, pk):
    """DELETE /notifications/<id>/ — removes it from your inbox (never anyone else's)."""
    deleted, _ = Notification.objects.filter(user=request.user, pk=pk).delete()
    if not deleted:
        return Response(status=status.HTTP_404_NOT_FOUND)
    return Response(status=status.HTTP_204_NO_CONTENT)


@api_view(['GET', 'POST'])
@permission_classes([IsAuthenticated])
def announcements(request):
    """Super admin only. POST {title, body} -> every active account gets it in their inbox (and a
    push unless they muted announcements). GET -> what was sent before."""
    if not request.user.is_superuser:
        return Response(status=status.HTTP_403_FORBIDDEN)
    if request.method == 'GET':
        return Response({'results': [
            {'id': a.pk, 'title': a.title, 'body': a.body, 'recipients': a.recipients, 'created_at': a.created_at,
             'category': a.category, 'audience': a.audience, 'screen': a.screen, 'pushed': a.pushed}
            for a in Announcement.objects.all()[:50]]})
    title = str(request.data.get('title', '')).strip()
    body = str(request.data.get('body', '')).strip()
    category = str(request.data.get('category', 'info'))
    audience = str(request.data.get('audience', 'all'))
    screen = str(request.data.get('screen', ''))
    push = request.data.get('push', True) is not False
    if not 3 <= len(title) <= 140 or len(body) > 500:
        return Response({'detail': 'Give a title (3-140 characters) and a body up to 500.'}, status=400)
    if category not in ('info', 'update', 'maintenance', 'urgent') or audience not in ('all', 'staff') \
            or screen not in ('', 'billing', 'maintenance', 'map', 'inbox'):
        return Response({'detail': 'Unknown category, audience or link.'}, status=400)
    from django.contrib.auth import get_user_model
    from django.db.models import Q
    from .service import notify
    users = get_user_model().objects.filter(is_active=True)
    if audience == 'staff':
        users = users.filter(Q(is_staff=True) | Q(is_superuser=True))
    sent = 0
    for user in users.iterator():
        if notify(user, 'system', title, body, {'screen': screen, 'category': category}, push=push) is not None:
            sent += 1
    ann = Announcement.objects.create(title=title, body=body, created_by=request.user, recipients=sent,
                                      category=category, audience=audience, screen=screen, pushed=push)
    return Response({'id': ann.pk, 'recipients': sent}, status=status.HTTP_201_CREATED)
