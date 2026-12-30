import io
from datetime import timedelta

from django.core.files.base import ContentFile
from django.utils import timezone
from rest_framework.test import APITestCase

from accounts.models import User
from gallery.models import Media
from notifications.models import Notification
from places.models import Category, Place, RoadReport


def make_media(owner, purpose, target, status='pending'):
    m = Media(owner=owner, purpose=purpose, target_id=str(target), status=status, kind='image')
    m.file.save('a.jpg', ContentFile(b'x'), save=False)
    m.thumb.save('t.jpg', ContentFile(b'x'), save=False)
    m.save()
    return m


class ContributionTests(APITestCase):
    def setUp(self):
        self.author = User.objects.create_user('author', password='x-pass-1234')
        self.other = User.objects.create_user('other', password='x-pass-1234')
        self.mod = User.objects.create_user('mod', password='x-pass-1234', is_staff=True)
        cat = Category.objects.create(name='Garage', slug='garage-c')
        self.place = Place.objects.create(category=cat, name='Joe Garage', latitude=0.3, longitude=32.5, created_by=self.author)
        self.m1 = make_media(self.author, 'place', self.place.pk)
        self.m2 = make_media(self.author, 'place', self.place.pk)

    def test_login_required_and_staff_only(self):
        self.assertEqual(self.client.get('/api/v1/contributions/').status_code, 401)
        self.client.force_authenticate(self.other)
        self.assertEqual(self.client.get('/api/v1/contributions/submissions/').status_code, 403)
        self.assertEqual(self.client.post('/api/v1/contributions/review/', {}, format='json').status_code, 403)
        self.assertEqual(self.client.get('/api/v1/contributions/reason-templates/').status_code, 403)

    def test_approve_place_but_reject_some_media_with_reasons(self):
        self.client.force_authenticate(self.mod)
        groups = self.client.get('/api/v1/contributions/submissions/').json()['results']
        self.assertEqual(len(groups), 1)
        self.assertEqual(len(groups[0]['media']), 2)
        body = {'target_type': 'place', 'target_id': str(self.place.pk), 'decision': 'approve',
                'media': [{'id': str(self.m1.pk), 'action': 'approve'},
                          {'id': str(self.m2.pk), 'action': 'reject'}]}
        self.assertEqual(self.client.post('/api/v1/contributions/review/', body, format='json').status_code, 400)  # no reason
        body['media'][1]['reason'] = 'Blurry or too dark to see anything'
        self.assertEqual(self.client.post('/api/v1/contributions/review/', body, format='json').status_code, 200)
        self.place.refresh_from_db(); self.m1.refresh_from_db(); self.m2.refresh_from_db()
        self.assertEqual(self.place.status, 'approved')
        self.assertEqual((self.m1.status, self.m2.status), ('approved', 'rejected'))
        self.assertEqual(Notification.objects.filter(user=self.author, kind='moderation').count(), 1)

        self.client.force_authenticate(self.author)
        mine = self.client.get('/api/v1/contributions/').json()['places'][0]
        self.assertEqual(mine['status'], 'approved')
        rejected = [m for m in mine['media'] if m['status'] == 'rejected'][0]
        self.assertEqual(rejected['review_note'], 'Blurry or too dark to see anything')
        self.assertTrue(rejected['can_appeal'])
        # the author can appeal the single rejected file, then it shows on the item
        res = self.client.post('/api/v1/appeals/', {'target_type': 'media', 'target_id': rejected['id'],
                                                     'message': 'It was taken in daylight, please recheck.'}, format='json')
        self.assertEqual(res.status_code, 201, res.content)
        mine = self.client.get('/api/v1/contributions/').json()['places'][0]
        self.assertEqual([m for m in mine['media'] if m['id'] == rejected['id']][0]['appeal']['status'], 'open')

    def test_reject_whole_place_needs_reason_and_is_appealable(self):
        self.client.force_authenticate(self.mod)
        body = {'target_type': 'place', 'target_id': str(self.place.pk), 'decision': 'reject', 'reason': 'Duplicate of a place that is already on the map',
                'media': [{'id': str(self.m1.pk), 'action': 'reject', 'reason': 'Duplicate'}, {'id': str(self.m2.pk), 'action': 'reject', 'reason': 'Duplicate'}]}
        self.assertEqual(self.client.post('/api/v1/contributions/review/', {**body, 'reason': ''}, format='json').status_code, 400)
        self.assertEqual(self.client.post('/api/v1/contributions/review/', body, format='json').status_code, 200)
        self.client.force_authenticate(self.author)
        mine = self.client.get('/api/v1/contributions/').json()['places'][0]
        self.assertEqual(mine['status'], 'hidden')
        self.assertIn('Duplicate', mine['review_note'])
        self.assertTrue(mine['can_appeal'])

    def test_media_of_others_only_shows_own_files_and_no_foreign_notes(self):
        mm = make_media(self.other, 'place', self.place.pk)
        self.client.force_authenticate(self.other)
        data = self.client.get('/api/v1/contributions/').json()['places']
        self.assertEqual(len(data), 1)
        self.assertEqual([m['id'] for m in data[0]['media']], [str(mm.pk)])
        self.assertFalse(data[0]['mine'])
        self.assertEqual(data[0]['review_note'], '')

    def test_report_media_travels_with_the_report(self):
        r = RoadReport.objects.create(kind='pothole', latitude=0.3, longitude=32.5, created_by=self.author,
                                      expires_at=timezone.now() + timedelta(days=2))
        mm = make_media(self.author, 'report', r.pk)
        self.client.force_authenticate(self.mod)
        groups = self.client.get('/api/v1/contributions/submissions/').json()['results']
        rep = [g for g in groups if g['target_type'] == 'road_report'][0]
        self.assertEqual(rep['media'][0]['id'], str(mm.pk))
        res = self.client.post('/api/v1/contributions/review/', {'target_type': 'road_report', 'target_id': str(r.pk),
                               'media': [{'id': str(mm.pk), 'action': 'reject', 'reason': 'Inappropriate content'}]}, format='json')
        self.assertEqual(res.status_code, 200, res.content)
        r.refresh_from_db()
        self.assertEqual(r.status, 'active')  # the report stays live, only the media was rejected
