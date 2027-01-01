"""Temporary passwords handed out by admins/staff. The person must replace it at next sign-in."""
import secrets

from django.utils import timezone
from rest_framework.exceptions import APIException, PermissionDenied

_LETTERS = 'abcdefghjkmnpqrstuvwxyzABCDEFGHJKLMNPQRSTUVWXYZ'  # no look-alikes (l, I, O, 0...)
_DIGITS = '23456789'
# Requests that still work while a password change is pending: changing it, and knowing who I am.
ALLOWED_PATHS = ('/api/v1/auth/password/', '/api/v1/auth/me/', '/api/v1/auth/refresh/')


class PasswordChangeRequired(APIException):
    status_code = 403
    default_code = 'password_change_required'
    default_detail = {'detail': 'Choose a new password to continue.', 'code': 'password_change_required'}


def generate_password():
    """14 characters in three groups, e.g. 'Kxmq-7Tph-Wn4b', at least two digits."""
    chars = [secrets.choice(_LETTERS) for _ in range(10)] + [secrets.choice(_DIGITS) for _ in range(2)]
    secrets.SystemRandom().shuffle(chars)
    raw = ''.join(chars)
    return f'{raw[:4]}-{raw[4:8]}-{raw[8:]}'


def reset_password(actor, user, *, clients_only=False):
    """Sets a random password, signs the person out everywhere and requires a change at next sign-in.
    Returns the password once; it is never stored in readable form."""
    from places import moderation
    from .models import UserSession
    if user.pk == actor.pk:
        raise PermissionDenied('Change your own password from your profile.')
    if clients_only and (user.is_staff or user.is_superuser):
        raise PermissionDenied('Staff can only manage clients, not other staff or admins.')
    if user.is_superuser and not actor.is_superuser:
        raise PermissionDenied('Only platform admins can reset a platform admin.')
    temp = generate_password()
    now = timezone.now()
    user.set_password(temp)
    user.must_change_password = True
    user.tokens_valid_after = now
    user.save(update_fields=['password', 'must_change_password', 'tokens_valid_after'])
    UserSession.objects.filter(user=user, revoked_at__isnull=True).update(revoked_at=now)
    moderation.record(actor, 'user.password_reset', 'user', user.pk, user.get_username())
    return temp
