from rest_framework import generics
from rest_framework.permissions import AllowAny, IsAuthenticated
from rest_framework.response import Response
from rest_framework.views import APIView
from rest_framework_simplejwt.views import TokenObtainPairView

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
