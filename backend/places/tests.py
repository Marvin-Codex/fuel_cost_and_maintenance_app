"""Community map (places) API tests."""
from datetime import timedelta

from django.utils import timezone
from django.core.cache import cache
from django.core.management import call_command
from django.urls import reverse
from rest_framework import status
from rest_framework.test import APIClient, APITestCase

from accounts.models import User

from .models import AuditLog, Category, Flag, Place, PlaceEdit, Review, RoadReport

KAMPALA = (0.3476, 32.6168)  # Ntinda


def make_place(category, name='Garage', lat=KAMPALA[0], lng=KAMPALA[1], **kw):
    kw.setdefault('status', Place.Status.APPROVED)
    return Place.objects.create(category=category, name=name, latitude=lat, longitude=lng, **kw)


class PlacesTestBase(APITestCase):
    def setUp(self):
        cache.clear()  # throttle counters live in the cache
        call_command('seed_places', verbosity=0)
        self.mechanic = Category.objects.get(slug='mechanic')
        self.fuel = Category.objects.get(slug='fuel_station')
        self.user = User.objects.create_user(username='amina', password='pw-123456')
        self.other = User.objects.create_user(username='brian', password='pw-123456')
        self.staff = User.objects.create_user(username='staff', password='pw-123456', is_staff=True)
        self.list_url = reverse('places:place-list')

    def detail(self, place, name=''):
        return reverse(f'places:place-{name}' if name else 'places:place-detail', args=[place.pk])


class ReadTests(PlacesTestBase):
    def test_anonymous_can_list_categories_and_approved_places_only(self):
        make_place(self.mechanic, 'Visible')
        make_place(self.mechanic, 'Waiting', status=Place.Status.PENDING)
        make_place(self.mechanic, 'Gone', status=Place.Status.HIDDEN)
        cats = self.client.get(reverse('places:place-category-list'))
        self.assertEqual(cats.status_code, 200)
        self.assertGreaterEqual(len(cats.json()), 8)
        res = self.client.get(self.list_url)
        self.assertEqual([p['name'] for p in res.json()['results']], ['Visible'])

    def test_nearby_filters_by_radius_and_sorts_by_distance(self):
        make_place(self.mechanic, 'Far', lat=0.3476 + 0.2)           # ~22 km
        make_place(self.mechanic, 'Mid', lat=0.3476 + 0.02)          # ~2.2 km
        make_place(self.mechanic, 'Near', lat=0.3476 + 0.002)        # ~220 m
        res = self.client.get(self.list_url, {'lat': KAMPALA[0], 'lng': KAMPALA[1], 'radius': 5000})
        names = [p['name'] for p in res.json()['results']]
        self.assertEqual(names, ['Near', 'Mid'])
        distances = [p['distance_m'] for p in res.json()['results']]
        self.assertEqual(distances, sorted(distances))
        self.assertTrue(200 < distances[0] < 240)

    def test_nearby_default_radius_and_category_filter(self):
        make_place(self.mechanic, 'M', lat=KAMPALA[0] + 0.001)
        make_place(self.fuel, 'F', lat=KAMPALA[0] + 0.001)
        res = self.client.get(self.list_url, {'lat': KAMPALA[0], 'lng': KAMPALA[1], 'category': 'fuel_station'})
        self.assertEqual([p['name'] for p in res.json()['results']], ['F'])

    def test_nearby_validates_inputs(self):
        for params in ({'lat': 'x', 'lng': 1}, {'lat': 95, 'lng': 1}, {'lat': 1}, {'lat': 1, 'lng': 1, 'radius': 10**6}):
            res = self.client.get(self.list_url, params)
            self.assertEqual(res.status_code, 400, params)

    def test_search_by_name(self):
        make_place(self.mechanic, 'Kato Motors')
        make_place(self.mechanic, 'Other Garage')
        res = self.client.get(self.list_url, {'q': 'kato'})
        self.assertEqual([p['name'] for p in res.json()['results']], ['Kato Motors'])

    def test_pending_place_visible_only_to_its_creator_and_staff(self):
        p = make_place(self.mechanic, 'Mine', status=Place.Status.PENDING, created_by=self.user)
        self.assertEqual(self.client.get(self.detail(p)).status_code, 404)
        self.client.force_authenticate(self.other)
        self.assertEqual(self.client.get(self.detail(p)).status_code, 404)
        self.client.force_authenticate(self.user)
        self.assertEqual(self.client.get(self.detail(p)).status_code, 200)
        self.client.force_authenticate(self.staff)
        self.assertEqual(self.client.get(self.detail(p)).status_code, 200)

    def test_mine_lists_own_places_in_any_status(self):
        make_place(self.mechanic, 'Pending', status=Place.Status.PENDING, created_by=self.user)
        make_place(self.mechanic, 'NotMine', created_by=self.other)
        self.client.force_authenticate(self.user)
        res = self.client.get(self.list_url, {'mine': 'true'})
        self.assertEqual([p['name'] for p in res.json()['results']], ['Pending'])

    def test_workspace_header_is_not_required(self):
        """Community data is global: no X-Workspace, and an invalid one is ignored."""
        make_place(self.mechanic)
        self.client.force_authenticate(self.user)
        res = self.client.get(self.list_url, HTTP_X_WORKSPACE='not-a-uuid')
        self.assertEqual(res.status_code, 200)


class WriteTests(PlacesTestBase):
    payload = {'category': 'mechanic', 'name': 'New Garage', 'latitude': 0.31, 'longitude': 32.58, 'phone': '+256700000000'}

    def test_anonymous_cannot_create(self):
        self.assertEqual(self.client.post(self.list_url, self.payload, format='json').status_code, 401)

    def test_user_create_is_pending_and_unverified(self):
        self.client.force_authenticate(self.user)
        res = self.client.post(self.list_url, self.payload, format='json')
        self.assertEqual(res.status_code, 201, res.content)
        self.assertEqual(res.json()['status'], 'pending')
        self.assertFalse(res.json()['verified'])
        self.assertEqual(Place.objects.get(pk=res.json()['id']).created_by, self.user)

    def test_user_cannot_set_status_or_verified(self):
        self.client.force_authenticate(self.user)
        res = self.client.post(self.list_url, {**self.payload, 'status': 'approved', 'verified': True}, format='json')
        self.assertEqual(res.json()['status'], 'pending')
        self.assertFalse(res.json()['verified'])

    def test_staff_create_is_approved_and_verified(self):
        self.client.force_authenticate(self.staff)
        res = self.client.post(self.list_url, self.payload, format='json')
        self.assertEqual((res.json()['status'], res.json()['verified']), ('approved', True))

    def test_invalid_coordinates_and_category_rejected(self):
        self.client.force_authenticate(self.user)
        self.assertEqual(self.client.post(self.list_url, {**self.payload, 'latitude': 123}, format='json').status_code, 400)
        self.assertEqual(self.client.post(self.list_url, {**self.payload, 'category': 'nope'}, format='json').status_code, 400)

    def test_duplicate_within_100m_rejected(self):
        make_place(self.mechanic, 'New Garage', lat=0.31, lng=32.58)
        self.client.force_authenticate(self.user)
        res = self.client.post(self.list_url, self.payload, format='json')
        self.assertEqual(res.status_code, 400)
        self.assertEqual(Place.objects.count(), 1)

    def test_only_staff_can_edit_delete_approve_hide(self):
        p = make_place(self.mechanic, 'P', status=Place.Status.PENDING, created_by=self.user)
        self.client.force_authenticate(self.user)
        self.assertEqual(self.client.patch(self.detail(p), {'name': 'X'}, format='json').status_code, 403)
        self.assertEqual(self.client.delete(self.detail(p)).status_code, 403)
        self.assertEqual(self.client.post(self.detail(p, 'approve')).status_code, 403)
        self.client.force_authenticate(self.staff)
        self.assertEqual(self.client.post(self.detail(p, 'approve')).json()['status'], 'approved')
        self.assertEqual(self.client.post(self.detail(p, 'hide')).json()['status'], 'hidden')
        self.assertEqual(self.client.patch(self.detail(p), {'name': 'Renamed'}, format='json').status_code, 200)
        self.assertEqual(self.client.delete(self.detail(p)).status_code, 204)

    def test_write_throttle_applies(self):
        self.client.force_authenticate(self.user)
        codes = []
        for i in range(32):
            res = self.client.post(
                self.list_url, {**self.payload, 'name': f'G{i}', 'latitude': 0.1 + i * 0.01}, format='json'
            )
            codes.append(res.status_code)
        self.assertEqual(codes[:30], [201] * 30)
        self.assertEqual(codes[30], 429)


class ReviewTests(PlacesTestBase):
    def setUp(self):
        super().setUp()
        self.place = make_place(self.mechanic, 'Reviewed')
        self.url = self.detail(self.place, 'reviews')

    def test_review_requires_login(self):
        self.assertEqual(self.client.post(self.url, {'rating': 5}, format='json').status_code, 401)

    def test_create_then_update_same_review_and_aggregate(self):
        self.client.force_authenticate(self.user)
        first = self.client.post(self.url, {'rating': 4, 'text': 'Good'}, format='json')
        self.assertEqual(first.status_code, 201)
        second = self.client.post(self.url, {'rating': 2, 'text': 'Changed my mind'}, format='json')
        self.assertEqual(second.status_code, 200)
        self.assertEqual(Review.objects.filter(place=self.place).count(), 1)
        self.client.force_authenticate(self.other)
        self.client.post(self.url, {'rating': 5}, format='json')
        self.place.refresh_from_db()
        self.assertEqual((self.place.rating_avg, self.place.rating_count), (3.5, 2))

    def test_rating_bounds(self):
        self.client.force_authenticate(self.user)
        for bad in (0, 6, 'x', None):
            self.assertEqual(self.client.post(self.url, {'rating': bad}, format='json').status_code, 400, bad)

    def test_list_reviews_marks_own_and_hides_hidden(self):
        Review.objects.create(place=self.place, user=self.other, rating=3, text='ok')
        Review.objects.create(place=self.place, user=self.staff, rating=1, status=Review.Status.HIDDEN)
        self.client.force_authenticate(self.user)
        self.client.post(self.url, {'rating': 5, 'text': 'mine'}, format='json')
        res = self.client.get(self.url).json()
        self.assertEqual(res['count'], 2)
        self.assertEqual(sorted(r['is_mine'] for r in res['results']), [False, True])

    def test_delete_own_review_recomputes_rating(self):
        self.client.force_authenticate(self.user)
        self.client.post(self.url, {'rating': 5}, format='json')
        self.assertEqual(self.client.delete(self.url).status_code, 204)
        self.place.refresh_from_db()
        self.assertEqual((self.place.rating_avg, self.place.rating_count), (0, 0))
        self.assertEqual(self.client.delete(self.url).status_code, 404)

    def test_cannot_review_unapproved_place(self):
        p = make_place(self.mechanic, 'Pending', status=Place.Status.PENDING, created_by=self.user)
        self.client.force_authenticate(self.user)
        res = self.client.post(self.detail(p, 'reviews'), {'rating': 5}, format='json')
        self.assertEqual(res.status_code, 400)

    def test_my_review_is_embedded_in_place_payload(self):
        self.client.force_authenticate(self.user)
        self.client.post(self.url, {'rating': 4, 'text': 'nice'}, format='json')
        res = self.client.get(self.detail(self.place)).json()
        self.assertEqual(res['my_review']['rating'], 4)
        self.assertEqual((res['rating_avg'], res['rating_count']), (4.0, 1))


class SeedTests(PlacesTestBase):
    def test_seed_is_idempotent(self):
        before = Category.objects.count()
        call_command('seed_places', '--demo', verbosity=0)
        call_command('seed_places', '--demo', verbosity=0)
        self.assertEqual(Category.objects.count(), before)
        self.assertEqual(Place.objects.count(), 3)


class StaffOnlyLeakTests(PlacesTestBase):
    """Regular users must never see moderation data or capabilities."""

    def test_status_filter_does_not_expose_others_pending_places_to_users(self):
        make_place(self.mechanic, 'Secret pending', status=Place.Status.PENDING, created_by=self.other)
        make_place(self.mechanic, 'Hidden one', status=Place.Status.HIDDEN)
        self.client.force_authenticate(self.user)
        for status_value in ('pending', 'hidden', 'approved'):
            res = self.client.get(self.list_url, {'status': status_value})
            names = [p['name'] for p in res.json()['results']]
            self.assertNotIn('Secret pending', names)
            self.assertNotIn('Hidden one', names)

    def test_staff_can_list_pending_queue(self):
        make_place(self.mechanic, 'Queue me', status=Place.Status.PENDING, created_by=self.user)
        make_place(self.mechanic, 'Already live')
        self.client.force_authenticate(self.staff)
        res = self.client.get(self.list_url, {'status': 'pending'})
        self.assertEqual([p['name'] for p in res.json()['results']], ['Queue me'])
        self.assertEqual(res.json()['results'][0]['submitted_by'], 'amina')

    def test_submitted_by_is_null_for_everyone_but_staff(self):
        p = make_place(self.mechanic, 'Mine', status=Place.Status.PENDING, created_by=self.user)
        for client_user in (None, self.user, self.other):
            self.client.force_authenticate(client_user)
            res = self.client.get(self.detail(p)) if client_user in (self.user,) else self.client.get(self.list_url)
            body = res.json()
            items = body['results'] if 'results' in body else [body]
            self.assertTrue(all(i['submitted_by'] is None for i in items))

    def test_access_snapshot_exposes_staff_flag_and_user_id(self):
        self.client.force_authenticate(self.user)
        body = self.client.get(reverse('my-access')).json()
        self.assertIs(body['is_staff'], False)
        self.assertEqual(body['user_id'], str(self.user.pk))
        self.client.force_authenticate(self.staff)
        self.assertIs(self.client.get(reverse('my-access')).json()['is_staff'], True)

    def test_regular_user_gets_403_on_every_moderation_endpoint(self):
        p = make_place(self.mechanic, 'P', status=Place.Status.PENDING, created_by=self.other)
        self.client.force_authenticate(self.user)
        for call in (
            lambda: self.client.post(self.detail(p, 'approve')),
            lambda: self.client.post(self.detail(p, 'hide')),
            lambda: self.client.patch(self.detail(p), {'name': 'x'}, format='json'),
            lambda: self.client.delete(self.detail(p)),
        ):
            self.assertIn(call().status_code, (403, 404))
        p.refresh_from_db()
        self.assertEqual(p.status, Place.Status.PENDING)


class RoadReportTests(PlacesTestBase):
    def setUp(self):
        super().setUp()
        self.url = reverse('places:road-report-list')
        self.third = User.objects.create_user(username='cara', password='pw-123456')
        self.fourth = User.objects.create_user(username='dan', password='pw-123456')

    def near(self, **extra):
        return {'lat': KAMPALA[0], 'lng': KAMPALA[1], 'radius': 5000, **extra}

    def post_report(self, user=None, kind='accident', lat=KAMPALA[0], lng=KAMPALA[1]):
        if user:
            self.client.force_authenticate(user)
        return self.client.post(self.url, {'kind': kind, 'latitude': lat, 'longitude': lng, 'note': ' crash '}, format='json')

    def vote(self, report_id, user, value):
        self.client.force_authenticate(user)
        return self.client.post(reverse('places:road-report-vote', args=[report_id]), {'value': value}, format='json')

    def test_anonymous_reads_but_cannot_write(self):
        self.assertEqual(self.client.get(self.url, self.near()).status_code, 200)
        self.assertIn(self.post_report().status_code, (401, 403))

    def test_list_requires_location(self):
        self.assertEqual(self.client.get(self.url).status_code, 400)

    def test_create_sets_expiry_and_is_listed_nearby_only(self):
        res = self.post_report(self.user)
        self.assertEqual(res.status_code, 201)
        self.assertEqual(res.json()['note'], 'crash')
        self.assertTrue(res.json()['is_mine'])
        self.post_report(self.other, kind='police', lat=0.9)  # far away
        self.client.force_authenticate(None)
        kinds = [r['kind'] for r in self.client.get(self.url, self.near()).json()['results']]
        self.assertEqual(kinds, ['accident'])

    def test_danger_zone_lingers_and_has_a_radius(self):
        from datetime import timedelta
        from django.utils import timezone
        res = self.post_report(self.user, kind='theft')
        self.assertEqual(res.status_code, 201)
        self.assertEqual(res.json()['zone_radius_m'], 300)
        life = RoadReport.objects.get(pk=res.json()['id']).expires_at - timezone.now()
        self.assertGreater(life, timedelta(days=13))
        self.assertIsNone(self.post_report(self.other, kind='accident').json()['zone_radius_m'])

    def test_duplicate_nearby_same_kind_is_rejected_with_existing_id(self):
        first = self.post_report(self.user).json()
        res = self.post_report(self.other)
        self.assertEqual(res.status_code, 400)
        self.assertEqual(res.json()['existing_id'], first['id'])
        self.assertEqual(self.post_report(self.other, kind='police').status_code, 201)

    def test_expired_reports_disappear(self):
        from datetime import timedelta
        from django.utils import timezone
        rid = self.post_report(self.user).json()['id']
        RoadReport.objects.filter(pk=rid).update(expires_at=timezone.now() - timedelta(minutes=1))
        self.client.force_authenticate(None)
        self.assertEqual(self.client.get(self.url, self.near()).json()['count'], 0)

    def test_confirmations_extend_life_but_are_capped(self):
        rid = self.post_report(self.user).json()['id']
        before = RoadReport.objects.get(pk=rid).expires_at
        self.vote(rid, self.other, 'confirm')
        mid = RoadReport.objects.get(pk=rid).expires_at
        self.assertGreater(mid, before)
        for u in (self.third, self.fourth, self.staff):
            self.vote(rid, u, 'confirm')
        r = RoadReport.objects.get(pk=rid)
        self.assertLessEqual(r.expires_at, r.created_at + RoadReport.ttl_for('accident') * 3)

    def test_vote_is_one_per_user_changeable_and_not_for_author(self):
        rid = self.post_report(self.user).json()['id']
        self.assertEqual(self.vote(rid, self.user, 'confirm').status_code, 400)
        self.assertEqual(self.vote(rid, self.other, 'bogus').status_code, 400)
        self.vote(rid, self.other, 'confirm')
        res = self.vote(rid, self.other, 'clear')
        self.assertEqual((res.json()['confirm_count'], res.json()['clear_count']), (0, 1))
        self.assertEqual(res.json()['my_vote'], 'clear')

    def test_enough_clear_votes_resolve_it(self):
        rid = self.post_report(self.user).json()['id']
        for u in (self.other, self.third, self.fourth):
            self.vote(rid, u, 'clear')
        self.assertEqual(RoadReport.objects.get(pk=rid).status, RoadReport.Status.RESOLVED)
        self.client.force_authenticate(None)
        self.assertEqual(self.client.get(self.url, self.near()).json()['count'], 0)

    def test_only_author_or_staff_can_resolve(self):
        rid = self.post_report(self.user).json()['id']
        url = reverse('places:road-report-resolve', args=[rid])
        self.client.force_authenticate(self.other)
        self.assertEqual(self.client.post(url).status_code, 403)
        self.client.force_authenticate(self.user)
        self.assertEqual(self.client.post(url).status_code, 200)

    def test_hide_is_staff_only_and_submitter_is_private(self):
        rid = self.post_report(self.user).json()['id']
        url = reverse('places:road-report-hide', args=[rid])
        self.client.force_authenticate(self.other)
        self.assertEqual(self.client.get(self.url, self.near()).json()['results'][0]['submitted_by'], None)
        self.assertEqual(self.client.post(url).status_code, 403)
        self.client.force_authenticate(self.staff)
        self.assertEqual(self.client.get(self.url, self.near()).json()['results'][0]['submitted_by'], 'amina')
        self.assertEqual(self.client.post(url).status_code, 200)
        self.client.force_authenticate(None)
        self.assertEqual(self.client.get(self.url, self.near()).json()['count'], 0)

    def test_invalid_kind_rejected(self):
        self.assertEqual(self.post_report(self.user, kind='ufo').status_code, 400)


class ModerationTests(PlacesTestBase):
    def setUp(self):
        super().setUp()
        self.flag_url = reverse('places:community-flag-list')
        self.audit_url = reverse('places:community-audit-list')
        self.place = make_place(self.mechanic, 'Dodgy Garage', created_by=self.other)
        self.users = [User.objects.create_user(username=f'u{i}', password='pw-123456') for i in range(3)]

    def flag(self, user, target_type='place', target_id=None, reason='spam'):
        self.client.force_authenticate(user)
        return self.client.post(self.flag_url, {
            'target_type': target_type, 'target_id': str(target_id or self.place.pk), 'reason': reason,
        }, format='json')

    def test_flag_requires_login(self):
        self.client.force_authenticate(None)
        res = self.client.post(self.flag_url, {'target_type': 'place', 'target_id': str(self.place.pk), 'reason': 'spam'}, format='json')
        self.assertEqual(res.status_code, 401)

    def test_flag_created_once_per_user_and_not_on_own_content(self):
        self.assertEqual(self.flag(self.user).status_code, 201)
        dup = self.flag(self.user)
        self.assertEqual(dup.status_code, 400)
        self.assertEqual(dup.json()['code'], 'already_flagged')
        self.assertEqual(self.flag(self.other).status_code, 400)  # own place

    def test_cannot_flag_hidden_pending_or_missing_content(self):
        hidden = make_place(self.mechanic, 'Hidden', status=Place.Status.HIDDEN)
        pending = make_place(self.mechanic, 'Pending', status=Place.Status.PENDING)
        for p in (hidden, pending):
            self.assertEqual(self.flag(self.user, target_id=p.pk).status_code, 404)
        import uuid
        self.assertEqual(self.flag(self.user, target_id=uuid.uuid4()).status_code, 404)
        self.assertEqual(self.flag(self.user, reason='nonsense').status_code, 400)

    def test_queue_and_audit_are_moderator_only(self):
        self.flag(self.user)
        for url in (self.flag_url, self.audit_url):
            self.client.force_authenticate(None)
            self.assertEqual(self.client.get(url).status_code, 401)
            self.client.force_authenticate(self.user)
            self.assertEqual(self.client.get(url).status_code, 403)
            self.client.force_authenticate(self.staff)
            self.assertEqual(self.client.get(url).status_code, 200)
        flag_id = Flag.objects.get().pk
        self.client.force_authenticate(self.user)
        res = self.client.post(reverse('places:community-flag-resolve', args=[flag_id]), {'action': 'hide'}, format='json')
        self.assertEqual(res.status_code, 403)
        self.place.refresh_from_db()
        self.assertEqual(self.place.status, Place.Status.APPROVED)

    def test_queue_shows_target_reporter_and_count(self):
        self.flag(self.user)
        self.flag(self.users[0], reason='wrong_info')
        self.client.force_authenticate(self.staff)
        row = self.client.get(self.flag_url).json()['results'][0]
        self.assertEqual(row['target']['label'], 'Dodgy Garage')
        self.assertEqual(row['flag_count'], 2)
        self.assertIn(row['reported_by'], ('amina', 'u0'))

    def test_hide_resolves_all_flags_hides_target_and_is_audited(self):
        self.flag(self.user)
        self.flag(self.users[0])
        flag_id = Flag.objects.first().pk
        self.client.force_authenticate(self.staff)
        res = self.client.post(reverse('places:community-flag-resolve', args=[flag_id]), {'action': 'hide'}, format='json')
        self.assertEqual(res.json(), {'resolved': 2, 'action': 'hide'})
        self.place.refresh_from_db()
        self.assertEqual(self.place.status, Place.Status.HIDDEN)
        self.assertEqual(Flag.objects.filter(status=Flag.Status.OPEN).count(), 0)
        actions = list(AuditLog.objects.values_list('action', 'actor_name'))
        self.assertIn(('place.hide', 'staff'), actions)
        again = self.client.post(reverse('places:community-flag-resolve', args=[flag_id]), {'action': 'hide'}, format='json')
        self.assertEqual(again.status_code, 400)

    def test_dismiss_keeps_content(self):
        self.flag(self.user)
        self.client.force_authenticate(self.staff)
        self.client.post(reverse('places:community-flag-resolve', args=[Flag.objects.get().pk]), {'action': 'dismiss'}, format='json')
        self.place.refresh_from_db()
        self.assertEqual(self.place.status, Place.Status.APPROVED)
        self.assertEqual(Flag.objects.get().status, Flag.Status.DISMISSED)

    def test_hiding_a_flagged_review_updates_place_rating(self):
        review = Review.objects.create(place=self.place, user=self.users[0], rating=1, text='rude')
        Review.objects.create(place=self.place, user=self.users[1], rating=5)
        self.place.refresh_from_db()
        self.assertEqual(self.place.rating_count, 2)
        self.flag(self.user, 'review', review.pk, 'offensive')
        self.client.force_authenticate(self.staff)
        self.client.post(reverse('places:community-flag-resolve', args=[Flag.objects.get().pk]), {'action': 'hide'}, format='json')
        self.place.refresh_from_db()
        self.assertEqual((self.place.rating_count, self.place.rating_avg), (1, 5.0))

    def test_road_report_is_auto_hidden_after_three_flags(self):
        report = RoadReport.objects.create(
            kind='accident', latitude=0.3, longitude=32.5, created_by=self.other,
            expires_at=timezone.now() + timedelta(hours=2),
        )
        self.flag(self.user, 'road_report', report.pk)
        self.flag(self.users[0], 'road_report', report.pk)
        report.refresh_from_db()
        self.assertEqual(report.status, RoadReport.Status.ACTIVE)
        self.flag(self.users[1], 'road_report', report.pk)
        report.refresh_from_db()
        self.assertEqual(report.status, RoadReport.Status.HIDDEN)
        self.assertTrue(AuditLog.objects.filter(action='road_report.autohide', actor_name='system').exists())

    def test_staff_actions_on_places_are_audited(self):
        pending = make_place(self.mechanic, 'New', status=Place.Status.PENDING)
        self.client.force_authenticate(self.staff)
        self.client.post(reverse('places:place-approve', args=[pending.pk]))
        self.client.post(reverse('places:place-hide', args=[pending.pk]))
        self.assertEqual(
            list(AuditLog.objects.order_by('created_at').values_list('action', flat=True)),
            ['place.approve', 'place.hide'],
        )
        self.client.force_authenticate(self.user)
        self.assertEqual(self.client.post(reverse('places:place-hide', args=[self.place.pk])).status_code, 403)
        self.assertEqual(AuditLog.objects.count(), 2)


class PriceSpecEditTests(PlacesTestBase):
    def setUp(self):
        super().setUp()
        self.station = make_place(self.fuel, 'Shell Ntinda', created_by=self.other)
        self.garage = make_place(self.mechanic, 'Kato Motors', created_by=self.other)
        self.users = [User.objects.create_user(username=f'p{i}', password='pw-123456') for i in range(4)]

    def price(self, user, fuel_type='petrol', price=5200, place=None):
        self.client.force_authenticate(user)
        return self.client.post(reverse('places:place-fuel-prices', args=[(place or self.station).pk]),
                                {'fuel_type': fuel_type, 'price_ugx': price}, format='json')

    def get_place(self, place=None):
        self.client.force_authenticate(None)
        return self.client.get(reverse('places:place-detail', args=[(place or self.station).pk])).json()

    def test_price_report_requires_login_and_fuel_station(self):
        self.client.force_authenticate(None)
        url = reverse('places:place-fuel-prices', args=[self.station.pk])
        self.assertEqual(self.client.post(url, {'fuel_type': 'petrol', 'price_ugx': 5000}, format='json').status_code, 401)
        self.assertEqual(self.price(self.user, place=self.garage).status_code, 400)

    def test_price_bounds_and_fuel_type_validated(self):
        self.assertEqual(self.price(self.user, price=100).status_code, 400)
        self.assertEqual(self.price(self.user, price=900000).status_code, 400)
        self.assertEqual(self.price(self.user, fuel_type='water').status_code, 400)

    def test_price_cooldown_per_user_station_fuel(self):
        self.assertEqual(self.price(self.user).status_code, 201)
        again = self.price(self.user)
        self.assertEqual((again.status_code, again.json()['code']), (400, 'price_cooldown'))
        self.assertEqual(self.price(self.user, fuel_type='diesel', price=4800).status_code, 201)

    def test_public_price_is_median_so_one_bad_report_cannot_move_it(self):
        for u, p in zip(self.users[:3], (5200, 5300, 5250)):
            self.price(u, price=p)
        self.price(self.users[3], price=19000)  # outlier, still inside bounds
        petrol = [x for x in self.get_place()['fuel_prices'] if x['fuel_type'] == 'petrol'][0]
        self.assertEqual(petrol['price_ugx'], 5275)  # median of 5200, 5250, 5300, 19000
        self.assertEqual(petrol['reports'], 4)

    def test_old_reports_are_ignored(self):
        from .models import FuelPrice
        self.price(self.user)
        FuelPrice.objects.update(created_at=timezone.now() - timedelta(days=5))
        self.assertEqual(self.get_place()['fuel_prices'], [])

    def test_nearby_list_includes_prices_and_specialization_filter(self):
        self.client.force_authenticate(self.staff)
        self.client.patch(reverse('places:place-detail', args=[self.garage.pk]),
                          {'specializations': ['engine', 'tyres']}, format='json')
        self.price(self.user)
        self.client.force_authenticate(None)
        res = self.client.get(self.list_url, {'lat': KAMPALA[0], 'lng': KAMPALA[1], 'radius': 5000}).json()['results']
        by_name = {p['name']: p for p in res}
        self.assertEqual(by_name['Shell Ntinda']['fuel_prices'][0]['price_ugx'], 5200)
        self.assertEqual(sorted(by_name['Kato Motors']['specializations']), ['engine', 'tyres'])
        only = self.client.get(self.list_url, {'specialization': 'engine,tyres'}).json()['results']
        self.assertEqual([p['name'] for p in only], ['Kato Motors'])
        self.assertEqual(self.client.get(self.list_url, {'specialization': 'engine,brakes'}).json()['count'], 0)
        self.assertGreaterEqual(len(self.client.get(reverse('places:place-specialization-list')).json()), 10)

    def test_regular_user_cannot_patch_but_can_propose_edit(self):
        self.client.force_authenticate(self.user)
        self.assertEqual(self.client.patch(reverse('places:place-detail', args=[self.garage.pk]), {'phone': '1'}, format='json').status_code, 403)
        res = self.client.post(reverse('places:place-edits', args=[self.garage.pk]),
                               {'phone': '+256700111222', 'specializations': ['brakes'], 'note': 'new number'}, format='json')
        self.assertEqual(res.status_code, 201)
        self.garage.refresh_from_db()
        self.assertEqual(self.garage.phone, '')  # nothing applied yet
        dup = self.client.post(reverse('places:place-edits', args=[self.garage.pk]), {'phone': '+256700999999'}, format='json')
        self.assertEqual(dup.json()['code'], 'edit_pending')

    def test_edit_validation(self):
        self.client.force_authenticate(self.user)
        url = reverse('places:place-edits', args=[self.garage.pk])
        self.assertEqual(self.client.post(url, {'foo': 'bar'}, format='json').status_code, 400)
        self.assertEqual(self.client.post(url, {'name': 'Kato Motors'}, format='json').status_code, 400)  # no change
        self.assertEqual(self.client.post(url, {'specializations': ['nope']}, format='json').status_code, 400)
        self.assertEqual(self.client.post(url, {'latitude': 999}, format='json').status_code, 400)
        self.assertEqual(self.client.post(url, {'status': 'hidden', 'name': 'X'}, format='json').status_code, 201)
        edit = PlaceEdit.objects.get()
        self.assertEqual(list(edit.changes), ['name'])  # status is not an editable field

    def test_moderator_queue_accept_reject_and_audit(self):
        self.client.force_authenticate(self.user)
        self.client.post(reverse('places:place-edits', args=[self.garage.pk]), {'phone': '+256700111222', 'specializations': ['brakes']}, format='json')
        edit = PlaceEdit.objects.get()
        list_url = reverse('places:place-edit-list')
        self.assertEqual(self.client.get(list_url).status_code, 403)
        self.assertEqual(self.client.post(reverse('places:place-edit-accept', args=[edit.pk])).status_code, 403)
        self.client.force_authenticate(self.staff)
        row = self.client.get(list_url).json()['results'][0]
        self.assertEqual(row['current']['phone'], '')
        self.assertEqual(row['changes']['phone'], '+256700111222')
        self.assertEqual(self.client.post(reverse('places:place-edit-accept', args=[edit.pk])).status_code, 200)
        self.garage.refresh_from_db()
        self.assertEqual(self.garage.phone, '+256700111222')
        self.assertEqual(list(self.garage.specializations.values_list('slug', flat=True)), ['brakes'])
        self.assertEqual(self.client.post(reverse('places:place-edit-accept', args=[edit.pk])).status_code, 400)
        self.assertTrue(AuditLog.objects.filter(action='place.edit_accept', actor_name='staff').exists())

    def test_reject_leaves_place_unchanged(self):
        self.client.force_authenticate(self.user)
        self.client.post(reverse('places:place-edits', args=[self.garage.pk]), {'name': 'Hijacked'}, format='json')
        edit = PlaceEdit.objects.get()
        self.client.force_authenticate(self.staff)
        self.client.post(reverse('places:place-edit-reject', args=[edit.pk]))
        self.garage.refresh_from_db()
        self.assertEqual(self.garage.name, 'Kato Motors')
        self.assertTrue(AuditLog.objects.filter(action='place.edit_reject').exists())


class PlaceSearchTests(PlacesTestBase):
    """Trip-planning search: community places first, then OpenStreetMap."""

    def setUp(self):
        super().setUp()
        self.url = reverse('places:place-search')
        self.shell = make_place(self.fuel, 'Shell Ntinda', address_text='Ntinda Rd')
        self.kato = make_place(self.mechanic, 'Kato Motors', address_text='Shell Lane')
        self.pending = make_place(self.mechanic, 'Shellac Garage', status=Place.Status.PENDING)
        self.hidden = make_place(self.mechanic, 'Shell Hidden', status=Place.Status.HIDDEN)

    def search(self, q):
        return self.client.get(self.url, {'q': q})

    @staticmethod
    def osm(*items):
        import io, json
        from unittest import mock
        body = io.BytesIO(json.dumps(list(items)).encode())
        cm = mock.MagicMock()
        cm.__enter__.return_value = body
        return mock.patch('places.search.urllib.request.urlopen', return_value=cm)

    def test_public_and_short_queries_return_nothing(self):
        self.assertEqual(self.search('').data['results'], [])
        self.assertEqual(self.search('s').data['results'], [])

    def test_name_matches_first_then_address_and_only_approved(self):
        with self.osm():
            res = self.search('shell')
        self.assertEqual(res.status_code, 200)
        names = [r['primary'] for r in res.data['results']]
        self.assertEqual(names, ['Shell Ntinda', 'Kato Motors'])  # startswith, then address match
        self.assertNotIn('Shellac Garage', names)  # pending never appears
        self.assertNotIn('Shell Hidden', names)
        first = res.data['results'][0]
        self.assertEqual(first['source'], 'community')
        self.assertEqual(first['kind'], self.fuel.name)

    def test_osm_results_follow_community_and_are_shaped(self):
        item = {'place_id': 9, 'name': 'Entebbe', 'display_name': 'Entebbe, Wakiso, Uganda',
                'lat': '0.05', 'lon': '32.46', 'type': 'town', 'category': 'place'}
        with self.osm(item):
            res = self.search('ntinda')
        results = res.data['results']
        self.assertEqual(results[0]['source'], 'community')
        osm = [r for r in results if r['source'] == 'osm']
        self.assertEqual(osm[0]['primary'], 'Entebbe')
        self.assertEqual(osm[0]['secondary'], 'Wakiso · Uganda')
        self.assertEqual(osm[0]['kind'], 'Town')
        self.assertEqual((osm[0]['lat'], osm[0]['lng']), (0.05, 32.46))

    def test_osm_duplicate_of_a_community_place_is_dropped(self):
        dup = {'place_id': 1, 'name': 'Shell Ntinda', 'display_name': 'Shell Ntinda, Kampala',
               'lat': str(KAMPALA[0]), 'lon': str(KAMPALA[1]), 'type': 'fuel'}
        with self.osm(dup):
            res = self.search('shell ntinda')
        self.assertEqual([r['source'] for r in res.data['results']], ['community'])

    def test_osm_outage_still_returns_community_results_and_is_not_cached(self):
        import urllib.error
        from unittest import mock
        with mock.patch('places.search.urllib.request.urlopen', side_effect=urllib.error.URLError('down')) as m:
            res = self.search('shell')
            self.search('shell')
        self.assertEqual(res.status_code, 200)
        self.assertEqual(res.data['results'][0]['primary'], 'Shell Ntinda')
        self.assertEqual(m.call_count, 2)  # failures are retried, not cached

    def test_osm_success_is_cached(self):
        item = {'place_id': 9, 'name': 'Jinja', 'display_name': 'Jinja, Uganda', 'lat': '0.4', 'lon': '33.2'}
        with self.osm(item) as m:
            self.search('jinja')
            self.search('Jinja')
        self.assertEqual(m.call_count, 1)

    def test_two_letter_queries_do_not_hit_osm(self):
        with self.osm() as m:
            self.search('sh')
        self.assertEqual(m.call_count, 0)

    def test_bad_osm_rows_are_skipped(self):
        junk = [{'display_name': 'x', 'lat': 'nope', 'lon': '1'}, {'lat': '1', 'lon': '1'}]
        with self.osm(*junk):
            res = self.search('zzzz')
        self.assertEqual(res.data['results'], [])


class IncidentStatsTests(APITestCase):
    URL = '/api/v1/incident-stats/'

    def setUp(self):
        from datetime import timedelta

        self.staff = User.objects.create_user('mod', password='x-pass-1234', is_staff=True)
        self.user = User.objects.create_user('plain', password='x-pass-1234')
        now = timezone.now()

        def report(kind, lat, lng, days_ago, status='active'):
            r = RoadReport.objects.create(
                kind=kind, latitude=lat, longitude=lng, status=status, created_by=self.user,
                expires_at=now - timedelta(days=days_ago) + timedelta(hours=1),
            )
            RoadReport.objects.filter(pk=r.pk).update(created_at=now - timedelta(days=days_ago))
        report('accident', 0.3476, 32.5825, 1)
        report('pothole', 0.3479, 32.5828, 3)
        report('accident', 0.3470, 32.5820, 20, status='resolved')
        report('flood', 0.5000, 32.9000, 100, status='hidden')
        report('police', 0.9000, 33.1000, 300)
        report('pothole', 0.7000, 32.7000, 500)

    def test_only_staff_can_see_incident_history(self):
        self.assertEqual(APIClient().get(self.URL).status_code, 401)
        self.client.force_authenticate(self.user)
        self.assertEqual(self.client.get(self.URL).status_code, 403)

    def test_periods_widen_the_window_and_history_includes_cleared_and_hidden(self):
        self.client.force_authenticate(self.staff)
        totals = {p: self.client.get(self.URL, {'period': p}).json()['total']
                  for p in ('week', 'month', '3months', '6months', 'year', 'all')}
        self.assertEqual(totals, {'week': 2, 'month': 3, '3months': 3, '6months': 4, 'year': 5, 'all': 6})
        body = self.client.get(self.URL, {'period': 'year'}).json()

        self.assertIn('hidden', body['by_status'])

    def test_repeat_areas_are_grouped_and_ranked_first(self):
        self.client.force_authenticate(self.staff)
        body = self.client.get(self.URL, {'period': 'month'}).json()
        top = body['hotspots'][0]
        self.assertEqual(top['count'], 3)
        self.assertTrue(top['repeat'])
        self.assertEqual(body['repeat_areas'], 1)
        self.assertEqual(len(body['points']), 3)

    def test_kind_filter_and_unknown_period(self):
        self.client.force_authenticate(self.staff)
        body = self.client.get(self.URL, {'period': 'banana', 'kind': 'accident'}).json()
        self.assertEqual((body['period'], body['total']), ('month', 2))

    def test_expired_reports_are_kept_by_the_purge_command(self):
        from io import StringIO

        from django.core.management import call_command

        before = RoadReport.objects.count()
        call_command('purge_road_reports', stdout=StringIO())
        call_command('purge_road_reports', '--days', '30', stderr=StringIO(), stdout=StringIO())
        self.assertEqual(RoadReport.objects.count(), before)


class HiddenContentTests(APITestCase):
    URL = '/api/v1/community-hidden/'

    def setUp(self):
        from datetime import timedelta
        self.staff = User.objects.create_user('mod', password='x-pass-1234', is_staff=True)
        self.user = User.objects.create_user('plain', password='x-pass-1234')
        cat = Category.objects.create(name='Garage', slug='garage-h')
        self.place = Place.objects.create(category=cat, name='Hidden Garage', latitude=0.3, longitude=32.5,
                                          status=Place.Status.HIDDEN)
        self.report = RoadReport.objects.create(
            kind='pothole', latitude=0.3, longitude=32.5, status='hidden', created_by=self.user,
            expires_at=timezone.now() + timedelta(days=2))

    def test_only_moderators(self):
        self.assertEqual(APIClient().get(self.URL).status_code, 401)
        self.client.force_authenticate(self.user)
        self.assertEqual(self.client.get(self.URL).status_code, 403)
        self.assertEqual(self.client.post(self.URL, {'target_type': 'place', 'target_id': str(self.place.pk)}).status_code, 403)

    def test_list_and_restore(self):
        self.client.force_authenticate(self.staff)
        kinds = {i['target_type'] for i in self.client.get(self.URL).json()['results']}
        self.assertEqual(kinds, {'place', 'road_report'})
        for t, obj in (('place', self.place), ('road_report', self.report)):
            res = self.client.post(self.URL, {'target_type': t, 'target_id': str(obj.pk)})
            self.assertEqual(res.status_code, 200, res.content)
        self.place.refresh_from_db(); self.report.refresh_from_db()
        self.assertEqual(self.place.status, Place.Status.APPROVED)
        self.assertEqual(self.report.status, RoadReport.Status.ACTIVE)
        self.assertEqual(self.client.get(self.URL).json()['results'], [])
        self.assertTrue(AuditLog.objects.filter(action='place.restore').exists())
        # already visible -> refused
        self.assertEqual(self.client.post(self.URL, {'target_type': 'place', 'target_id': str(self.place.pk)}).status_code, 400)


class ClientReportIdTests(APITestCase):
    def test_app_can_choose_the_report_id_once(self):
        import uuid as _uuid
        user = User.objects.create_user('rep', password='x-pass-1234')
        self.client.force_authenticate(user)
        wanted = str(_uuid.uuid4())
        body = {'id': wanted, 'kind': 'pothole', 'note': '', 'latitude': 0.31, 'longitude': 32.5}
        res = self.client.post('/api/v1/road-reports/', body, format='json')
        self.assertEqual(res.status_code, 201, res.content)
        self.assertEqual(res.json()['id'], wanted)
        bad = self.client.post('/api/v1/road-reports/', {**body, 'id': 'nope', 'latitude': 0.9}, format='json')
        self.assertEqual(bad.status_code, 400)
        # a taken id is ignored: the server makes its own
        other = self.client.post('/api/v1/road-reports/', {**body, 'latitude': 0.8}, format='json')
        self.assertEqual(other.status_code, 201)
        self.assertNotEqual(other.json()['id'], wanted)


class LiveContentTests(APITestCase):
    def setUp(self):
        from django.contrib.auth import get_user_model
        U = get_user_model()
        self.staff = U.objects.create_user(username='st', password='x', is_staff=True)
        self.user = U.objects.create_user(username='u', password='x')
        self.cat = Category.objects.create(slug='mech', name='Mechanic')
        self.place = Place.objects.create(category=self.cat, name='Joe Garage', latitude=0.3, longitude=32.5,
                                          status=Place.Status.APPROVED, created_by=self.user)
        Place.objects.create(category=self.cat, name='Pending One', latitude=0.3, longitude=32.5)
        self.report = RoadReport.objects.create(kind='pothole', latitude=0.3, longitude=32.5, created_by=self.user,
                                                expires_at=timezone.now() + timedelta(hours=5))

    def test_users_are_refused(self):
        self.client.force_authenticate(self.user)
        self.assertEqual(self.client.get('/api/v1/community-live/').status_code, 403)
        self.assertEqual(self.client.delete(f'/api/v1/community-live/?target_type=place&target_id={self.place.pk}').status_code, 403)

    def test_lists_only_live_items_and_filters(self):
        self.client.force_authenticate(self.staff)
        r = self.client.get('/api/v1/community-live/')
        self.assertEqual(r.data['count'], 2)
        self.assertEqual(self.client.get('/api/v1/community-live/?type=place&q=joe').data['count'], 1)
        self.assertEqual(self.client.get('/api/v1/community-live/?type=road_report&filter=flood').data['count'], 0)

    def test_edit_delete_are_audited(self):
        self.client.force_authenticate(self.staff)
        r = self.client.patch('/api/v1/community-live/', {'target_type': 'place', 'target_id': str(self.place.pk),
                                                          'fields': {'name': 'Joe Motors'}}, format='json')
        self.assertEqual(r.status_code, 200)
        self.place.refresh_from_db(); self.assertEqual(self.place.name, 'Joe Motors')
        self.client.patch('/api/v1/community-live/', {'target_type': 'road_report', 'target_id': str(self.report.pk),
                                                      'fields': {'note': 'deep'}}, format='json')
        d = self.client.delete(f'/api/v1/community-live/?target_type=road_report&target_id={self.report.pk}')
        self.assertEqual(d.status_code, 204)
        actions = set(AuditLog.objects.values_list('action', flat=True))
        self.assertTrue({'place.edit', 'road_report.edit', 'road_report.delete'} <= actions)


class OwnerAlertTests(APITestCase):
    def setUp(self):
        self.owner = User.objects.create_user(username='own', password='x')
        self.other = User.objects.create_user(username='oth', password='x')
        cat = Category.objects.create(slug='fuel', name='Fuel')
        self.place = Place.objects.create(category=cat, name='Shell', latitude=0.3, longitude=32.5,
                                          status=Place.Status.APPROVED, created_by=self.owner)
        self.report = RoadReport.objects.create(kind='flood', latitude=0.3, longitude=32.5, created_by=self.owner,
                                                expires_at=timezone.now() + timedelta(hours=5))

    def inbox(self, user):
        from notifications.models import Notification
        return list(Notification.objects.filter(user=user).values_list('title', flat=True))

    def test_owner_hears_about_reviews_edits_and_confirmations(self):
        self.client.force_authenticate(self.other)
        self.client.post(f'/api/v1/places/{self.place.pk}/reviews/', {'rating': 5, 'text': 'good'}, format='json')
        self.client.post(f'/api/v1/places/{self.place.pk}/edits/', {'phone': '0700000000'}, format='json')
        self.client.post(f'/api/v1/road-reports/{self.report.pk}/vote/', {'value': 'confirm'}, format='json')
        titles = self.inbox(self.owner)
        self.assertIn('New review on your place', titles)
        self.assertIn('Someone suggested an edit to your place', titles)
        self.assertIn('Someone confirmed your report', titles)
        self.assertEqual(self.inbox(self.other), [])

    def test_no_alert_for_own_actions_or_review_updates(self):
        self.client.force_authenticate(self.owner)
        self.client.post(f'/api/v1/places/{self.place.pk}/reviews/', {'rating': 4}, format='json')
        self.assertEqual(self.inbox(self.owner), [])
        self.client.force_authenticate(self.other)
        for r in (3, 5):
            self.client.post(f'/api/v1/places/{self.place.pk}/reviews/', {'rating': r}, format='json')
        self.assertEqual(self.inbox(self.owner).count('New review on your place'), 1)


class StaffAlertTests(APITestCase):
    def test_moderators_hear_about_new_reviews(self):
        from notifications.models import Notification
        mod = User.objects.create_user(username='mod', password='x', is_staff=True)
        owner = User.objects.create_user(username='o2', password='x')
        rev = User.objects.create_user(username='r2', password='x')
        cat = Category.objects.create(slug='c2', name='C2')
        place = Place.objects.create(category=cat, name='P', latitude=0.3, longitude=32.5,
                                     status=Place.Status.APPROVED, created_by=owner)
        self.client.force_authenticate(rev)
        self.client.post(f'/api/v1/places/{place.pk}/reviews/', {'rating': 2}, format='json')
        self.assertTrue(Notification.objects.filter(user=mod, title='New review to look at').exists())
        self.assertFalse(Notification.objects.filter(user=rev).exists())
