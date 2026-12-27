from access.testing import upgrade
import hashlib
import secrets
import uuid
from datetime import timedelta

from django.urls import reverse
from django.utils import timezone
from rest_framework import status
from rest_framework.test import APITestCase

from accounts.models import User
from vehicles.test_helpers import make_vehicle

from .models import TelemetryDevice, TelemetryReading


class TelemetryAPITests(APITestCase):
    def setUp(self):
        self.owner = User.objects.create_user(
            username='telemetry-owner', password='pw-123456'
        )
        upgrade(self.owner)
        self.vehicle = make_vehicle(
            self.owner, name='Telemetry vehicle', license_plate='TELEM1'
        )
        self.other_vehicle = make_vehicle(
            self.owner, name='Other vehicle', license_plate='TELEM2'
        )
        self.token = secrets.token_urlsafe(32)
        self.device = TelemetryDevice.objects.create(
            vehicle=self.vehicle,
            workspace=self.vehicle.workspace,
            created_by=self.owner,
            name='Test gateway',
            token_digest=hashlib.sha256(self.token.encode()).hexdigest(),
        )
        self.client.force_authenticate(user=self.owner)

    def test_a_vehicle_takes_only_one_obd_gateway(self):
        again = self.client.post(
            reverse('telemetry:device-list'),
            {'vehicle': str(self.vehicle.pk), 'name': 'Second'}, format='json',
        )
        self.assertEqual(again.status_code, status.HTTP_400_BAD_REQUEST)

    def test_device_creation_returns_secret_once_and_stores_only_digest(self):
        from vehicles.test_helpers import make_vehicle
        spare = make_vehicle(self.owner, name='Spare', license_plate='SP1')
        response = self.client.post(
            reverse('telemetry:device-list'),
            {'vehicle': str(spare.pk), 'name': 'Garage gateway'},
            format='json',
        )

        self.assertEqual(response.status_code, status.HTTP_201_CREATED, response.data)
        token = response.data['token']
        device = TelemetryDevice.objects.get(pk=response.data['device']['id'])
        self.assertEqual(
            device.token_digest, hashlib.sha256(token.encode()).hexdigest()
        )
        self.assertNotEqual(device.token_digest, token)
        listed = self.client.get(
            reverse('telemetry:device-list'), {'vehicle': str(spare.pk)}
        )
        self.assertEqual(listed.status_code, status.HTTP_200_OK)
        self.assertNotIn('token', listed.data[0])

    def test_ingest_binds_samples_to_device_vehicle_and_is_idempotent(self):
        event_id = str(uuid.uuid4())
        payload = {
            'readings': [{
                'event_id': event_id,
                'code': 'engine_rpm',
                'value': 1420,
                'observed_at': timezone.now().isoformat(),
            }],
        }
        self.client.force_authenticate(user=None)
        response = self.client.post(
            reverse('telemetry:ingest'),
            payload,
            format='json',
            HTTP_AUTHORIZATION=f'Telemetry {self.token}',
        )
        retry = self.client.post(
            reverse('telemetry:ingest'),
            payload,
            format='json',
            HTTP_AUTHORIZATION=f'Telemetry {self.token}',
        )

        self.assertEqual(response.status_code, status.HTTP_202_ACCEPTED, response.data)
        self.assertEqual(retry.status_code, status.HTTP_202_ACCEPTED, retry.data)
        self.assertEqual(TelemetryReading.objects.count(), 1)
        self.assertEqual(
            TelemetryReading.objects.get().vehicle_id, self.vehicle.pk
        )

    def test_ingest_rejects_unknown_signals_and_revoked_credentials(self):
        self.client.force_authenticate(user=None)
        payload = {
            'readings': [{
                'event_id': str(uuid.uuid4()),
                'code': 'invented_sensor',
                'value': 12,
                'observed_at': timezone.now().isoformat(),
            }],
        }
        invalid = self.client.post(
            reverse('telemetry:ingest'), payload, format='json',
            HTTP_AUTHORIZATION=f'Telemetry {self.token}',
        )
        self.assertEqual(invalid.status_code, status.HTTP_400_BAD_REQUEST)

        self.device.revoked_at = timezone.now()
        self.device.save(update_fields=['revoked_at'])
        revoked = self.client.post(
            reverse('telemetry:ingest'),
            {'readings': [{
                'event_id': str(uuid.uuid4()),
                'code': 'engine_rpm',
                'value': 1000,
                'observed_at': timezone.now().isoformat(),
            }]},
            format='json',
            HTTP_AUTHORIZATION=f'Telemetry {self.token}',
        )
        self.assertEqual(revoked.status_code, status.HTTP_401_UNAUTHORIZED)

    def test_latest_is_vehicle_scoped_and_includes_only_received_values(self):
        TelemetryReading.objects.create(
            device=self.device,
            vehicle=self.vehicle,
            event_id=uuid.uuid4(),
            code='engine_rpm',
            value=985,
            observed_at=timezone.now(),
        )
        own = self.client.get(
            reverse('telemetry:latest'), {'vehicle': str(self.vehicle.pk)}
        )
        other = self.client.get(
            reverse('telemetry:latest'), {'vehicle': str(uuid.uuid4())}
        )

        self.assertEqual(own.status_code, status.HTTP_200_OK, own.data)
        self.assertEqual(own.data['readings'][0]['value'], 985)
        self.assertEqual(own.data['readings'][0]['unit'], 'rpm')
        self.assertEqual(other.status_code, status.HTTP_403_FORBIDDEN)

    def test_ingest_rejects_stale_timestamps_and_out_of_range_values(self):
        self.client.force_authenticate(user=None)
        for value, observed_at in [
            (16385, timezone.now()),
            (1200, timezone.now() - timedelta(days=31)),
        ]:
            response = self.client.post(
                reverse('telemetry:ingest'),
                {'readings': [{
                    'event_id': str(uuid.uuid4()),
                    'code': 'engine_rpm',
                    'value': value,
                    'observed_at': observed_at.isoformat(),
                }]},
                format='json',
                HTTP_AUTHORIZATION=f'Telemetry {self.token}',
            )
            self.assertEqual(response.status_code, status.HTTP_400_BAD_REQUEST)