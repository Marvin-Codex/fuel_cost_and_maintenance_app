"""Auth + registration tests: JWT login plus the workspace bootstrap."""
from io import StringIO
from unittest.mock import patch

from django.contrib.auth import get_user_model
from django.core.management import CommandError, call_command
from django.urls import reverse
from rest_framework import status
from rest_framework.test import APITestCase

from access.models import Membership as WsMembership
from access.models import Plan as WsPlan
from access.models import Workspace

from .models import User


class AuthAPITests(APITestCase):
    def setUp(self):
        self.password = 'test-Pass-123'
        self.user = User.objects.create_user(
            username='jane', email='jane@example.com', password=self.password
        )

    def _login(self, username='jane', password=None):
        return self.client.post(
            reverse('accounts:login'),
            {'username': username, 'password': password or self.password},
            format='json',
        )

    def test_login_happy_path_returns_tokens_and_user(self):
        res = self._login()
        self.assertEqual(res.status_code, status.HTTP_200_OK)
        self.assertIn('access', res.data)
        self.assertIn('refresh', res.data)
        self.assertEqual(res.data['user']['username'], 'jane')

    def test_login_wrong_password_returns_401(self):
        res = self._login(password='wrong-password')
        self.assertEqual(res.status_code, status.HTTP_401_UNAUTHORIZED)

    def test_me_requires_auth(self):
        res = self.client.get(reverse('accounts:me'))
        self.assertEqual(res.status_code, status.HTTP_401_UNAUTHORIZED)

    def test_me_returns_current_user(self):
        token = self._login().data['access']
        self.client.credentials(HTTP_AUTHORIZATION=f'Bearer {token}')
        me = self.client.get(reverse('accounts:me'))
        self.assertEqual(me.status_code, status.HTTP_200_OK)
        self.assertEqual(me.data['username'], 'jane')

    def test_signup_creates_personal_workspace(self):
        membership = WsMembership.objects.get(user=self.user)
        self.assertEqual(membership.workspace.kind, 'personal')
        self.assertEqual(membership.role.key, 'owner')
        self.assertEqual(membership.workspace.plan.key, 'personal-free')

    def test_me_access_snapshot(self):
        token = self._login().data['access']
        self.client.credentials(HTTP_AUTHORIZATION=f'Bearer {token}')
        res = self.client.get('/api/v1/auth/me/access/')
        self.assertEqual(res.status_code, status.HTTP_200_OK)
        self.assertEqual(len(res.data['workspaces']), 1)
        self.assertIn('vehicles.add', res.data['workspaces'][0]['permissions'])


class RegistrationFlowTests(APITestCase):
    def setUp(self):
        self.password = 'test-Pass-123'
        User.objects.create_user(
            username='owner', email='owner@example.com', password=self.password
        )

    def _register(self, **payload):
        base = {
            'username': 'newuser', 'email': 'new@example.com',
            'password': self.password, 'accept_terms': True,
        }
        base.update(payload)
        return self.client.post(reverse('accounts:register'), base, format='json')

    def test_personal_registration_creates_personal_workspace(self):
        res = self._register()
        self.assertEqual(res.status_code, status.HTTP_201_CREATED)
        user = User.objects.get(username='newuser')
        membership = WsMembership.objects.get(user=user)
        self.assertEqual(membership.workspace.kind, 'personal')

    def test_choosing_a_paid_package_at_signup_does_not_grant_it(self):
        pro = WsPlan.objects.get(key='personal-pro')
        res = self._register(plan_id=str(pro.id))
        self.assertEqual(res.status_code, status.HTTP_201_CREATED, res.data)
        user = User.objects.get(username='newuser')
        workspace = WsMembership.objects.get(user=user).workspace
        self.assertEqual(workspace.plan.key, 'personal-free')  # upgrade happens through Billing

    def test_create_org_creates_a_workspace_owned_by_the_registrant(self):
        res = self._register(
            account_type='organization', organization_name='Kampala Fleet',
        )
        self.assertEqual(res.status_code, status.HTTP_201_CREATED, res.data)
        workspace = Workspace.objects.get(name='Kampala Fleet')
        self.assertEqual(workspace.kind, 'organization')
        ws_membership = WsMembership.objects.get(
            user__username='newuser', workspace=workspace
        )
        self.assertEqual(ws_membership.role.key, 'owner')

class WorkspaceAPITests(APITestCase):
    def setUp(self):
        self.user = User.objects.create_user(username='ws-user', password='pw-123456')
        self.client.force_authenticate(user=self.user)

    def test_mine_lists_personal_workspace(self):
        res = self.client.get('/api/v1/access/workspaces/mine/')
        self.assertEqual(res.status_code, status.HTTP_200_OK, res.data)
        self.assertEqual(len(res.data), 1)
        self.assertEqual(res.data[0]['role'], 'owner')

    def test_add_member_flow(self):
        from access.models import Role as WsRole
        plan = WsPlan.objects.get(key='group')
        owner_role = WsRole.objects.get(workspace=None, key='owner')
        ws = Workspace.objects.create(name='Group', kind='group', plan=plan)
        WsMembership.objects.create(user=self.user, workspace=ws, role=owner_role)
        User.objects.create_user(username='ws-friend', password='pw-123456')
        res = self.client.post(
            '/api/v1/access/workspaces/%s/add_member/' % ws.pk,
            {'username': 'ws-friend', 'role': 'viewer'},
            format='json',
            HTTP_X_WORKSPACE=str(ws.pk),
        )
        self.assertEqual(res.status_code, status.HTTP_200_OK, res.data)


class ProfileTests(APITestCase):
    def setUp(self):
        self.user = get_user_model().objects.create_user(
            'pat', email='pat@example.com', password='old-pass-123'
        )
        self.client.force_authenticate(self.user)

    def test_update_name_and_email_but_not_username(self):
        r = self.client.patch(
            '/api/v1/auth/me/',
            {'first_name': 'Pat', 'last_name': 'Lee', 'email': 'new@example.com', 'username': 'hax'},
            format='json',
        )
        self.assertEqual(r.status_code, 200)
        self.user.refresh_from_db()
        self.assertEqual((self.user.first_name, self.user.email, self.user.username),
                         ('Pat', 'new@example.com', 'pat'))

    def test_email_must_be_unique(self):
        get_user_model().objects.create_user('sam', email='Sam@Example.com', password='x-pass-1234')
        r = self.client.patch('/api/v1/auth/me/', {'email': 'sam@example.com'}, format='json')
        self.assertEqual(r.status_code, 400)

    def test_change_password(self):
        bad = self.client.post('/api/v1/auth/password/',
                               {'current_password': 'nope', 'new_password': 'brand-new-pass-9'}, format='json')
        self.assertEqual(bad.status_code, 400)
        same = self.client.post('/api/v1/auth/password/',
                                {'current_password': 'old-pass-123', 'new_password': 'old-pass-123'}, format='json')
        self.assertEqual(same.status_code, 400)
        ok = self.client.post('/api/v1/auth/password/',
                              {'current_password': 'old-pass-123', 'new_password': 'brand-new-pass-9'}, format='json')
        self.assertEqual(ok.status_code, 200)
        self.user.refresh_from_db()
        self.assertTrue(self.user.check_password('brand-new-pass-9'))

    def test_requires_login(self):
        from rest_framework.test import APIClient

        self.assertEqual(APIClient().patch('/api/v1/auth/me/', {}, format='json').status_code, 401)
        self.assertEqual(APIClient().post('/api/v1/auth/password/', {}, format='json').status_code, 401)


class SessionTests(APITestCase):
    def login(self, ua='Mozilla/5.0 (Windows NT 10.0) Chrome/120 Safari/537'):
        from rest_framework.test import APIClient

        c = APIClient()
        r = c.post('/api/v1/auth/login/', {'username': 'pat', 'password': 'old-pass-123'},
                   format='json', HTTP_USER_AGENT=ua)
        self.assertEqual(r.status_code, 200)
        c.credentials(HTTP_AUTHORIZATION=f"Bearer {r.json()['access']}")
        return c, r.json()

    def setUp(self):
        get_user_model().objects.create_user('pat', email='p@x.com', password='old-pass-123')

    def test_login_lists_sessions_and_marks_current(self):
        a, _ = self.login()
        self.login(ua='Dart/3.4 (dart:io)')
        rows = a.get('/api/v1/auth/sessions/').json()
        self.assertEqual(len(rows), 2)
        self.assertEqual([r['current'] for r in rows].count(True), 1)
        self.assertIn('Chrome on Windows', {r['device'] for r in rows})
        self.assertIn('Mobile app', {r['device'] for r in rows})

    def test_revoking_a_session_kills_its_tokens(self):
        a, _ = self.login()
        b, b_tokens = self.login()
        other = [r for r in a.get('/api/v1/auth/sessions/').json() if not r['current']][0]
        self.assertEqual(a.delete(f"/api/v1/auth/sessions/{other['id']}/").status_code, 204)
        self.assertEqual(b.get('/api/v1/auth/me/').status_code, 401)
        from rest_framework.test import APIClient

        r = APIClient().post('/api/v1/auth/refresh/', {'refresh': b_tokens['refresh']}, format='json')
        self.assertEqual(r.status_code, 401)
        self.assertEqual(a.get('/api/v1/auth/me/').status_code, 200)

    def test_refresh_keeps_the_session(self):
        from rest_framework.test import APIClient

        _, tokens = self.login()
        r = APIClient().post('/api/v1/auth/refresh/', {'refresh': tokens['refresh']}, format='json')
        self.assertEqual(r.status_code, 200)
        c = APIClient()
        c.credentials(HTTP_AUTHORIZATION=f"Bearer {r.json()['access']}")
        self.assertEqual(len(c.get('/api/v1/auth/sessions/').json()), 1)

    def test_password_change_signs_out_other_devices_only(self):
        a, _ = self.login()
        b, _ = self.login()
        r = a.post('/api/v1/auth/password/',
                   {'current_password': 'old-pass-123', 'new_password': 'brand-new-pass-9'}, format='json')
        self.assertEqual(r.status_code, 200)
        self.assertEqual(b.get('/api/v1/auth/me/').status_code, 401)
        a.credentials(HTTP_AUTHORIZATION=f"Bearer {r.json()['access']}")
        self.assertEqual(a.get('/api/v1/auth/me/').status_code, 200)
        self.assertEqual(len(a.get('/api/v1/auth/sessions/').json()), 1)

    def test_revoke_others(self):
        a, _ = self.login()
        self.login()
        self.login()
        r = a.post('/api/v1/auth/sessions/revoke-others/')
        self.assertEqual(r.json()['signed_out'], 2)
        self.assertEqual(len(a.get('/api/v1/auth/sessions/').json()), 1)

    def test_legacy_token_without_sid_dies_on_password_change(self):
        from rest_framework.test import APIClient
        from rest_framework_simplejwt.tokens import RefreshToken

        user = get_user_model().objects.get(username='pat')
        legacy = APIClient()
        legacy.credentials(HTTP_AUTHORIZATION=f'Bearer {RefreshToken.for_user(user).access_token}')
        self.assertEqual(legacy.get('/api/v1/auth/me/').status_code, 200)
        a, _ = self.login()
        a.post('/api/v1/auth/password/',
               {'current_password': 'old-pass-123', 'new_password': 'brand-new-pass-9'}, format='json')
        import time
        time.sleep(1.1)  # iat has one-second resolution
        self.assertEqual(legacy.get('/api/v1/auth/me/').status_code, 401)
