from access.testing import upgrade
from datetime import timedelta
from decimal import Decimal

from django.urls import reverse
from django.utils import timezone
from rest_framework.test import APITestCase

from accounts.models import User
from fuel.models import FuelRecord
from trips.models import Trip
from vehicles.test_helpers import make_vehicle


class TripFuelEstimateTests(APITestCase):
    def setUp(self):
        self.user = User.objects.create_user(username='tf', password='test-pass-123')
        upgrade(self.user)
        self.vehicle = make_vehicle(self.user, name='Car', license_plate='TF1', odometer_km=1000)
        self.vehicle.tank_capacity_liters = Decimal('50')
        self.vehicle.combined_fuel_consumption_l_100km = Decimal('10')
        self.vehicle.save()
        self.client.force_authenticate(self.user)
        self.t0 = timezone.now() - timedelta(hours=10)

    def refill(self, litres, price='5000', hours_ago=10, full=False, trip=None, **extra):
        return FuelRecord.objects.create(
            owner=self.user, vehicle=self.vehicle, date=(timezone.now() - timedelta(hours=hours_ago)).date(),
            purchased_at=timezone.now() - timedelta(hours=hours_ago), quantity_liters=Decimal(litres),
            unit_price=Decimal(price), is_full_tank=full, trip=trip, fuel_type=self.vehicle.fuel_type, **extra)

    def trip(self, km, start_h=5, end_h=4, **extra):
        return Trip.objects.create(
            owner=self.user, vehicle=self.vehicle, start_location='A', destination='B',
            started_at=timezone.now() - timedelta(hours=start_h), ended_at=timezone.now() - timedelta(hours=end_h),
            distance_km=Decimal(km), **extra)

    def test_estimates_use_vehicle_spec_and_price_and_tank_level(self):
        self.refill('50', full=True, hours_ago=10)
        trip = self.trip('100')
        trip.refresh_from_db()
        self.assertEqual(trip.est_fuel_used_liters, Decimal('10.000'))
        self.assertEqual(trip.est_basis, 'vehicle')
        self.assertEqual(trip.est_price_per_liter, Decimal('5000.00'))
        self.assertEqual(trip.est_fuel_cost, Decimal('50000.00'))
        self.assertEqual(trip.est_tank_start_liters, Decimal('50.00'))
        self.assertEqual(trip.est_tank_end_liters, Decimal('40.00'))

    def test_measured_fuel_is_kept_and_estimate_records_it(self):
        self.refill('50', full=True)
        trip = self.trip('100', fuel_consumed_liters=Decimal('8'))
        trip.refresh_from_db()
        self.assertEqual(trip.fuel_consumed_liters, Decimal('8.000'))
        self.assertEqual(trip.est_fuel_used_liters, Decimal('8.000'))
        self.assertEqual(trip.est_basis, 'measured')

    def test_refill_during_trip_raises_end_level_and_sets_price(self):
        self.refill('50', full=True, hours_ago=10)
        trip = self.trip('100', start_h=5, end_h=1)
        self.refill('20', price='6000', hours_ago=3, trip=trip)
        trip.refresh_from_db()
        self.assertEqual(trip.est_tank_start_liters, Decimal('50.00'))
        self.assertEqual(trip.est_tank_end_liters, Decimal('50.00'))  # 50 + 20 - 10, capped at 50
        self.assertEqual(trip.est_price_per_liter, Decimal('6000.00'))
        self.assertEqual(trip.est_fuel_cost, Decimal('60000.00'))

    def test_attach_via_api_and_fuel_status(self):
        self.refill('50', full=True, hours_ago=10)
        trip = self.trip('100')
        stray = self.refill('15', hours_ago=6)
        status = self.client.get(f'/api/v1/trips/{trip.id}/fuel-status/', {'distance_km': 40}).data
        self.assertIn(str(stray.id), [r['id'] for r in status['attachable']])
        self.assertEqual(status['estimate']['fuel_used_liters'], 4.0)
        patched = self.client.patch(f'/api/v1/fuel/{stray.id}/', {'trip': str(trip.id)}, format='json')
        self.assertEqual(patched.status_code, 200, patched.data)
        status = self.client.get(f'/api/v1/trips/{trip.id}/fuel-status/').data
        self.assertEqual(len(status['attached']), 1)
        self.assertEqual(self.client.get('/api/v1/trips/', {'vehicle': str(self.vehicle.id)}).data['results'][0]['refuelled']['liters'], 15.0)
        self.assertEqual(len(self.client.get('/api/v1/fuel/', {'trip': str(trip.id)}).data['results']), 1)
        self.assertEqual(len(self.client.get('/api/v1/fuel/', {'unattached': '1'}).data['results']), 1)  # the full-tank anchor

    def test_cannot_attach_to_another_vehicles_trip(self):
        other = make_vehicle(self.user, name='Other', license_plate='TF2', odometer_km=10)
        trip = Trip.objects.create(owner=self.user, vehicle=other, start_location='A', destination='B',
                                   started_at=timezone.now() - timedelta(hours=2), ended_at=timezone.now() - timedelta(hours=1),
                                   distance_km=Decimal('5'))
        r = self.refill('10')
        resp = self.client.patch(f'/api/v1/fuel/{r.id}/', {'trip': str(trip.id)}, format='json')
        self.assertEqual(resp.status_code, 400)

    def test_create_refill_with_trip_client_id(self):
        import uuid
        cid = uuid.uuid4()
        trip = self.trip('10', client_id=cid)
        resp = self.client.post('/api/v1/fuel/', {
            'vehicle': str(self.vehicle.id), 'quantity_liters': '12', 'unit_price': '5000',
            'purchased_at': (timezone.now() - timedelta(minutes=5)).isoformat(),
            'trip_client_id': str(cid)}, format='json')
        self.assertEqual(resp.status_code, 201, resp.data)
        self.assertEqual(str(resp.data['trip']), str(trip.id))

    def test_fuel_level_endpoint_uses_estimates_for_unmeasured_trips(self):
        self.refill('50', full=True, hours_ago=10)
        self.trip('100')
        data = self.client.get('/api/v1/fuel/summary/', {'vehicle': str(self.vehicle.id)}).data
        level = data['fuel_level']
        self.assertTrue(level['available'], level)
        self.assertEqual(Decimal(str(level['remaining_liters'])), Decimal('40.00'))
