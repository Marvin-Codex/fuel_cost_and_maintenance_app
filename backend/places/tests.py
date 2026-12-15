from datetime import timedelta

from django.contrib.auth import get_user_model
from django.urls import reverse
from django.utils import timezone
from rest_framework import status
from rest_framework.test import APIClient, APITestCase

from places.models import (
    Category, Specialization, Place, Review, Flag, UserTrust
)
from reports.models import Report, ReportTypeConfig, ReportVote

User = get_user_model()


class MapFeatureTests(APITestCase):
    """Integration tests for the community map feature (places app)."""

    def setUp(self):
        self.user = User.objects.create_user(username='testuser', password='password')
        UserTrust.objects.get_or_create(user=self.user)
        self.client.force_authenticate(user=self.user)

        self.category = Category.objects.create(id='fuel', name='Fuel Station')
        self.spec_short = Specialization.objects.create(
            category=self.category, name='Petrol'
        )
        self.place = Place.objects.create(
            name='Test Station',
            category=self.category,
            lat=45.0, lng=9.0,
            address_text='Test Address',
            status=Place.STATUS_APPROVED,
            created_by=self.user,
        )
        # M2M can't be passed to create() — set it after.
        self.place.specializations.set([self.spec_short])

    # ---- Taxonomy ----

    def test_get_categories(self):
        """Category list returns the seeded category."""
        response = self.client.get(reverse('places:category-list'))
        self.assertEqual(response.status_code, status.HTTP_200_OK)
        ids = [c['id'] for c in response.data['results']] if isinstance(response.data, dict) else [c['id'] for c in response.data]
        self.assertIn('fuel', ids)

    # ---- Nearby search ----

    def test_nearby_search(self):
        """Nearby search returns the created place with a distance."""
        response = self.client.get(reverse('places:place-nearby'), {
            'lat': 45.0, 'lng': 9.0, 'radius': 1000,
        })
        self.assertEqual(response.status_code, status.HTTP_200_OK)
        # Pagination-aware extraction of the result list.
        results = response.data['results'] if isinstance(response.data, dict) else response.data
        self.assertEqual(len(results), 1)
        self.assertEqual(results[0]['name'], 'Test Station')
        self.assertIn('distance', results[0])

    def test_nearby_search_filters(self):
        """Nearby search filters by category."""
        other_cat = Category.objects.create(id='lodging', name='Lodging')
        Place.objects.create(
            name='Hostel',
            category=other_cat,
            lat=44.9, lng=9.1,
            status=Place.STATUS_APPROVED,
        )

        response = self.client.get(reverse('places:place-nearby'), {
            'lat': 45.0, 'lng': 9.0,
            'radius': 20000,
            'category': 'fuel',
        })
        self.assertEqual(response.status_code, status.HTTP_200_OK)
        results = response.data['results'] if isinstance(response.data, dict) else response.data
        self.assertEqual(len(results), 1)
        self.assertEqual(results[0]['category']['id'], 'fuel')

    def test_nearby_search_outside_radius(self):
        """Nearby search respects the radius."""
        response = self.client.get(reverse('places:place-nearby'), {
            'lat': 40.0, 'lng': 5.0,
            'radius': 1000,
        })
        self.assertEqual(response.status_code, status.HTTP_200_OK)
        results = response.data['results'] if isinstance(response.data, dict) else response.data
        self.assertEqual(len(results), 0)

    def test_nearby_search_requires_coords(self):
        """Nearby search requires lat and lng."""
        response = self.client.get(reverse('places:place-nearby'))
        self.assertEqual(response.status_code, status.HTTP_400_BAD_REQUEST)

    # ---- Place creation (trust levels) ----

    def test_create_place_expert_level(self):
        """Expert user creates approved places."""
        expert = User.objects.create_user(username='expert', password='password')
        trust = UserTrust.objects.get_or_create(user=expert)[0]
        trust.level = UserTrust.LEVEL_EXPERT
        trust.save()
        self.client.force_authenticate(user=expert)

        response = self.client.post(reverse('places:place-list'), {
            'name': 'New Approved Place',
            'category_id': 'fuel',
            'lat': 46.0, 'lng': 10.0,
            'address_text': 'New Address',
        })

        self.assertEqual(response.status_code, status.HTTP_201_CREATED)
        place = Place.objects.get(pk=response.data['id'])
        self.assertEqual(place.status, Place.STATUS_APPROVED)

    def test_create_place_non_expert_level(self):
        """Non-expert user creates pending places."""
        response = self.client.post(reverse('places:place-list'), {
            'name': 'Pending Place',
            'category_id': 'fuel',
            'lat': 46.0, 'lng': 10.0,
            'address_text': 'Pending Address',
        })

        self.assertEqual(response.status_code, status.HTTP_201_CREATED)
        place = Place.objects.get(pk=response.data['id'])
        self.assertEqual(place.status, Place.STATUS_PENDING)

    def test_create_place_validation(self):
        """Place creation requires lat/lng."""
        response = self.client.post(reverse('places:place-list'), {
            'name': 'Invalid Place',
            'category_id': 'fuel',
        })
        self.assertEqual(response.status_code, status.HTTP_400_BAD_REQUEST)
        self.assertIn('lat', response.data)

    # ---- Reviews ----

    def test_get_place_reviews(self):
        """List and create reviews via the place detail action."""
        Review.objects.create(
            place=self.place,
            user=self.user,
            rating=5,
            text='Great place!',
            status=Review.STATUS_PUBLISHED,
        )

        list_url = reverse('places:place-reviews', args=[self.place.id])
        response = self.client.get(list_url)
        self.assertEqual(response.status_code, status.HTTP_200_OK)
        self.assertEqual(len(response.data), 1)

        # Another user can post a review.
        other_user = User.objects.create_user(username='otheruser', password='password')
        self.client.force_authenticate(user=other_user)

        response = self.client.post(list_url, {
            'rating': 4,
            'text': 'Good place',
        })
        self.assertEqual(response.status_code, status.HTTP_201_CREATED)
        self.assertEqual(Review.objects.filter(place=self.place).count(), 2)

    def test_review_vote_helpful(self):
        """Toggling the helpful vote flips the stored value."""
        review = Review.objects.create(
            place=self.place,
            user=self.user,
            rating=4,
            status=Review.STATUS_PUBLISHED,
        )

        vote_url = reverse('places:review-helpful', args=[review.id])

        response = self.client.post(vote_url)
        self.assertEqual(response.status_code, status.HTTP_200_OK)
        self.assertTrue(response.data['helpful'])

        # Vote again to toggle off.
        response = self.client.post(vote_url)
        self.assertEqual(response.status_code, status.HTTP_200_OK)
        self.assertFalse(response.data['helpful'])

    # ---- Flags ----

    def test_flag_place(self):
        """Flagging a place stores the flag with the requester."""
        response = self.client.post(reverse('places:flag-list'), {
            'target_type': Flag.TARGET_PLACE,
            'target_id': str(self.place.id),
            'reason': 'test reason',
            'note': 'test note',
        })

        self.assertEqual(response.status_code, status.HTTP_201_CREATED)
        flag = Flag.objects.get(target_id=self.place.id)
        self.assertEqual(flag.reason, 'test reason')
        self.assertEqual(flag.flagged_by, self.user)

    # ---- Offline sync ----

    def test_place_sync(self):
        """Sync endpoint returns the place for its geohash cell."""
        response = self.client.get(reverse('places:place-sync'), {
            'cells': self.place.geohash,
        })
        self.assertEqual(response.status_code, status.HTTP_200_OK)
        self.assertEqual(len(response.data['upserts']), 1)
        self.assertEqual(response.data['upserts'][0]['id'], str(self.place.id))
        self.assertEqual(response.data['deleted'], [])
        self.assertIn('next_since', response.data)

    def test_place_sync_respects_since(self):
        """Sync with since=now returns no upserts for unchanged data."""
        response = self.client.get(reverse('places:place-sync'), {
            'cells': self.place.geohash,
            'since': timezone.now().isoformat(),
        })
        self.assertEqual(response.status_code, status.HTTP_200_OK)
        self.assertEqual(len(response.data['upserts']), 0)

    def test_place_sync_requires_cells(self):
        """Sync endpoint requires the cells parameter."""
        response = self.client.get(reverse('places:place-sync'))
        self.assertEqual(response.status_code, status.HTTP_400_BAD_REQUEST)


class ReportsTests(APITestCase):
    """Tests for the reports app."""

    def setUp(self):
        self.user = User.objects.create_user(username='reporter', password='password')
        self.client.force_authenticate(user=self.user)

        self.report_type = ReportTypeConfig.objects.create(
            type_key='danger',
            name='Danger',
            default_ttl_hours=168,
        )

    def make_report(self, **kwargs):
        """Create a Report with the required expires_at default."""
        kwargs.setdefault('report_type', self.report_type)
        kwargs.setdefault('lat', 45.0)
        kwargs.setdefault('lng', 9.0)
        kwargs.setdefault('status', Report.STATUS_ACTIVE)
        kwargs.setdefault('expires_at', timezone.now() + timedelta(hours=168))
        return Report.objects.create(**kwargs)

    def test_create_report(self):
        """Creating a report via the API sets expiry and active status."""
        response = self.client.post(reverse('reports:report-list'), {
            'report_type_id': self.report_type.type_key,
            'lat': 45.0,
            'lng': 9.0,
            'note': 'Test hazard',
        })

        self.assertEqual(response.status_code, status.HTTP_201_CREATED)
        report = Report.objects.get(pk=response.data['id'])
        self.assertEqual(report.report_type, self.report_type)
        self.assertEqual(report.status, Report.STATUS_ACTIVE)
        self.assertIsNotNone(report.expires_at)
        self.assertEqual(report.created_by, self.user)

    def test_create_report_unknown_type(self):
        """Unknown report type keys are rejected."""
        response = self.client.post(reverse('reports:report-list'), {
            'report_type_id': 'nonexistent',
            'lat': 45.0,
            'lng': 9.0,
        })
        self.assertEqual(response.status_code, status.HTTP_400_BAD_REQUEST)

    def test_create_report_validation(self):
        """Report creation requires lat/lng."""
        response = self.client.post(reverse('reports:report-list'), {
            'report_type_id': self.report_type.type_key,
        })
        self.assertEqual(response.status_code, status.HTTP_400_BAD_REQUEST)
        self.assertIn('lat', response.data)

    def test_get_reports_filtered(self):
        """Report list filters by bbox."""
        self.make_report()

        response = self.client.get(reverse('reports:report-list'), {
            'bbox': '44.0,8.0,46.0,10.0',
        })
        self.assertEqual(response.status_code, status.HTTP_200_OK)
        results = response.data['results'] if isinstance(response.data, dict) else response.data
        self.assertEqual(len(results), 1)

        # Outside the bbox -> no results.
        response = self.client.get(reverse('reports:report-list'), {
            'bbox': '0.0,0.0,1.0,1.0',
        })
        self.assertEqual(response.status_code, status.HTTP_200_OK)
        results = response.data['results'] if isinstance(response.data, dict) else response.data
        self.assertEqual(len(results), 0)

    def test_report_vote(self):
        """Voting on a report; a second vote by the same user fails."""
        report = self.make_report()

        vote_url = reverse('reports:report-vote', args=[report.id])

        response = self.client.post(vote_url, {'value': ReportVote.VALUE_CONFIRM})
        self.assertEqual(response.status_code, status.HTTP_201_CREATED)
        report.refresh_from_db()
        self.assertEqual(report.confirmations, 1)

        # Same user votes again -> rejected by the unique constraint.
        response = self.client.post(vote_url, {'value': ReportVote.VALUE_CONFIRM})
        self.assertEqual(response.status_code, status.HTTP_400_BAD_REQUEST)

    def test_report_vote_auto_hide(self):
        """Dismissals outnumbering confirmations auto-hide the report."""
        report = self.make_report()
        vote_url = reverse('reports:report-vote', args=[report.id])

        # Three different users dismiss -> dismissals(3) >= confirmations(0)+3.
        for i in range(3):
            u = User.objects.create_user(username=f'dismiss{i}', password='password')
            self.client.force_authenticate(user=u)
            response = self.client.post(vote_url, {'value': ReportVote.VALUE_DISMISS})
            self.assertEqual(response.status_code, status.HTTP_201_CREATED)

        report.refresh_from_db()
        self.assertEqual(report.status, Report.STATUS_HIDDEN)

    def test_report_types_list(self):
        """Report type config endpoint lists configured types."""
        response = self.client.get(reverse('reports:reporttype-list'))
        self.assertEqual(response.status_code, status.HTTP_200_OK)
        keys = [t['type_key'] for t in response.data['results']] if isinstance(response.data, dict) else [t['type_key'] for t in response.data]
        self.assertIn('danger', keys)


class ProposalVisibilityTests(APITestCase):
    """Trust-gated visibility of place edit proposals."""

    def setUp(self):
        self.category = Category.objects.create(id='fuel', name='Fuel')
        self.place = Place.objects.create(
            name='Test Place',
            category=self.category,
            lat=45.0, lng=9.0,
            status=Place.STATUS_APPROVED,
        )
        self.expert = User.objects.create_user(username='expertuser', password='password')
        trust = UserTrust.objects.get_or_create(user=self.expert)[0]
        trust.level = UserTrust.LEVEL_EXPERT
        trust.save()

        self.regular = User.objects.create_user(username='regularuser', password='password')
        UserTrust.objects.get_or_create(user=self.regular)

    def test_expert_sees_pending_proposals(self):
        """Experts see all pending proposals."""
        from places.models import PlaceEditProposal
        PlaceEditProposal.objects.create(
            place=self.place,
            proposed_by=self.regular,
            changes={'name': 'Updated Name'},
            status=PlaceEditProposal.STATUS_PENDING,
        )

        self.client.force_authenticate(user=self.expert)
        response = self.client.get(reverse('places:proposal-list'))
        self.assertEqual(response.status_code, status.HTTP_200_OK)
        results = response.data['results'] if isinstance(response.data, dict) else response.data
        self.assertEqual(len(results), 1)

    def test_regular_user_only_sees_own_proposals(self):
        """Non-experts only see proposals they filed."""
        from places.models import PlaceEditProposal
        PlaceEditProposal.objects.create(
            place=self.place,
            proposed_by=self.expert,
            changes={'name': 'Expert edit'},
            status=PlaceEditProposal.STATUS_PENDING,
        )

        self.client.force_authenticate(user=self.regular)
        response = self.client.get(reverse('places:proposal-list'))
        self.assertEqual(response.status_code, status.HTTP_200_OK)
        results = response.data['results'] if isinstance(response.data, dict) else response.data
        self.assertEqual(len(results), 0)