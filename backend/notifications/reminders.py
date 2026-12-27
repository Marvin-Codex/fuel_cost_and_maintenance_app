from fuel.alerts import _owner_can
from maintenance.models import MaintenanceReminder
from maintenance.serializers import MaintenanceReminderSerializer
from preferences.models import UserPreference

from . import fcm


def _wording(reminder, status):
    vehicle = reminder.vehicle.name or reminder.vehicle.license_plate
    if status == 'overdue':
        return f'{reminder.service_type} is overdue', f'{vehicle} needs this service now.'
    return f'{reminder.service_type} is due soon', f'{vehicle} will need this service shortly.'


def send_due_reminder_pushes():
    """Push each open reminder once per status (due soon, then overdue). Returns notifications sent."""
    sent = 0
    reminders = MaintenanceReminder.objects.filter(status=MaintenanceReminder.OPEN).select_related('vehicle', 'owner')
    for reminder in reminders:
        status = MaintenanceReminderSerializer(reminder).data['computed_status']
        if status not in ('overdue', 'due_soon'):
            if reminder.notified_status:  # rescheduled or back in good shape: the next time it is due, tell them again
                reminder.notified_status = ''
                reminder.save(update_fields=['notified_status'])
            continue
        if reminder.notified_status == status:
            continue
        if not _owner_can(reminder.owner, reminder.vehicle, 'reminders.push'):
            continue
        prefs = UserPreference.objects.filter(user=reminder.owner).first()
        if prefs is not None and not prefs.notifications_enabled:
            continue
        title, body = _wording(reminder, status)
        pushed = fcm.send_to_user(reminder.owner, title, body, {'type': 'reminder', 'reminder_id': reminder.id, 'status': status})
        if pushed:
            reminder.notified_status = status
            reminder.save(update_fields=['notified_status'])
            sent += pushed
    return sent
