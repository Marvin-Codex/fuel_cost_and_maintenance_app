"""Security regression tests: authentication, tenant isolation, privilege escalation, tokens,
brute force. Sweeps every URL the project exposes so new endpoints are covered automatically."""
import re
import time
import uuid
from datetime import date

from django.test import override_settings
from django.urls import get_resolver
from rest_framework.test import APIClient, APITestCase
from rest_framework_simplejwt.tokens import AccessToken, RefreshToken

from access.testing import upgrade
from accounts.models import User
from vehicles.test_helpers import make_vehicle

# Endpoints that are meant to be reachable without signing in (reads of public data, sign-in
# itself, device keys, share links). Everything else must answer 401/403 to an anonymous caller.
PUBLIC_PREFIXES = (
    'api/v1/auth/login', 'api/v1/auth/refresh', 'api/v1/auth/register',
    'api/v1/auth/organizations/public', 'api/v1/auth/plans/public', 'api/v1/auth/legal', 'api/v1/billing/contact',
    'api/v1/place-categories', 'api/v1/place-specializations', 'api/v1/place-search',
    'api/v1/shared-trips', 'api/v1/trackers/osmand', 'api/v1/trackers/ingest',
    'api/v1/places', 'api/v1/road-reports',  # public reads; writes are checked separately
    'api/v1/telemetry/ingest', 'api/v1/schema', 'api/v1/docs',
)


def all_routes():
    def walk(patterns, prefix=''):
        for p in patterns:
            s = prefix + str(p.pattern)
            if hasattr(p, 'url_patterns'):
                yield from walk(p.url_patterns, s)
            else:
                yield s
    for raw in walk(get_resolver().url_patterns):
        if raw.startswith('admin') or '(?P<format>' in raw or '<drf_format' in raw:
            continue
        path = raw.replace('^', '').replace('$', '').replace('\\Z', '')
        has_params = bool(re.search(r'\(\?P<\w+>|<\w+(:\w+)?>', path))
        path = re.sub(r'\(\?P<\w+>[^)]*\)', '1', path)
        path = re.sub(r'<uuid:\w+>', str(uuid.uuid4()), path)
        path = re.sub(r'<int:\w+>', '1', path)
        path = re.sub(r'<\w+:\w+>', 'x', path)
        path = path.replace('\\.', '.')
        if path.startswith('api/'):
            yield '/' + path, has_params


class SecurityBase(APITestCase):
    def setUp(self):
        self.a = User.objects.create_user('alice', email='a@x.com', password='alice-pass-123')
        self.b = User.objects.create_user('bob', email='b@x.com', password='bob-pass-1234')
        upgrade(self.a)
        upgrade(self.b)
        self.va = make_vehicle(self.a, name='SECRET-ALICE-CAR', license_plate='SECRETPLATE')
        self.vb = make_vehicle(self.b, name='Bobs', license_plate='BOB1')
        made = self.as_user(self.a).post('/api/v1/fuel-records/', {
            'vehicle': str(self.va.id), 'date': str(date.today()), 'odometer_km': 1000,
            'quantity_liters': '10', 'unit_price': '5000', 'fuel_type': 'petrol',
            'station': 'SECRET-STATION'}, format='json')
        assert made.status_code == 201, made.content

    def as_user(self, user):
        c = APIClient()
        c.force_authenticate(user)
        return c


class AnonymousAccessTests(SecurityBase):
    def test_every_private_endpoint_rejects_anonymous_callers(self):
        anon = APIClient()
        leaks = []
        for path, _ in all_routes():
            if path[1:].startswith(PUBLIC_PREFIXES):
                continue
            for method in ('get', 'post', 'patch', 'delete'):
                if (method, path) == ('get', '/api/v1/media/'):
                    continue  # public read of approved pictures; uploading is checked below
                r = getattr(anon, method)(path, {}, format='json')
                if r.status_code not in (401, 403, 404, 405):
                    leaks.append((method.upper(), path, r.status_code))
        self.assertEqual(leaks, [], f'Anonymous callers got through: {leaks}')

    def test_public_endpoints_never_accept_anonymous_writes_to_user_data(self):
        anon = APIClient()
        for path in ('/api/v1/places/', '/api/v1/road-reports/'):
            r = anon.post(path, {'name': 'x'}, format='json')
            self.assertIn(r.status_code, (401, 403), path)


class TenantIsolationTests(SecurityBase):
    def test_other_users_never_see_alices_data_in_any_list(self):
        bob = self.as_user(self.b)
        for path, has_params in all_routes():
            if has_params or not path.endswith('/') or path.startswith(('/api/v1/auth', '/api/schema', '/api/docs')):
                continue
            r = bob.get(path)
            if r.status_code == 200:
                self.assertNotIn('SECRET', r.content.decode('utf-8', 'ignore'), path)

    def test_other_users_cannot_open_alices_objects_by_id(self):
        alice, bob = self.as_user(self.a), self.as_user(self.b)
        checked = 0
        for path, has_params in all_routes():
            if has_params or not path.endswith('/') or path.startswith(('/api/v1/auth', '/api/schema', '/api/docs')):
                continue
            r = alice.get(path)
            if r.status_code != 200 or 'json' not in r.headers.get('Content-Type', ''):
                continue
            data = r.json()
            rows = data.get('results', data) if isinstance(data, dict) else data
            if not isinstance(rows, list):
                continue
            for row in rows:
                if not isinstance(row, dict) or 'id' not in row:
                    continue
                url = f"{path}{row['id']}/"
                if alice.get(url).status_code != 200:
                    continue
                checked += 1
                for method in ('get', 'patch', 'delete'):
                    got = getattr(bob, method)(url, {}, format='json')
                    self.assertIn(got.status_code, (403, 404, 405), f'{method} {url} -> {got.status_code}')
        self.assertGreater(checked, 0, 'The sweep found nothing to check: the test is not exercising anything.')

    def test_cannot_write_into_another_workspace_by_header_or_vehicle_id(self):
        bob = self.as_user(self.b)
        r = bob.get('/api/v1/vehicles/', HTTP_X_WORKSPACE=str(self.va.workspace_id))
        self.assertIn(r.status_code, (403, 404))
        r = bob.post('/api/v1/fuel-records/', {
            'vehicle': str(self.va.id), 'date': str(date.today()), 'quantity_liters': 5,
            'unit_price': 5000, 'odometer_km': 1200}, format='json')
        self.assertIn(r.status_code, (400, 403, 404))
        r = bob.post('/api/v1/trips/', {'vehicle': str(self.va.id), 'start_location': 'a',
                                        'end_location': 'b', 'distance_km': 5}, format='json')
        self.assertIn(r.status_code, (400, 403, 404))


class PrivilegeEscalationTests(SecurityBase):
    def test_profile_update_cannot_grant_rights(self):
        r = self.as_user(self.b).patch('/api/v1/auth/me/', {
            'is_superuser': True, 'is_staff': True, 'username': 'root', 'first_name': 'B'}, format='json')
        self.assertEqual(r.status_code, 200)
        self.b.refresh_from_db()
        self.assertFalse(self.b.is_superuser or self.b.is_staff)
        self.assertEqual(self.b.username, 'bob')

    def test_registration_cannot_create_staff_or_pick_a_paid_plan(self):
        r = APIClient().post('/api/v1/auth/register/', {
            'username': 'mallory', 'password': 'mallory-pass-123', 'email': 'm@x.com',
            'is_staff': True, 'is_superuser': True, 'plan': 'enterprise', 'plan_id': 1, 'accept_terms': True}, format='json')
        self.assertIn(r.status_code, (200, 201, 400), r.content)
        user = User.objects.filter(username='mallory').first()
        if user:
            self.assertFalse(user.is_staff or user.is_superuser)
            from access.models import Workspace
            ws = Workspace.objects.get(kind='personal', memberships__user=user)
            self.assertEqual(ws.plan.key, 'personal-free')

    def test_regular_users_cannot_reach_admin_or_moderation_apis(self):
        bob = self.as_user(self.b)
        for path in ('/api/v1/access/users/', '/api/v1/access/superadmin/overview/',
                     '/api/v1/access/permissions/', '/api/v1/billing/admin/payments/',
                     '/api/v1/community-audit/', '/api/v1/place-edits/'):
            self.assertIn(bob.get(path).status_code, (403, 404), path)
        self.assertIn(bob.post(f'/api/v1/billing/admin/payments/{uuid.uuid4()}/approve/').status_code, (403, 404))
        self.assertIn(bob.post(f'/api/v1/billing/admin/workspaces/{uuid.uuid4()}/grant/',
                               {'plan': 'enterprise'}, format='json').status_code, (403, 404))

    def test_owner_cannot_self_assign_a_plan(self):
        ws = self.va.workspace
        r = self.as_user(self.a).patch(f'/api/v1/access/workspaces/{ws.pk}/', {'plan': 'enterprise'}, format='json')
        ws.refresh_from_db()
        self.assertEqual(ws.plan.key, 'personal-pro')
        self.assertIn(r.status_code, (200, 400, 403))


class TokenTests(SecurityBase):
    def bearer(self, token):
        c = APIClient()
        c.credentials(HTTP_AUTHORIZATION=f'Bearer {token}')
        return c

    def test_forged_and_unsigned_tokens_are_rejected(self):
        import base64, json

        good = str(AccessToken.for_user(self.a))
        head, body, sig = good.split('.')
        pad = lambda s: s + '=' * (-len(s) % 4)
        claims = json.loads(base64.urlsafe_b64decode(pad(body)))
        claims['user_id'] = str(self.b.pk)
        forged_body = base64.urlsafe_b64encode(json.dumps(claims).encode()).decode().rstrip('=')
        none_head = base64.urlsafe_b64encode(b'{"alg":"none","typ":"JWT"}').decode().rstrip('=')
        for token in (f'{head}.{forged_body}.{sig}', f'{none_head}.{forged_body}.', good[:-3] + 'abc', 'garbage', ''):
            self.assertEqual(self.bearer(token).get('/api/v1/auth/me/').status_code, 401, token[:20])

    def test_refresh_token_is_not_accepted_as_an_access_token(self):
        refresh = str(RefreshToken.for_user(self.a))
        self.assertEqual(self.bearer(refresh).get('/api/v1/auth/me/').status_code, 401)

    def test_deactivated_user_loses_access_immediately(self):
        token = str(AccessToken.for_user(self.a))
        self.a.is_active = False
        self.a.save()
        self.assertEqual(self.bearer(token).get('/api/v1/auth/me/').status_code, 401)

    def test_one_user_cannot_revoke_anothers_session(self):
        from accounts.models import UserSession

        s = UserSession.objects.create(user=self.a)
        r = self.as_user(self.b).delete(f'/api/v1/auth/sessions/{s.id}/')
        self.assertEqual(r.status_code, 404)
        s.refresh_from_db()
        self.assertIsNone(s.revoked_at)


RATES = {'login_ip': '15/minute', 'login_user': '8/hour', 'register_ip': '10/hour'}


class PlanVisibilityTests(SecurityBase):
    def test_private_custom_plans_are_not_listed_to_regular_users(self):
        from access.models import Plan

        Plan.objects.create(key='secret-deal', name='SECRET-DEAL', is_public=False, is_active=True)
        body = self.as_user(self.b).get('/api/v1/access/plans/').content.decode()
        self.assertNotIn('SECRET-DEAL', body)


@override_settings(AUTH_THROTTLE_RATES=RATES)
class BruteForceTests(SecurityBase):
    def setUp(self):
        from django.core.cache import cache

        cache.clear()
        super().setUp()

    def test_one_account_cannot_be_guessed_from_many_addresses(self):
        codes = [APIClient().post('/api/v1/auth/login/', {'username': 'Alice', 'password': f'nope-{i}'},
                                  format='json', REMOTE_ADDR=f'10.0.0.{i}').status_code for i in range(12)]
        self.assertIn(429, codes, 'Rotating addresses defeats the login limit.')
        ok = APIClient().post('/api/v1/auth/login/', {'username': 'alice', 'password': 'alice-pass-123'},
                              format='json', REMOTE_ADDR='10.9.9.9')
        self.assertEqual(ok.status_code, 429, 'Even the right password is refused while the account is locked.')

    def test_login_is_rate_limited(self):
        c = APIClient()
        codes = [c.post('/api/v1/auth/login/', {'username': f'user{i}', 'password': 'wrong'},
                        format='json').status_code for i in range(40)]
        self.assertIn(429, codes, 'Unlimited password guessing is possible on /auth/login/.')

    def test_registration_is_rate_limited(self):
        c = APIClient()
        codes = [c.post('/api/v1/auth/register/', {'username': f'spam{i}', 'password': 'spam-pass-12345',
                                                   'email': f's{i}@x.com', 'accept_terms': True}, format='json').status_code
                 for i in range(15)]
        self.assertIn(429, codes, 'Unlimited account creation is possible on /auth/register/.')


class SuspensionTests(APITestCase):
    def setUp(self):
        from django.contrib.auth import get_user_model
        U = get_user_model()
        self.admin = U.objects.create_user(username='boss', password='pw-12345678', is_superuser=True, is_staff=True)
        self.user = U.objects.create_user(username='bob', password='pw-12345678')

    def login(self, name='bob'):
        return self.client.post('/api/v1/auth/login/', {'username': name, 'password': 'pw-12345678'}, format='json')

    def suspend(self, **body):
        self.client.force_authenticate(self.admin)
        r = self.client.post(f'/api/v1/access/users/{self.user.pk}/suspend/', body, format='json')
        self.client.force_authenticate(None)
        return r

    def test_timed_suspension_blocks_then_lifts(self):
        from datetime import timedelta
        from django.utils import timezone
        token = self.login().data['access']
        self.assertEqual(self.suspend(days=2, reason='spam').status_code, 200)
        r = self.login()
        self.assertEqual(r.status_code, 403)
        self.assertEqual(r.data['code'], 'account_suspended')
        self.assertIn('spam', r.data['detail'])
        self.client.credentials(HTTP_AUTHORIZATION=f'Bearer {token}')
        self.assertEqual(self.client.get('/api/v1/auth/me/').status_code, 403)
        self.client.credentials()
        self.user.refresh_from_db()
        self.user.suspended_until = timezone.now() - timedelta(minutes=1)  # the period has passed
        self.user.save()
        self.assertEqual(self.login().status_code, 200)

    def test_indefinite_and_lift(self):
        self.assertEqual(self.suspend(indefinite=True).status_code, 200)
        self.assertEqual(self.login().status_code, 403)
        self.client.force_authenticate(self.admin)
        self.client.post(f'/api/v1/access/users/{self.user.pk}/unsuspend/')
        self.client.force_authenticate(None)
        self.assertEqual(self.login().status_code, 200)

    def test_rules(self):
        self.client.force_authenticate(self.admin)
        own = self.client.post(f'/api/v1/access/users/{self.admin.pk}/suspend/', {'days': 1}, format='json')
        self.assertEqual(own.status_code, 403)
        self.assertEqual(self.client.post(f'/api/v1/access/users/{self.user.pk}/suspend/', {}, format='json').status_code, 400)
        self.client.force_authenticate(self.user)
        self.assertEqual(self.client.post(f'/api/v1/access/users/{self.user.pk}/suspend/', {'days': 1}, format='json').status_code, 403)


class StaffClientTests(APITestCase):
    def setUp(self):
        from django.contrib.auth import get_user_model
        U = get_user_model()
        self.staff = U.objects.create_user(username='mod', password='pw-12345678', is_staff=True)
        self.other_staff = U.objects.create_user(username='mod2', password='pw-12345678', is_staff=True)
        self.root = U.objects.create_user(username='root', password='pw-12345678', is_staff=True, is_superuser=True)
        self.client_user = U.objects.create_user(username='carol', password='pw-12345678', email='c@x.io')
        self.plain = U.objects.create_user(username='dan', password='pw-12345678')
        self.base = '/api/v1/auth/staff/clients/'

    def test_clients_only_are_listed(self):
        self.client.force_authenticate(self.staff)
        names = [r['username'] for r in self.client.get(self.base).data['results']]
        self.assertEqual(sorted(names), ['carol', 'dan'])
        self.assertEqual(self.client.get(self.base + '?q=c@x').data['count'], 1)

    def test_staff_cannot_touch_admins(self):
        self.client.force_authenticate(self.staff)
        for target in (self.other_staff, self.root):
            self.assertEqual(self.client.get(f'{self.base}{target.pk}/').status_code, 404)
            r = self.client.post(f'{self.base}{target.pk}/suspension/', {'days': 1}, format='json')
            self.assertEqual(r.status_code, 404)

    def test_staff_suspend_and_lift_client(self):
        self.client.force_authenticate(self.staff)
        r = self.client.post(f'{self.base}{self.client_user.pk}/suspension/', {'days': 3, 'reason': 'abuse'}, format='json')
        self.assertEqual(r.status_code, 200)
        self.assertTrue(r.data['is_suspended'])
        self.assertEqual(self.client.get(self.base + '?filter=suspended').data['count'], 1)
        self.assertEqual(self.client.delete(f'{self.base}{self.client_user.pk}/suspension/').status_code, 200)
        self.assertEqual(self.client.get(self.base + '?filter=suspended').data['count'], 0)

    def test_plain_users_refused(self):
        self.client.force_authenticate(self.plain)
        self.assertEqual(self.client.get(self.base).status_code, 403)


class PasswordResetTests(APITestCase):
    def setUp(self):
        from django.contrib.auth import get_user_model
        U = get_user_model()
        self.staff = U.objects.create_user(username='mod', password='pw-12345678', is_staff=True)
        self.root = U.objects.create_user(username='root', password='pw-12345678', is_staff=True, is_superuser=True)
        self.cl = U.objects.create_user(username='carol', password='old-pass-123')

    def test_staff_reset_forces_change_before_anything_else(self):
        self.client.force_authenticate(self.staff)
        r = self.client.post(f'/api/v1/auth/staff/clients/{self.cl.pk}/password/')
        self.assertEqual(r.status_code, 200)
        temp = r.data['temporary_password']
        self.assertRegex(temp, r'^\w{4}-\w{4}-\w{4}$')
        self.client.force_authenticate(None)
        self.assertEqual(self.client.post('/api/v1/auth/login/', {'username': 'carol', 'password': 'old-pass-123'}, format='json').status_code, 401)
        login = self.client.post('/api/v1/auth/login/', {'username': 'carol', 'password': temp}, format='json')
        self.assertEqual(login.status_code, 200)
        self.assertTrue(login.data['user']['must_change_password'])
        self.client.credentials(HTTP_AUTHORIZATION=f"Bearer {login.data['access']}")
        blocked = self.client.get('/api/v1/vehicles/')
        self.assertEqual(blocked.status_code, 403)
        self.assertEqual(blocked.data['code'], 'password_change_required')
        self.assertEqual(self.client.get('/api/v1/auth/me/').status_code, 200)
        done = self.client.post('/api/v1/auth/password/', {'current_password': temp, 'new_password': 'Brand-new-pw-77'}, format='json')
        self.assertEqual(done.status_code, 200)
        self.client.credentials(HTTP_AUTHORIZATION=f"Bearer {done.data['access']}")
        self.assertNotEqual(self.client.get('/api/v1/vehicles/').status_code, 403)

    def test_limits(self):
        self.client.force_authenticate(self.staff)
        self.assertEqual(self.client.post(f'/api/v1/auth/staff/clients/{self.root.pk}/password/').status_code, 404)
        self.client.force_authenticate(self.root)
        self.assertEqual(self.client.post(f'/api/v1/access/users/{self.root.pk}/reset-password/').status_code, 403)
        ok = self.client.post(f'/api/v1/access/users/{self.cl.pk}/reset-password/')
        self.assertEqual(ok.status_code, 200)
        self.assertIn('temporary_password', ok.data)


class LegalTests(APITestCase):
    def test_documents_are_public(self):
        idx = APIClient().get('/api/v1/auth/legal/')
        self.assertEqual(idx.status_code, 200)
        self.assertEqual({d['slug'] for d in idx.data['documents']}, {'terms', 'privacy', 'community'})
        doc = APIClient().get('/api/v1/auth/legal/privacy/')
        self.assertEqual(doc.status_code, 200)
        self.assertTrue(doc.data['sections'])
        self.assertEqual(APIClient().get('/api/v1/auth/legal/nope/').status_code, 404)

    def test_cannot_register_without_accepting(self):
        body = {'username': 'noaccept', 'password': 'Str0ng-pass-99', 'email': 'n@x.io'}
        for extra in ({}, {'accept_terms': False}):
            r = APIClient().post('/api/v1/auth/register/', {**body, **extra}, format='json')
            self.assertEqual(r.status_code, 400, r.content)
        self.assertFalse(User.objects.filter(username='noaccept').exists())

    def test_acceptance_is_recorded(self):
        from .legal import LEGAL_VERSION
        r = APIClient().post('/api/v1/auth/register/', {'username': 'yesaccept', 'password': 'Str0ng-pass-99',
                                                        'email': 'y@x.io', 'accept_terms': True}, format='json')
        self.assertEqual(r.status_code, 201, r.content)
        u = User.objects.get(username='yesaccept')
        self.assertEqual(u.terms_version, LEGAL_VERSION)
        self.assertIsNotNone(u.terms_accepted_at)


class DeleteAccountTests(APITestCase):
    def setUp(self):
        from django.contrib.auth import get_user_model
        from places.models import Category, Place
        U = get_user_model()
        self.user = U.objects.create_user(username='leaver', password='pw-12345678', email='l@x.io')
        self.other = U.objects.create_user(username='stayer', password='pw-12345678')
        cat = Category.objects.create(slug='dc', name='DC')
        self.place = Place.objects.create(category=cat, name='Mine', latitude=0.3, longitude=32.5,
                                          status='approved', created_by=self.user)
        self.client.force_authenticate(self.user)

    def challenge(self):
        return self.client.post('/api/v1/auth/delete-account/challenge/').data

    def test_needs_password_and_matching_text(self):
        ch = self.challenge()
        self.assertEqual(len(ch['code']), 6)
        bad_pw = self.client.post('/api/v1/auth/delete-account/', {'token': ch['token'], 'typed': ch['code'], 'password': 'nope'}, format='json')
        self.assertEqual(bad_pw.status_code, 400)
        bad_txt = self.client.post('/api/v1/auth/delete-account/', {'token': ch['token'], 'typed': 'WRONG1', 'password': 'pw-12345678'}, format='json')
        self.assertEqual(bad_txt.status_code, 400)
        self.assertTrue(type(self.user).objects.filter(pk=self.user.pk).exists())

    def test_token_is_for_this_user_only(self):
        ch = self.challenge()
        self.client.force_authenticate(self.other)
        r = self.client.post('/api/v1/auth/delete-account/', {'token': ch['token'], 'typed': ch['code'], 'password': 'pw-12345678'}, format='json')
        self.assertEqual(r.status_code, 400)
        self.assertTrue(type(self.other).objects.filter(pk=self.other.pk).exists())

    def test_deletes_account_and_contributions(self):
        from places.models import Place
        ch = self.challenge()
        r = self.client.post('/api/v1/auth/delete-account/', {'token': ch['token'], 'typed': ch['code'].lower(), 'password': 'pw-12345678'}, format='json')
        self.assertEqual(r.status_code, 204, r.content)
        self.assertFalse(type(self.user).objects.filter(pk=self.user.pk).exists())
        self.assertFalse(Place.objects.filter(pk=self.place.pk).exists())
        self.assertTrue(type(self.other).objects.filter(pk=self.other.pk).exists())

    def test_payment_records_kept_unlinked(self):
        from access.models import Plan, Workspace
        from billing.models import PaymentRequest
        plan = Plan.objects.first()
        ws = Workspace.objects.create(name='Gone', plan=plan)
        from access.models import Membership
        pr = PaymentRequest.objects.create(workspace=ws, user=self.user, plan=plan, amount=1000,
                                           payer_phone='0700', reference='R1', status='approved')
        ch = self.challenge()
        r = self.client.post('/api/v1/auth/delete-account/', {'token': ch['token'], 'typed': ch['code'], 'password': 'pw-12345678'}, format='json')
        self.assertEqual(r.status_code, 204, r.content)
        pr.refresh_from_db()
        self.assertIsNone(pr.user)
        self.assertEqual(pr.reference, 'R1')

    def test_sole_owner_with_members_is_blocked_and_admins_cannot(self):
        from access.models import Membership, Plan, Role, Workspace
        ws = Workspace.objects.create(name='Fleet Co', kind='organization', plan=Plan.objects.first())
        owner_role = Role.objects.filter(workspace=None, key='owner').first()
        viewer_role = Role.objects.filter(workspace=None).exclude(key='owner').first()
        self.assertTrue(owner_role and viewer_role, 'role templates missing in test DB')
        if True:
            Membership.objects.create(user=self.user, workspace=ws, role=owner_role)
            Membership.objects.create(user=self.other, workspace=ws, role=viewer_role)
            self.assertTrue(self.challenge()['blockers'])
            ch = self.challenge()
            r = self.client.post('/api/v1/auth/delete-account/', {'token': ch['token'], 'typed': ch['code'], 'password': 'pw-12345678'}, format='json')
            self.assertEqual(r.status_code, 400)
            self.assertTrue(type(self.user).objects.filter(pk=self.user.pk).exists())
        root = type(self.user).objects.create_user(username='root9', password='pw-12345678', is_superuser=True, is_staff=True)
        self.client.force_authenticate(root)
        self.assertTrue(self.challenge()['blockers'])
