"""Account suspension: one exception, used by sign-in, token refresh and every API call."""
from rest_framework.exceptions import APIException


class AccountSuspended(APIException):
    status_code = 403
    default_code = 'account_suspended'
    default_detail = 'Your account is suspended.'

    def __init__(self, user):
        super().__init__(detail={
            'detail': user.suspension_message(), 'code': 'account_suspended',
            'until': None if user.suspended_indefinitely else user.suspended_until,
            'indefinite': user.suspended_indefinitely, 'reason': user.suspension_reason,
        })


def assert_not_suspended(user):
    if user is not None and user.is_suspended:
        raise AccountSuspended(user)


def _end_of(data, now):
    """(until, indefinite) from {"indefinite": true} | {"days": n} | {"until": iso}, or a 400."""
    from datetime import timedelta
    from django.utils import timezone
    from django.utils.dateparse import parse_datetime
    from rest_framework.exceptions import ValidationError
    if data.get('indefinite') is True:
        return None, True
    if data.get('days') not in (None, ''):
        try:
            days = float(data['days'])
        except (TypeError, ValueError):
            raise ValidationError({'detail': 'Days must be a number.'})
        if not 0 < days <= 3650:
            raise ValidationError({'detail': 'Days must be between 0 and 3650.'})
        return now + timedelta(days=days), False
    if data.get('until'):
        until = parse_datetime(str(data['until']))
        if until is None:
            raise ValidationError({'detail': 'Give the end date as YYYY-MM-DDTHH:MM.'})
        if timezone.is_naive(until):
            until = timezone.make_aware(until, timezone.utc)
        if until <= now:
            raise ValidationError({'detail': 'The end date must be in the future.'})
        return until, False
    raise ValidationError({'detail': 'Choose how long: days, an end date, or indefinite.'})


def apply_suspension(actor, user, data, *, clients_only=False):
    """Suspends `user`. Nobody suspends themselves or a platform admin; staff (clients_only) may
    only suspend clients, never other staff."""
    from django.utils import timezone
    from rest_framework.exceptions import PermissionDenied
    from places import moderation
    from .models import UserSession
    if user.pk == actor.pk:
        raise PermissionDenied('You cannot suspend your own account.')
    if user.is_superuser:
        raise PermissionDenied('Platform admins cannot be suspended. Remove their admin rights first.')
    if clients_only and user.is_staff:
        raise PermissionDenied('Staff can only manage clients, not other staff or admins.')
    now = timezone.now()
    until, indefinite = _end_of(data, now)
    reason = str(data.get('reason') or '').strip()[:280]
    user.suspended_until, user.suspended_indefinitely = until, indefinite
    user.suspension_reason, user.suspended_at, user.suspended_by = reason, now, actor
    user.save(update_fields=['suspended_until', 'suspended_indefinitely', 'suspension_reason', 'suspended_at', 'suspended_by'])
    # Sessions end now; the API check also refuses any token that is still in the wild.
    UserSession.objects.filter(user=user, revoked_at__isnull=True).update(revoked_at=now)
    moderation.record(actor, 'user.suspend', 'user', user.pk, user.get_username(), reason=reason,
                      until=None if indefinite else until.isoformat(), indefinite=indefinite)
    return user


def lift_suspension(actor, user, *, clients_only=False):
    from rest_framework.exceptions import PermissionDenied
    from places import moderation
    if clients_only and (user.is_staff or user.is_superuser):
        raise PermissionDenied('Staff can only manage clients, not other staff or admins.')
    user.suspended_until, user.suspended_indefinitely, user.suspension_reason = None, False, ''
    user.save(update_fields=['suspended_until', 'suspended_indefinitely', 'suspension_reason'])
    moderation.record(actor, 'user.unsuspend', 'user', user.pk, user.get_username())
    return user
