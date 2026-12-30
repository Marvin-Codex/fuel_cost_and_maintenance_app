from django.contrib.auth import get_user_model
from django.db import IntegrityError, transaction
from django.utils import timezone
from rest_framework import status
from rest_framework.decorators import api_view, permission_classes
from rest_framework.permissions import IsAuthenticated
from rest_framework.response import Response

from notifications.service import notify
from places import moderation
from places.permissions import IsModerator

from . import targets
from .models import Appeal


def _json(a, *, staff=False):
    out = {
        'id': str(a.id), 'target_type': a.target_type, 'target_id': a.target_id, 'label': a.label,
        'message': a.message, 'status': a.status, 'status_label': a.get_status_display(),
        'response': a.response, 'created_at': a.created_at, 'decided_at': a.decided_at,
    }
    if staff:
        out['user'] = a.user.get_username()
        out['decided_by'] = a.decided_by.get_username() if a.decided_by_id else ''
    return out


@api_view(['GET', 'POST'])
@permission_classes([IsAuthenticated])
def appeals(request):
    """GET: your appeals and their answers.  POST {target_type, target_id, message}: appeal a hiding."""
    if request.method == 'GET':
        return Response({'results': [_json(a) for a in Appeal.objects.filter(user=request.user)[:100]]})
    message = str(request.data.get('message', '')).strip()
    if len(message) < 10:
        return Response({'detail': 'Tell us in a sentence or two why this should be restored.'}, status=400)
    if len(message) > 1000:
        return Response({'detail': 'Please keep it under 1000 characters.'}, status=400)
    kind, ident = str(request.data.get('target_type', '')), str(request.data.get('target_id', ''))
    target = targets.find(kind, ident)
    # Same answer for "not yours" and "not there" so ids cannot be probed.
    if target is None or target.author is None or target.author.pk != request.user.pk:
        return Response({'detail': 'You can only appeal your own content.'}, status=404)
    if not target.hidden:
        return Response({'detail': 'That content is not hidden.'}, status=400)
    try:
        with transaction.atomic():
            appeal = Appeal.objects.create(user=request.user, target_type=kind, target_id=ident,
                                           label=target.label[:200], message=message)
    except IntegrityError:
        return Response({'detail': 'You already have an appeal open for this.'}, status=400)
    for staff in get_user_model().objects.filter(is_active=True, is_staff=True).exclude(pk=request.user.pk)[:50]:
        notify(staff, 'moderation', 'New appeal', f'{request.user.get_username()} appealed: {target.label}',
               {'screen': 'appeals'}, push=False, dedupe_key=f'appeal-{appeal.id}')
    return Response(_json(appeal), status=status.HTTP_201_CREATED)


@api_view(['GET'])
@permission_classes([IsModerator])
def queue(request):
    """GET /appeals/queue/?status=open|restored|denied|all &type= &q= &sort=oldest|newest &page= (moderators)."""
    from places.paging import matches, page_of, paged_response
    p = request.query_params
    rows = Appeal.objects.select_related('user', 'decided_by')
    wanted = p.get('status', 'open')
    if wanted != 'all':
        rows = rows.filter(status=wanted)
    if p.get('type'):
        rows = rows.filter(target_type=p['type'])
    rows = rows.order_by('-created_at' if p.get('sort') == 'newest' else 'created_at')
    if p.get('q'):
        rows = [a for a in rows[:1000] if matches(p['q'], a.label, a.message, a.user.get_username(), a.response)]
    meta, window = page_of(request, rows if isinstance(rows, list) else rows)
    return paged_response(meta, [_json(a, staff=True) for a in window])


@api_view(['POST'])
@permission_classes([IsModerator])
def decide(request, pk):
    """POST /appeals/<id>/decide/ {decision: restore|deny, response}. The person is told either way."""
    decision = request.data.get('decision')
    response = str(request.data.get('response', '')).strip()
    if decision not in ('restore', 'deny'):
        return Response({'detail': 'decision must be restore or deny.'}, status=400)
    if decision == 'deny' and len(response) < 5:
        return Response({'detail': 'Give the person a short reason.'}, status=400)
    with transaction.atomic():
        appeal = Appeal.objects.select_for_update().filter(pk=pk).first()
        if appeal is None:
            return Response(status=status.HTTP_404_NOT_FOUND)
        if appeal.status != Appeal.Status.OPEN:
            return Response({'detail': 'This appeal was already answered.'}, status=400)
        if decision == 'restore':
            target = targets.find(appeal.target_type, appeal.target_id)
            if target is not None and target.hidden:
                target.restore()
        appeal.status = Appeal.Status.RESTORED if decision == 'restore' else Appeal.Status.DENIED
        appeal.response = response[:1000]
        appeal.decided_by = request.user
        appeal.decided_at = timezone.now()
        appeal.save()
        moderation.record(request.user, f'appeal.{decision}', appeal.target_type, appeal.target_id, appeal.label)
    if decision == 'restore':
        title, body = 'Appeal upheld', f'Your {appeal.label} is visible again.'
    else:
        title, body = 'Appeal declined', f'Your {appeal.label} stays hidden.'
    if appeal.response:
        body += f' Moderator: {appeal.response}'
    notify(appeal.user, 'appeal', title, body, {'screen': 'contributions', 'appeal_id': str(appeal.id), 'target_type': appeal.target_type, 'target_id': appeal.target_id})
    return Response(_json(appeal, staff=True))
