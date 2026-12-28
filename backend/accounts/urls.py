from django.urls import path
from rest_framework_simplejwt.views import TokenRefreshView

from .views import (
    PasswordChangeView,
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
    path('refresh/', TokenRefreshView.as_view(), name='token_refresh'),
    path('password/', PasswordChangeView.as_view(), name='password-change'),
    path('me/', MeView.as_view(), name='me'),
    path('plans/public/', PublicPlanListView.as_view(), name='plan-list-public'),
    path(
        'organizations/public/',
        PublicOrganizationListView.as_view(),
        name='organization-list-public',
    ),
]
