from access.testing import upgrade
from datetime import timedelta
from decimal import Decimal

from django.urls import reverse
from django.utils import timezone
from rest_framework.test import APIClient, APITestCase

from accounts.models import User
from vehicles.test_helpers import make_vehicle

from .models import GpsPoint, Trip, TripShare
from .sharing import hash_token


class TripShareTests(APITestCase):
    def setUp(self):
        self.owner = User.objects.create_user(username='sharer', password='test-pass-123')
        upgrade(self.owner)
        self.stranger = User.objects.create_user(username='nosy', password='test-pass-123')
        self.vehicle = make_vehicle(self.owner, name='Hilux', license_plate='SH1', odometer_km=1000)
        self.start = timezone.now() - timedelta(hours=1)
        self.trip = Trip.objects.create(
            owner=self.owner, vehicle=self.vehicle, start_location='My home', destination='Client office',
            started_at=self.start, ended_at=self.start + timedelta(minutes=20), distance_km=Decimal('4.00'))
        # A 0.0005-deg step is ~55 m: 41 points, ~2.2 km; first/last ~4-5 points are within 250 m.
        for i in range(41):
            GpsPoint.objects.create(
                trip=self.trip, vehicle=self.vehicle, latitude=Decimal('0.300000') + Decimal('0.0005') * i,
                longitude=Decimal('32.600000'), speed_kmh=Decimal('30'), timestamp=self.start + timedelta(seconds=30 * i))
        self.client.force_authenticate(self.owner)
        self.anon = APIClient()

    def make(self, **body):
        return self.client.post(reverse('trips:trip-shares', args=[self.trip.id]), body, format='json')

    def test_owner_creates_a_link_and_anyone_can_open_it_without_logging_in(self):
        res = self.make(expires_in_hours=2)
        self.assertEqual(res.status_code, 201, res.data)
        token = res.data['url'].rsplit('/', 1)[1]
        self.assertTrue(res.data['url'].endswith(f'/shared/trip/{token}'))
        self.assertFalse(TripShare.objects.filter(token_hash=token).exists(), 'token must not be stored raw')
        self.assertTrue(TripShare.objects.filter(token_hash=hash_token(token)).exists())
        pub = self.anon.get(reverse('trips:shared-trip', args=[token]))
        self.assertEqual(pub.status_code, 200, pub.data)
        self.assertEqual(pub['Cache-Control'], 'no-store')
        self.assertEqual(TripShare.objects.get().view_count, 1)

    def test_public_payload_is_trimmed_and_hides_places_and_everything_private(self):
        token = self.make(expires_in_hours=1).data['url'].rsplit('/', 1)[1]
        data = self.anon.get(reverse('trips:shared-trip', args=[token])).data
        self.assertEqual(data['trip']['start_location'], '')
        self.assertEqual(data['trip']['destination'], '')
        self.assertTrue(data['trimmed'])
        self.assertLess(len(data['points']), 41 - 6)
        self.assertGreater(len(data['points']), 20)
        first = float(data['points'][0]['latitude'])
        self.assertGreater(first - 0.3, 0.002)  # starts >~250 m from the real start
        blob = str(data)
        for secret in ('SH1', 'Hilux', 'fuel', 'insights', 'sharer'):
            self.assertNotIn(secret, blob)

    def test_places_and_full_path_only_when_chosen(self):
        token = self.make(expires_in_hours=1, show_places=True, trim_ends=False).data['url'].rsplit('/', 1)[1]
        data = self.anon.get(reverse('trips:shared-trip', args=[token])).data
        self.assertEqual(data['trip']['start_location'], 'My home')
        self.assertEqual(len(data['points']), 41)
        self.assertFalse(data['trimmed'])

    def test_expired_revoked_and_garbage_links_are_all_404(self):
        res = self.make(expires_in_hours=1)
        token = res.data['url'].rsplit('/', 1)[1]
        url = reverse('trips:shared-trip', args=[token])
        TripShare.objects.update(expires_at=timezone.now() - timedelta(minutes=1))
        self.assertEqual(self.anon.get(url).status_code, 404)
        TripShare.objects.update(expires_at=timezone.now() + timedelta(hours=1))
        self.assertEqual(self.anon.get(url).status_code, 200)
        rev = self.client.delete(reverse('trips:trip-revoke-share', args=[self.trip.id, res.data['id']]))
        self.assertEqual(rev.status_code, 204)
        self.assertEqual(self.anon.get(url).status_code, 404)
        self.assertEqual(self.anon.get(reverse('trips:shared-trip', args=['x' * 43])).status_code, 404)

    def test_validation_limits(self):
        self.assertEqual(self.make(expires_in_hours=0).status_code, 400)
        self.assertEqual(self.make(expires_in_hours=24 * 31).status_code, 400)
        self.assertEqual(self.make(expires_in_hours='abc').status_code, 400)
        empty = Trip.objects.create(owner=self.owner, vehicle=self.vehicle, start_location='A', destination='B',
                                    started_at=self.start, ended_at=self.start + timedelta(minutes=5), distance_km=Decimal('1.00'))
        res = self.client.post(reverse('trips:trip-shares', args=[empty.id]), {'expires_in_hours': 1}, format='json')
        self.assertEqual(res.status_code, 400)
        for _ in range(10):
            self.assertEqual(self.make(expires_in_hours=1).status_code, 201)
        self.assertEqual(self.make(expires_in_hours=1).status_code, 400)

    def test_strangers_cannot_create_list_or_revoke_links(self):
        res = self.make(expires_in_hours=1)
        self.client.force_authenticate(self.stranger)
        self.assertEqual(self.make(expires_in_hours=1).status_code, 404)
        self.assertEqual(self.client.get(reverse('trips:trip-shares', args=[self.trip.id])).status_code, 404)
        self.assertEqual(self.client.delete(reverse('trips:trip-revoke-share', args=[self.trip.id, res.data['id']])).status_code, 404)
        self.client.force_authenticate(None)
        self.assertIn(self.client.post(reverse('trips:trip-shares', args=[self.trip.id]), {}, format='json').status_code, (401, 403))

    def test_list_never_reveals_the_link(self):
        self.make(expires_in_hours=1)
        res = self.client.get(reverse('trips:trip-shares', args=[self.trip.id]))
        self.assertEqual(res.status_code, 200)
        self.assertEqual(len(res.data), 1)
        self.assertNotIn('url', res.data[0])
        self.assertNotIn('token', str(res.data))
