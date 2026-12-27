import logging

from .anomalies import anomalies_for_record

log = logging.getLogger(__name__)


def notify_fuel_anomalies(record):
    """Push the owner when a new refill looks wrong. Never lets an alert failure break saving a refill."""
    try:
        from notifications import fcm
        from preferences.models import UserPreference

        issues = anomalies_for_record(record)
        if not issues:
            return 0
        prefs = UserPreference.objects.filter(user=record.owner).first()
        if prefs is not None and not prefs.notifications_enabled:
            return 0
        top = sorted(issues, key=lambda i: i['severity'] != 'high')[0]
        vehicle = record.vehicle.name or record.vehicle.license_plate
        return fcm.send_to_user(
            record.owner, f'Unusual fuel use: {vehicle}', top['message'],
            {'type': 'fuel_anomaly', 'record_id': str(record.id), 'vehicle_id': str(record.vehicle_id)},
        )
    except Exception:  # pragma: no cover - alerts are best effort
        log.exception('fuel anomaly alert failed')
        return 0
