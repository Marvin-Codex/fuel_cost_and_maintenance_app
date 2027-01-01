from django.urls import path

from .staff import ClientDetailView, ClientListView, ClientPasswordView, ClientSuspendView
from .refresh import SessionTokenRefreshView
from .views import (
    PasswordChangeView,
    SessionDetailView,
    SessionListView,
    SessionRevokeOthersView,
    LoginView,
    MeView,
    DeleteAccountChallengeView,
    DeleteAccountView,
    LegalDocumentView,
    LegalIndexView,
    PublicOrganizationListView,
    PublicPlanListView,
    RegisterView,
)

app_name = 'accounts'

urlpatterns = [
    path('register/', RegisterView.as_view(), name='register'),
    path('login/', LoginView.as_view(), name='login'),
    path('refresh/', SessionTokenRefreshView.as_view(), name='token_refresh'),
    path('password/', PasswordChangeView.as_view(), name='password-change'),
    path('sessions/', SessionListView.as_view(), name='session-list'),
    path('sessions/revoke-others/', SessionRevokeOthersView.as_view(), name='session-revoke-others'),
    path('sessions/<uuid:pk>/', SessionDetailView.as_view(), name='session-detail'),
    path('me/', MeView.as_view(), name='me'),
    path('delete-account/challenge/', DeleteAccountChallengeView.as_view(), name='delete-account-challenge'),
    path('delete-account/', DeleteAccountView.as_view(), name='delete-account'),
    path('legal/', LegalIndexView.as_view(), name='legal'),
    path('legal/<slug:slug>/', LegalDocumentView.as_view(), name='legal-document'),
    path('staff/clients/', ClientListView.as_view(), name='staff-clients'),
    path('staff/clients/<uuid:pk>/', ClientDetailView.as_view(), name='staff-client'),
    path('staff/clients/<uuid:pk>/password/', ClientPasswordView.as_view(), name='staff-client-password'),
    path('staff/clients/<uuid:pk>/suspension/', ClientSuspendView.as_view(), name='staff-client-suspension'),
    path('plans/public/', PublicPlanListView.as_view(), name='plan-list-public'),
    path(
        'organizations/public/',
        PublicOrganizationListView.as_view(),
        name='organization-list-public',
    ),
]
