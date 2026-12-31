"""The full history of a place or road report: who added it, edits, moderator decisions, flags,
suggestions, appeals, and the media that came with it. Built from the records themselves, so it can
never disagree with them. Authors see "Moderation team" instead of moderators' names, and never see
who flagged their content."""
from appeals.models import Appeal
from gallery.models import Media
from places.models import AuditLog, Flag, Place, PlaceEdit, RoadReport

PURPOSE = {'place': Media.Purpose.PLACE, 'road_report': Media.Purpose.REPORT}

TITLES = {
    'place.approve': ('Approved', 'ok'), 'place.hide': ('Rejected / hidden', 'bad'),
    'road_report.hide': ('Hidden by a moderator', 'bad'), 'road_report.autohide': ('Hidden automatically after several reports', 'bad'),
    'place.restore': ('Restored', 'ok'), 'road_report.restore': ('Restored', 'ok'),
    'place.deactivate_own': ('Deactivated by its author', 'warn'), 'road_report.deactivate_own': ('Deactivated by its author', 'warn'),
    'place.reactivate_own': ('Reactivated by its author', 'ok'), 'road_report.reactivate_own': ('Reactivated by its author', 'ok'),
    'place.edit_own': ('Edited by its author', 'info'), 'road_report.edit_own': ('Edited by its author', 'info'),
    'place.edit_accept': ('Suggested edit accepted', 'ok'), 'place.edit_reject': ('Suggested edit rejected', 'bad'),
    'flag.actioned': ('Reports reviewed, content hidden', 'bad'), 'flag.dismissed': ('Reports reviewed, nothing hidden', 'info'),
    'appeal.restore': ('Appeal accepted, restored', 'ok'), 'appeal.deny': ('Appeal declined', 'bad'),
    'media.approve': ('File approved', 'ok'), 'media.reject': ('File rejected', 'bad'),
    'media.hide': ('File hidden', 'bad'), 'media.restore': ('File restored', 'ok'),
}


def _name(user):
    return user.get_username() if user else 'unknown'


def build(kind, obj, viewer, staff):
    """Newest last. Each event: {at, kind, tone, title, by, detail}."""
    author = getattr(obj, 'created_by', None)
    events = []

    def add(at, ev_kind, title, by=None, detail='', tone='info'):
        if at:
            events.append({'at': at, 'kind': ev_kind, 'tone': tone, 'title': title, 'by': by, 'detail': detail})

    def moderator(name):
        return name if staff else 'Moderation team'

    add(obj.created_at, 'created', 'Added', _name(author), tone='info')

    media = Media.objects.filter(purpose=PURPOSE[kind], target_id=str(obj.pk)).select_related('owner')
    if not staff:
        media = media.filter(owner=viewer)
    media = list(media)
    media_ids = {m.pk for m in media}
    media_label = {m.pk: ('video' if m.kind == Media.Kind.VIDEO else 'picture') for m in media}
    for m in media:
        add(m.created_at, 'media', f'A {media_label[m.pk]} was added', _name(m.owner))

    audit = AuditLog.objects.filter(target_type=kind, target_id=obj.pk)
    audit_media = AuditLog.objects.filter(target_type='media', target_id__in=media_ids)
    for a in list(audit) + list(audit_media):
        title, tone = TITLES.get(a.action, (a.action.replace('.', ' ').replace('_', ' ').capitalize(), 'info'))
        if a.target_type == 'media' and a.action in ('media.approve', 'media.reject', 'media.hide', 'media.restore'):
            title = title.replace('File', media_label.get(a.target_id, 'File').capitalize())
        detail = str(a.detail.get('reason') or '')
        if a.action.endswith('_own') and not a.action.endswith('edit_own'):
            by = a.actor_name
        elif a.action.endswith('edit_own'):
            changes = a.detail.get('changes') or {}
            detail = ', '.join(f"{k}: {v[0]} → {v[1]}" if isinstance(v, list) and len(v) == 2 else k for k, v in changes.items())
            by = a.actor_name
        elif a.action.startswith('flag.'):
            by = moderator(a.actor_name)
        else:
            by = moderator(a.actor_name) if a.actor_name != 'system' else 'System'
        add(a.created_at, 'moderation', title, by, detail, tone)

    for f in Flag.objects.filter(target_type=kind, target_id=obj.pk).select_related('created_by'):
        who = _name(f.created_by) if staff else 'A community member'
        add(f.created_at, 'flag', 'Reported', who, f'{f.get_reason_display()}' + (f': {f.note}' if staff and f.note else ''), 'warn')

    if kind == 'place':
        for e in PlaceEdit.objects.filter(place=obj).select_related('proposed_by'):
            mine_edit = staff or e.proposed_by_id == viewer.pk or e.proposed_by_id == getattr(author, 'pk', None)
            if mine_edit:
                add(e.created_at, 'suggestion', 'Edit suggested', _name(e.proposed_by),
                    ', '.join(sorted(e.changes.keys())) + (f' · {e.note}' if e.note else ''))

    targets = [(kind, str(obj.pk))] + [('media', str(m.pk)) for m in media]
    appeals = Appeal.objects.none()
    for ttype, tid in targets:
        appeals = appeals | Appeal.objects.filter(target_type=ttype, target_id=tid)
    for a in appeals.select_related('user', 'decided_by'):
        if not staff and a.user_id != viewer.pk:
            continue
        what = 'Appeal sent' if a.target_type == kind else f'Appeal sent for a {media_label.get(_uuid(a.target_id), "file")}'
        add(a.created_at, 'appeal', what, _name(a.user), a.message, 'warn')
        if a.decided_at:
            add(a.decided_at, 'appeal', 'Appeal ' + ('accepted' if a.status == 'restored' else 'declined'),
                moderator(_name(a.decided_by)), a.response, 'ok' if a.status == 'restored' else 'bad')
    events.sort(key=lambda e: e['at'])
    return events, media


def _uuid(value):
    import uuid
    try:
        return uuid.UUID(str(value))
    except ValueError:
        return None
