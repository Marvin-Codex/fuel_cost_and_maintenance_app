from datetime import timedelta
from unittest import mock

from django.utils import timezone
from rest_framework.test import APIClient, APITestCase

from accounts.models import User
from notifications.models import Notification
from places.models import Category, Flag, Place, RoadReport

from .models import Appeal


class AppealTests(APITestCase):
    def setUp(self):
        self.author = User.objects.create_user('author', password='x-pass-1234')
        self.other = User.objects.create_user('other', password='x-pass-1234')
        self.mod = User.objects.create_user('mod', password='x-pass-1234', is_staff=True)
        cat = Category.objects.create(name='Garage', slug='garage-a')
        self.place = Place.objects.create(category=cat, name='My Garage', latitude=0.3, longitude=32.5,
                                          status=Place.Status.HIDDEN, created_by=self.author)
        self.report = RoadReport.objects.create(
            kind='pothole', latitude=0.3, longitude=32.5, status='hidden', created_by=self.author,
            expires_at=timezone.now() + timedelta(days=2))

    def appeal(self, user, obj=None, kind='place', message='This was a real garage, please look again.'):
        obj = obj or self.place
        self.client.force_authenticate(user)
        return self.client.post('/api/v1/appeals/', {'target_type': kind, 'target_id': str(obj.pk), 'message': message}, format='json')

    def test_login_required(self):
        self.assertEqual(APIClient().post('/api/v1/appeals/', {}, format='json').status_code, 401)

    def test_only_the_author_can_appeal_hidden_content(self):
        self.assertEqual(self.appeal(self.other).status_code, 404)           # not theirs
        self.place.status = Place.Status.APPROVED; self.place.save()
        self.assertEqual(self.appeal(self.author).status_code, 400)          # not hidden
        self.place.status = Place.Status.HIDDEN; self.place.save()
        self.assertEqual(self.appeal(self.author, message='short').status_code, 400)
        res = self.appeal(self.author)
        self.assertEqual(res.status_code, 201, res.content)
        self.assertEqual(self.appeal(self.author).status_code, 400)          # already open
        self.assertTrue(Notification.objects.filter(user=self.mod, title='New appeal').exists())

    def test_staff_endpoints_are_staff_only(self):
        self.appeal(self.author)
        self.client.force_authenticate(self.other)
        self.assertEqual(self.client.get('/api/v1/appeals/queue/').status_code, 403)
        a = Appeal.objects.get()
        self.assertEqual(self.client.post(f'/api/v1/appeals/{a.id}/decide/', {'decision': 'restore'}, format='json').status_code, 403)

    def test_restore_puts_content_back_and_tells_the_author(self):
        self.appeal(self.author)
        a = Appeal.objects.get()
        self.client.force_authenticate(self.mod)
        self.assertEqual(len(self.client.get('/api/v1/appeals/queue/').json()['results']), 1)
        res = self.client.post(f'/api/v1/appeals/{a.id}/decide/', {'decision': 'restore', 'response': 'Verified, sorry.'}, format='json')
        self.assertEqual(res.status_code, 200, res.content)
        self.place.refresh_from_db()
        self.assertEqual(self.place.status, Place.Status.APPROVED)
        note = Notification.objects.get(user=self.author, kind='appeal')
        self.assertIn('Appeal upheld', note.title)
        self.assertIn('Verified, sorry.', note.body)
        # cannot answer twice
        self.assertEqual(self.client.post(f'/api/v1/appeals/{a.id}/decide/', {'decision': 'deny', 'response': 'no no no'}, format='json').status_code, 400)

    def test_deny_needs_a_reason_and_allows_a_new_appeal_once_answered(self):
        self.appeal(self.author, self.report, 'road_report')
        a = Appeal.objects.get()
        self.client.force_authenticate(self.mod)
        self.assertEqual(self.client.post(f'/api/v1/appeals/{a.id}/decide/', {'decision': 'deny'}, format='json').status_code, 400)
        self.client.post(f'/api/v1/appeals/{a.id}/decide/', {'decision': 'deny', 'response': 'Looks like spam.'}, format='json')
        self.report.refresh_from_db()
        self.assertEqual(self.report.status, 'hidden')
        mine = self.client.force_authenticate(self.author) or self.client.get('/api/v1/appeals/').json()['results']
        self.assertEqual(mine[0]['status'], 'denied')
        self.assertEqual(mine[0]['response'], 'Looks like spam.')
        # answered, so they may appeal again; but only one at a time
        self.assertEqual(self.appeal(self.author, self.report, 'road_report', message='Here is more detail: it is a real pothole.').status_code, 201)
        self.assertEqual(self.appeal(self.author, self.report, 'road_report', message='Sending yet another one now.').status_code, 400)

    def test_hiding_via_flags_tells_the_author_and_thanks_the_flagger(self):
        from places import moderation
        self.place.status = Place.Status.APPROVED; self.place.save()
        Flag.objects.create(target_type='place', target_id=self.place.pk, reason='spam', created_by=self.other)
        moderation.resolve_flags(self.mod, 'place', self.place.pk, hide=True)
        told = Notification.objects.get(user=self.author, kind='moderation')
        self.assertEqual(told.data['can_appeal'], True)
        self.assertEqual(told.data['target_id'], str(self.place.pk))
        self.assertTrue(Notification.objects.filter(user=self.other, title='Your report was reviewed').exists())


class MutingAndAnnouncementTests(APITestCase):
    def test_muted_kind_skips_the_push_but_not_the_inbox(self):
        from notifications.service import notify
        from preferences.models import UserPreference
        u = User.objects.create_user('muter', password='x-pass-1234')
        UserPreference.objects.update_or_create(user=u, defaults={'muted_notification_kinds': ['reminder']})
        with mock.patch('notifications.service.fcm.send_to_user') as send:
            notify(u, 'reminder', 'Oil change')
            send.assert_not_called()
            notify(u, 'billing', 'Paid')
            send.assert_called_once()
        self.assertEqual(Notification.objects.filter(user=u).count(), 2)

    def test_billing_cannot_be_muted(self):
        u = User.objects.create_user('muter2', password='x-pass-1234')
        self.client.force_authenticate(u)
        res = self.client.patch('/api/v1/system/preferences/', {'muted_notification_kinds': ['billing']}, format='json')
        self.assertEqual(res.status_code, 400, res.content)

    def test_announcements_are_super_admin_only(self):
        a = User.objects.create_user('a1', password='x-pass-1234')
        boss = User.objects.create_user('boss', password='x-pass-1234', is_staff=True, is_superuser=True)
        self.client.force_authenticate(a)
        self.assertEqual(self.client.post('/api/v1/notifications/announcements/', {'title': 'Hello all'}, format='json').status_code, 403)
        self.client.force_authenticate(boss)
        res = self.client.post('/api/v1/notifications/announcements/', {'title': 'Maintenance tonight', 'body': 'Short downtime at 22:00.'}, format='json')
        self.assertEqual(res.status_code, 201, res.content)
        self.assertTrue(Notification.objects.filter(user=a, title='Maintenance tonight').exists())
