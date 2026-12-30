from django.core.management.base import BaseCommand
from django.utils import timezone

from access.models import Workspace
from access.services import apply_expiry, notify_expiring


class Command(BaseCommand):
    help = "Move workspaces whose paid period ended to their free/scheduled plan. Run daily."

    def handle(self, *args, **options):
        due = Workspace.objects.filter(plan_expires_at__lte=timezone.now()).select_related("plan")
        n = 0
        for ws in due:
            before = ws.plan_id
            if apply_expiry(ws).plan_id != before:
                n += 1
        self.stdout.write(f"Expired {n} workspace plan(s). Warned {notify_expiring()} workspace(s) whose plan ends soon.")
