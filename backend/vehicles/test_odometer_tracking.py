from datetime import timedelta
from decimal import Decimal

from django.urls import reverse
from django.utils import timezone
from rest_framework.test import APITestCase

from accounts.models import User

from .odometer import add_estimated_distance, advance_odometer, record_reading
from .test_helpers import make_vehicle


class OdometerTrackingTests(APITestCase):
    def setUp(self):
        self.owner = User.objects.create_user(username='odo', password='test-pass-123')
        self.vehicle = make_vehicle(self.owner, name='Hilux', license_plate='OD1', odometer_km=10000)
        self.client.force_authenticate(self.owner)

    def fresh(self):
        self.vehicle.refresh_from_db()
        return self.vehicle

    def test_a_vehicle_created_with_a_reading_counts_it_as_confirmed(self):
        self.assertEqual(self.fresh().odometer_confirmed_km, 10000)

    def test_trip_distance_without_a_reading_moves_the_estimate_not_the_confirmed_reading(self):
        add_estimated_distance(self.vehicle, 42.4)
        v = self.fresh()
        self.assertEqual((v.odometer_km, v.odometer_confirmed_km), (10042, 10000))

    def test_a_real_reading_can_correct_an_overshooting_estimate_downwards(self):
        add_estimated_distance(self.vehicle, 100)  # estimate 10100
        summary = record_reading(self.vehicle, 10080)  # the dashboard says only 80 km were driven
        v = self.fresh()
        self.assertEqual((v.odometer_km, v.odometer_confirmed_km), (10080, 10080))
        self.assertEqual(summary['drift_km'], -20)
        self.assertTrue(summary['was_estimate'])

    def test_readings_below_the_last_confirmed_one_are_refused(self):
        self.assertIsNone(record_reading(self.vehicle, 9990))
        self.assertEqual(self.fresh().odometer_km, 10000)

    def test_the_distance_factor_learns_from_readings_and_is_applied_afterwards(self):
        add_estimated_distance(self.vehicle, 100)
        record_reading(self.vehicle, 10120)  # GPS under-read: 120 real km for 100 estimated
        self.assertEqual(self.fresh().distance_factor, Decimal('1.1000'))  # halfway to 1.2
        add_estimated_distance(self.vehicle, 100)
        self.assertEqual(self.fresh().odometer_km, 10120 + 110)

    def test_factor_is_clamped_and_ignores_tiny_estimates(self):
        add_estimated_distance(self.vehicle, 10)
        record_reading(self.vehicle, 10500)  # absurd ratio, but under the learning threshold
        self.assertEqual(self.fresh().distance_factor, Decimal('1.0000'))
        add_estimated_distance(self.vehicle, 100)
        record_reading(self.vehicle, 12000)
        self.assertEqual(self.fresh().distance_factor, Decimal('1.1250'))  # ratio clamped to 1.25

    def test_back_dated_records_cannot_pull_the_odometer_down(self):
        add_estimated_distance(self.vehicle, 50)  # 10050
        advance_odometer(self.vehicle, 10020)
        self.assertEqual(self.fresh().odometer_km, 10050)
        advance_odometer(self.vehicle, 10200)
        self.assertEqual(self.fresh().odometer_confirmed_km, 10200)

    def test_endpoint_confirms_a_reading_and_reports_the_drift(self):
        add_estimated_distance(self.vehicle, 60)
        url = reverse('vehicles:vehicle-odometer', args=[self.vehicle.id])
        res = self.client.post(url, {'reading': 10050}, format='json')
        self.assertEqual(res.status_code, 200, res.data)
        self.assertEqual(res.data['odometer_km'], 10050)
        self.assertFalse(res.data['is_estimated'])
        self.assertEqual(res.data['calibration']['drift_km'], -10)
        got = self.client.get(url)
        self.assertEqual(got.data['confirmed_km'], 10050)

    def test_endpoint_validation(self):
        url = reverse('vehicles:vehicle-odometer', args=[self.vehicle.id])
        for bad in ('abc', None, -5, 99999999, 9000):
            self.assertEqual(self.client.post(url, {'reading': bad}, format='json').status_code, 400, bad)

    def test_a_stranger_cannot_read_or_set_it(self):
        other = User.objects.create_user(username='nosy-odo', password='test-pass-123')
        self.client.force_authenticate(other)
        url = reverse('vehicles:vehicle-odometer', args=[self.vehicle.id])
        self.assertEqual(self.client.get(url).status_code, 404)
        self.assertEqual(self.client.post(url, {'reading': 20000}, format='json').status_code, 404)

    def test_vehicle_json_says_whether_the_odometer_is_an_estimate(self):
        self.assertFalse(self.client.get(reverse('vehicles:vehicle-detail', args=[self.vehicle.id])).data['odometer_is_estimated'])
        add_estimated_distance(self.vehicle, 5)
        data = self.client.get(reverse('vehicles:vehicle-detail', args=[self.vehicle.id])).data
        self.assertTrue(data['odometer_is_estimated'])
        self.assertEqual(data['odometer_confirmed_km'], 10000)

    def test_gps_trip_with_no_readings_keeps_service_reminders_moving(self):
        started = timezone.now() - timedelta(hours=1)
        res = self.client.post(reverse('trips:trip-list'), {
            'vehicle': str(self.vehicle.id), 'start_location': 'A', 'destination': 'B',
            'started_at': started.isoformat(), 'ended_at': (started + timedelta(minutes=30)).isoformat(),
            'distance_km': '25.00'}, format='json')
        self.assertEqual(res.status_code, 201, res.data)
        self.assertEqual(self.fresh().odometer_km, 10025)
