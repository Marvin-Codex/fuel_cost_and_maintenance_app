from django.urls import path
from rest_framework_simplejwt.views import TokenRefreshView

from .views import (
    IntegrityReportView,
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
    path('integrity/report/', IntegrityReportView.as_view(), name='integrity-report'),
    path('me/', MeView.as_view(), name='me'),
    path('plans/public/', PublicPlanListView.as_view(), name='plan-list-public'),
    path(
        'organizations/public/',
        PublicOrganizationListView.as_view(),
        name='organization-list-public',
    ),
]
