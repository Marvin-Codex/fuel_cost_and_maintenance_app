"""Bring EXISTING databases in line with the plan-gating release.

seed_defaults() only creates missing rows, so plans/roles that already exist need the new
permissions and limit keys added here. Nothing an admin customised is removed, except that the
Personal (free) package no longer includes the Pro-only features listed below.
"""
from django.db import migrations

NEW_CODES = {
    "costs.view": ("Analytics", "Per-vehicle cost dashboard and comparison"),
    "fuel.alerts": ("Intelligence", "Fuel anomaly alerts (leak / theft / missed log)"),
    "trips.share": ("Trips", "Share trips with a live link"),
    "reminders.push": ("Maintenance", "Push notifications for service reminders"),
}
PRO_ONLY = ["costs.view", "fuel.alerts", "trips.share", "reminders.push", "predictions.use",
            "analytics.export", "telemetry.manage"]
PLAN_ADD = {  # plan key -> codes to add
    "personal-pro": ["costs.view", "fuel.alerts", "trips.share", "reminders.push", "telemetry.manage"],
    "group": ["costs.view", "fuel.alerts", "trips.share", "reminders.push", "telemetry.manage"],
    "enterprise": list(NEW_CODES),
}
PLAN_LIMITS = {
    "personal-free": {"devices": 0, "share_links": 0, "drivers": 0},
    "personal-pro": {"devices": 5, "share_links": 10, "drivers": 0},
    "group": {"devices": 10, "share_links": 25, "drivers": 3},
    "enterprise": {"devices": None, "share_links": None, "drivers": None},
}
PRICES = {
    "personal-pro": {"monthly": 10000, "currency": "UGX"},
    "group": {"monthly": 25000, "currency": "UGX"},
    "enterprise": {"monthly": 0, "currency": "UGX", "contact_sales": True},
}
ROLE_ADD = {
    "owner": list(NEW_CODES), "admin": list(NEW_CODES),
    "manager": list(NEW_CODES), "member": ["costs.view", "fuel.alerts", "trips.share", "reminders.push"],
}


def forwards(apps, schema_editor):
    Permission = apps.get_model("access", "Permission")
    Plan = apps.get_model("access", "Plan")
    Role = apps.get_model("access", "Role")
    perms = {}
    for code, (group, label) in NEW_CODES.items():
        perms[code], _ = Permission.objects.update_or_create(code=code, defaults={"group": group, "label": label})
    perms.update({p.code: p for p in Permission.objects.all()})

    for key, codes in PLAN_ADD.items():
        plan = Plan.objects.filter(key=key).first()
        if plan:
            plan.entitlements.add(*[perms[c] for c in codes if c in perms])
    for key, extra in PLAN_LIMITS.items():
        plan = Plan.objects.filter(key=key).first()
        if plan:
            plan.limits = {**extra, **plan.limits}  # keep anything already configured
            if key in PRICES and not (plan.price_config or {}).get("monthly"):
                plan.price_config = {**PRICES[key]}
            plan.save()
    free = Plan.objects.filter(key="personal-free").first()
    if free:
        free.entitlements.remove(*[perms[c] for c in PRO_ONLY if c in perms])
    for key, codes in ROLE_ADD.items():
        role = Role.objects.filter(workspace__isnull=True, key=key).first()
        if role:
            role.permissions.add(*[perms[c] for c in codes if c in perms])


class Migration(migrations.Migration):
    dependencies = [("access", "0005_billing_fields")]
    operations = [migrations.RunPython(forwards, migrations.RunPython.noop)]
