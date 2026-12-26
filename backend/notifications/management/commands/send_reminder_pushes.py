from django.core.management.base import BaseCommand

from notifications.reminders import send_due_reminder_pushes


class Command(BaseCommand):
    help = 'Send push notifications for service reminders that are due soon or overdue. Run it on a schedule (hourly is plenty).'

    def handle(self, *args, **options):
        self.stdout.write(f'Sent {send_due_reminder_pushes()} notification(s).')
