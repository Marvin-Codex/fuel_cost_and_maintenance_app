from datetime import timedelta

from django.core.management.base import BaseCommand
from django.utils import timezone

from gallery.models import Media


class Command(BaseCommand):
    help = 'Deletes short videos on road reports after N days (storage cost). Run daily.'

    def add_arguments(self, parser):
        parser.add_argument('--days', type=int, default=30)

    def handle(self, *args, **opts):
        cutoff = timezone.now() - timedelta(days=opts['days'])
        old = Media.objects.filter(
            kind=Media.Kind.VIDEO, purpose=Media.Purpose.REPORT, created_at__lt=cutoff)
        n = 0
        for m in old:   # one by one so the stored files are removed too
            m.delete()
            n += 1
        self.stdout.write(f'Removed {n} old report video(s).')
