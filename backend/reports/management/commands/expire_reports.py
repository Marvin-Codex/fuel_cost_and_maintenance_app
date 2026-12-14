from django.core.management.base import BaseCommand
from reports.services.expiry import expire_due_reports


class Command(BaseCommand):
    help = 'Expire hazard reports whose TTL has passed (run every 5 minutes via cron).'

    def handle(self, *args, **options):
        count = expire_due_reports()
        self.stdout.write(self.style.SUCCESS(f'Expired {count} reports.'))
