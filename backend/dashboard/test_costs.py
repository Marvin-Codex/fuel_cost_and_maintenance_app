from access.testing import upgrade
from datetime import date, datetime, timedelta, timezone as tz
from decimal import Decimal
from unittest import mock

from django.urls import reverse
from rest_framework.test import APITestCase

from accounts.models import User
from fuel.anomalies import detect_for_vehicle
from fuel.models import FuelRecord
from maintenance.models import MaintenanceRecord
from trips.models import Trip
from vehicles.test_helpers import make_vehicle


def refill(owner, vehicle, day, litres, odo=None, full=True, price=5000):
    return FuelRecord.objects.create(
        owner=owner, vehicle=vehicle, date=day, quantity_liters=Decimal(litres), unit_price=Decimal(price),
        odometer_km=odo, is_full_tank=full, fuel_type=vehicle.fuel_type)


class CostDashboardTests(APITestCase):
    def setUp(self):
        self.owner = User.objects.create_user(username='cost-owner', password='test-pass-123')
        upgrade(self.owner)
        self.cheap = make_vehicle(self.owner, name='Vitz', license_plate='C1')
        self.dear = make_vehicle(self.owner, name='Hilux', license_plate='C2')
        self.idle = make_vehicle(self.owner, name='Spare', license_plate='C3')
        self.client.force_authenticate(user=self.owner)
        start = datetime(2026, 3, 3, 8, 0, tzinfo=tz.utc)
        for veh, litres, km in [(self.cheap, 10, 100), (self.dear, 30, 100)]:
            refill(self.owner, veh, date(2026, 3, 2), litres, price=5000)
            for i in range(2):
                Trip.objects.create(owner=self.owner, vehicle=veh, start_location='A', destination='B',
                                    started_at=start + timedelta(days=i), ended_at=start + timedelta(days=i, hours=1),
                                    distance_km=Decimal(km // 2))
        MaintenanceRecord.objects.create(owner=self.owner, vehicle=self.dear, service_type='Oil Change',
                                         service_date=date(2026, 4, 1), cost=Decimal('50000'), odometer_km=100)

    def test_cost_per_km_trip_month_and_ranking(self):
        data = self.client.get(reverse('dashboard:costs')).data
        by_name = {v['name']: v for v in data['vehicles']}
        self.assertEqual(by_name['Vitz']['total_cost'], 50000)
        self.assertEqual(by_name['Vitz']['cost_per_km'], 500.0)
        self.assertEqual(by_name['Vitz']['cost_per_trip'], 25000.0)  # 500/km x 50 km average trip
        self.assertEqual(by_name['Hilux']['total_cost'], 150000 + 50000)
        self.assertEqual(by_name['Hilux']['cost_per_km'], 2000.0)
        self.assertEqual([m['month'] for m in by_name['Hilux']['monthly']], ['2026-03', '2026-04'])
        self.assertEqual(by_name['Hilux']['avg_monthly_cost'], 100000.0)
        self.assertEqual((by_name['Vitz']['rank'], by_name['Hilux']['rank']), (1, 2))
        self.assertIsNone(by_name['Spare']['rank'])
        self.assertFalse(by_name['Spare']['comparable'])
        c = data['comparison']
        self.assertEqual((c['cheapest_name'], c['dearest_name']), ('Vitz', 'Hilux'))
        self.assertEqual(c['saving_per_100km'], 150000.0)

    def test_short_distance_vehicle_is_not_ranked(self):
        refill(self.owner, self.idle, date(2026, 3, 5), 5)
        Trip.objects.create(owner=self.owner, vehicle=self.idle, start_location='A', destination='B',
                            started_at=datetime(2026, 3, 5, 8, tzinfo=tz.utc), ended_at=datetime(2026, 3, 5, 9, tzinfo=tz.utc),
                            distance_km=Decimal('2'))
        spare = {v['name']: v for v in self.client.get(reverse('dashboard:costs')).data['vehicles']}['Spare']
        self.assertFalse(spare['comparable'])
        self.assertIsNone(spare['rank'])

    def test_date_filter_and_other_users_cannot_see_vehicles(self):
        data = self.client.get(reverse('dashboard:costs'), {'from': '2026-04-01'}).data
        self.assertEqual({v['name']: v['total_cost'] for v in data['vehicles']}['Hilux'], 50000)
        stranger = User.objects.create_user(username='stranger', password='test-pass-123')
        upgrade(stranger)
        self.client.force_authenticate(user=stranger)
        self.assertEqual(self.client.get(reverse('dashboard:costs')).data['vehicles'], [])

    def test_login_required(self):
        self.client.force_authenticate(user=None)
        self.assertIn(self.client.get(reverse('dashboard:costs')).status_code, (401, 403))
        self.assertIn(self.client.get(reverse('dashboard:fuel-anomalies')).status_code, (401, 403))


def drive(owner, vehicle, day, km):
    at = datetime(day.year, day.month, day.day, 8, 0, tzinfo=tz.utc)
    return Trip.objects.create(owner=owner, vehicle=vehicle, start_location='A', destination='B',
                               started_at=at, ended_at=at + timedelta(hours=1), distance_km=Decimal(km))


class FuelAnomalyTests(APITestCase):
    def setUp(self):
        self.owner = User.objects.create_user(username='anom-owner', password='test-pass-123')
        upgrade(self.owner)
        self.car = make_vehicle(self.owner, name='Premio', license_plate='A1',
                                tank_capacity_liters=Decimal('60'), combined_fuel_consumption_l_100km=Decimal('8'))
        self.client.force_authenticate(user=self.owner)
        self.start = date.today() - timedelta(days=90)

    def detect(self):
        from fuel.anomalies import load_for_vehicle
        records, trips = load_for_vehicle(self.car)
        return detect_for_vehicle(self.car, records, trips)

    def steady(self, cycles=8):
        """A 20 L start, then 500 km of trips and a 40 L refill (8 L/100km) per cycle. Not full tanks, no odometer."""
        day = self.start
        refill(self.owner, self.car, day, 20, full=False)
        for _ in range(cycles):
            drive(self.owner, self.car, day + timedelta(days=4), 500)
            day += timedelta(days=5)
            refill(self.owner, self.car, day, 40, full=False)
        return day

    def test_normal_history_raises_nothing(self):
        self.steady()
        self.assertEqual(self.detect(), [])
        self.assertEqual(self.client.get(reverse('dashboard:fuel-anomalies')).data['count'], 0)

    def test_fuel_logged_far_beyond_the_distance_is_flagged_as_an_estimate(self):
        day = self.steady()
        found = []
        for n in range(1, 4):  # three big refills with no driving between them
            refill(self.owner, self.car, day + timedelta(days=n), 60, full=False)
        found = [a for a in self.detect() if a['code'] == 'consumption_high']
        self.assertEqual(len(found), 2)  # the 2nd and 3rd; the 1st is still explained by the tank
        self.assertTrue(all(a['estimate'] for a in found))
        self.assertIn('Estimate', found[0]['message'])
        self.assertEqual(found[-1]['usual_l_per_100km'], 8.0)
        data = self.client.get(reverse('dashboard:fuel-anomalies')).data
        self.assertEqual(data['count'], 2)

    def test_one_big_refill_after_a_long_drive_is_not_flagged(self):
        day = self.steady()
        drive(self.owner, self.car, day + timedelta(days=4), 700)
        refill(self.owner, self.car, day + timedelta(days=5), 58, full=False)  # tank was low
        self.assertEqual(self.detect(), [])

    def test_trips_of_every_kind_count_as_distance(self):
        day = self.steady()
        # An odometer-style trip with no GPS counts like any other.
        Trip.objects.filter(vehicle=self.car).update(start_odometer_km=None, end_odometer_km=None)
        self.assertEqual(self.detect(), [])
        refill(self.owner, self.car, day + timedelta(days=1), 60, full=False)
        refill(self.owner, self.car, day + timedelta(days=2), 60, full=False)
        self.assertEqual(len([a for a in self.detect() if a['code'] == 'consumption_high']), 1)

    def test_over_capacity_and_unusually_large_volume(self):
        self.steady()
        big = refill(self.owner, self.car, date.today(), 70, full=False)
        self.assertEqual({a['code'] for a in self.detect() if a['record_id'] == str(big.id)}, {'over_capacity'})
        self.car.tank_capacity_liters = None
        self.car.save()
        # With no tank size there is no buffer, so the same 70 L is judged on distance and size.
        flagged = {a['code'] for a in self.detect() if a['record_id'] == str(big.id)}
        self.assertTrue(flagged and flagged <= {'volume_high', 'consumption_high'})

    def test_without_distance_there_is_nothing_to_compare(self):
        refill(self.owner, self.car, self.start, 40, full=False)
        refill(self.owner, self.car, self.start + timedelta(days=3), 40, full=False)
        self.assertEqual(self.detect(), [])

    def test_saving_a_suspicious_refill_pushes_the_owner(self):
        day = self.steady()
        refill(self.owner, self.car, day + timedelta(days=1), 60, full=False)
        with mock.patch('notifications.fcm.send_to_user', return_value=1) as send:
            response = self.client.post('/api/v1/fuel/', {
                'vehicle': str(self.car.id), 'date': (day + timedelta(days=2)).isoformat(),
                'quantity_liters': '60', 'unit_price': '5000', 'fuel_type': 'petrol'}, format='json')
        self.assertEqual(response.status_code, 201, response.data)
        self.assertEqual(send.call_count, 1)
        self.assertEqual(send.call_args.args[3]['type'], 'fuel_anomaly')

    def test_normal_refill_sends_no_push_and_failure_never_blocks_saving(self):
        day = self.steady()
        drive(self.owner, self.car, day + timedelta(days=4), 500)
        payload = {'vehicle': str(self.car.id), 'date': (day + timedelta(days=5)).isoformat(),
                   'quantity_liters': '40', 'unit_price': '5000', 'fuel_type': 'petrol'}
        with mock.patch('notifications.fcm.send_to_user', return_value=1) as send:
            r = self.client.post('/api/v1/fuel/', payload, format='json')
            self.assertEqual(r.status_code, 201, r.data)
        send.assert_not_called()
        refill(self.owner, self.car, day + timedelta(days=6), 60, full=False)
        payload.update(quantity_liters='60', date=(day + timedelta(days=7)).isoformat())
        with mock.patch('notifications.fcm.send_to_user', side_effect=RuntimeError('boom')):
            self.assertEqual(self.client.post('/api/v1/fuel/', payload, format='json').status_code, 201)
