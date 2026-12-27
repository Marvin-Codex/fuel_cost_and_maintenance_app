"""Test helpers: put a user's workspace on a paid package so Pro features are reachable."""
from .models import Plan, Workspace


def upgrade(user, plan_key="personal-pro", **limit_overrides):
    ws = Workspace.objects.filter(memberships__user=user, kind="personal").first()
    ws.plan = Plan.objects.get(key=plan_key)
    if limit_overrides:
        ws.limit_overrides = {**ws.limit_overrides, **limit_overrides}
    ws.save()
    return ws
