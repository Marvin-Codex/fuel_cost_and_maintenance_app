"""Access app routes: workspaces, plans, roles."""
from django.urls import path
from rest_framework.routers import DefaultRouter

from .views import (
    MembershipViewSet,
    PlanViewSet,
    RoleViewSet,
    SuperRoleListViewSet,
    UserViewSet,
    VehiclePresetViewSet,
    WorkspaceAdminViewSet,
    WorkspaceViewSet,
    permission_catalog,
    superadmin_ml_accuracy,
    superadmin_ml_trips_csv,
    superadmin_overview,
)

router = DefaultRouter()
router.register('workspaces', WorkspaceViewSet, basename='workspace')
router.register('super-workspaces', WorkspaceAdminViewSet, basename='access-workspace')
router.register('super-roles', SuperRoleListViewSet, basename='access-super-role')
router.register('plans', PlanViewSet, basename='access-plan')
router.register('roles', RoleViewSet, basename='access-role')
router.register('users', UserViewSet, basename='access-user')
router.register('memberships', MembershipViewSet, basename='access-membership')
router.register('vehicle-presets', VehiclePresetViewSet, basename='vehicle-preset')

urlpatterns = [
    *router.urls,
    path('superadmin/overview/', superadmin_overview, name='superadmin-overview'),
    path('superadmin/ml/trips.csv', superadmin_ml_trips_csv, name='superadmin-ml-trips'),
    path('superadmin/ml/accuracy/', superadmin_ml_accuracy, name='superadmin-ml-accuracy'),
    path('superadmin/permissions/', permission_catalog, name='superadmin-permissions'),
]