from django.urls import path

from .views import (
    FleetView, HistoryView, OsmAndIngestView, TrackerDetailView, TrackerIngestView,
    TrackerListView, TrackerRevokeView,
)

app_name = 'trackers'

urlpatterns = [
    path('trackers/', TrackerListView.as_view(), name='list'),
    path('trackers/fleet/', FleetView.as_view(), name='fleet'),
    path('trackers/history/', HistoryView.as_view(), name='history'),
    path('trackers/ingest/', TrackerIngestView.as_view(), name='ingest'),
    path('trackers/osmand/', OsmAndIngestView.as_view(), name='osmand'),
    path('trackers/<uuid:tracker_id>/', TrackerDetailView.as_view(), name='detail'),
    path('trackers/<uuid:tracker_id>/revoke/', TrackerRevokeView.as_view(), name='revoke'),
]
