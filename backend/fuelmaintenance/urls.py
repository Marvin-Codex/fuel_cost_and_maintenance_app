"""
URL configuration for fuelmaintenance project.
"""
from django.contrib import admin
from django.urls import include, path
from drf_spectacular.views import SpectacularAPIView, SpectacularSwaggerView
from django.conf import settings
from rest_framework.permissions import AllowAny, IsAdminUser

from access.drf import my_access

from django.urls import re_path
from gallery.views import serve_public_file

urlpatterns = [
    # Local-disk pictures: /media/avatars/<id>/..., /media/places/..., etc. (not used with R2).
    re_path(r'^media/(?P<path>(?:avatars|places|reports|vehicles)/.+)$', serve_public_file, name='gallery-file'),
    path('admin/', admin.site.urls),
    # Offline-first access snapshot (spec �9): cached by web + Flutter.
    path('api/v1/auth/me/access/', my_access, name='my-access'),
    path('api/me/access/', my_access, name='my-access-short'),
    # Web auth (SimpleJWT) � matches the frontend api/auth.js contract.
    path('api/v1/auth/', include('accounts.urls')),
    path('api/v1/access/', include('access.urls')),
    # Resource APIs.
    path('api/v1/', include('vehicles.urls')),
    path('api/v1/', include('fuel.urls')),
    path('api/v1/', include('trips.urls')),
    path('api/v1/', include('maintenance.urls')),
    path('api/v1/system/', include('preferences.urls')),
    path('api/v1/dashboard/', include('dashboard.urls')),
    # Routing proxy (same-origin OSRM for the trip map).
    path('api/v1/', include('routing.urls')),
    path('api/v1/', include('telemetry.urls')),
    # Community map (global data; not workspace-scoped).
    path('api/v1/', include('places.urls')),
    path('api/v1/', include('gallery.urls')),
    path('api/v1/', include('trackers.urls')),
    path('api/v1/notifications/', include('notifications.urls')),
    path('api/v1/contributions/', include('contributions.urls')),
    path('api/v1/appeals/', include('appeals.urls')),
    path('api/v1/billing/', include('billing.urls')),
    # OpenAPI schema (public � both clients codegen/reference from it).
    path(
        'api/schema/',
        SpectacularAPIView.as_view(permission_classes=[AllowAny] if settings.DEBUG else [IsAdminUser]),
        name='schema',
    ),
    path(
        'api/docs/',
        SpectacularSwaggerView.as_view(url_name='schema', permission_classes=[AllowAny] if settings.DEBUG else [IsAdminUser]),
        name='docs',
    ),
]
