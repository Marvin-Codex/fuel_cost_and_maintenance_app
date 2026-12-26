from datetime import timedelta
from decimal import Decimal

from django.utils import timezone
from rest_framework.test import APITestCase

from access.models import Membership as WsMembership
from access.models import Plan, Role, Workspace
from access.services import add_member
from accounts.models import User
from trips.models import Trip
from vehicles.models import Vehicle, VehicleAssignment
from vehicles.test_helpers import make_vehicle


def payload(vehicle=None, km='12.5'):
    now = timezone.now()
    body = {'start_location': 'A', 'destination': 'B', 'started_at': (now - timedelta(hours=1)).isoformat(),
            'ended_at': now.isoformat(), 'distance_km': km}
    if vehicle is not None:
        body['vehicle'] = str(vehicle.id)
    return body


class UnknownVehicleTripTests(APITestCase):
    def setUp(self):
        self.user = User.objects.create_user(username='u1', password='test-pass-123')
        self.other = User.objects.create_user(username='u2', password='test-pass-123')
        self.vehicle = make_vehicle(self.user, name='Car', license_plate='UV1', odometer_km=5000)
        self.client.force_authenticate(self.user)

    def test_trip_without_a_vehicle_is_recorded_and_touches_nothing_stored(self):
        res = self.client.post('/api/v1/trips/', payload(), format='json')
        self.assertEqual(res.status_code, 201, res.data)
        self.assertIsNone(res.data['vehicle'])
        trip = Trip.objects.get(pk=res.data['id'])
        self.assertIsNone(trip.est_fuel_used_liters)
        self.vehicle.refresh_from_db()
        self.assertEqual(self.vehicle.odometer_km, 5000)
        listing = self.client.get('/api/v1/trips/')
        self.assertEqual(listing.data['count'], 1)
        status = self.client.get(f'/api/v1/trips/{trip.id}/fuel-status/')
        self.assertEqual(status.data['attachable'], [])
        self.assertIsNone(status.data['estimate'])

    def test_it_belongs_to_the_person_who_recorded_it(self):
        self.client.post('/api/v1/trips/', payload(), format='json')
        self.client.force_authenticate(self.other)
        self.assertEqual(self.client.get('/api/v1/trips/').data['count'], 0)

    def test_analytics_groups_them_as_unknown_vehicle(self):
        self.client.post('/api/v1/trips/', payload(), format='json')
        self.client.post('/api/v1/trips/', payload(self.vehicle, '30'), format='json')
        res = self.client.get('/api/v1/dashboard/analytics/', {'group_by': 'vehicle'})
        labels = {g['label'] for g in res.data['groups']}
        self.assertIn('Unknown vehicle', labels)
        self.assertIn('Car', labels)
        picked = self.client.get('/api/v1/dashboard/analytics/', {'group_by': 'vehicle', 'vehicle': str(self.vehicle.id)})
        self.assertNotIn('Unknown vehicle', {g['label'] for g in picked.data['groups']})

    def test_someone_assigned_to_specific_vehicles_cannot_record_unknown_ones(self):
        plan = Plan.objects.get(key='enterprise')
        ws = Workspace.objects.create(name='Fleet', kind='organization', plan=plan)
        WsMembership.objects.create(user=self.user, workspace=ws, role=Role.objects.get(workspace=None, key='owner'))
        mine = Vehicle.objects.create(workspace=ws, owner=self.user, name='Assigned', license_plate='UV2')
        driver = User.objects.create_user(username='driver', password='test-pass-123')
        add_member(ws, driver, 'staff')
        VehicleAssignment.objects.create(membership=WsMembership.objects.get(user=driver, workspace=ws), vehicle=mine)
        self.client.force_authenticate(driver)
        header = {'HTTP_X_WORKSPACE': str(ws.pk)}
        blocked = self.client.post('/api/v1/trips/', payload(), format='json', **header)
        self.assertEqual(blocked.status_code, 403, blocked.data)
        allowed = self.client.post('/api/v1/trips/', payload(mine), format='json', **header)
        self.assertEqual(allowed.status_code, 201, allowed.data)

    def test_ml_dataset_flags_unknown_vehicle_rows(self):
        from trips.ml_dataset import trip_rows
        self.client.post('/api/v1/trips/', payload(), format='json')
        rows = trip_rows()
        self.assertEqual(len(rows), 1)
        self.assertFalse(rows[0]['vehicle_known'])
        self.assertIsNone(rows[0]['make'])
