import uuid
from decimal import Decimal

from django.urls import reverse
from django.utils import timezone
from rest_framework import status
from rest_framework.test import APITestCase

from accounts.models import User
from vehicles.test_helpers import make_vehicle

from .models import MaintenanceRecord, MaintenanceReminder


class MaintenanceAPITests(APITestCase):
    def setUp(self):
        self.owner = User.objects.create_user(username='service-owner', password='test-pass-123')
        self.other = User.objects.create_user(username='service-other', password='test-pass-123')
        self.vehicle = make_vehicle(
            self.owner, name='Premio', license_plate='SERV1', odometer_km=42000
        )
        self.other_vehicle = make_vehicle(
            self.other, name='Hilux', license_plate='SERV2', odometer_km=30000
        )
        self.client.force_authenticate(user=self.owner)

    def test_create_service_record(self):
        response = self.client.post(
            reverse('maintenance:maintenance-record-list'),
            {
                'vehicle': str(self.vehicle.id),
                'service_type': 'Oil & Filter Change',
                'service_date': timezone.localdate().isoformat(),
                'odometer_km': 42100,
                'cost': '180000.00',
                'parts_replaced': ['Oil filter', '5W-30 oil'],
                'technician': 'A. Mechanic',
                'notes': 'Routine service',
            },
            format='json',
        )
        self.assertEqual(response.status_code, status.HTTP_201_CREATED, response.data)
        self.assertEqual(response.data['parts_replaced'], ['Oil filter', '5W-30 oil'])
        self.assertEqual(MaintenanceRecord.objects.get().owner, self.owner)
        self.vehicle.refresh_from_db()
        self.assertEqual(self.vehicle.odometer_km, 42100)

    def test_create_reminder_returns_computed_due_status(self):
        response = self.client.post(
            reverse('maintenance:maintenance-reminder-list'),
            {
                'vehicle': str(self.vehicle.id),
                'service_type': 'Oil Change',
                'due_odometer_km': 42500,
            },
            format='json',
        )
        self.assertEqual(response.status_code, status.HTTP_201_CREATED, response.data)
        self.assertEqual(response.data['km_remaining'], 500)
        self.assertEqual(response.data['computed_status'], 'due_soon')

    def test_reminder_client_id_makes_retries_idempotent(self):
        client_id = str(uuid.uuid4())
        payload = {
            'vehicle': str(self.vehicle.id),
            'service_type': 'Oil Change',
            'due_odometer_km': 42500,
            'client_id': client_id,
        }

        first = self.client.post(
            reverse('maintenance:maintenance-reminder-list'),
            payload,
            format='json',
        )
        retry = self.client.post(
            reverse('maintenance:maintenance-reminder-list'),
            payload,
            format='json',
        )

        self.assertEqual(first.status_code, status.HTTP_201_CREATED, first.data)
        self.assertEqual(retry.status_code, status.HTTP_201_CREATED, retry.data)
        self.assertEqual(retry.data['id'], first.data['id'])
        self.assertEqual(
            MaintenanceReminder.objects.filter(
                owner=self.owner,
                client_id=client_id,
            ).count(),
            1,
        )

    def test_reminder_requires_date_or_odometer(self):
        response = self.client.post(
            reverse('maintenance:maintenance-reminder-list'),
            {'vehicle': str(self.vehicle.id), 'service_type': 'Oil Change'},
            format='json',
        )
        self.assertEqual(response.status_code, status.HTTP_400_BAD_REQUEST)

    def test_complete_reminder_updates_status(self):
        reminder = MaintenanceReminder.objects.create(
            owner=self.owner,
            vehicle=self.vehicle,
            service_type='Oil Change',
            due_odometer_km=42500,
        )
        response = self.client.post(
            reverse('maintenance:maintenance-reminder-complete', args=[reminder.id])
        )
        self.assertEqual(response.status_code, status.HTTP_200_OK)
        reminder.refresh_from_db()
        self.assertEqual(reminder.status, MaintenanceReminder.COMPLETED)
        self.assertIsNotNone(reminder.completed_at)

    def test_service_records_are_vehicle_scoped(self):
        MaintenanceRecord.objects.create(
            owner=self.other,
            vehicle=self.other_vehicle,
            service_type='Oil Change',
            service_date=timezone.localdate(),
            odometer_km=30100,
            cost=Decimal('50000'),
        )
        response = self.client.get(reverse('maintenance:maintenance-record-list'))
        self.assertEqual(response.data['count'], 0)

    def test_service_summary(self):
        MaintenanceRecord.objects.create(
            owner=self.owner,
            vehicle=self.vehicle,
            service_type='Oil Change',
            service_date=timezone.localdate(),
            odometer_km=42100,
            cost=Decimal('180000.00'),
        )
        response = self.client.get(reverse('maintenance:maintenance-record-summary'))
        self.assertEqual(response.status_code, status.HTTP_200_OK)
        self.assertEqual(response.data['record_count'], 1)
        self.assertEqual(response.data['this_month_cost'], Decimal('180000.00'))


class RecurringReminderTests(APITestCase):
    def setUp(self):
        self.owner = User.objects.create_user(username='repeat-owner', password='test-pass-123')
        self.vehicle = make_vehicle(
            self.owner, name='Premio', license_plate='REP1', odometer_km=42000
        )
        self.client.force_authenticate(user=self.owner)
        self.reminders = reverse('maintenance:maintenance-reminder-list')
        self.records = reverse('maintenance:maintenance-record-list')

    def _reminder(self, **extra):
        body = {
            'vehicle': str(self.vehicle.id),
            'service_type': 'Oil Change',
            'due_odometer_km': 43000,
            **extra,
        }
        response = self.client.post(self.reminders, body, format='json')
        self.assertEqual(response.status_code, status.HTTP_201_CREATED, response.data)
        return response.data

    def _log(self, **extra):
        body = {
            'vehicle': str(self.vehicle.id),
            'service_type': 'oil change',
            'service_date': timezone.localdate().isoformat(),
            'odometer_km': 42900,
            'cost': '100.00',
            **extra,
        }
        response = self.client.post(self.records, body, format='json')
        self.assertEqual(response.status_code, status.HTTP_201_CREATED, response.data)
        return response.data

    def test_reminder_needs_a_due_date_or_reading(self):
        response = self.client.post(
            self.reminders,
            {'vehicle': str(self.vehicle.id), 'service_type': 'Brakes'},
            format='json',
        )
        self.assertEqual(response.status_code, status.HTTP_400_BAD_REQUEST)

    def test_logging_the_service_rolls_a_repeating_reminder_forward(self):
        self._reminder(repeat_every_km=5000, repeat_every_months=6)
        self._log()
        done = MaintenanceReminder.objects.get(status=MaintenanceReminder.COMPLETED)
        self.assertIsNotNone(done.completed_at)
        nxt = MaintenanceReminder.objects.get(status=MaintenanceReminder.OPEN)
        self.assertEqual(nxt.due_odometer_km, 47900)
        self.assertEqual(nxt.repeat_every_km, 5000)
        self.assertIsNotNone(nxt.due_date)
        self.assertGreater((nxt.due_date - timezone.localdate()).days, 170)

    def test_one_off_reminder_is_just_completed(self):
        self._reminder()
        self._log()
        self.assertEqual(MaintenanceReminder.objects.filter(status='open').count(), 0)
        self.assertEqual(MaintenanceReminder.objects.filter(status='completed').count(), 1)

    def test_other_service_types_are_untouched(self):
        self._reminder(service_type='Brake pads')
        self._log()
        self.assertEqual(MaintenanceReminder.objects.filter(status='open').count(), 1)

    def test_complete_action_rolls_forward_from_current_odometer(self):
        data = self._reminder(repeat_every_km=5000)
        response = self.client.post(
            reverse('maintenance:maintenance-reminder-complete', args=[data['id']])
        )
        self.assertEqual(response.status_code, 200)
        nxt = MaintenanceReminder.objects.get(status='open')
        self.assertEqual(nxt.due_odometer_km, 47000)

    def test_dismiss_does_not_roll_forward(self):
        data = self._reminder(repeat_every_km=5000)
        response = self.client.post(
            reverse('maintenance:maintenance-reminder-dismiss', args=[data['id']])
        )
        self.assertEqual(response.status_code, 200)
        self.assertEqual(response.data['status'], 'dismissed')
        self.assertEqual(MaintenanceReminder.objects.filter(status='open').count(), 0)

    def test_due_soon_margins_are_per_reminder(self):
        far = self._reminder(due_odometer_km=44500)
        self.assertEqual(far['computed_status'], 'upcoming')
        near = self._reminder(due_odometer_km=44500, remind_before_km=3000)
        self.assertEqual(near['computed_status'], 'due_soon')
        soon = self._reminder(
            due_odometer_km=None,
            due_date=(timezone.localdate() + timezone.timedelta(days=5)).isoformat(),
        )
        self.assertEqual(soon['computed_status'], 'due_soon')

    def test_add_months_clamps_to_month_end(self):
        from datetime import date
        from .reminders import add_months
        self.assertEqual(add_months(date(2026, 8, 31), 6), date(2027, 2, 28))
        self.assertEqual(add_months(date(2026, 11, 15), 3), date(2027, 2, 15))


class ReminderDeleteTests(APITestCase):
    def setUp(self):
        self.owner = User.objects.create_user(username='del-owner', password='test-pass-123')
        self.other = User.objects.create_user(username='del-other', password='test-pass-123')
        self.vehicle = make_vehicle(self.owner, name='Premio', license_plate='DEL1', odometer_km=100)
        self.client.force_authenticate(user=self.owner)

    def test_owner_can_delete_a_reminder(self):
        reminder = MaintenanceReminder.objects.create(
            owner=self.owner, vehicle=self.vehicle, service_type='Oil Change', due_odometer_km=500)
        response = self.client.delete(
            reverse('maintenance:maintenance-reminder-detail', args=[reminder.id]))
        self.assertEqual(response.status_code, status.HTTP_204_NO_CONTENT)
        self.assertFalse(MaintenanceReminder.objects.filter(pk=reminder.pk).exists())

    def test_cannot_delete_someone_elses_reminder(self):
        other_vehicle = make_vehicle(self.other, name='Hilux', license_plate='DEL2', odometer_km=100)
        reminder = MaintenanceReminder.objects.create(
            owner=self.other, vehicle=other_vehicle, service_type='Oil Change', due_odometer_km=500)
        response = self.client.delete(
            reverse('maintenance:maintenance-reminder-detail', args=[reminder.id]))
        self.assertEqual(response.status_code, status.HTTP_404_NOT_FOUND)
        self.assertTrue(MaintenanceReminder.objects.filter(pk=reminder.pk).exists())
