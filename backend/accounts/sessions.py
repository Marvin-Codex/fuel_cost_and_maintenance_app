"""Signed-in sessions: tracked per device, individually revocable.

Every token pair carries a `sid` claim naming a `UserSession`. The API rejects tokens whose
session was revoked. Tokens without a `sid` (issued before this feature) are honoured until
they expire, unless the user changed their password since (`User.tokens_valid_after`).
"""
from datetime import timedelta

from django.utils import timezone
from rest_framework_simplejwt.authentication import JWTAuthentication
from rest_framework_simplejwt.exceptions import InvalidToken
from rest_framework_simplejwt.tokens import RefreshToken

from .models import UserSession
from .suspension import assert_not_suspended

TOUCH_EVERY = timedelta(minutes=5)


def device_label(user_agent: str) -> str:
    ua = (user_agent or '').lower()
    if not ua:
        return 'Unknown device'
    if 'dart' in ua or 'okhttp' in ua or 'cfnetwork' in ua:
        return 'Mobile app'
    os_name = next(
        (name for key, name in (
            ('android', 'Android'), ('iphone', 'iPhone'), ('ipad', 'iPad'),
            ('windows', 'Windows'), ('mac os', 'Mac'), ('linux', 'Linux'),
        ) if key in ua),
        'Unknown OS',
    )
    browser = next(
        (name for key, name in (
            ('edg/', 'Edge'), ('opr/', 'Opera'), ('firefox', 'Firefox'),
            ('chrome', 'Chrome'), ('safari', 'Safari'),
        ) if key in ua),
        'Browser',
    )
    return f'{browser} on {os_name}'


def client_ip(request):
    forwarded = request.META.get('HTTP_X_FORWARDED_FOR', '')
    value = forwarded.split(',')[0].strip() if forwarded else request.META.get('REMOTE_ADDR', '')
    return value or None


def start_session(user, request):
    agent = (request.META.get('HTTP_USER_AGENT', '') if request else '')[:300]
    return UserSession.objects.create(
        user=user, user_agent=agent, device_label=device_label(agent),
        ip_address=client_ip(request) if request else None,
    )


def token_pair(user, session):
    refresh = RefreshToken.for_user(user)
    refresh['sid'] = str(session.id)
    return {'access': str(refresh.access_token), 'refresh': str(refresh)}


def _assert_not_void(user, claims):
    """Raise InvalidToken when the session was revoked, or a legacy token predates the cutoff."""
    assert_not_suspended(user)
    sid = claims.get('sid')
    if sid:
        alive = UserSession.objects.filter(pk=sid, user=user, revoked_at__isnull=True).exists()
        if not alive:
            raise InvalidToken('This session has been signed out.')
        return sid
    cutoff = user.tokens_valid_after
    if cutoff and int(claims.get('iat') or 0) <= int(cutoff.timestamp()):
        raise InvalidToken('Please sign in again.')
    return None


class SessionJWTAuthentication(JWTAuthentication):
    def authenticate(self, request):
        result = super().authenticate(request)
        if result is not None and result[0].must_change_password:
            from .passwords import ALLOWED_PATHS, PasswordChangeRequired
            if not request.path.startswith(ALLOWED_PATHS):
                raise PasswordChangeRequired()
        return result

    def get_user(self, validated_token):
        user = super().get_user(validated_token)
        sid = _assert_not_void(user, validated_token)
        if sid:
            now = timezone.now()
            UserSession.objects.filter(
                pk=sid, last_seen_at__lt=now - TOUCH_EVERY
            ).update(last_seen_at=now)
        return user
