from access.testing import upgrade
from datetime import timedelta

from django.core.management import call_command
from django.test import override_settings
from django.urls import reverse
from django.utils import timezone
from rest_framework import status
from rest_framework.test import APITestCase

from accounts.models import User
from vehicles.test_helpers import make_vehicle

from .models import Tracker, TrackerPosition

GATEWAY = 'gw-secret-key-for-tests'


def fix(minutes_ago=1, lat=0.3476, lng=32.5825, **extra):
    return {
        'latitude': lat, 'longitude': lng,
        'observed_at': (timezone.now() - timedelta(minutes=minutes_ago)).isoformat(),
        **extra,
    }


@override_settings(TRACKER_GATEWAY_KEY=GATEWAY)
class TrackerTests(APITestCase):
    def setUp(self):
        self.owner = User.objects.create_user(username='fleet-owner', password='pw-123456')
        upgrade(self.owner)
        self.vehicle = make_vehicle(self.owner, name='Hilux', license_plate='UAA001A')
        self.second = make_vehicle(self.owner, name='Canter', license_plate='UAA002B')
        self.stranger = User.objects.create_user(username='stranger', password='pw-123456')
        upgrade(self.stranger)
        self.stranger_vehicle = make_vehicle(self.stranger, name='Other', license_plate='UBB003C')
        self.client.force_authenticate(self.owner)

    def register(self, identifier='356307042441013', vehicle=None, **kw):
        body = {'name': 'Hilux tracker', 'identifier': identifier, 'protocol': 'GT06', **kw}
        if vehicle is not False:
            body['vehicle'] = str((vehicle or self.vehicle).pk)
        return self.client.post(reverse('trackers:list'), body, format='json')

    def gateway(self, payload):
        self.client.force_authenticate(None)
        return self.client.post(reverse('trackers:ingest'), payload, format='json',
                                HTTP_AUTHORIZATION=f'Gateway {GATEWAY}')

    # ---- registration ----
    def test_register_returns_token_once_and_stores_only_a_digest(self):
        res = self.register()
        self.assertEqual(res.status_code, status.HTTP_201_CREATED, res.data)
        tracker = Tracker.objects.get(pk=res.data['tracker']['id'])
        self.assertNotEqual(tracker.token_digest, res.data['token'])
        self.assertEqual(tracker.protocol, 'gt06')
        listed = self.client.get(reverse('trackers:list'))
        self.assertEqual(len(listed.data), 1)
        self.assertNotIn('token', listed.data[0])
        self.assertEqual(listed.data[0]['state'], 'offline')

    def test_identifier_is_unique_across_the_system(self):
        self.register()
        self.assertEqual(self.register().status_code, 400)
        self.client.force_authenticate(self.stranger)
        res = self.client.post(reverse('trackers:list'), {
            'name': 'x', 'identifier': '356307042441013', 'vehicle': str(self.stranger_vehicle.pk)}, format='json')
        self.assertEqual(res.status_code, 400)

    def test_one_tracker_per_vehicle_but_obd_can_share_it(self):
        self.assertEqual(self.register().status_code, 201)
        dup = self.register(identifier='356307042441999')
        self.assertEqual(dup.status_code, 400)
        self.assertIn('vehicle', dup.json())
        # a different vehicle is fine; an OBD gateway may sit on the tracked vehicle
        self.assertEqual(self.register(identifier='356307042441888', vehicle=self.second).status_code, 201)
        obd = self.client.post('/api/v1/telemetry/devices/', {'vehicle': str(self.vehicle.pk), 'name': 'OBD'}, format='json')
        self.assertEqual(obd.status_code, 201, obd.content)
        again = self.client.post('/api/v1/telemetry/devices/', {'vehicle': str(self.vehicle.pk), 'name': 'OBD2'}, format='json')
        self.assertEqual(again.status_code, 400)

    def test_tracker_needs_a_vehicle_and_cannot_be_detached(self):
        self.assertEqual(self.register(vehicle=False).status_code, 400)
        tid = self.register().json()['tracker']['id']
        res = self.client.patch(reverse('trackers:detail', args=[tid]), {'vehicle': None}, format='json')
        self.assertEqual(res.status_code, 400)

    def test_cannot_attach_a_tracker_to_someone_elses_vehicle(self):
        res = self.register(vehicle=self.stranger_vehicle)
        self.assertEqual(res.status_code, 403)
        self.assertFalse(Tracker.objects.exists())

    def test_assign_and_detach_vehicle(self):
        tid = self.register().data['tracker']['id']
        res = self.client.patch(reverse('trackers:detail', args=[tid]), {'vehicle': str(self.second.pk)}, format='json')
        self.assertEqual(res.data['vehicle_name'], 'Canter')

    # ---- gateway ingest ----
    def test_gateway_ingest_stores_positions_and_updates_latest(self):
        self.register()
        res = self.gateway({'identifier': '356307042441013', 'positions': [
            fix(5, speed_kmh=0, ignition=False), fix(1, lat=0.35, speed_kmh=42.5, heading=90,
                                                    ignition=True, battery_v=12.4, odometer_m=1000,
                                                    extra={'gsm': 4})]})
        self.assertEqual(res.status_code, 200, res.data)
        self.assertEqual(res.data, {'accepted': 2, 'duplicates': 0})
        tracker = Tracker.objects.get()
        self.assertEqual(tracker.last_latitude, 0.35)
        self.assertEqual(tracker.last_speed_kmh, 42.5)
        self.assertTrue(tracker.last_ignition)
        self.assertEqual(TrackerPosition.objects.filter(vehicle=self.vehicle).count(), 2)
        self.assertEqual(TrackerPosition.objects.get(latitude=0.35).extra, {'gsm': 4})

    def test_resending_a_fix_is_a_harmless_duplicate(self):
        self.register()
        batch = {'identifier': '356307042441013', 'positions': [fix(3)]}
        self.gateway(batch)
        res = self.gateway(batch)
        self.assertEqual(res.data, {'accepted': 0, 'duplicates': 1})
        self.assertEqual(TrackerPosition.objects.count(), 1)

    def test_late_out_of_order_batch_does_not_rewind_latest(self):
        self.register()
        self.gateway({'identifier': '356307042441013', 'positions': [fix(1, lat=0.5)]})
        self.gateway({'identifier': '356307042441013', 'positions': [fix(60, lat=0.1)]})
        self.assertEqual(Tracker.objects.get().last_latitude, 0.5)

    def test_gateway_needs_the_right_key(self):
        self.register()
        self.client.force_authenticate(None)
        url = reverse('trackers:ingest')
        body = {'identifier': '356307042441013', 'positions': [fix()]}
        self.assertEqual(self.client.post(url, body, format='json').status_code, 401)
        self.assertEqual(self.client.post(url, body, format='json', HTTP_AUTHORIZATION='Gateway wrong').status_code, 401)
        with override_settings(TRACKER_GATEWAY_KEY=''):  # unset key disables the gateway entirely
            self.assertEqual(self.client.post(url, body, format='json', HTTP_AUTHORIZATION='Gateway ').status_code, 401)
        self.assertEqual(TrackerPosition.objects.count(), 0)

    def test_signed_in_users_cannot_use_ingest(self):
        self.register()
        res = self.client.post(reverse('trackers:ingest'), {
            'identifier': '356307042441013', 'positions': [fix()]}, format='json')
        self.assertIn(res.status_code, (401, 403))
        self.assertEqual(TrackerPosition.objects.count(), 0)

    def test_unknown_and_revoked_trackers_are_404(self):
        self.assertEqual(self.gateway({'identifier': 'nope-1234', 'positions': [fix()]}).status_code, 404)
        self.client.force_authenticate(self.owner)
        tid = self.register().data['tracker']['id']
        self.client.force_authenticate(self.owner)
        self.assertEqual(self.client.post(reverse('trackers:revoke', args=[tid])).status_code, 204)
        self.assertEqual(self.gateway({'identifier': '356307042441013', 'positions': [fix()]}).status_code, 404)
        self.client.force_authenticate(self.owner)
        self.assertEqual(self.client.get(reverse('trackers:list')).data, [])

    def test_bad_positions_are_rejected(self):
        self.register()
        ident = '356307042441013'
        future = (timezone.now() + timedelta(hours=1)).isoformat()
        old = (timezone.now() - timedelta(days=90)).isoformat()
        for bad in [
            {'latitude': 91, 'longitude': 0, 'observed_at': timezone.now().isoformat()},
            {'latitude': 0, 'longitude': 181, 'observed_at': timezone.now().isoformat()},
            {'latitude': 0, 'longitude': 0, 'observed_at': future},
            {'latitude': 0, 'longitude': 0, 'observed_at': old},
            {**fix(), 'speed_kmh': -1},
            {**fix(), 'extra': {'blob': 'x' * 3000}},
        ]:
            self.assertEqual(self.gateway({'identifier': ident, 'positions': [bad]}).status_code, 400, bad)
        self.assertEqual(self.gateway({'identifier': ident, 'positions': []}).status_code, 400)
        self.assertEqual(self.gateway({'identifier': ident, 'positions': [fix(i) for i in range(1, 502)]}).status_code, 400)
        self.assertEqual(TrackerPosition.objects.count(), 0)

    # ---- direct device token ----
    def test_device_token_ingest_is_bound_to_that_tracker(self):
        token = self.register().data['token']
        self.client.force_authenticate(None)
        # the body's identifier is ignored: a device can only write for itself
        res = self.client.post(reverse('trackers:ingest'), {'identifier': 'someone-else', 'positions': [fix()]},
                               format='json', HTTP_AUTHORIZATION=f'Tracker {token}')
        self.assertEqual(res.status_code, 200, res.data)
        self.assertEqual(TrackerPosition.objects.get().tracker.identifier, '356307042441013')
        bad = self.client.post(reverse('trackers:ingest'), {'positions': [fix()]}, format='json',
                               HTTP_AUTHORIZATION='Tracker ' + 'x' * 40)
        self.assertEqual(bad.status_code, 401)

    # ---- OsmAnd-style HTTP ----
    def test_osmand_get_converts_knots_and_validates_token(self):
        token = self.register().data['token']
        self.client.force_authenticate(None)
        ts = int((timezone.now() - timedelta(minutes=1)).timestamp())
        res = self.client.get(reverse('trackers:osmand'), {
            'id': '356307042441013', 'token': token, 'lat': '0.31', 'lon': '32.58',
            'timestamp': ts, 'speed': '10', 'bearing': '370'})
        self.assertEqual(res.status_code, 200, res.data)
        pos = TrackerPosition.objects.get()
        self.assertAlmostEqual(pos.speed_kmh, 18.5)  # 10 knots
        self.assertEqual(pos.heading, 10)  # 370 wraps
        wrong_id = self.client.get(reverse('trackers:osmand'), {'id': 'other-1234', 'token': token, 'lat': 0, 'lon': 0})
        self.assertEqual(wrong_id.status_code, 404)
        no_token = self.client.get(reverse('trackers:osmand'), {'id': '356307042441013', 'lat': 0, 'lon': 0})
        self.assertEqual(no_token.status_code, 404)

    # ---- monitoring ----
    def test_fleet_shows_state_and_only_the_callers_trackers(self):
        self.register()
        self.gateway({'identifier': '356307042441013', 'positions': [fix(1, speed_kmh=40)]})
        self.client.force_authenticate(self.owner)
        fleet = self.client.get(reverse('trackers:fleet')).data
        self.assertEqual(len(fleet), 1)
        self.assertEqual(fleet[0]['state'], 'moving')
        self.assertEqual(fleet[0]['vehicle_name'], 'Hilux')
        self.assertTrue(fleet[0]['vehicle_plate'])
        self.client.force_authenticate(self.stranger)
        self.assertEqual(self.client.get(reverse('trackers:fleet')).data, [])
        self.assertEqual(self.client.get(reverse('trackers:list')).data, [])

    def test_tracker_goes_offline_when_silent(self):
        self.register()
        self.gateway({'identifier': '356307042441013', 'positions': [fix(1)]})
        Tracker.objects.update(last_seen_at=timezone.now() - timedelta(minutes=30))
        self.client.force_authenticate(self.owner)
        self.assertEqual(self.client.get(reverse('trackers:fleet')).data[0]['state'], 'offline')

    def test_history_is_scoped_ordered_and_limited(self):
        self.register()
        self.gateway({'identifier': '356307042441013', 'positions': [fix(m) for m in (30, 20, 10)]})
        self.client.force_authenticate(self.owner)
        url = reverse('trackers:history')
        res = self.client.get(url, {'vehicle': str(self.vehicle.pk)})
        self.assertEqual(res.data['count'], 3)
        times = [p['observed_at'] for p in res.data['positions']]
        self.assertEqual(times, sorted(times))
        capped = self.client.get(url, {'vehicle': str(self.vehicle.pk), 'limit': 2})
        self.assertTrue(capped.data['truncated'])
        self.assertEqual(self.client.get(url, {'vehicle': str(self.stranger_vehicle.pk)}).status_code, 403)
        self.assertEqual(self.client.get(url, {'vehicle': str(self.vehicle.pk), 'from': 'junk'}).status_code, 400)
        too_wide = self.client.get(url, {'vehicle': str(self.vehicle.pk),
                                         'from': (timezone.now() - timedelta(days=60)).isoformat()})
        self.assertEqual(too_wide.status_code, 400)

    def test_history_stays_with_the_vehicle_the_tracker_was_on(self):
        tid = self.register().data['tracker']['id']
        self.gateway({'identifier': '356307042441013', 'positions': [fix(10)]})
        self.client.force_authenticate(self.owner)
        self.client.patch(reverse('trackers:detail', args=[tid]), {'vehicle': str(self.second.pk)}, format='json')
        self.gateway({'identifier': '356307042441013', 'positions': [fix(5)]})
        self.client.force_authenticate(self.owner)
        first = self.client.get(reverse('trackers:history'), {'vehicle': str(self.vehicle.pk)}).data
        second = self.client.get(reverse('trackers:history'), {'vehicle': str(self.second.pk)}).data
        self.assertEqual((first['count'], second['count']), (1, 1))

    def test_purge_command_removes_only_old_positions(self):
        self.register()
        self.gateway({'identifier': '356307042441013', 'positions': [fix(1)]})
        tracker = Tracker.objects.get()
        TrackerPosition.objects.create(tracker=tracker, latitude=0, longitude=0,
                                       observed_at=timezone.now() - timedelta(days=100))
        call_command('purge_tracker_positions', '--days', '90', verbosity=0)
        self.assertEqual(TrackerPosition.objects.count(), 1)
