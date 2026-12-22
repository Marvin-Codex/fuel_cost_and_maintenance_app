from datetime import date, timedelta
from decimal import Decimal

from django.urls import reverse
from django.utils import timezone
from rest_framework.test import APITestCase

from accounts.models import User
from fuel.models import FuelRecord
from vehicles.test_helpers import make_vehicle

from .fuel_efficiency import trip_fuel
from .models import Trip


class TripFuelEfficiencyTests(APITestCase):
    def setUp(self):
        self.owner = User.objects.create_user(username='fuel-eff', password='test-pass-123')
        self.vehicle = make_vehicle(self.owner, name='Hilux', license_plate='FE1', odometer_km=1000)
        self.start = timezone.now() - timedelta(days=1)
        self.client.force_authenticate(self.owner)

    def trip(self, km, liters=None, price=None, offset=0):
        return Trip.objects.create(
            owner=self.owner, vehicle=self.vehicle, start_location='A', destination='B',
            started_at=self.start - timedelta(hours=offset), ended_at=self.start - timedelta(hours=offset) + timedelta(minutes=30),
            distance_km=Decimal(str(km)), fuel_consumed_liters=None if liters is None else Decimal(str(liters)),
            fuel_price_per_liter=None if price is None else Decimal(str(price)))

    def test_measured_trip_is_compared_with_the_vehicles_other_trips(self):
        self.trip(100, 10, offset=5)
        self.trip(100, 10, offset=4)
        t = self.trip(50, 6, price=5000)  # 12 L/100 km vs baseline 10
        f = trip_fuel(t, None, include_refills=False)
        self.assertEqual(f['basis'], 'measured')
        self.assertEqual(f['l_per_100km'], 12.0)
        self.assertEqual(f['km_per_l'], 8.33)
        self.assertEqual(f['cost'], 30000.0)
        self.assertEqual((f['baseline_l_per_100km'], f['baseline_source']), (10.0, 'trips'))
        self.assertEqual(f['vs_baseline_percent'], 20.0)

    def test_unmeasured_trip_is_estimated_from_refills_and_labelled(self):
        FuelRecord.objects.create(owner=self.owner, vehicle=self.vehicle, date=date.today() - timedelta(days=9),
                                  odometer_km=1000, quantity_liters=40, unit_price=5000, is_full_tank=True)
        FuelRecord.objects.create(owner=self.owner, vehicle=self.vehicle, date=date.today() - timedelta(days=2),
                                  odometer_km=1500, quantity_liters=50, unit_price=5000, is_full_tank=True)  # 10 L/100 km
        t = self.trip(80)
        f = trip_fuel(t, None, include_refills=True)
        self.assertEqual((f['basis'], f['baseline_source']), ('estimated', 'refills'))
        self.assertEqual(f['liters'], 8.0)
        self.assertEqual(f['l_per_100km'], 10.0)
        self.assertIsNone(f['vs_baseline_percent'])

    def test_refills_are_ignored_without_fuel_access(self):
        FuelRecord.objects.create(owner=self.owner, vehicle=self.vehicle, date=date.today() - timedelta(days=9),
                                  odometer_km=1000, quantity_liters=40, unit_price=5000, is_full_tank=True)
        FuelRecord.objects.create(owner=self.owner, vehicle=self.vehicle, date=date.today() - timedelta(days=2),
                                  odometer_km=1500, quantity_liters=50, unit_price=5000, is_full_tank=True)
        f = trip_fuel(self.trip(80), None, include_refills=False)
        self.assertIsNone(f['basis'])
        self.assertIsNone(f['baseline_l_per_100km'])

    def test_no_data_means_no_number_rather_than_a_guess(self):
        f = trip_fuel(self.trip(80), None, include_refills=True)
        self.assertEqual((f['basis'], f['liters'], f['l_per_100km']), (None, None, None))

    def test_track_endpoint_returns_fuel_estimate(self):
        self.trip(100, 8, offset=3)
        t = self.trip(10)
        res = self.client.get(reverse('trips:trip-track', args=[t.id]))
        self.assertEqual(res.status_code, 200, res.data)
        fuel = res.data['fuel']
        self.assertEqual((fuel['basis'], fuel['liters']), ('estimated', 0.8))
