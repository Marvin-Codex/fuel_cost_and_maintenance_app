import uuid

from django.conf import settings
from django.db import models


class Tracker(models.Model):
    """A hardware GPS tracker (or any device that reports positions) fitted to a vehicle.

    Protocol-neutral on purpose: whatever the device speaks, a gateway or the device itself
    turns it into the normalized position format and calls the ingest API. `protocol` is only
    a label for humans ("gt06", "teltonika"...), nothing in this app branches on it.
    """

    id = models.UUIDField(primary_key=True, default=uuid.uuid4, editable=False)
    workspace = models.ForeignKey('access.Workspace', on_delete=models.CASCADE, related_name='trackers')
    vehicle = models.ForeignKey(
        'vehicles.Vehicle', null=True, blank=True, on_delete=models.SET_NULL, related_name='trackers')
    created_by = models.ForeignKey(
        settings.AUTH_USER_MODEL, on_delete=models.PROTECT, related_name='registered_trackers')
    name = models.CharField(max_length=100)
    # What the device calls itself: IMEI, serial number... Unique across the whole system so two
    # workspaces can never both receive the same device's data.
    identifier = models.CharField(max_length=64, unique=True)
    protocol = models.CharField(max_length=30, blank=True)
    # Only for devices that call the API directly (HTTP / OsmAnd style). Stored hashed.
    token_digest = models.CharField(max_length=64, unique=True)
    created_at = models.DateTimeField(auto_now_add=True)
    revoked_at = models.DateTimeField(null=True, blank=True)

    # Latest known state, kept on the tracker so the live map needs one query, not a scan.
    last_seen_at = models.DateTimeField(null=True, blank=True)  # when we last heard from it
    last_observed_at = models.DateTimeField(null=True, blank=True)  # timestamp of its newest fix
    last_latitude = models.FloatField(null=True, blank=True)
    last_longitude = models.FloatField(null=True, blank=True)
    last_speed_kmh = models.FloatField(null=True, blank=True)
    last_heading = models.FloatField(null=True, blank=True)
    last_ignition = models.BooleanField(null=True, blank=True)
    last_battery_v = models.FloatField(null=True, blank=True)
    last_odometer_m = models.BigIntegerField(null=True, blank=True)

    class Meta:
        ordering = ['name']
        indexes = [models.Index(fields=['workspace', 'revoked_at'], name='tracker_ws_active_idx')]

    def __str__(self):
        return f'{self.name} ({self.identifier})'


class TrackerPosition(models.Model):
    tracker = models.ForeignKey(Tracker, on_delete=models.CASCADE, related_name='positions')
    # Copied at ingest time so history stays with the vehicle the tracker was on then.
    vehicle = models.ForeignKey(
        'vehicles.Vehicle', null=True, on_delete=models.SET_NULL, related_name='tracker_positions')
    latitude = models.FloatField()
    longitude = models.FloatField()
    speed_kmh = models.FloatField(null=True, blank=True)
    heading = models.FloatField(null=True, blank=True)
    altitude_m = models.FloatField(null=True, blank=True)
    satellites = models.PositiveSmallIntegerField(null=True, blank=True)
    hdop = models.FloatField(null=True, blank=True)
    ignition = models.BooleanField(null=True, blank=True)
    odometer_m = models.BigIntegerField(null=True, blank=True)
    battery_v = models.FloatField(null=True, blank=True)
    extra = models.JSONField(default=dict, blank=True)  # anything else the device reports
    observed_at = models.DateTimeField()
    received_at = models.DateTimeField(auto_now_add=True)

    class Meta:
        ordering = ['observed_at']
        constraints = [
            models.UniqueConstraint(fields=['tracker', 'observed_at'], name='tracker_position_once'),
        ]
        indexes = [models.Index(fields=['vehicle', 'observed_at'], name='tracker_pos_vehicle_idx')]
