from access.testing import upgrade
from datetime import timedelta
from unittest import mock

from django.utils import timezone
from rest_framework.test import APITestCase

from accounts.models import User
from maintenance.models import MaintenanceReminder
from notifications import fcm
from notifications.models import DeviceToken
from notifications.reminders import send_due_reminder_pushes
from preferences.models import UserPreference
from vehicles.test_helpers import make_vehicle


class DeviceTokenTests(APITestCase):
    def setUp(self):
        self.user = User.objects.create_user(username='p1', password='test-pass-123')
        self.other = User.objects.create_user(username='p2', password='test-pass-123')

    def test_register_and_unregister(self):
        self.client.force_authenticate(self.user)
        res = self.client.post('/api/v1/notifications/devices/', {'token': 'tok-1', 'platform': 'android'}, format='json')
        self.assertEqual(res.status_code, 201)
        self.assertEqual(DeviceToken.objects.get(token='tok-1').user, self.user)
        self.client.post('/api/v1/notifications/devices/', {'token': 'tok-1', 'platform': 'android'}, format='json')
        self.assertEqual(DeviceToken.objects.count(), 1)  # registering twice is harmless
        self.client.delete('/api/v1/notifications/devices/', {'token': 'tok-1'}, format='json')
        self.assertEqual(DeviceToken.objects.count(), 0)

    def test_a_phone_signed_into_another_account_moves_over(self):
        DeviceToken.objects.create(user=self.user, token='shared')
        self.client.force_authenticate(self.other)
        self.client.post('/api/v1/notifications/devices/', {'token': 'shared', 'platform': 'ios'}, format='json')
        self.assertEqual(DeviceToken.objects.get(token='shared').user, self.other)

    def test_others_cannot_unregister_my_phone(self):
        DeviceToken.objects.create(user=self.user, token='mine')
        self.client.force_authenticate(self.other)
        self.client.delete('/api/v1/notifications/devices/', {'token': 'mine'}, format='json')
        self.assertTrue(DeviceToken.objects.filter(token='mine').exists())

    def test_requires_login(self):
        self.assertEqual(self.client.post('/api/v1/notifications/devices/', {'token': 'x'}, format='json').status_code, 401)

    def test_sending_is_a_noop_without_credentials(self):
        DeviceToken.objects.create(user=self.user, token='t')
        with mock.patch.dict('os.environ', {}, clear=False):
            self.assertEqual(fcm.send_to_user(self.user, 'a', 'b'), 0)


class ReminderPushTests(APITestCase):
    def setUp(self):
        self.user = User.objects.create_user(username='r1', password='test-pass-123')
        upgrade(self.user)
        self.vehicle = make_vehicle(self.user, name='Car', license_plate='RP1', odometer_km=1000)

    def reminder(self, days):
        return MaintenanceReminder.objects.create(
            owner=self.user, vehicle=self.vehicle, service_type='Oil change',
            due_date=timezone.localdate() + timedelta(days=days))

    def run_pushes(self):
        with mock.patch('notifications.reminders.fcm.send_to_user', return_value=1) as send:
            return send_due_reminder_pushes(), send

    def test_each_status_alerts_once(self):
        r = self.reminder(3)  # due soon
        sent, send = self.run_pushes()
        self.assertEqual(sent, 1)
        self.assertIn('due soon', send.call_args.args[1])
        self.assertEqual(self.run_pushes()[0], 0)  # not again
        r.due_date = timezone.localdate() - timedelta(days=1)
        r.save()
        sent, send = self.run_pushes()
        self.assertEqual(sent, 1)
        self.assertIn('overdue', send.call_args.args[1])

    def test_far_off_reminders_stay_quiet(self):
        self.reminder(90)
        self.assertEqual(self.run_pushes()[0], 0)

    def test_respects_the_notifications_setting(self):
        self.reminder(1)
        UserPreference.objects.update_or_create(user=self.user, defaults={'notifications_enabled': False})
        self.assertEqual(self.run_pushes()[0], 0)

    def test_nothing_is_marked_sent_when_no_phone_received_it(self):
        r = self.reminder(1)
        with mock.patch('notifications.reminders.fcm.send_to_user', return_value=0):
            self.assertEqual(send_due_reminder_pushes(), 0)
        r.refresh_from_db()
        self.assertEqual(r.notified_status, '')


class PushDiagnosticsTests(APITestCase):
    def test_problem_explains_missing_credentials(self):
        from unittest import mock
        with mock.patch.dict('os.environ', {'FIREBASE_CREDENTIALS_JSON': '', 'FIREBASE_CREDENTIALS_FILE': ''}):
            self.assertIn('not set', fcm.problem())
        with mock.patch.dict('os.environ', {'FIREBASE_CREDENTIALS_JSON': '', 'FIREBASE_CREDENTIALS_FILE': '/nope.json'}):
            self.assertIn('does not exist', fcm.problem())
        with mock.patch.dict('os.environ', {'FIREBASE_CREDENTIALS_JSON': '{not json'}):
            self.assertIn('not usable', fcm.problem())

    def test_reminder_is_pushed_again_after_it_recovered(self):
        from datetime import date, timedelta
        from unittest import mock
        from maintenance.models import MaintenanceReminder
        from notifications.models import DeviceToken
        from notifications.reminders import send_due_reminder_pushes
        owner = User.objects.create_user(username='again', password='x-pass-12345')
        upgrade(owner)
        car = make_vehicle(owner, name='Car', license_plate='AG1')
        DeviceToken.objects.create(user=owner, token='t1', platform='android')
        reminder = MaintenanceReminder.objects.create(
            owner=owner, vehicle=car, service_type='Oil Change', due_date=date.today() - timedelta(days=1))
        with mock.patch('notifications.fcm.send_to_user', return_value=1) as send:
            self.assertEqual(send_due_reminder_pushes(), 1)
            self.assertEqual(send_due_reminder_pushes(), 0)  # same status: not repeated
            reminder.due_date = date.today() + timedelta(days=400)
            reminder.save()
            self.assertEqual(send_due_reminder_pushes(), 0)  # fine again: clears the memory
            reminder.refresh_from_db()
            self.assertEqual(reminder.notified_status, '')
            reminder.due_date = date.today() - timedelta(days=1)
            reminder.save()
            self.assertEqual(send_due_reminder_pushes(), 1)  # due again: told again
        self.assertEqual(send.call_count, 2)
