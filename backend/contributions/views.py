"""One place for everything a person has added to the community map, and for staff to review it.

Pictures and videos travel with the place or report they were added to, so a moderator can approve
a place and still reject some (or all) of its media, each with a reason the author sees.
"""
from django.db import transaction
from django.http import Http404
from django.utils import timezone
from rest_framework.decorators import api_view, permission_classes
from rest_framework.permissions import IsAuthenticated
from rest_framework.response import Response

from appeals.models import Appeal
from appeals.views import _json as appeal_json
from gallery import targets as media_targets
from gallery.models import Media
from gallery.views import media_json
from notifications.service import notify
from places import moderation
from places.models import AuditLog, Place, RoadReport
from places.permissions import IsModerator
from places.serializers import PlaceSerializer

from . import trail

LIMIT = 100
MEDIA_PURPOSE = {'place': Media.Purpose.PLACE, 'road_report': Media.Purpose.REPORT}
DECLINED = (Media.Status.HIDDEN, Media.Status.REJECTED)

# Quick answers a moderator can pick instead of typing.
REASON_TEMPLATES = {
    'place': [
        'Duplicate of a place that is already on the map',
        'We could not confirm this place exists at that location',
        'The location looks wrong. Please re-add it with the pin in the right spot',
        'Missing or unclear name or details',
        'Not a vehicle-related business',
        'Contains spam, ads or inappropriate content',
    ],
    'road_report': [
        'This looks like a duplicate of another report',
        'We could not confirm this report',
        'The location does not match the description',
        'Contains inappropriate or personal information',
    ],
    'media': [
        'Blurry or too dark to see anything',
        'Does not show this place or road condition',
        'Shows people or number plates that should not be public',
        'Inappropriate content',
        'Duplicate of a picture already added',
        'Video is too long, too heavy or unclear',
    ],
}


def _appeal_state(appeals, target_type, target_id, declined):
    mine = [a for a in appeals if a.target_type == target_type and a.target_id == str(target_id)]
    latest = mine[0] if mine else None
    blocked = any(a.status == Appeal.Status.OPEN for a in mine)  # wait for an answer before appealing again
    return (appeal_json(latest) if latest else None), bool(declined and not blocked)


def _media_item(request, m, appeals):
    data = media_json(request, m)
    appeal, can = _appeal_state(appeals, 'media', m.pk, m.status in DECLINED)
    data.update(status_label=m.get_status_display(), appeal=appeal, can_appeal=can,
                can_delete=m.purpose in MEDIA_PURPOSE.values())
    return data


def _status_label(kind, obj):
    if obj.status == 'hidden' and obj.author_deactivated:
        return 'Deactivated by you'
    if kind == 'place':
        return {'pending': 'Waiting for review', 'approved': 'Live on the map', 'hidden': 'Declined'}[obj.status]
    return {'active': 'Live', 'resolved': 'Cleared by drivers', 'hidden': 'Hidden by a moderator'}[obj.status]


@api_view(['GET'])
@permission_classes([IsAuthenticated])
def mine(request):
    """Everything the signed-in person added: places, road reports and pictures/videos, grouped."""
    user = request.user
    appeals = list(Appeal.objects.filter(user=user).order_by('-created_at'))
    my_media = list(Media.objects.filter(owner=user, purpose__in=MEDIA_PURPOSE.values()))
    by_target = {}
    for m in my_media:
        by_target.setdefault((m.purpose, m.target_id), []).append(m)

    def build(kind, obj, label, detail, lat, lng, created):
        purpose = MEDIA_PURPOSE[kind]
        declined = obj.status == 'hidden' and not obj.author_deactivated
        appeal, can = _appeal_state(appeals, kind, obj.pk, declined)
        authored = getattr(obj, 'created_by_id', None) == user.pk
        return {
            'target_type': kind, 'target_id': str(obj.pk), 'label': label, 'detail': detail,
            'latitude': lat, 'longitude': lng, 'created_at': created,
            'status': obj.status, 'status_label': _status_label(kind, obj),
            'review_note': obj.review_note if authored else '',
            'mine': authored, 'appeal': appeal if authored else None, 'can_appeal': can and authored,
            **(_permissions(kind, obj) if authored else {}),
            'media': [_media_item(request, m, appeals) for m in by_target.get((purpose, str(obj.pk)), [])],
        }

    place_ids = {k[1] for k in by_target if k[0] == Media.Purpose.PLACE}
    report_ids = {k[1] for k in by_target if k[0] == Media.Purpose.REPORT}
    places = Place.objects.filter(created_by=user).select_related('category')
    extra = Place.objects.filter(pk__in=place_ids).exclude(created_by=user).select_related('category')
    reports = RoadReport.objects.filter(created_by=user)
    extra_reports = RoadReport.objects.filter(pk__in=report_ids).exclude(created_by=user)
    out_places = [build('place', p, p.name, p.category.name, p.latitude, p.longitude, p.created_at)
                  for p in [*places.order_by('-created_at')[:LIMIT], *extra]]
    out_reports = [build('road_report', r, r.get_kind_display(), r.note, r.latitude, r.longitude, r.created_at)
                   for r in [*reports.order_by('-created_at')[:LIMIT], *extra_reports]]
    return Response({'places': out_places, 'reports': out_reports})


@api_view(['GET'])
@permission_classes([IsModerator])
def reason_templates(request):
    return Response(REASON_TEMPLATES)


@api_view(['GET'])
@permission_classes([IsModerator])
def submissions(request):
    """Places and reports with the media that came with them, waiting for a decision.

    ?q= search (name, author, details)  ?type= place|road_report  ?kind= with_media|decision
    ?sort= oldest (default)|newest|most_media|author  ?page= ?page_size= (default 10)
    """
    from places.paging import matches, page_of, paged_response
    p = request.query_params
    pending_media = list(Media.objects.filter(status=Media.Status.PENDING, purpose__in=MEDIA_PURPOSE.values())
                         .values_list('purpose', 'target_id'))
    counts = {}
    for purpose, tid in pending_media:
        counts[(purpose, tid)] = counts.get((purpose, tid), 0) + 1
    place_ids = {t for (pu, t) in counts if pu == Media.Purpose.PLACE}
    report_ids = {t for (pu, t) in counts if pu == Media.Purpose.REPORT}
    place_map = {str(x.pk): x for x in Place.objects.filter(status=Place.Status.PENDING).select_related('category', 'created_by')}
    for x in Place.objects.filter(pk__in=place_ids).select_related('category', 'created_by'):
        place_map.setdefault(str(x.pk), x)
    report_map = {str(x.pk): x for x in RoadReport.objects.filter(pk__in=report_ids).select_related('created_by')}

    rows = []  # (type, obj, label, detail, author, pending media count)
    kind = p.get('type')
    if kind in (None, '', 'place'):
        for x in place_map.values():
            detail = ' · '.join(v for v in (x.category.name, x.address_text, x.description) if v)
            rows.append(('place', x, x.name, detail, x.created_by.get_username() if x.created_by_id else 'unknown',
                         counts.get((Media.Purpose.PLACE, str(x.pk)), 0)))
    if kind in (None, '', 'road_report'):
        for x in report_map.values():
            rows.append(('road_report', x, x.get_kind_display(), x.note,
                         x.created_by.get_username() if x.created_by_id else 'unknown',
                         counts.get((Media.Purpose.REPORT, str(x.pk)), 0)))
    rows = [r for r in rows if matches(p.get('q'), r[2], r[3], r[4])]
    if p.get('kind') == 'with_media':
        rows = [r for r in rows if r[5] > 0]
    elif p.get('kind') == 'decision':
        rows = [r for r in rows if r[0] == 'place' and r[1].status == Place.Status.PENDING]
    sort = p.get('sort')
    if sort == 'newest':
        rows.sort(key=lambda r: r[1].created_at, reverse=True)
    elif sort == 'most_media':
        rows.sort(key=lambda r: (-r[5], r[1].created_at))
    elif sort == 'author':
        rows.sort(key=lambda r: (r[4].lower(), r[1].created_at))
    else:
        rows.sort(key=lambda r: r[1].created_at)
    meta, window = page_of(request, rows, size=10, maximum=30)

    def media_for(purpose, target_id):
        return [{**media_json(request, m), 'owner': m.owner.get_username(), 'status_label': m.get_status_display()}
                for m in Media.objects.filter(purpose=purpose, target_id=str(target_id)).select_related('owner')]

    groups = []
    for typ, x, label, detail, author, _n in window:
        groups.append({
            'target_type': typ, 'target_id': str(x.pk), 'label': label, 'status': x.status, 'detail': detail,
            'author': author, 'latitude': x.latitude, 'longitude': x.longitude, 'created_at': x.created_at,
            'needs_decision': typ == 'place' and x.status == Place.Status.PENDING,
            'media': media_for(Media.Purpose.PLACE if typ == 'place' else Media.Purpose.REPORT, x.pk),
        })
    return paged_response(meta, groups, templates=REASON_TEMPLATES)


def _clean_reason(value):
    return str(value or '').strip()[:280]


@api_view(['POST'])
@permission_classes([IsModerator])
def review(request):
    """Decide a place/report and its media in one go.

    Body: {target_type, target_id, decision: 'approve'|'reject'|null, reason,
           media: [{id, action: 'approve'|'reject', reason}]}
    Anything rejected needs a reason; the author is told once, with each reason.
    """
    kind = request.data.get('target_type')
    if kind not in MEDIA_PURPOSE:
        return Response({'detail': 'target_type must be place or road_report.'}, status=400)
    target = moderation.get_target(kind, request.data.get('target_id'))
    if target is None:
        raise Http404
    decision = request.data.get('decision') or None
    if decision not in (None, 'approve', 'reject'):
        return Response({'detail': 'decision must be approve or reject.'}, status=400)
    reason = _clean_reason(request.data.get('reason'))
    if decision == 'reject' and len(reason) < 3:
        return Response({'detail': 'Give a reason or pick a template for the rejection.'}, status=400)
    if decision == 'approve' and kind != 'place':
        return Response({'detail': 'Only places need approving.'}, status=400)
    items = request.data.get('media') or []
    if not isinstance(items, list):
        return Response({'detail': 'media must be a list.'}, status=400)
    purpose = MEDIA_PURPOSE[kind]
    rows = []
    for it in items:
        m = Media.objects.filter(pk=str(it.get('id')), purpose=purpose, target_id=str(target.pk)).select_related('owner').first() \
            if isinstance(it, dict) else None
        if m is None:
            return Response({'detail': 'One of those files does not belong here.'}, status=400)
        if it.get('action') not in ('approve', 'reject'):
            return Response({'detail': 'Each file needs approve or reject.'}, status=400)
        why = _clean_reason(it.get('reason'))
        if it['action'] == 'reject' and len(why) < 3:
            return Response({'detail': 'Give a reason or pick a template for each rejected file.'}, status=400)
        rows.append((m, it['action'], why))

    notes = {}  # user -> (lines, can_appeal targets)
    with transaction.atomic():
        label = moderation.label_for(target)
        author = getattr(target, 'created_by', None)
        if decision == 'approve':
            target.status = Place.Status.APPROVED
            target.review_note = ''
            target.save(update_fields=['status', 'review_note', 'updated_at'])
            moderation.record(request.user, 'place.approve', 'place', target.pk, label)
            if author:
                notes.setdefault(author, []).append(f'{label} was approved and is on the community map.')
        elif decision == 'reject':
            target.review_note = reason
            if kind == 'place':
                target.status = Place.Status.HIDDEN
                target.save(update_fields=['status', 'review_note', 'updated_at'])
            else:
                target.status = RoadReport.Status.HIDDEN
                target.save(update_fields=['status', 'review_note'])
            moderation.record(request.user, f'{kind}.hide', kind, target.pk, label, reason=reason)
            if author:
                notes.setdefault(author, []).append(f'{label} was declined. Reason: {reason}.')
        for m, action, why in rows:
            m.status = Media.Status.APPROVED if action == 'approve' else Media.Status.REJECTED
            m.review_note = '' if action == 'approve' else why
            m.reviewed_at = timezone.now()
            m.save(update_fields=['status', 'review_note', 'reviewed_at'])
            moderation.record(request.user, f'media.{action}', 'media', m.pk, f'{m.kind} on {label}', reason=why, parent=label)
            noun = 'video' if m.kind == Media.Kind.VIDEO else 'picture'
            notes.setdefault(m.owner, []).append(
                f'A {noun} on {label} was approved.' if action == 'approve'
                else f'A {noun} on {label} was rejected. Reason: {why}.')

    for user, lines in notes.items():
        if user.pk == request.user.pk:
            continue
        notify(user, 'moderation', 'A moderator reviewed your submission', ' '.join(lines)[:480],
               {'screen': 'contributions', 'target_type': kind, 'target_id': str(target.pk),
                'can_appeal': any('rejected' in x or 'declined' in x for x in lines)})
    return Response({'ok': True})


# ---- edit / delete / history ------------------------------------------------------------

def _reacted(kind, obj):
    """True once a moderator (or the system) has acted on it. The author's own edits don't count."""
    initial = Place.Status.PENDING if kind == 'place' else RoadReport.Status.ACTIVE
    if obj.status != initial:
        return True
    return AuditLog.objects.filter(target_type=kind, target_id=obj.pk).exclude(action__endswith='_own').exists()


def _moderated_since_deactivation(kind, obj):
    last = AuditLog.objects.filter(target_type=kind, target_id=obj.pk, action__endswith='.deactivate_own').first()
    if last is None:
        return False
    return AuditLog.objects.filter(target_type=kind, target_id=obj.pk, created_at__gt=last.created_at) \
        .exclude(action__endswith='_own').exists()


def _permissions(kind, obj):
    open_ = not _reacted(kind, obj)
    live = obj.status == (Place.Status.APPROVED if kind == 'place' else RoadReport.Status.ACTIVE)
    can_reactivate = obj.author_deactivated and obj.status == 'hidden' and not _moderated_since_deactivation(kind, obj)
    if can_reactivate and kind == 'road_report' and obj.expires_at <= timezone.now():
        can_reactivate = False
    return {
        'can_edit': open_ and not obj.author_deactivated, 'can_delete': True,
        'can_deactivate': live and not obj.author_deactivated, 'can_reactivate': can_reactivate,
        'can_suggest': kind == 'place' and obj.status == Place.Status.APPROVED,
        'locked': not open_,
    }


def _own_or_staff(request, kind, ident):
    if kind not in MEDIA_PURPOSE:
        raise Http404
    obj = moderation.get_target(kind, ident)
    if obj is None:
        raise Http404
    staff = media_targets.is_staff(request.user)
    if not staff and getattr(obj, 'created_by_id', None) != request.user.pk:
        # People who only added pictures to someone else's item may see that item's trail of their own files.
        if not Media.objects.filter(owner=request.user, purpose=MEDIA_PURPOSE[kind], target_id=str(obj.pk)).exists():
            raise Http404
    return obj, staff


REPORT_EDITABLE = ('kind', 'note')


@api_view(['GET', 'PATCH', 'DELETE'])
@permission_classes([IsAuthenticated])
def detail(request, kind, pk):
    """GET: the item with its full history. PATCH/DELETE: the author, until a moderator reacts."""
    obj, staff = _own_or_staff(request, kind, pk)
    authored = getattr(obj, 'created_by_id', None) == request.user.pk
    if request.method == 'GET':
        events, media = trail.build(kind, obj, request.user, staff)
        appeals = list(Appeal.objects.filter(user=request.user).order_by('-created_at'))
        if kind == 'place':
            summary = {'label': obj.name, 'detail': ' · '.join(x for x in (obj.category.name, obj.address_text, obj.description) if x)}
        else:
            summary = {'label': obj.get_kind_display(), 'detail': obj.note}
        return Response({
            'target_type': kind, 'target_id': str(obj.pk), **summary,
            'status': obj.status, 'status_label': _status_label(kind, obj),
            'author': obj.created_by.get_username() if obj.created_by_id else 'unknown',
            'latitude': obj.latitude, 'longitude': obj.longitude, 'created_at': obj.created_at,
            'review_note': obj.review_note if (authored or staff) else '',
            'mine': authored, **(_permissions(kind, obj) if authored else {}),
            'media': [_media_item(request, m, appeals) for m in media],
            'trail': events,
        })
    if not authored:
        raise Http404
    if request.method == 'PATCH' and _reacted(kind, obj):
        return Response({'detail': 'A moderator has already reviewed this, so it is locked. '
                                   + ('You can suggest an edit instead.' if kind == 'place' and obj.status == Place.Status.APPROVED else '')},
                        status=403)
    if request.method == 'DELETE':
        label = moderation.label_for(obj)
        for m in Media.objects.filter(purpose=MEDIA_PURPOSE[kind], target_id=str(obj.pk)):
            m.delete()
        moderation.record(request.user, f'{kind}.delete_own', kind, obj.pk, label)
        obj.delete()
        return Response(status=204)
    # PATCH
    changes = {}
    if kind == 'place':
        incoming = {k: v for k, v in request.data.items() if k in ('name', 'description', 'address_text', 'phone', 'whatsapp', 'email')}
        if not incoming:
            return Response({'detail': 'Nothing to change.'}, status=400)
        ser = PlaceSerializer(obj, data=incoming, partial=True, context={'request': request})
        ser.is_valid(raise_exception=True)
        for k, v in ser.validated_data.items():
            if getattr(obj, k) != v:
                changes[k] = [getattr(obj, k), v]
        if changes:
            ser.save()
    else:
        for k in REPORT_EDITABLE:
            if k in request.data:
                v = str(request.data[k]).strip()
                if k == 'kind' and v not in RoadReport.Kind.values:
                    return Response({'detail': 'Unknown report type.'}, status=400)
                if k == 'note' and len(v) > 280:
                    return Response({'detail': 'Keep the note under 280 characters.'}, status=400)
                if getattr(obj, k) != v:
                    changes[k] = [getattr(obj, k), v]
                    setattr(obj, k, v)
        if not changes and not any(k in request.data for k in REPORT_EDITABLE):
            return Response({'detail': 'Nothing to change.'}, status=400)
        if changes:
            obj.save(update_fields=list(changes))
    if changes:
        moderation.record(request.user, f'{kind}.edit_own', kind, obj.pk, moderation.label_for(obj), changes=changes)
    return Response({'ok': True, 'changed': list(changes)})


@api_view(['POST'])
@permission_classes([IsAuthenticated])
def switch(request, kind, pk, action):
    """The author takes their own place/report down (deactivate) or puts it back (reactivate)."""
    if action not in ('deactivate', 'reactivate'):
        raise Http404
    obj, _staff = _own_or_staff(request, kind, pk)
    if getattr(obj, 'created_by_id', None) != request.user.pk:
        raise Http404
    perms = _permissions(kind, obj)
    live = Place.Status.APPROVED if kind == 'place' else RoadReport.Status.ACTIVE
    if action == 'deactivate':
        if not perms['can_deactivate']:
            return Response({'detail': 'Only live items can be deactivated.'}, status=400)
        obj.status, obj.author_deactivated = 'hidden', True
    else:
        if not perms['can_reactivate']:
            return Response({'detail': 'This cannot be reactivated. A moderator has acted on it or it has expired.'}, status=400)
        obj.status, obj.author_deactivated = live, False
    obj.save()
    moderation.record(request.user, f'{kind}.{action}_own', kind, obj.pk, moderation.label_for(obj))
    return Response({'ok': True, 'status': obj.status})
