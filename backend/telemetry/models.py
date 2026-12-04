import uuid

from django.conf import settings
from django.db import models


class TelemetryDevice(models.Model):
    id = models.UUIDField(primary_key=True, default=uuid.uuid4, editable=False)
    vehicle = models.ForeignKey(
        'vehicles.Vehicle', on_delete=models.CASCADE, related_name='telemetry_devices'
    )
    workspace = models.ForeignKey(
        'access.Workspace', on_delete=models.CASCADE, related_name='telemetry_devices'
    )
    created_by = models.ForeignKey(
        settings.AUTH_USER_MODEL,
        on_delete=models.PROTECT,
        related_name='registered_telemetry_devices',
    )
    name = models.CharField(max_length=100)
    token_digest = models.CharField(max_length=64, unique=True)
    created_at = models.DateTimeField(auto_now_add=True)
    last_seen_at = models.DateTimeField(null=True, blank=True)
    revoked_at = models.DateTimeField(null=True, blank=True)

    class Meta:
        ordering = ['-created_at']
        indexes = [
            models.Index(fields=['vehicle', 'revoked_at'], name='telem_device_vehicle_idx'),
        ]

    def __str__(self):
        return f'{self.name} ({self.vehicle_id})'


class TelemetryReading(models.Model):
    device = models.ForeignKey(
        TelemetryDevice, on_delete=models.CASCADE, related_name='readings'
    )
    vehicle = models.ForeignKey(
        'vehicles.Vehicle', on_delete=models.CASCADE, related_name='telemetry_readings'
    )
    event_id = models.UUIDField()
    code = models.CharField(max_length=40)
    value = models.FloatField()
    observed_at = models.DateTimeField()
    received_at = models.DateTimeField(auto_now_add=True)

    class Meta:
        ordering = ['-observed_at', '-id']
        constraints = [
            models.UniqueConstraint(
                fields=['device', 'event_id'], name='telem_device_event_unique'
            ),
        ]
        indexes = [
            models.Index(
                fields=['vehicle', 'code', '-observed_at'],
                name='telem_vehicle_code_time_idx',
            ),
        ]