from datetime import timedelta

from django.core.management.base import BaseCommand
from django.utils import timezone

from places.models import RoadReport


class Command(BaseCommand):
    help = (
        'Road reports are kept as history for the incident statistics, so by default this deletes '
        'nothing. Pass --days N to remove reports that expired more than N days ago (N >= 365).'
    )

    def add_arguments(self, parser):
        parser.add_argument('--days', type=int, default=None)

    def handle(self, *args, **opts):
        days = opts['days']
        if days is None:
            self.stdout.write('History is kept: nothing deleted. Use --days N (>= 365) to purge.')
            return
        if days < 365:
            self.stderr.write('Refusing to purge less than a year of incident history.')
            return
        cutoff = timezone.now() - timedelta(days=days)
        deleted, _ = RoadReport.objects.filter(expires_at__lt=cutoff).delete()
        self.stdout.write(f'Deleted {deleted} road reports older than {days} days.')
