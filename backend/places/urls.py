from rest_framework.routers import DefaultRouter

from django.urls import path

from .live import LiveContentView
from .incidents import IncidentStatsView
from .search import PlaceSearchView
from .views import (
    AuditLogViewSet, CategoryViewSet, FlagViewSet, PlaceEditViewSet, PlaceViewSet,
    HiddenContentView, RoadReportViewSet, SpecializationViewSet,
)

app_name = 'places'

router = DefaultRouter()
router.register('place-categories', CategoryViewSet, basename='place-category')
router.register('road-reports', RoadReportViewSet, basename='road-report')
router.register('community-flags', FlagViewSet, basename='community-flag')
router.register('community-audit', AuditLogViewSet, basename='community-audit')
router.register('place-specializations', SpecializationViewSet, basename='place-specialization')
router.register('place-edits', PlaceEditViewSet, basename='place-edit')
router.register('places', PlaceViewSet, basename='place')

urlpatterns = [
    path('place-search/', PlaceSearchView.as_view(), name='place-search'),
    path('community-live/', LiveContentView.as_view(), name='community-live'),
    path('community-hidden/', HiddenContentView.as_view(), name='community-hidden'),
    path('incident-stats/', IncidentStatsView.as_view(), name='incident-stats'),
] + router.urls
