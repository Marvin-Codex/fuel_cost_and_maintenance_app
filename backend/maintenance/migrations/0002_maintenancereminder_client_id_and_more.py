from django.db import migrations, models


class Migration(migrations.Migration):

    dependencies = [
        ('maintenance', '0001_initial'),
    ]

    operations = [
        migrations.AddField(
            model_name='maintenancereminder',
            name='client_id',
            field=models.UUIDField(blank=True, null=True),
        ),
        migrations.AddConstraint(
            model_name='maintenancereminder',
            constraint=models.UniqueConstraint(
                condition=models.Q(('client_id__isnull', False)),
                fields=('owner', 'client_id'),
                name='reminder_owner_client_id_unique',
            ),
        ),
    ]
