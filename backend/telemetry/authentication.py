import hashlib

from rest_framework.authentication import BaseAuthentication
from rest_framework.exceptions import AuthenticationFailed

from .models import TelemetryDevice


class TelemetryDeviceTokenAuthentication(BaseAuthentication):
    keyword = 'Telemetry'

    def authenticate(self, request):
        authorization = request.headers.get('Authorization', '')
        prefix = f'{self.keyword} '
        if not authorization.startswith(prefix):
            return None
        token = authorization[len(prefix):].strip()
        if len(token) < 32 or len(token) > 256:
            raise AuthenticationFailed('Invalid telemetry device credential.')
        digest = hashlib.sha256(token.encode('utf-8')).hexdigest()
        device = TelemetryDevice.objects.select_related(
            'created_by', 'vehicle', 'workspace'
        ).filter(token_digest=digest, revoked_at__isnull=True).first()
        if device is None:
            raise AuthenticationFailed('Invalid or revoked telemetry device credential.')
        return device.created_by, device

    def authenticate_header(self, request):
        return self.keyword