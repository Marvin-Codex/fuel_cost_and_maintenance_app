"""One place for everything a person has added to the community map, and for staff to review it.

Pictures and videos travel with the place or report they were added to, so a moderator can approve
a place and still reject some (or all) of its media, each with a reason the author sees.
"""
from django.db import transaction
from django.http import Http404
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
from places.models import Place, RoadReport
from places.permissions import IsModerator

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
    data.update(status_label=m.get_status_display(), appeal=appeal, can_appeal=can)
    return data


def _status_label(kind, obj):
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
        declined = obj.status == 'hidden'
        appeal, can = _appeal_state(appeals, kind, obj.pk, declined)
        authored = getattr(obj, 'created_by_id', None) == user.pk
        return {
            'target_type': kind, 'target_id': str(obj.pk), 'label': label, 'detail': detail,
            'latitude': lat, 'longitude': lng, 'created_at': created,
            'status': obj.status, 'status_label': _status_label(kind, obj),
            'review_note': obj.review_note if authored else '',
            'mine': authored, 'appeal': appeal if authored else None, 'can_appeal': can and authored,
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
    """Places and reports with the media that came with them, waiting for a decision."""
    pending_media = list(Media.objects.filter(status=Media.Status.PENDING, purpose__in=MEDIA_PURPOSE.values())
                         .select_related('owner')[:500])
    wanted = {('place', m.target_id) for m in pending_media if m.purpose == Media.Purpose.PLACE}
    wanted_r = {m.target_id for m in pending_media if m.purpose == Media.Purpose.REPORT}
    places = Place.objects.filter(status=Place.Status.PENDING).select_related('category', 'created_by')
    place_map = {str(p.pk): p for p in places}
    for p in Place.objects.filter(pk__in=[t for _, t in wanted]).select_related('category', 'created_by'):
        place_map.setdefault(str(p.pk), p)
    report_map = {str(r.pk): r for r in RoadReport.objects.filter(pk__in=wanted_r).select_related('created_by')}

    def media_for(purpose, target_id):
        return [{**media_json(request, m), 'owner': m.owner.get_username(), 'status_label': m.get_status_display()}
                for m in Media.objects.filter(purpose=purpose, target_id=str(target_id)).select_related('owner')]

    groups = []
    for p in sorted(place_map.values(), key=lambda x: x.created_at)[:LIMIT]:
        groups.append({
            'target_type': 'place', 'target_id': str(p.pk), 'label': p.name, 'status': p.status,
            'detail': ' · '.join(x for x in (p.category.name, p.address_text, p.description) if x),
            'author': p.created_by.get_username() if p.created_by_id else 'unknown',
            'latitude': p.latitude, 'longitude': p.longitude, 'created_at': p.created_at,
            'needs_decision': p.status == Place.Status.PENDING,
            'media': media_for(Media.Purpose.PLACE, p.pk),
        })
    for r in sorted(report_map.values(), key=lambda x: x.created_at)[:LIMIT]:
        groups.append({
            'target_type': 'road_report', 'target_id': str(r.pk), 'label': r.get_kind_display(), 'status': r.status,
            'detail': r.note, 'author': r.created_by.get_username() if r.created_by_id else 'unknown',
            'latitude': r.latitude, 'longitude': r.longitude, 'created_at': r.created_at,
            'needs_decision': False, 'media': media_for(Media.Purpose.REPORT, r.pk),
        })
    return Response({'results': groups, 'templates': REASON_TEMPLATES})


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
            moderation.record(request.user, f'{kind}.hide', kind, target.pk, label)
            if author:
                notes.setdefault(author, []).append(f'{label} was declined. Reason: {reason}.')
        for m, action, why in rows:
            m.status = Media.Status.APPROVED if action == 'approve' else Media.Status.REJECTED
            m.review_note = '' if action == 'approve' else why
            m.save(update_fields=['status', 'review_note'])
            moderation.record(request.user, f'media.{action}', 'media', m.pk, f'{m.kind} on {label}')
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
