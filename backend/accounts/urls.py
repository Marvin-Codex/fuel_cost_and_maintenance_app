from django.urls import path

from .refresh import SessionTokenRefreshView
from .views import (
    PasswordChangeView,
    SessionDetailView,
    SessionListView,
    SessionRevokeOthersView,
    LoginView,
    MeView,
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
    path('plans/public/', PublicPlanListView.as_view(), name='plan-list-public'),
    path(
        'organizations/public/',
        PublicOrganizationListView.as_view(),
        name='organization-list-public',
    ),
]
