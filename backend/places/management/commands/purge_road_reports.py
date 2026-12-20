from datetime import timedelta

from django.core.management.base import BaseCommand
from django.utils import timezone

from places.models import RoadReport


class Command(BaseCommand):
    help = 'Delete road reports that expired (or were cleared/hidden) more than N days ago.'

    def add_arguments(self, parser):
        parser.add_argument('--days', type=int, default=7)

    def handle(self, *args, **opts):
        cutoff = timezone.now() - timedelta(days=opts['days'])
        deleted, _ = RoadReport.objects.filter(expires_at__lt=cutoff).delete()
        self.stdout.write(f'Deleted {deleted} old road reports.')
