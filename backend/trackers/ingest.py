"""Store normalized positions and keep each tracker's "latest" snapshot current."""
from django.db import transaction
from django.utils import timezone

from .models import Tracker, TrackerPosition

FIELDS = ('speed_kmh', 'heading', 'altitude_m', 'satellites', 'hdop', 'ignition', 'odometer_m', 'battery_v')


@transaction.atomic
def store_positions(tracker, positions):
    """Save `positions` (validated dicts) for `tracker`. Returns (accepted, duplicates).

    A fix the tracker already sent (same observed_at) is a duplicate, not an error: devices
    and gateways resend after a dropped connection, and that must be harmless.
    """
    rows = {}
    for p in positions:
        rows[p['observed_at']] = TrackerPosition(
            tracker=tracker,
            vehicle=tracker.vehicle,
            latitude=p['latitude'],
            longitude=p['longitude'],
            observed_at=p['observed_at'],
            extra=p.get('extra') or {},
            **{f: p.get(f) for f in FIELDS},
        )
    wanted = sorted(rows)
    existing = set(
        TrackerPosition.objects.filter(tracker=tracker, observed_at__in=wanted)
        .values_list('observed_at', flat=True)
    )
    fresh = [rows[t] for t in wanted if t not in existing]
    TrackerPosition.objects.bulk_create(fresh, ignore_conflicts=True)

    now = timezone.now()
    fields = ['last_seen_at']
    tracker.last_seen_at = now
    if fresh:
        newest = fresh[-1]
        # Only move the snapshot forward: a late, out-of-order batch must not rewind it.
        if tracker.last_observed_at is None or newest.observed_at > tracker.last_observed_at:
            tracker.last_observed_at = newest.observed_at
            tracker.last_latitude = newest.latitude
            tracker.last_longitude = newest.longitude
            tracker.last_speed_kmh = newest.speed_kmh
            tracker.last_heading = newest.heading
            tracker.last_ignition = newest.ignition
            tracker.last_battery_v = newest.battery_v
            tracker.last_odometer_m = newest.odometer_m
            fields += [
                'last_observed_at', 'last_latitude', 'last_longitude', 'last_speed_kmh',
                'last_heading', 'last_ignition', 'last_battery_v', 'last_odometer_m',
            ]
    tracker.save(update_fields=fields)
    return len(fresh), len(rows) - len(fresh)
