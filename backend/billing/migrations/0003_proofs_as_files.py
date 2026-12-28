import billing.models
from django.core.files.base import ContentFile
from django.db import migrations, models


def move_to_files(apps, schema_editor):
    Proof = apps.get_model("billing", "PaymentProof")
    for proof in Proof.objects.all().iterator():
        if proof.data:
            proof.image.save("proof.jpg", ContentFile(bytes(proof.data)), save=True)


class Migration(migrations.Migration):
    dependencies = [("billing", "0002_amount_paid")]

    operations = [
        migrations.AddField(
            model_name="paymentproof",
            name="image",
            field=models.FileField(null=True, upload_to=billing.models.proof_path, max_length=200),
        ),
        migrations.RunPython(move_to_files, migrations.RunPython.noop),
        migrations.RemoveField(model_name="paymentproof", name="data"),
        migrations.AlterField(
            model_name="paymentproof",
            name="image",
            field=models.FileField(upload_to=billing.models.proof_path, max_length=200),
        ),
    ]
