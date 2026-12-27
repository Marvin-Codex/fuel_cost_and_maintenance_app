from datetime import timedelta
from decimal import Decimal

from django.utils import timezone
from rest_framework.test import APITestCase

from accounts.models import User
from fuel.models import FuelRecord
from trips.ml_dataset import COLUMNS, accuracy_report, trip_rows
from trips.models import Trip
from vehicles.test_helpers import make_vehicle


class MlDatasetTests(APITestCase):
    def setUp(self):
        self.user = User.objects.create_user(username='ml', password='test-pass-123')
        self.vehicle = make_vehicle(self.user, name='Car', license_plate='SECRET-PLATE', odometer_km=1000)
        self.vehicle.combined_fuel_consumption_l_100km = Decimal('10')
        self.vehicle.save()

    def refill(self, litres, odo, hours_ago):
        when = timezone.now() - timedelta(hours=hours_ago)
        return FuelRecord.objects.create(
            owner=self.user, vehicle=self.vehicle, date=when.date(), purchased_at=when,
            quantity_liters=Decimal(litres), unit_price=Decimal('5000'), is_full_tank=True,
            odometer_km=odo, fuel_type=self.vehicle.fuel_type)

    def trip(self, km, hours_ago, **extra):
        return Trip.objects.create(
            owner=self.user, vehicle=self.vehicle, start_location='Home', destination='Work', notes='private',
            started_at=timezone.now() - timedelta(hours=hours_ago),
            ended_at=timezone.now() - timedelta(hours=hours_ago - 1), distance_km=Decimal(km), **extra)

    def seed(self):
        self.refill('40', 1000, 30)
        self.trip('100', 20)
        self.trip('100', 10)
        self.refill('24', 1200, 2)  # 24 L over 200 km = 12 L/100 km

    def test_rows_hold_features_and_labels_but_nothing_identifying(self):
        self.seed()
        rows = trip_rows()
        self.assertEqual(len(rows), 2)
        self.assertEqual(set(rows[0]), set(COLUMNS))
        self.assertEqual(rows[0]['label_source'], 'estimated')
        blob = str(rows)
        for private in ('SECRET-PLATE', 'Home', 'Work', 'private'):
            self.assertNotIn(private, blob)

    def test_accuracy_compares_estimates_with_the_tank(self):
        self.seed()
        report = accuracy_report()
        self.assertEqual(report['summary']['intervals'], 1)
        row = report['intervals'][0]
        self.assertEqual(row['actual_l100'], 12.0)
        self.assertEqual(row['trip_km'], 200.0)
        self.assertIsNotNone(row['error_percent'])
        self.assertEqual(report['summary']['trips']['total'], 2)

    def test_only_platform_admins_can_download(self):
        self.seed()
        self.client.force_authenticate(self.user)
        self.assertEqual(self.client.get('/api/v1/access/superadmin/ml/trips.csv').status_code, 403)
        self.assertEqual(self.client.get('/api/v1/access/superadmin/ml/accuracy/').status_code, 403)
        admin = User.objects.create_superuser(username='root', password='test-pass-123')
        self.client.force_authenticate(admin)
        csv_response = self.client.get('/api/v1/access/superadmin/ml/trips.csv')
        self.assertEqual(csv_response.status_code, 200)
        self.assertTrue(csv_response.content.decode().startswith('trip_id,vehicle_id'))
        self.assertEqual(self.client.get('/api/v1/access/superadmin/ml/accuracy/').status_code, 200)
