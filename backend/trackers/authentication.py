import hashlib
import hmac

from django.conf import settings
from rest_framework.authentication import BaseAuthentication
from rest_framework.exceptions import AuthenticationFailed

from .models import Tracker


class GatewayAuth:
    """Marker for a request authenticated as the trusted gateway service."""


class TrackerIngestAuthentication(BaseAuthentication):
    """Two ways to call ingest:

    * `Authorization: Gateway <TRACKER_GATEWAY_KEY>`: the TCP gateway, which sends for many
      trackers and names each one by `identifier` in the body.
    * `Authorization: Tracker <token>`: a device calling the API directly with the token it
      was given at registration.
    """

    def authenticate(self, request):
        header = request.headers.get('Authorization', '')
        scheme, _, secret = header.partition(' ')
        secret = secret.strip()
        if scheme == 'Gateway':
            key = getattr(settings, 'TRACKER_GATEWAY_KEY', '')
            if not key or not hmac.compare_digest(secret.encode(), key.encode()):
                raise AuthenticationFailed('Invalid gateway credential.')
            return _anonymous(), GatewayAuth()
        if scheme == 'Tracker':
            tracker = tracker_for_token(secret)
            if tracker is None:
                raise AuthenticationFailed('Invalid or revoked tracker credential.')
            return tracker.created_by, tracker
        return None

    def authenticate_header(self, request):
        return 'Tracker'


def _anonymous():
    from django.contrib.auth.models import AnonymousUser
    return AnonymousUser()


def tracker_for_token(token):
    if not 32 <= len(token or '') <= 256:
        return None
    digest = hashlib.sha256(token.encode('utf-8')).hexdigest()
    return Tracker.objects.select_related('vehicle', 'workspace', 'created_by').filter(
        token_digest=digest, revoked_at__isnull=True).first()
