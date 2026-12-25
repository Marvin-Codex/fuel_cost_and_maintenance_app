"""Recurring service reminders: roll the next one forward when a service is done."""
import calendar
from datetime import date

from django.utils import timezone

from .models import MaintenanceReminder


def add_months(day, months):
    index = day.month - 1 + months
    year, month = day.year + index // 12, index % 12 + 1
    return date(year, month, min(day.day, calendar.monthrange(year, month)[1]))


def next_due(reminder, odometer_km, done_on):
    """(due_date, due_odometer_km) for the reminder after one done at this reading and date."""
    due_km = (
        odometer_km + reminder.repeat_every_km if reminder.repeat_every_km else None
    )
    due_date = (
        add_months(done_on, reminder.repeat_every_months)
        if reminder.repeat_every_months else None
    )
    return due_date, due_km


def finish_reminder(reminder, odometer_km, done_on):
    """Mark an open reminder done and, if it repeats, create the next one. Returns the next."""
    reminder.status = MaintenanceReminder.COMPLETED
    reminder.completed_at = timezone.now()
    reminder.save(update_fields=['status', 'completed_at', 'updated_at'])
    if not (reminder.repeat_every_km or reminder.repeat_every_months):
        return None
    due_date, due_km = next_due(reminder, odometer_km, done_on)
    return MaintenanceReminder.objects.create(
        owner=reminder.owner,
        organization=reminder.organization,
        vehicle=reminder.vehicle,
        service_type=reminder.service_type,
        due_date=due_date,
        due_odometer_km=due_km,
        repeat_every_km=reminder.repeat_every_km,
        repeat_every_months=reminder.repeat_every_months,
        remind_before_km=reminder.remind_before_km,
        remind_before_days=reminder.remind_before_days,
        notes=reminder.notes,
    )


def roll_reminders_for_record(record):
    """A service was logged: close the open reminders for that service and schedule the next."""
    open_reminders = MaintenanceReminder.objects.filter(
        vehicle=record.vehicle,
        status=MaintenanceReminder.OPEN,
        service_type__iexact=record.service_type.strip(),
        # Never touch a reminder created after this record (e.g. one rolled by a repeated request).
        created_at__lte=record.created_at,
    ).select_related('vehicle')
    base_km = record.odometer_km or record.vehicle.odometer_km
    for reminder in open_reminders:
        # A backdated service from before the reminder existed does not count.
        if record.service_date < timezone.localtime(reminder.created_at).date():
            continue
        finish_reminder(reminder, base_km, record.service_date)
