from django.utils import timezone
from rest_framework import generics
from rest_framework.permissions import AllowAny, IsAuthenticated
from rest_framework.response import Response
from rest_framework.throttling import ScopedRateThrottle
from rest_framework.views import APIView
from rest_framework_simplejwt.views import TokenObtainPairView

from .sessions import start_session, token_pair
from .throttles import LoginAddressThrottle, LoginUsernameThrottle, RegisterAddressThrottle
from .serializers import (
    AccessPlanSerializer,
    LoginSerializer,
    PasswordChangeSerializer,
    ProfileUpdateSerializer,
    PublicWorkspaceSerializer,
    RegisterSerializer,
    UserSerializer,
)


class RegisterView(generics.CreateAPIView):
    serializer_class = RegisterSerializer
    permission_classes = [AllowAny]
    throttle_classes = [RegisterAddressThrottle]

    def perform_create(self, serializer):
        user = serializer.save()
        from notifications.service import notify
        notify(user, 'welcome', 'Welcome aboard',
               'You start on the Free package. A paid package starts once your payment is made and confirmed.',
               {'screen': 'billing'}, push=False)


class LoginView(TokenObtainPairView):
    """POST /api/v1/auth/login/ — username + password → JWT pair + user."""

    serializer_class = LoginSerializer
    throttle_classes = [LoginAddressThrottle, LoginUsernameThrottle]


class LegalIndexView(APIView):
    """GET /api/v1/auth/legal/ - the current version and the list of documents (public)."""

    permission_classes = [AllowAny]
    authentication_classes = []

    def get(self, request):
        from .legal import index
        return Response(index())


class LegalDocumentView(APIView):
    """GET /api/v1/auth/legal/<slug>/ - one document as sections (public)."""

    permission_classes = [AllowAny]
    authentication_classes = []

    def get(self, request, slug):
        from django.http import Http404
        from .legal import document
        doc = document(slug)
        if doc is None:
            raise Http404
        return Response(doc)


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
        return Response(UserSerializer(request.user, context={'request': request}).data)

    def patch(self, request):
        serializer = ProfileUpdateSerializer(request.user, data=request.data, partial=True)
        serializer.is_valid(raise_exception=True)
        serializer.save()
        return Response(UserSerializer(request.user, context={'request': request}).data)


class PasswordChangeView(APIView):
    """POST /api/v1/auth/password/ — change the signed-in user's own password."""

    permission_classes = [IsAuthenticated]
    throttle_classes = [ScopedRateThrottle]
    throttle_scope = 'password_change'

    def post(self, request):
        serializer = PasswordChangeSerializer(data=request.data, context={'request': request})
        serializer.is_valid(raise_exception=True)
        user = request.user
        user.set_password(serializer.validated_data['new_password'])
        user.tokens_valid_after = timezone.now()
        user.must_change_password = False
        user.save(update_fields=['password', 'tokens_valid_after', 'must_change_password'])
        # Sign out every other device; this one continues on a fresh token pair.
        current = current_session(request) or start_session(user, request)
        user.sessions.filter(revoked_at__isnull=True).exclude(pk=current.pk).update(
            revoked_at=timezone.now()
        )
        return Response({'detail': 'Password updated.', **token_pair(user, current)})


class DeleteAccountChallengeView(APIView):
    """POST /api/v1/auth/delete-account/challenge/ -> a random text to retype, and anything in the way."""

    permission_classes = [IsAuthenticated]
    throttle_classes = [ScopedRateThrottle]
    throttle_scope = 'password_change'

    def post(self, request):
        from .deletion import blockers, new_challenge
        return Response({**new_challenge(request.user), 'blockers': blockers(request.user)})


class DeleteAccountView(APIView):
    """POST /api/v1/auth/delete-account/ {token, typed, password} -> permanently deletes the account."""

    permission_classes = [IsAuthenticated]
    throttle_classes = [ScopedRateThrottle]
    throttle_scope = 'password_change'

    def post(self, request):
        from rest_framework.exceptions import ValidationError
        from .deletion import blockers, check_challenge, delete_account
        user = request.user
        if not user.check_password(str(request.data.get('password') or '')):
            raise ValidationError({'detail': 'Your password is incorrect.'})
        check_challenge(user, request.data.get('token'), request.data.get('typed'))
        reasons = blockers(user)
        if reasons:
            raise ValidationError({'detail': reasons[0], 'blockers': reasons})
        delete_account(user)
        return Response(status=204)


def current_session(request):
    sid = getattr(request.auth, 'get', lambda *_: None)('sid')
    if not sid:
        return None
    return request.user.sessions.filter(pk=sid, revoked_at__isnull=True).first()


def _session_dict(session, current_id):
    return {
        'id': str(session.id),
        'device': session.device_label or 'Unknown device',
        'ip_address': session.ip_address,
        'created_at': session.created_at,
        'last_seen_at': session.last_seen_at,
        'current': str(session.id) == current_id,
    }


class SessionListView(APIView):
    """GET /api/v1/auth/sessions/ — the devices currently signed in to this account."""

    permission_classes = [IsAuthenticated]

    def get(self, request):
        current_id = str(getattr(request.auth, 'get', lambda *_: '')('sid') or '')
        rows = request.user.sessions.filter(revoked_at__isnull=True)
        return Response([_session_dict(row, current_id) for row in rows])


class SessionDetailView(APIView):
    """DELETE /api/v1/auth/sessions/<id>/ — sign that device out."""

    permission_classes = [IsAuthenticated]

    def delete(self, request, pk):
        updated = request.user.sessions.filter(pk=pk, revoked_at__isnull=True).update(
            revoked_at=timezone.now()
        )
        if not updated:
            return Response(status=404)
        return Response(status=204)


class SessionRevokeOthersView(APIView):
    """POST /api/v1/auth/sessions/revoke-others/ — sign out every device except this one."""

    permission_classes = [IsAuthenticated]

    def post(self, request):
        current = current_session(request)
        rows = request.user.sessions.filter(revoked_at__isnull=True)
        if current:
            rows = rows.exclude(pk=current.pk)
        return Response({'signed_out': rows.update(revoked_at=timezone.now())})
