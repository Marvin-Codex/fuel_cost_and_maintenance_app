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

    def test_notifications_setting_only_stops_the_phone_push(self):
        from notifications.models import Notification
        self.reminder(1)
        UserPreference.objects.update_or_create(user=self.user, defaults={'notifications_enabled': False})
        sent, send = self.run_pushes()
        self.assertEqual(sent, 1)  # still in the inbox...
        send.assert_not_called()   # ...but no push to the phone
        self.assertEqual(Notification.objects.filter(user=self.user, kind='reminder').count(), 1)

    def test_reminder_lands_in_the_inbox_even_without_a_phone(self):
        from notifications.models import Notification
        r = self.reminder(1)
        with mock.patch('notifications.reminders.fcm.send_to_user', return_value=0):
            self.assertEqual(send_due_reminder_pushes(), 1)
        self.assertEqual(Notification.objects.filter(user=self.user).count(), 1)
        r.refresh_from_db()
        self.assertEqual(r.notified_status, 'due_soon')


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


class InboxTests(APITestCase):
    def setUp(self):
        from django.contrib.auth import get_user_model
        U = get_user_model()
        self.a = U.objects.create_user('inbox-a', password='x-pass-1234')
        self.b = U.objects.create_user('inbox-b', password='x-pass-1234')

    def test_requires_login(self):
        self.assertEqual(self.client.get('/api/v1/notifications/').status_code, 401)

    def test_list_read_delete_are_private(self):
        from .service import notify
        mine = notify(self.a, 'system', 'Hello', 'body', {'screen': 'billing'})
        theirs = notify(self.b, 'system', 'Secret', 'x')
        self.client.force_authenticate(self.a)
        body = self.client.get('/api/v1/notifications/').json()
        self.assertEqual(body['unread_count'], 1)
        self.assertEqual([n['title'] for n in body['results']], ['Hello'])
        # cannot touch someone else's
        self.assertEqual(self.client.delete(f'/api/v1/notifications/{theirs.pk}/').status_code, 404)
        self.client.post('/api/v1/notifications/read/', {'ids': [theirs.pk]}, format='json')
        theirs.refresh_from_db()
        self.assertIsNone(theirs.read_at)
        # mark mine read, then delete
        self.assertEqual(self.client.post('/api/v1/notifications/read/', {'all': True}, format='json').json()['marked'], 1)
        self.assertEqual(self.client.get('/api/v1/notifications/').json()['unread_count'], 0)
        self.assertEqual(self.client.delete(f'/api/v1/notifications/{mine.pk}/').status_code, 204)
        self.assertEqual(self.client.post('/api/v1/notifications/read/', {'ids': 'x'}, format='json').status_code, 400)

    def test_dedupe_and_trim(self):
        from .models import Notification
        from .service import KEEP_PER_USER, notify
        self.assertIsNotNone(notify(self.a, 'plan', 'Ends soon', dedupe_key='k1'))
        self.assertIsNone(notify(self.a, 'plan', 'Ends soon', dedupe_key='k1'))
        for i in range(KEEP_PER_USER + 5):
            notify(self.a, 'system', f'n{i}')
        self.assertEqual(Notification.objects.filter(user=self.a).count(), KEEP_PER_USER)

    def test_register_sends_welcome(self):
        from .models import Notification
        res = self.client.post('/api/v1/auth/register/', {
            'username': 'newbie', 'email': 'n@example.com', 'password': 'Str0ng-pass-99', 'accept_terms': True}, format='json')
        self.assertEqual(res.status_code, 201, res.content)
        self.assertTrue(Notification.objects.filter(user__username='newbie', kind='welcome').exists())

    def test_expiring_plan_notifies_owner_once(self):
        from access.services import notify_expiring
        from .models import Notification
        ws = upgrade(self.a)
        ws.plan_expires_at = timezone.now() + timedelta(days=2)
        ws.save()
        self.assertEqual(notify_expiring(), 1)
        notify_expiring()  # the daily job runs again: still one message
        self.assertEqual(Notification.objects.filter(user=self.a, kind='plan').count(), 1)
