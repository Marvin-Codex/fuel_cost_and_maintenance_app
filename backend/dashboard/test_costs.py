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
        self.client.force_authenticate(user=stranger)
        self.assertEqual(self.client.get(reverse('dashboard:costs')).data['vehicles'], [])

    def test_login_required(self):
        self.client.force_authenticate(user=None)
        self.assertIn(self.client.get(reverse('dashboard:costs')).status_code, (401, 403))
        self.assertIn(self.client.get(reverse('dashboard:fuel-anomalies')).status_code, (401, 403))


class FuelAnomalyTests(APITestCase):
    def setUp(self):
        self.owner = User.objects.create_user(username='anom-owner', password='test-pass-123')
        self.car = make_vehicle(self.owner, name='Premio', license_plate='A1')
        self.client.force_authenticate(user=self.owner)

    def steady_history(self, n=5):
        """n normal fills of 8 L per 100 km."""
        odo, day = 1000, date.today() - timedelta(days=60)
        refill(self.owner, self.car, day, 40, odo)
        for i in range(n):
            odo += 100
            day += timedelta(days=5)
            refill(self.owner, self.car, day, 8, odo)
        return odo, day

    def test_normal_history_raises_nothing(self):
        self.steady_history()
        self.assertEqual(self.client.get(reverse('dashboard:fuel-anomalies')).data['count'], 0)

    def test_refill_far_above_usual_consumption_is_flagged(self):
        odo, day = self.steady_history()
        bad = refill(self.owner, self.car, day + timedelta(days=2), 20, odo + 100)  # 20 L/100km vs 8
        data = self.client.get(reverse('dashboard:fuel-anomalies')).data
        codes = {(a['record_id'], a['code']) for a in data['anomalies']}
        self.assertIn((str(bad.id), 'consumption_high'), codes)
        flagged = [a for a in data['anomalies'] if a['code'] == 'consumption_high'][0]
        self.assertEqual(flagged['severity'], 'high')
        self.assertEqual(flagged['usual_l_per_100km'], 8.0)

    def test_over_capacity_and_unusually_large_volume(self):
        self.car.tank_capacity_liters = Decimal('45')
        self.car.save()
        self.steady_history()
        big = refill(self.owner, self.car, date.today(), 60, full=False)
        codes = {a['code'] for a in detect_for_vehicle(self.car, FuelRecord.objects.filter(vehicle=self.car))
                 if a['record_id'] == str(big.id)}
        self.assertEqual(codes, {'over_capacity'})
        self.car.tank_capacity_liters = None
        self.car.save()
        codes = {a['code'] for a in detect_for_vehicle(self.car, FuelRecord.objects.filter(vehicle=self.car))
                 if a['record_id'] == str(big.id)}
        self.assertEqual(codes, {'volume_high'})

    def test_new_vehicle_uses_its_rating_and_needs_an_odometer(self):
        self.car.combined_fuel_consumption_l_100km = Decimal('8')
        self.car.save()
        refill(self.owner, self.car, date.today() - timedelta(days=9), 40, 1000)
        refill(self.owner, self.car, date.today(), 30, 1100)  # 30 L/100km vs rated 8
        found = detect_for_vehicle(self.car, FuelRecord.objects.filter(vehicle=self.car))
        self.assertEqual([a['code'] for a in found], ['consumption_high'])
        # No odometer, no consumption check (nothing to compare)
        FuelRecord.objects.all().delete()
        refill(self.owner, self.car, date.today() - timedelta(days=9), 40)
        refill(self.owner, self.car, date.today(), 30)
        self.assertEqual(detect_for_vehicle(self.car, FuelRecord.objects.filter(vehicle=self.car)), [])

    def test_saving_a_suspicious_refill_pushes_the_owner(self):
        odo, day = self.steady_history()
        with mock.patch('notifications.fcm.send_to_user', return_value=1) as send:
            response = self.client.post('/api/v1/fuel/', {
                'vehicle': str(self.car.id), 'date': (day + timedelta(days=1)).isoformat(),
                'quantity_liters': '25', 'unit_price': '5000', 'odometer_km': odo + 100,
                'is_full_tank': True, 'fuel_type': 'petrol'}, format='json')
        self.assertEqual(response.status_code, 201, response.data)
        self.assertEqual(send.call_count, 1)
        self.assertEqual(send.call_args.args[3]['type'], 'fuel_anomaly')

    def test_normal_refill_sends_no_push_and_failure_never_blocks_saving(self):
        odo, day = self.steady_history()
        payload = {'vehicle': str(self.car.id), 'date': (day + timedelta(days=1)).isoformat(), 'quantity_liters': '8',
                   'unit_price': '5000', 'odometer_km': odo + 100, 'is_full_tank': True, 'fuel_type': 'petrol'}
        with mock.patch('notifications.fcm.send_to_user', return_value=1) as send:
            r = self.client.post('/api/v1/fuel/', payload, format='json')
            self.assertEqual(r.status_code, 201, r.data)
        send.assert_not_called()
        payload.update(quantity_liters='30', odometer_km=odo + 200, date=(day + timedelta(days=2)).isoformat())
        with mock.patch('notifications.fcm.send_to_user', side_effect=RuntimeError('boom')):
            self.assertEqual(self.client.post('/api/v1/fuel/', payload, format='json').status_code, 201)
