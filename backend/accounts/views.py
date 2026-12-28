from rest_framework import generics
from rest_framework.permissions import AllowAny, IsAuthenticated
from rest_framework.response import Response
from rest_framework.throttling import ScopedRateThrottle
from rest_framework.views import APIView
from rest_framework_simplejwt.authentication import JWTAuthentication
from rest_framework_simplejwt.views import TokenObtainPairView

from .models import CompromisedDevice
from .serializers import (
    AccessPlanSerializer,
    LoginSerializer,
    PublicWorkspaceSerializer,
    RegisterSerializer,
    UserSerializer,
)


class RegisterView(generics.CreateAPIView):
    serializer_class = RegisterSerializer
    permission_classes = [AllowAny]


class LoginView(TokenObtainPairView):
    """POST /api/v1/auth/login/ — username + password → JWT pair + user."""

    serializer_class = LoginSerializer


class PublicPlanListView(generics.ListAPIView):
    """GET /api/v1/auth/plans/public/ — public access packages for registration."""

    permission_classes = [AllowAny]
    serializer_class = AccessPlanSerializer

    def get_queryset(self):
        from access.models import Plan as AccessPlan

        return AccessPlan.objects.filter(
            is_public=True, is_active=True,
        ).prefetch_related('entitlements').order_by('id')


class PublicOrganizationListView(generics.ListAPIView):
    """GET /api/v1/auth/organizations/public/ — active organization workspaces."""

    permission_classes = [AllowAny]
    serializer_class = PublicWorkspaceSerializer

    def get_queryset(self):
        from access.models import Workspace

        return Workspace.objects.filter(
            kind='organization', is_active=True,
        ).only('id', 'name', 'kind').order_by('name')


class MeView(APIView):
    """GET /api/v1/auth/me/ — the authenticated user's own profile."""

    permission_classes = [IsAuthenticated]

    def get(self, request):
        return Response(UserSerializer(request.user).data)


class IntegrityReportView(APIView):
    """The app calls this when it finds itself on a rooted/jailbroken phone. Open to unsigned
    callers (it happens before login), so it is throttled and only stores short strings."""

    authentication_classes = []
    permission_classes = [AllowAny]
    throttle_classes = [ScopedRateThrottle]
    throttle_scope = 'integrity'

    def post(self, request):
        install_id = str(request.data.get('install_id', '')).strip()[:64]
        if len(install_id) < 8:
            return Response({'install_id': 'Required.'}, status=400)
        user = None
        header = request.headers.get('Authorization', '')
        if header.startswith('Bearer '):
            try:
                user = JWTAuthentication().get_user(
                    JWTAuthentication().get_validated_token(header[7:].encode())
                )
            except Exception:  # an expired/invalid token just means "not linked to a user"
                user = None
        fields = {
            'platform': str(request.data.get('platform', ''))[:10],
            'reason': str(request.data.get('reason', ''))[:200],
            'app_version': str(request.data.get('app_version', ''))[:30],
        }
        device, created = CompromisedDevice.objects.get_or_create(
            install_id=install_id, defaults={**fields, 'user': user}
        )
        if not created:
            for key, value in fields.items():
                setattr(device, key, value)
            if user is not None:
                device.user = user
            device.reports += 1
            device.save()
        return Response({'flagged': True}, status=201 if created else 200)
