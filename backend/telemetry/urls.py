from django.urls import path

from .views import (
    TelemetryDeviceRevokeView,
    TelemetryDeviceView,
    TelemetryHistoryView,
    TelemetryIngestView,
    TelemetryLatestView,
)

app_name = 'telemetry'

urlpatterns = [
    path('telemetry/devices/', TelemetryDeviceView.as_view(), name='device-list'),
    path(
        'telemetry/devices/<uuid:device_id>/revoke/',
        TelemetryDeviceRevokeView.as_view(),
        name='device-revoke',
    ),
    path('telemetry/ingest/', TelemetryIngestView.as_view(), name='ingest'),
    path('telemetry/latest/', TelemetryLatestView.as_view(), name='latest'),
    path('telemetry/history/', TelemetryHistoryView.as_view(), name='history'),
]