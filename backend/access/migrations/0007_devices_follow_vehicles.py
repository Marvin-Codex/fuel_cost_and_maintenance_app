from django.db import migrations


def forwards(apps, schema_editor):
    Plan = apps.get_model("access", "Plan")
    for plan in Plan.objects.all():
        if "devices" in plan.limits:
            plan.limits = {k: v for k, v in plan.limits.items() if k != "devices"}
            plan.save(update_fields=["limits"])


class Migration(migrations.Migration):
    dependencies = [("access", "0006_plan_gating_sync")]
    operations = [migrations.RunPython(forwards, migrations.RunPython.noop)]
