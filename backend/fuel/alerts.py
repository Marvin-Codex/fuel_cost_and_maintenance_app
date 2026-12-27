import logging

from .anomalies import anomalies_for_record

log = logging.getLogger(__name__)


def _owner_can(user, vehicle, code):
    """Does this user's package + role include `code` in the vehicle's workspace?"""
    from access.services import AccessDenied, resolve_access

    if vehicle.workspace_id is None:
        return False
    try:
        return resolve_access(user, vehicle.workspace).can(code)
    except AccessDenied:
        return False


def notify_fuel_anomalies(record):
    """Push the owner when a new refill looks wrong. Never lets an alert failure break saving a refill."""
    try:
        from notifications import fcm
        from preferences.models import UserPreference

        if not _owner_can(record.owner, record.vehicle, 'fuel.alerts'):
            return 0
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
