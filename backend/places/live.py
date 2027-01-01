"""Staff view of what is live on the community map right now: approved places and active,
unexpired road reports. Search / sort / filter / page, plus edit and delete (both audited).
Deactivating reuses the existing hide endpoints."""
from django.utils import timezone
from rest_framework import status
from rest_framework.response import Response
from rest_framework.views import APIView

from . import moderation
from .models import Category, Place, RoadReport
from .paging import matches, page_of, paged_response
from .permissions import IsModerator
from .serializers import PlaceSerializer

LIMIT = 500
PLACE_FIELDS = ('name', 'description', 'address_text', 'phone', 'whatsapp', 'email', 'category')
REPORT_FIELDS = ('note', 'kind')


def _author(obj):
    return obj.created_by.get_username() if obj.created_by_id else 'Deleted account'


class LiveContentView(APIView):
    permission_classes = [IsModerator]

    def get(self, request):
        """?type=place|road_report  ?q=  ?filter=<category slug | report kind>  ?sort=newest|oldest|label|popular"""
        p = request.query_params
        want, flt = p.get('type') or '', p.get('filter') or ''
        now = timezone.now()
        items = []
        if want in ('', 'place'):
            qs = Place.objects.filter(status=Place.Status.APPROVED).select_related('category', 'created_by')
            if flt:
                qs = qs.filter(category__slug=flt)
            for pl in qs.order_by('-created_at')[:LIMIT]:
                items.append({
                    'target_type': 'place', 'target_id': str(pl.pk), 'label': pl.name, 'kind': pl.category.name,
                    'detail': pl.address_text or (pl.description or '')[:120], 'author': _author(pl),
                    'at': pl.created_at, 'verified': pl.verified, 'score': pl.rating_count,
                    'rating_avg': pl.rating_avg, 'rating_count': pl.rating_count,
                    'latitude': pl.latitude, 'longitude': pl.longitude})
        if want in ('', 'road_report'):
            qs = RoadReport.objects.filter(status=RoadReport.Status.ACTIVE, expires_at__gt=now).select_related('created_by')
            if flt:
                qs = qs.filter(kind=flt)
            for r in qs.order_by('-created_at')[:LIMIT]:
                items.append({
                    'target_type': 'road_report', 'target_id': str(r.pk), 'label': r.get_kind_display(), 'kind': r.kind,
                    'detail': r.note, 'author': _author(r), 'at': r.created_at, 'expires_at': r.expires_at,
                    'score': r.confirm_count, 'confirm_count': r.confirm_count, 'clear_count': r.clear_count,
                    'latitude': r.latitude, 'longitude': r.longitude})
        items = [i for i in items if matches(p.get('q'), i['label'], i['detail'], i['kind'], i['author'])]
        sort = p.get('sort')
        if sort == 'label':
            items.sort(key=lambda i: i['label'].lower())
        elif sort == 'popular':
            items.sort(key=lambda i: i['score'], reverse=True)
        else:
            items.sort(key=lambda i: i['at'], reverse=sort != 'oldest')
        meta, rows = page_of(request, items)
        return paged_response(meta, rows)

    def _target(self, data):
        ttype = data.get('target_type')
        model = {'place': Place, 'road_report': RoadReport}.get(ttype)
        try:
            obj = model.objects.filter(pk=str(data.get('target_id'))).first() if model else None
        except Exception:  # malformed id
            obj = None
        return ttype, obj

    def patch(self, request):
        """{target_type, target_id, fields: {...}} -> edits the live item and logs what changed."""
        ttype, obj = self._target(request.data)
        if obj is None:
            return Response({'detail': 'Not found.'}, status=status.HTTP_404_NOT_FOUND)
        fields = request.data.get('fields')
        if not isinstance(fields, dict):
            return Response({'detail': 'Send the changes as fields.'}, status=400)
        before = {}
        if ttype == 'place':
            allowed = {k: v for k, v in fields.items() if k in PLACE_FIELDS}
            ser = PlaceSerializer(obj, data=allowed, partial=True, context={'request': request})
            ser.is_valid(raise_exception=True)
            before = {k: (obj.category.slug if k == 'category' else getattr(obj, k)) for k in allowed}
            ser.save()
            obj.refresh_from_db()
            after = {k: (obj.category.slug if k == 'category' else getattr(obj, k)) for k in allowed}
        else:
            allowed = {k: v for k, v in fields.items() if k in REPORT_FIELDS}
            if 'kind' in allowed and allowed['kind'] not in RoadReport.Kind.values:
                return Response({'kind': ['Unknown report type.']}, status=400)
            if 'note' in allowed:
                allowed['note'] = str(allowed['note'])[:280]
            before = {k: getattr(obj, k) for k in allowed}
            for k, v in allowed.items():
                setattr(obj, k, v)
            obj.save(update_fields=list(allowed) or None)
            after = {k: getattr(obj, k) for k in allowed}
        changed = {k: {'from': before[k], 'to': after[k]} for k in after if before[k] != after[k]}
        if changed:
            moderation.record(request.user, f'{ttype}.edit', ttype, obj.pk, moderation.label_for(obj), changes=changed)
        return Response({'saved': True, 'changed': list(changed)})

    def delete(self, request):
        """?target_type=&target_id= -> removes it for good (reviews/votes/pictures go with it)."""
        ttype, obj = self._target(request.query_params)
        if obj is None:
            return Response({'detail': 'Not found.'}, status=status.HTTP_404_NOT_FOUND)
        label, pk = moderation.label_for(obj), obj.pk
        moderation.record(request.user, f'{ttype}.delete', ttype, pk, label)
        obj.delete()
        return Response(status=status.HTTP_204_NO_CONTENT)
