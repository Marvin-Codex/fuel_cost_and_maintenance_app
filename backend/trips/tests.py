from datetime import timedelta
from decimal import Decimal

from django.urls import reverse
from django.utils import timezone
from rest_framework import status
from rest_framework.test import APITestCase

from accounts.models import User
from vehicles.test_helpers import make_vehicle

from .models import Trip


class TripAPITests(APITestCase):
    def setUp(self):
        self.owner = User.objects.create_user(username='trip-owner', password='test-pass-123')
        self.other = User.objects.create_user(username='trip-other', password='test-pass-123')
        self.vehicle = make_vehicle(
            self.owner, name='Premio', license_plate='TRIP1', odometer_km=10000
        )
        self.other_vehicle = make_vehicle(
            self.other, name='Hilux', license_plate='TRIP2', odometer_km=20000
        )
        self.client.force_authenticate(user=self.owner)

    def test_create_calculates_duration_speed_and_fuel_cost(self):
        started_at = timezone.now() - timedelta(hours=1)
        response = self.client.post(
            reverse('trips:trip-list'),
            {
                'vehicle': str(self.vehicle.id),
                'start_location': 'Kampala',
                'destination': 'Entebbe',
                'started_at': started_at.isoformat(),
                'ended_at': (started_at + timedelta(minutes=48)).isoformat(),
                'distance_km': '32.00',
                'start_odometer_km': 10000,
                'end_odometer_km': 10032,
                'fuel_consumed_liters': '2.700',
                'fuel_price_per_liter': '5200.00',
            },
            format='json',
        )
        self.assertEqual(response.status_code, status.HTTP_201_CREATED, response.data)
        self.assertEqual(response.data['duration_seconds'], 2880)
        self.assertEqual(response.data['average_speed_kmh'], 40.0)
        self.assertEqual(response.data['fuel_cost'], '14040.00')
        self.vehicle.refresh_from_db()
        self.assertEqual(self.vehicle.odometer_km, 10032)

    def _odo_trip(self, start, end):
        started_at = timezone.now() - timedelta(hours=1)
        return self.client.post(reverse('trips:trip-list'), {
            'vehicle': str(self.vehicle.id), 'start_location': 'A', 'destination': 'B',
            'started_at': started_at.isoformat(), 'ended_at': (started_at + timedelta(minutes=30)).isoformat(),
            'distance_km': str(end - start) + '.00', 'start_odometer_km': start, 'end_odometer_km': end,
        }, format='json')

    def test_offline_odometer_trip_keeps_the_start_reading_its_driver_noted(self):
        res = self._odo_trip(9980, 10030)  # the server's odometer is 10000; the driver noted 9980
        self.assertEqual(res.status_code, status.HTTP_201_CREATED, res.data)
        self.assertEqual(res.data['start_odometer_km'], 9980)
        self.assertEqual(res.data['distance_km'], '50.00')

    def test_a_noted_start_at_or_above_the_end_is_not_honoured(self):
        res = self._odo_trip(10040, 10030)
        self.assertEqual(res.status_code, status.HTTP_400_BAD_REQUEST, res.data)

    def test_distance_without_end_reading_moves_the_odometer_as_an_estimate(self):
        started_at = timezone.now() - timedelta(hours=1)
        response = self.client.post(
            reverse('trips:trip-list'),
            {
                'vehicle': str(self.vehicle.id),
                'start_location': 'Kampala',
                'destination': 'Entebbe',
                'started_at': started_at.isoformat(),
                'ended_at': (started_at + timedelta(minutes=48)).isoformat(),
                'distance_km': '32.40',
            },
            format='json',
        )

        self.assertEqual(response.status_code, status.HTTP_201_CREATED, response.data)
        self.vehicle.refresh_from_db()
        self.assertEqual(self.vehicle.odometer_km, 10032)
        self.assertEqual(self.vehicle.odometer_confirmed_km, 10000)

    def test_start_and_complete_trip_derive_distance_from_odometer(self):
        response = self.client.post(
            reverse('trips:trip-list'),
            {
                'vehicle': str(self.vehicle.id),
                'start_location': 'Kampala',
                'destination': 'Entebbe',
            },
            format='json',
        )
        self.assertEqual(response.status_code, status.HTTP_201_CREATED, response.data)
        self.assertIsNone(response.data['ended_at'])
        self.assertIsNone(response.data['distance_km'])
        self.assertEqual(response.data['start_odometer_km'], 10000)

        completion = self.client.patch(
            reverse('trips:trip-detail', args=[response.data['id']]),
            {'end_odometer_km': 10038},
            format='json',
        )
        self.assertEqual(completion.status_code, status.HTTP_200_OK, completion.data)
        self.assertEqual(completion.data['distance_km'], '38.00')
        self.assertEqual(completion.data['end_odometer_km'], 10038)
        self.vehicle.refresh_from_db()
        self.assertEqual(self.vehicle.odometer_km, 10038)

    def test_trip_rejects_distance_conflicting_with_odometer_difference(self):
        started_at = timezone.now() - timedelta(hours=1)
        response = self.client.post(
            reverse('trips:trip-list'),
            {
                'vehicle': str(self.vehicle.id),
                'start_location': 'Kampala',
                'destination': 'Entebbe',
                'started_at': started_at.isoformat(),
                'ended_at': (started_at + timedelta(minutes=48)).isoformat(),
                'start_odometer_km': 10000,
                'end_odometer_km': 10038,
                'distance_km': '32.40',
            },
            format='json',
        )
        self.assertEqual(response.status_code, status.HTTP_400_BAD_REQUEST)
        self.assertIn('distance_km', response.data)
        self.assertFalse(Trip.objects.exists())

    def test_completed_trip_cannot_lower_vehicle_odometer(self):
        started = self.client.post(
            reverse('trips:trip-list'),
            {
                'vehicle': str(self.vehicle.id),
                'start_location': 'Kampala',
                'destination': 'Entebbe',
            },
            format='json',
        )
        self.assertEqual(started.status_code, status.HTTP_201_CREATED, started.data)
        self.vehicle.odometer_km = self.vehicle.odometer_confirmed_km = 10050
        self.vehicle.save(update_fields=['odometer_km', 'odometer_confirmed_km'])
        response = self.client.patch(
            reverse('trips:trip-detail', args=[started.data['id']]),
            {'end_odometer_km': 10040},
            format='json',
        )
        self.assertEqual(response.status_code, status.HTTP_400_BAD_REQUEST)
        self.assertIsNone(Trip.objects.get(pk=started.data['id']).ended_at)

    def test_trip_cannot_reference_another_users_vehicle(self):
        now = timezone.now()
        response = self.client.post(
            reverse('trips:trip-list'),
            {
                'vehicle': str(self.other_vehicle.id),
                'start_location': 'Kampala',
                'destination': 'Jinja',
                'started_at': now.isoformat(),
                'ended_at': (now + timedelta(hours=1)).isoformat(),
                'distance_km': '80',
            },
            format='json',
        )
        self.assertEqual(response.status_code, status.HTTP_400_BAD_REQUEST)
        self.assertFalse(Trip.objects.exists())

    def test_trip_end_must_be_after_start(self):
        now = timezone.now()
        response = self.client.post(
            reverse('trips:trip-list'),
            {
                'vehicle': str(self.vehicle.id),
                'start_location': 'Kampala',
                'destination': 'Jinja',
                'started_at': now.isoformat(),
                'ended_at': (now - timedelta(minutes=1)).isoformat(),
                'distance_km': '80',
            },
            format='json',
        )
        self.assertEqual(response.status_code, status.HTTP_400_BAD_REQUEST)
        self.assertIn('ended_at', response.data)

    def test_summary_aggregates_trip_stats(self):
        started_at = timezone.now() - timedelta(hours=1)
        Trip.objects.create(
            owner=self.owner,
            vehicle=self.vehicle,
            start_location='Kampala',
            destination='Entebbe',
            started_at=started_at,
            ended_at=started_at + timedelta(minutes=48),
            distance_km=Decimal('32.40'),
            fuel_consumed_liters=Decimal('2.700'),
            fuel_price_per_liter=Decimal('5200'),
        )
        Trip.objects.create(
            owner=self.owner,
            vehicle=self.vehicle,
            start_location='Entebbe',
            started_at=timezone.now(),
            start_odometer_km=10032,
        )
        response = self.client.get(reverse('trips:trip-summary'))
        self.assertEqual(response.status_code, status.HTTP_200_OK)
        self.assertEqual(response.data['today']['trip_count'], 1)
        self.assertEqual(response.data['today']['duration_seconds'], 2880)
        self.assertEqual(response.data['today']['fuel_cost'], Decimal('14040.00'))
        self.assertEqual(response.data['this_week']['trip_count'], 1)
        self.assertEqual(response.data['totals']['average_distance_km'], Decimal('32.40'))
        self.assertEqual(response.data['most_fuel_used']['fuel_consumed_liters'], '2.700')

    def test_trip_list_filters_by_vehicle_and_date(self):
        today = timezone.localdate()
        Trip.objects.create(
            owner=self.owner,
            vehicle=self.vehicle,
            start_location='Kampala',
            destination='Entebbe',
            started_at=timezone.now(),
            ended_at=timezone.now() + timedelta(minutes=30),
            distance_km=Decimal('30'),
        )
        Trip.objects.create(
            owner=self.owner,
            vehicle=self.vehicle,
            start_location='Kampala',
            destination='Jinja',
            started_at=timezone.now() - timedelta(days=2),
            ended_at=timezone.now() - timedelta(days=2) + timedelta(hours=1),
            distance_km=Decimal('80'),
        )
        response = self.client.get(
            reverse('trips:trip-list'),
            {
                'vehicle': str(self.vehicle.id),
                'date_from': today.isoformat(),
                'date_to': today.isoformat(),
            },
        )
        self.assertEqual(response.status_code, status.HTTP_200_OK)
        self.assertEqual(response.data['count'], 1)
        self.assertEqual(response.data['results'][0]['destination'], 'Entebbe')

    def test_trip_cost_handles_integer_model_inputs(self):
        started_at = timezone.now()
        trip = Trip.objects.create(
            owner=self.owner,
            vehicle=self.vehicle,
            start_location='Kampala',
            destination='Entebbe',
            started_at=started_at,
            ended_at=started_at + timedelta(minutes=30),
            distance_km=30,
            fuel_consumed_liters=3,
            fuel_price_per_liter=5200,
        )
        self.assertEqual(trip.fuel_cost, Decimal('15600.00'))

    def test_trip_list_is_owner_scoped(self):
        now = timezone.now()
        Trip.objects.create(
            owner=self.other,
            vehicle=self.other_vehicle,
            start_location='Entebbe',
            destination='Kampala',
            started_at=now,
            ended_at=now + timedelta(minutes=40),
            distance_km=Decimal('30'),
        )
        response = self.client.get(reverse('trips:trip-list'))
        self.assertEqual(response.data['count'], 0)


class GpsPointAPITests(APITestCase):
    """Tests for GPS point batch ingestion endpoint."""

    def setUp(self):
        self.owner = User.objects.create_user(username='gps-owner', password='test-pass-123')
        self.vehicle = make_vehicle(
            self.owner, name='Premio', license_plate='GPS1', odometer_km=10000
        )
        self.client.force_authenticate(user=self.owner)

    def test_batch_upload_gps_points_creates_points(self):
        from uuid import uuid4
        trip = Trip.objects.create(
            owner=self.owner,
            vehicle=self.vehicle,
            start_location='Kampala',
            destination='Entebbe',
            started_at=timezone.now() - timedelta(hours=1),
            # A trip with a distance is a completed trip: the DB requires ended_at (> started_at).
            ended_at=timezone.now(),
            end_odometer_km=10050,
            distance_km=Decimal('50.00'),
        )
        response = self.client.post(
            reverse('trips:trip-gps-points-batch', args=[trip.id]),
            {
                'points': [
                    {'latitude': 0.345, 'longitude': 32.58},
                    {'latitude': 0.346, 'longitude': 32.59},
                ]
            },
            format='json',
        )
        self.assertEqual(response.status_code, status.HTTP_201_CREATED)
        self.assertEqual(response.data['created_count'], 2)
        from .models import GpsPoint
        self.assertEqual(GpsPoint.objects.filter(trip=trip).count(), 2)

    def test_batch_upload_rejects_invalid_latitude(self):
        trip = Trip.objects.create(
            owner=self.owner,
            vehicle=self.vehicle,
            start_location='Kampala',
            destination='Entebbe',
            started_at=timezone.now(),
        )
        response = self.client.post(
            reverse('trips:trip-gps-points-batch', args=[trip.id]),
            {
                'points': [
                    {'latitude': 91.0, 'longitude': 32.58},  # Invalid
                ]
            },
            format='json',
        )
        self.assertEqual(response.status_code, status.HTTP_400_BAD_REQUEST)

    def test_batch_upload_rejects_invalid_longitude(self):
        trip = Trip.objects.create(
            owner=self.owner,
            vehicle=self.vehicle,
            start_location='Kampala',
            started_at=timezone.now(),
        )
        response = self.client.post(
            reverse('trips:trip-gps-points-batch', args=[trip.id]),
            {
                'points': [
                    {'latitude': 0.0, 'longitude': -200.0},  # Invalid
                ]
            },
            format='json',
        )
        self.assertEqual(response.status_code, status.HTTP_400_BAD_REQUEST)

    def test_batch_upload_requires_list(self):
        trip = Trip.objects.create(
            owner=self.owner,
            vehicle=self.vehicle,
            start_location='Kampala',
            started_at=timezone.now(),
        )
        response = self.client.post(
            reverse('trips:trip-gps-points-batch', args=[trip.id]),
            {'points': 'not-a-list'},
            format='json',
        )
        self.assertEqual(response.status_code, status.HTTP_400_BAD_REQUEST)

    def test_gps_point_inherits_vehicle_from_trip(self):
        from .models import GpsPoint
        trip = Trip.objects.create(
            owner=self.owner,
            vehicle=self.vehicle,
            start_location='Kampala',
            started_at=timezone.now(),
        )
        response = self.client.post(
            reverse('trips:trip-gps-points-batch', args=[trip.id]),
            {
                'points': [
                    {'latitude': 0.0, 'longitude': 0.0},
                ]
            },
            format='json',
        )
        self.assertEqual(response.status_code, status.HTTP_201_CREATED)
        point = GpsPoint.objects.first()
        self.assertEqual(point.vehicle.id, self.vehicle.id)


class TripTrackTests(APITestCase):
    """The saved trail: every point with its time, plus statistics."""

    def setUp(self):
        self.owner = User.objects.create_user(username='track-owner', password='test-pass-123')
        self.vehicle = make_vehicle(self.owner, name='Hilux', license_plate='TRK1', odometer_km=1000)
        self.start = timezone.now() - timedelta(hours=1)
        self.trip = Trip.objects.create(
            owner=self.owner, vehicle=self.vehicle, start_location='A', destination='B',
            started_at=self.start, ended_at=self.start + timedelta(minutes=10),
            distance_km=Decimal('1.00'), end_odometer_km=1001)
        self.client.force_authenticate(self.owner)

    def upload(self, points, trip=None):
        return self.client.post(
            reverse('trips:trip-gps-points-batch', args=[(trip or self.trip).id]),
            {'points': points}, format='json')

    def pt(self, seconds, lat, lng=32.58, **extra):
        return {'latitude': lat, 'longitude': lng,
                'timestamp': (self.start + timedelta(seconds=seconds)).isoformat(), **extra}

    def test_track_includes_driving_insights(self):
        self.upload([self.pt(0, 0.300, speed_kmh='0'), self.pt(2, 0.3003, speed_kmh='36'),
                     self.pt(4, 0.3006, speed_kmh='0')])
        res = self.client.get(reverse('trips:trip-track', args=[self.trip.id]))
        self.assertEqual(res.status_code, 200, res.data)
        ins = res.data['insights']
        self.assertEqual((ins['harsh_acceleration'], ins['harsh_braking']), (1, 1))
        self.assertEqual({e['type'] for e in ins['events']}, {'harsh_acceleration', 'harsh_braking'})

    def test_track_returns_ordered_points_and_stats(self):
        # ~111 m north per 0.001 deg, 60 s each => ~6.7 km/h; then a stop.
        self.upload([self.pt(120, 0.302, speed_kmh='7.0'), self.pt(0, 0.300, speed_kmh='0.0'),
                     self.pt(60, 0.301, speed_kmh='6.0'), self.pt(180, 0.302)])
        res = self.client.get(reverse('trips:trip-track', args=[self.trip.id]))
        self.assertEqual(res.status_code, 200, res.data)
        times = [p['timestamp'] for p in res.data['points']]
        self.assertEqual(times, sorted(times))
        stats = res.data['stats']
        self.assertEqual(stats['point_count'], 4)
        self.assertAlmostEqual(stats['distance_km'], 0.222, delta=0.005)
        self.assertEqual(stats['duration_seconds'], 180)
        self.assertAlmostEqual(stats['avg_speed_kmh'], 4.4, delta=0.2)
        self.assertEqual(stats['max_speed_kmh'], 7.0)  # the device's own reading wins
        self.assertEqual(stats['stopped_seconds'], 60)  # the last minute did not move
        self.assertEqual(res.data['trip']['id'], str(self.trip.id))

    def test_track_of_a_trip_without_points_is_empty_not_an_error(self):
        res = self.client.get(reverse('trips:trip-track', args=[self.trip.id]))
        self.assertEqual(res.status_code, 200)
        self.assertEqual(res.data['points'], [])
        self.assertEqual(res.data['stats']['point_count'], 0)

    def test_resending_points_does_not_double_the_trail(self):
        batch = [self.pt(0, 0.300), self.pt(60, 0.301)]
        self.assertEqual(self.upload(batch).data['created_count'], 2)
        again = self.upload(batch)
        self.assertEqual((again.data['created_count'], again.data['duplicate_count']), (0, 2))
        self.assertEqual(self.trip.gps_points.count(), 2)

    def test_someone_elses_trip_trail_is_not_visible(self):
        self.upload([self.pt(0, 0.300), self.pt(60, 0.301)])
        stranger = User.objects.create_user(username='track-stranger', password='test-pass-123')
        self.client.force_authenticate(stranger)
        res = self.client.get(reverse('trips:trip-track', args=[self.trip.id]))
        self.assertEqual(res.status_code, 404)
        self.assertEqual(self.upload([self.pt(120, 0.5)]).status_code, 404)
