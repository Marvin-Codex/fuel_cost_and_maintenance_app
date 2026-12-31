import uuid
from datetime import timedelta

from django.core.files.base import ContentFile
from django.utils import timezone
from rest_framework.test import APITestCase

from accounts.models import User
from gallery.models import Media
from notifications.models import Notification
from places.models import Category, Flag, Place, RoadReport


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


class QueueToolsTests(APITestCase):
    def setUp(self):
        self.mod = User.objects.create_user('mod2', password='x-pass-1234', is_staff=True)
        self.au = User.objects.create_user('zed', password='x-pass-1234')
        cat = Category.objects.create(name='Garage', slug='garage-q')
        for i in range(25):
            Place.objects.create(category=cat, name=f'Place {i:02d}', latitude=0.3, longitude=32.5, created_by=self.au)
        make_media(self.au, 'place', Place.objects.get(name='Place 03').pk)
        self.client.force_authenticate(self.mod)

    def test_submissions_search_sort_filter_page(self):
        r = self.client.get('/api/v1/contributions/submissions/').json()
        self.assertEqual((r['count'], r['pages'], r['page'], len(r['results'])), (25, 3, 1, 10))
        self.assertEqual(self.client.get('/api/v1/contributions/submissions/?page=3').json()['results'][-1]['label'], 'Place 24')
        self.assertEqual(self.client.get('/api/v1/contributions/submissions/?page=99').json()['page'], 3)  # clamped
        one = self.client.get('/api/v1/contributions/submissions/?q=place 07').json()
        self.assertEqual([g['label'] for g in one['results']], ['Place 07'])
        self.assertEqual(self.client.get('/api/v1/contributions/submissions/?kind=with_media').json()['count'], 1)
        self.assertEqual(self.client.get('/api/v1/contributions/submissions/?type=road_report').json()['count'], 0)
        self.assertEqual(self.client.get('/api/v1/contributions/submissions/?sort=newest').json()['results'][0]['label'], 'Place 24')
        self.assertEqual(self.client.get('/api/v1/contributions/submissions/?sort=most_media').json()['results'][0]['label'], 'Place 03')
        self.assertEqual(self.client.get('/api/v1/contributions/submissions/?q=zed').json()['count'], 25)

    def test_other_queues_share_the_page_shape(self):
        from places.models import AuditLog, Flag
        for i in range(25):
            AuditLog.objects.create(actor_name='mod2', action='place.approve' if i % 2 else 'media.reject',
                                    target_type='place', target_id=uuid.uuid4(), target_label=f'Thing {i}')
        r = self.client.get('/api/v1/community-audit/?page_size=10').json()
        self.assertEqual((r['count'], r['pages'], len(r['results'])), (25, 3, 10))
        self.assertEqual(self.client.get('/api/v1/community-audit/?action=media').json()['count'], 13)
        self.assertEqual(self.client.get('/api/v1/community-audit/?q=thing 24').json()['count'], 1)
        for url in ('/api/v1/community-flags/', '/api/v1/place-edits/', '/api/v1/community-hidden/', '/api/v1/appeals/queue/'):
            body = self.client.get(url + '?q=zzz&sort=oldest').json()
            self.assertEqual(body['count'], 0, url)
            self.assertIn('pages', body, url)


class HiddenMediaPagingTests(APITestCase):
    def test_hidden_and_rejected_media_are_paged_with_the_rest_and_restorable(self):
        mod = User.objects.create_user('mod3', password='x-pass-1234', is_staff=True)
        au = User.objects.create_user('au3', password='x-pass-1234')
        pid = uuid.uuid4()
        made = [make_media(au, 'place', pid, status='rejected' if i % 2 else 'hidden') for i in range(23)]
        self.client.force_authenticate(mod)
        r = self.client.get('/api/v1/community-hidden/?type=media').json()
        self.assertEqual((r['count'], r['pages'], len(r['results'])), (23, 2, 20))
        self.assertEqual(self.client.get('/api/v1/community-hidden/?type=media&page=2').json()['results'].__len__(), 3)
        self.assertEqual(self.client.get('/api/v1/community-hidden/?type=place').json()['count'], 0)
        res = self.client.post('/api/v1/community-hidden/', {'target_type': 'media', 'target_id': str(made[0].pk)}, format='json')
        self.assertEqual(res.status_code, 200)
        made[0].refresh_from_db()
        self.assertEqual(made[0].status, 'approved')


class HiddenMediaDetailsTests(APITestCase):
    def test_hidden_media_shows_parent_and_dates(self):
        mod = User.objects.create_user('mod4', password='x-pass-1234', is_staff=True)
        au = User.objects.create_user('au4', password='x-pass-1234')
        cat = Category.objects.create(name='Garage', slug='garage-d')
        place = Place.objects.create(category=cat, name='Parent Garage', latitude=0.3, longitude=32.5, created_by=au)
        m = make_media(au, 'place', place.pk)
        self.client.force_authenticate(mod)
        self.client.post('/api/v1/contributions/review/', {'target_type': 'place', 'target_id': str(place.pk),
            'media': [{'id': str(m.pk), 'action': 'reject', 'reason': 'Blurry'}]}, format='json')
        item = self.client.get('/api/v1/community-hidden/?type=media').json()['results'][0]
        self.assertEqual(item['parent'], 'Parent Garage')
        self.assertEqual(item['parent_type'], 'place')
        self.assertTrue(item['uploaded_at'] and item['decided_at'])
        self.assertEqual(self.client.get('/api/v1/community-hidden/?type=media&q=parent garage').json()['count'], 1)


class EditDeleteTrailTests(APITestCase):
    def setUp(self):
        self.au = User.objects.create_user('au5', password='x-pass-1234')
        self.other = User.objects.create_user('other5', password='x-pass-1234')
        self.mod = User.objects.create_user('mod5', password='x-pass-1234', is_staff=True)
        cat = Category.objects.create(name='Garage', slug='garage-e')
        self.place = Place.objects.create(category=cat, name='Old Name', latitude=0.3, longitude=32.5, created_by=self.au)
        self.m = make_media(self.au, 'place', self.place.pk)

    def url(self, kind='place', obj=None):
        return f'/api/v1/contributions/{kind}/{(obj or self.place).pk}/'

    def test_author_edits_and_deletes_until_a_moderator_reacts(self):
        self.client.force_authenticate(self.other)
        self.assertEqual(self.client.patch(self.url(), {'name': 'Hacked'}, format='json').status_code, 404)
        self.assertEqual(self.client.delete(self.url()).status_code, 404)
        self.client.force_authenticate(self.au)
        mine = self.client.get('/api/v1/contributions/').json()['places'][0]
        self.assertTrue(mine['can_edit'] and mine['can_delete'])
        self.assertTrue(mine['media'][0]['can_delete'])
        self.assertEqual(self.client.patch(self.url(), {'name': 'New Name'}, format='json').status_code, 200)
        self.place.refresh_from_db()
        self.assertEqual(self.place.name, 'New Name')
        self.client.force_authenticate(self.mod)
        self.client.post('/api/v1/contributions/review/', {'target_type': 'place', 'target_id': str(self.place.pk), 'decision': 'approve'}, format='json')
        self.client.force_authenticate(self.au)
        self.assertEqual(self.client.patch(self.url(), {'name': 'Again'}, format='json').status_code, 403)
        mine = self.client.get('/api/v1/contributions/').json()['places'][0]
        self.assertTrue(mine['locked'] and mine['can_suggest'] and not mine['can_edit'])
        self.assertTrue(mine['can_delete'] and mine['can_deactivate'])

    def test_author_can_delete_after_review_and_can_deactivate_and_reactivate(self):
        self.place.status = 'approved'; self.place.save()
        self.client.force_authenticate(self.au)
        self.assertEqual(self.client.delete(f'/api/v1/media/{self.m.pk}/').status_code, 204)
        self.assertEqual(self.client.post(self.url() + 'deactivate/').status_code, 200)
        self.place.refresh_from_db()
        self.assertEqual((self.place.status, self.place.author_deactivated), ('hidden', True))
        mine = self.client.get('/api/v1/contributions/').json()['places'][0]
        self.assertEqual(mine['status_label'], 'Deactivated by you')
        self.assertTrue(mine['can_reactivate'] and not mine['can_appeal'])
        self.client.force_authenticate(self.mod)
        self.assertEqual(self.client.get('/api/v1/community-hidden/?type=place').json()['count'], 0)  # not a moderation matter
        self.client.force_authenticate(self.au)
        self.assertEqual(self.client.post(self.url() + 'reactivate/').status_code, 200)
        self.place.refresh_from_db()
        self.assertEqual((self.place.status, self.place.author_deactivated), ('approved', False))
        titles = [e['title'] for e in self.client.get(self.url()).json()['trail']]
        self.assertIn('Deactivated by its author', titles)
        self.assertIn('Reactivated by its author', titles)
        self.client.force_authenticate(self.other)
        self.assertEqual(self.client.post(self.url() + 'deactivate/').status_code, 404)

    def test_cannot_reactivate_after_a_moderator_hid_it(self):
        from places import moderation
        self.place.status = 'approved'; self.place.save()
        self.client.force_authenticate(self.au)
        self.client.post(self.url() + 'deactivate/')
        moderation.record(self.mod, 'place.hide', 'place', self.place.pk, 'x', reason='bad')
        self.assertEqual(self.client.post(self.url() + 'reactivate/').status_code, 400)

    def test_delete_removes_place_and_media(self):
        self.client.force_authenticate(self.au)
        self.assertEqual(self.client.delete(self.url()).status_code, 204)
        self.assertFalse(Place.objects.filter(pk=self.place.pk).exists())
        self.assertFalse(Media.objects.filter(pk=self.m.pk).exists())

    def test_report_edit(self):
        r = RoadReport.objects.create(kind='pothole', latitude=0.3, longitude=32.5, created_by=self.au,
                                      expires_at=timezone.now() + timedelta(days=2))
        self.client.force_authenticate(self.au)
        self.assertEqual(self.client.patch(self.url('road_report', r), {'note': 'Deep one', 'kind': 'nonsense'}, format='json').status_code, 400)
        self.assertEqual(self.client.patch(self.url('road_report', r), {'note': 'Deep one'}, format='json').status_code, 200)
        r.refresh_from_db()
        self.assertEqual(r.note, 'Deep one')

    def test_trail_for_author_and_staff(self):
        self.client.force_authenticate(self.au)
        self.client.patch(self.url(), {'name': 'New Name'}, format='json')
        self.client.force_authenticate(self.mod)
        self.client.post('/api/v1/contributions/review/', {'target_type': 'place', 'target_id': str(self.place.pk), 'decision': 'approve',
                         'media': [{'id': str(self.m.pk), 'action': 'reject', 'reason': 'Blurry or too dark to see anything'}]}, format='json')
        Flag.objects.create(target_type='place', target_id=self.place.pk, reason='spam', created_by=self.other)
        staff_view = self.client.get(self.url()).json()
        titles = [e['title'] for e in staff_view['trail']]
        self.assertEqual(titles[0], 'Added')
        for t in ('Edited by its author', 'Approved', 'Picture rejected', 'Reported'):
            self.assertIn(t, titles)
        self.assertIn('mod5', [e['by'] for e in staff_view['trail']])
        self.client.force_authenticate(self.au)
        own = self.client.get(self.url()).json()
        by = [e['by'] for e in own['trail']]
        self.assertNotIn('mod5', by)
        self.assertNotIn('other5', by)
        self.assertIn('Moderation team', by)
        self.assertEqual(self.client.get(self.url('place')).status_code, 200)
        self.client.force_authenticate(self.other)
        self.assertEqual(self.client.get(self.url()).status_code, 404)
