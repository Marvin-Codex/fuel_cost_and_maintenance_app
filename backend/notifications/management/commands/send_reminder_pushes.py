from django.core.management.base import BaseCommand

from notifications import fcm
from notifications.models import DeviceToken
from notifications.reminders import send_due_reminder_pushes


class Command(BaseCommand):
    help = 'Send push notifications for service reminders that are due soon or overdue. Run it on a schedule (hourly is plenty).'

    def handle(self, *args, **options):
        problem = fcm.problem()
        if problem:
            self.stderr.write(self.style.ERROR(f'Push is OFF: {problem}'))
        sent = send_due_reminder_pushes()
        self.stdout.write(f'Sent {sent} notification(s). Registered devices: {DeviceToken.objects.count()}.')
