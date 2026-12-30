"""Moderation helpers: resolve a flag's target, hide it, and write the audit log."""
from django.conf import settings
from django.db import transaction
from django.utils import timezone

from .models import AuditLog, Flag, Place, Review, RoadReport

# A road report hidden automatically once this many different people flag it. Reports are
# time-sensitive, so waiting for a moderator would leave a bad one visible for its whole life.
AUTOHIDE_REPORT_FLAGS = getattr(settings, 'ROAD_REPORT_AUTOHIDE_FLAGS', 3)

_MODELS = {
    Flag.TargetType.PLACE: Place,
    Flag.TargetType.REVIEW: Review,
    Flag.TargetType.ROAD_REPORT: RoadReport,
}


def record(actor, action, target_type, target_id, label='', **detail):
    AuditLog.objects.create(
        actor=actor if getattr(actor, 'is_authenticated', False) else None,
        actor_name=actor.get_username() if getattr(actor, 'is_authenticated', False) else 'system',
        action=action, target_type=target_type, target_id=target_id,
        target_label=(label or '')[:200], detail=detail,
    )


def get_target(target_type, target_id):
    model = _MODELS.get(target_type)
    return model.objects.filter(pk=target_id).first() if model else None


def label_for(target):
    if isinstance(target, Place):
        return target.name
    if isinstance(target, Review):
        return f'{target.rating}★ review of {target.place.name}'
    if isinstance(target, RoadReport):
        return target.get_kind_display()
    return ''


def is_visible_to_public(target):
    if isinstance(target, Place):
        return target.status == Place.Status.APPROVED
    if isinstance(target, Review):
        return target.status == Review.Status.PUBLISHED and target.place.status == Place.Status.APPROVED
    if isinstance(target, RoadReport):
        return target.status == RoadReport.Status.ACTIVE and target.expires_at > timezone.now()
    return False


def author_id(target):
    if isinstance(target, Review):
        return target.user_id
    return getattr(target, 'created_by_id', None)


def hide_target(target, notify_author=True):
    _hide(target)
    if notify_author:
        tell_author_hidden(target)


def tell_author_hidden(target, noun=None):
    """Tells the person who made hidden content, and that they can appeal."""
    try:
        from appeals import targets as appeal_targets
        from notifications.service import notify
        kind = {Place: 'place', Review: 'review', RoadReport: 'road_report'}.get(type(target))
        found = appeal_targets.find(kind, target.pk) if kind else None
        if found is None or found.author is None:
            return
        notify(found.author, 'moderation', f'Your {noun or found.label} was hidden',
               (f'Reason: {target.review_note}. ' if getattr(target, 'review_note', '') else 'It was flagged and a moderator or the system hid it. ')
               + 'Open My contributions to see it, or to appeal if you think that is a mistake.',
               {'screen': 'contributions', 'target_type': kind, 'target_id': str(target.pk), 'can_appeal': True},
               dedupe_key=f'hidden-{kind}-{target.pk}-{timezone.now():%Y%m%d%H%M}')
    except Exception:  # pragma: no cover - never block moderation
        pass


def _hide(target):
    if isinstance(target, Place):
        target.status = Place.Status.HIDDEN
        target.save(update_fields=['status', 'updated_at'])
    elif isinstance(target, Review):
        target.status = Review.Status.HIDDEN
        target.save(update_fields=['status', 'updated_at'])  # signal refreshes the place rating
    elif isinstance(target, RoadReport):
        target.status = RoadReport.Status.HIDDEN
        target.save(update_fields=['status'])


def unhide_target(target):
    """Puts hidden content back. Places and reviews return as approved/published."""
    if isinstance(target, Place):
        target.status = Place.Status.APPROVED
        target.save(update_fields=['status', 'updated_at'])
    elif isinstance(target, Review):
        target.status = Review.Status.PUBLISHED
        target.save(update_fields=['status', 'updated_at'])
    elif isinstance(target, RoadReport):
        target.status = RoadReport.Status.ACTIVE
        target.save(update_fields=['status'])


def _thank_flaggers(flags, target, hidden):
    """Tells people who reported something what came of it (never who made it)."""
    try:
        from notifications.service import notify
        what = label_for(target) if target is not None else 'the content'
        for f in flags:
            notify(f.created_by, 'moderation', 'Your report was reviewed',
                   f'We hid {what}. Thanks for helping keep the map accurate.' if hidden
                   else f'We looked at {what} and left it up.',
                   {'screen': 'map'}, push=False, dedupe_key=f'flag-{f.pk}')
    except Exception:  # pragma: no cover
        pass


@transaction.atomic
def resolve_flags(moderator, target_type, target_id, *, hide):
    """Close every open flag on one item. If hide, also hide the item. Returns flags closed."""
    target = get_target(target_type, target_id)
    flags = Flag.objects.select_for_update().filter(
        target_type=target_type, target_id=target_id, status=Flag.Status.OPEN,
    )
    count = flags.count()
    if target is not None and hide:
        hide_target(target)
        record(moderator, f'{target_type}.hide', target_type, target_id, label_for(target), via='flag', flags=count)
    status = Flag.Status.ACTIONED if hide else Flag.Status.DISMISSED
    flaggers = list(flags.select_related('created_by'))
    flags.update(status=status, resolved_by=moderator, resolved_at=timezone.now())
    _thank_flaggers(flaggers, target, hide)
    record(moderator, 'flag.actioned' if hide else 'flag.dismissed', target_type, target_id,
           label_for(target) if target else '', flags=count)
    return count


def maybe_autohide(target_type, target_id):
    """Auto-hide a road report that enough different users have flagged."""
    if target_type != Flag.TargetType.ROAD_REPORT:
        return
    n = Flag.objects.filter(target_type=target_type, target_id=target_id, status=Flag.Status.OPEN).count()
    if n < AUTOHIDE_REPORT_FLAGS:
        return
    report = RoadReport.objects.filter(pk=target_id, status=RoadReport.Status.ACTIVE).first()
    if report:
        hide_target(report)
        record(None, 'road_report.autohide', target_type, target_id, label_for(report), flags=n)


def snapshot_fields(place, fields):
    """Current values of the given editable fields, in the same shape proposals use."""
    out = {}
    for f in fields:
        if f == 'specializations':
            out[f] = sorted(place.specializations.values_list('slug', flat=True))
        else:
            out[f] = getattr(place, f)
    return out
