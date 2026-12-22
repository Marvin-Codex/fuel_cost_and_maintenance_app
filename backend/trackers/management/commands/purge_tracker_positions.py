from datetime import timedelta

from django.core.management.base import BaseCommand
from django.utils import timezone

from trackers.models import TrackerPosition


class Command(BaseCommand):
    help = 'Delete tracker positions older than N days (default 90). Run daily from a scheduler.'

    def add_arguments(self, parser):
        parser.add_argument('--days', type=int, default=90)

    def handle(self, *args, **options):
        cutoff = timezone.now() - timedelta(days=options['days'])
        deleted, _ = TrackerPosition.objects.filter(observed_at__lt=cutoff).delete()
        self.stdout.write(f'Deleted {deleted} positions older than {options["days"]} days.')
