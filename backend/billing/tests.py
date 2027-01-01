import io
import tempfile
from datetime import timedelta

from django.contrib.auth import get_user_model
from django.core.files.uploadedfile import SimpleUploadedFile
from django.test import override_settings
from django.utils import timezone
from PIL import Image
from rest_framework.test import APITestCase

from access.models import Plan, PlanChange, Workspace
from access.services import apply_expiry
from access.testing import upgrade
from vehicles.plan import read_only_vehicle_ids
from vehicles.test_helpers import make_vehicle

from .models import PaymentRequest

User = get_user_model()


def png(color='red'):
    buf = io.BytesIO()
    Image.new('RGB', (40, 40), color).save(buf, 'PNG')
    return SimpleUploadedFile('p.png', buf.getvalue(), content_type='image/png')


_MEDIA = tempfile.mkdtemp(prefix='proofs-')


@override_settings(BILLING_PAY_NUMBER='0700000000', BILLING_PAY_NAME='Shop', MEDIA_ROOT=_MEDIA)
class BillingFlowTests(APITestCase):
    def setUp(self):
        self.user = User.objects.create_user(username='cust', password='pw-123456', email='c@x.com')
        self.staff = User.objects.create_user(username='staff1', password='pw-123456', is_staff=True)
        self.root = User.objects.create_user(username='root', password='pw-123456', is_superuser=True, is_staff=True)
        self.ws = Workspace.objects.filter(memberships__user=self.user).first()

    def submit(self, ref='MP123456', images=1, plan='personal-pro', months=1):
        self.client.force_authenticate(self.user)
        return self.client.post('/api/v1/billing/requests/', {
            'plan': plan, 'months': months, 'payer_phone': '0771234567', 'reference': ref, 'amount_paid': 10000 * months,
            'images': [png() for _ in range(images)],
        }, format='multipart')

    def test_overview_shows_pay_number_and_plans(self):
        self.client.force_authenticate(self.user)
        data = self.client.get('/api/v1/billing/').json()
        self.assertEqual(data['pay']['number'], '0700000000')
        self.assertEqual(data['plan']['key'], 'personal-free')
        self.assertTrue(any(p['key'] == 'personal-pro' and p['purchasable'] for p in data['plans']))

    def test_submit_approve_upgrades_and_notifies_history(self):
        res = self.submit()
        self.assertEqual(res.status_code, 201, res.content)
        self.assertEqual(res.json()['amount'], 10000.0)
        self.client.force_authenticate(self.staff)
        pending = self.client.get('/api/v1/billing/admin/payments/').json()
        self.assertEqual(pending['counts']['pending'], 1)
        rid = res.json()['id']
        ok = self.client.post(f'/api/v1/billing/admin/payments/{rid}/approve/', {}, format='json')
        self.assertEqual(ok.status_code, 200, ok.content)
        self.ws.refresh_from_db()
        self.assertEqual(self.ws.plan.key, 'personal-pro')
        self.assertGreater(self.ws.plan_expires_at, timezone.now() + timedelta(days=29))
        self.assertTrue(PlanChange.objects.filter(workspace=self.ws, kind='upgrade').exists())
        # cannot be reviewed twice
        again = self.client.post(f'/api/v1/billing/admin/payments/{rid}/reject/', {'message': 'x'}, format='json')
        self.assertEqual(again.status_code, 400)

    def test_renewal_extends_the_current_period(self):
        rid = self.submit().json()['id']
        self.client.force_authenticate(self.staff)
        self.client.post(f'/api/v1/billing/admin/payments/{rid}/approve/', {}, format='json')
        self.ws.refresh_from_db()
        first_end = self.ws.plan_expires_at
        rid2 = self.submit(ref='MP999999').json()['id']
        self.client.force_authenticate(self.staff)
        self.client.post(f'/api/v1/billing/admin/payments/{rid2}/approve/', {}, format='json')
        self.ws.refresh_from_db()
        self.assertAlmostEqual((self.ws.plan_expires_at - first_end).days, 30, delta=1)
        self.assertTrue(PlanChange.objects.filter(workspace=self.ws, kind='renewal').exists())

    def test_reject_needs_a_message_and_allows_retry_with_same_reference(self):
        rid = self.submit().json()['id']
        self.client.force_authenticate(self.staff)
        self.assertEqual(self.client.post(f'/api/v1/billing/admin/payments/{rid}/reject/', {}, format='json').status_code, 400)
        self.assertEqual(self.client.post(f'/api/v1/billing/admin/payments/{rid}/reject/', {'message': 'Amount too low'}, format='json').status_code, 200)
        self.assertEqual(PaymentRequest.objects.get(pk=rid).review_message, 'Amount too low')
        self.assertEqual(self.submit().status_code, 201)

    def test_validation(self):
        self.assertEqual(self.submit(images=6).status_code, 400)
        self.assertEqual(self.submit(ref='ab').status_code, 400)
        self.assertEqual(self.submit(plan='personal-free').status_code, 400)
        self.assertEqual(self.submit().status_code, 201)
        self.assertEqual(self.submit(ref='OTHER-REF1').status_code, 400)  # one pending at a time
        bad = self.client.post('/api/v1/billing/requests/', {'plan': 'group', 'payer_phone': '0771234567', 'reference': 'ZZ-1234', 'amount_paid': 25000,
                               'images': [SimpleUploadedFile('x.png', b'not an image', content_type='image/png')]}, format='multipart')
        self.assertEqual(bad.status_code, 400)

    def test_amount_paid_is_required(self):
        self.client.force_authenticate(self.user)
        res = self.client.post('/api/v1/billing/requests/', {'plan': 'personal-pro', 'payer_phone': '0771234567', 'reference': 'NOAMT-1'}, format='multipart')
        self.assertEqual(res.status_code, 400)

    def test_expired_workspace_stops_getting_pro_push_rights(self):
        from access.services import resolve_access
        upgrade(self.user)
        Workspace.objects.filter(pk=self.ws.pk).update(plan_expires_at=timezone.now() - timedelta(minutes=1))
        access = resolve_access(self.user, Workspace.objects.get(pk=self.ws.pk))
        self.assertFalse(access.can('reminders.push'))

    def test_duplicate_reference_is_refused(self):
        self.submit()
        other = User.objects.create_user(username='cust2', password='pw-123456')
        self.client.force_authenticate(other)
        res = self.client.post('/api/v1/billing/requests/', {'plan': 'personal-pro', 'payer_phone': '0771234567', 'reference': 'mp123456', 'amount_paid': 10000}, format='multipart')
        self.assertEqual(res.status_code, 400)

    def test_regular_users_cannot_review_or_see_proofs_of_others(self):
        rid = self.submit().json()['id']
        stranger = User.objects.create_user(username='nosy', password='pw-123456')
        self.client.force_authenticate(stranger)
        self.assertEqual(self.client.get('/api/v1/billing/admin/payments/').status_code, 403)
        self.assertEqual(self.client.post(f'/api/v1/billing/admin/payments/{rid}/approve/', {}, format='json').status_code, 403)
        self.assertEqual(self.client.get(f'/api/v1/billing/requests/{rid}/proofs/0/').status_code, 403)
        self.client.force_authenticate(self.user)
        self.assertEqual(self.client.get(f'/api/v1/billing/requests/{rid}/proofs/0/')['Content-Type'], 'image/jpeg')
        self.client.force_authenticate(self.staff)
        self.assertEqual(self.client.get(f'/api/v1/billing/requests/{rid}/proofs/0/').status_code, 200)

    def test_owner_cannot_self_assign_a_plan(self):
        self.client.force_authenticate(self.user)
        res = self.client.patch(f'/api/v1/access/workspaces/{self.ws.pk}/', {'plan': Plan.objects.get(key='enterprise').pk}, format='json')
        self.assertEqual(res.status_code, 400)
        self.ws.refresh_from_db()
        self.assertEqual(self.ws.plan.key, 'personal-free')

    def test_expiry_and_scheduled_downgrade(self):
        upgrade(self.user)
        self.ws.refresh_from_db()
        self.ws.plan_expires_at = timezone.now() + timedelta(days=5)
        self.ws.save()
        self.client.force_authenticate(self.user)
        self.assertEqual(self.client.post('/api/v1/billing/downgrade/').status_code, 200)
        self.ws.refresh_from_db()
        self.assertEqual(self.ws.scheduled_plan.key, 'personal-free')
        self.assertEqual(self.client.delete('/api/v1/billing/downgrade/').status_code, 200)
        self.client.post('/api/v1/billing/downgrade/')
        Workspace.objects.filter(pk=self.ws.pk).update(plan_expires_at=timezone.now() - timedelta(minutes=1))
        ws = apply_expiry(Workspace.objects.get(pk=self.ws.pk))
        self.assertEqual(ws.plan.key, 'personal-free')
        self.assertIsNone(ws.plan_expires_at)
        self.assertTrue(PlanChange.objects.filter(workspace=ws, kind='downgrade').exists())

    def test_expired_plan_makes_extra_vehicles_read_only_not_deleted(self):
        upgrade(self.user)
        cars = [make_vehicle(self.user, name=f'C{i}', license_plate=f'RO{i}') for i in range(3)]
        Workspace.objects.filter(pk=self.ws.pk).update(plan_expires_at=timezone.now() - timedelta(minutes=1))
        ws = apply_expiry(Workspace.objects.get(pk=self.ws.pk))
        ro = read_only_vehicle_ids(ws)
        self.assertEqual(ro, {str(cars[1].pk), str(cars[2].pk)})
        self.client.force_authenticate(self.user)
        # writing to the locked vehicle is refused, the first one still works
        bad = self.client.post('/api/v1/fuel-records/', {'vehicle': cars[1].pk, 'date': '2026-01-01', 'quantity_liters': '10', 'price_per_liter': '5000', 'total_cost': '50000', 'odometer_km': 10}, format='json')
        self.assertEqual(bad.status_code, 403, bad.content)
        self.assertEqual(bad.json()['code'], 'vehicle_read_only')
        self.assertEqual(self.client.patch(f'/api/v1/vehicles/{cars[1].pk}/', {'name': 'x'}, format='json').status_code, 403)
        # deactivating one frees a slot -> reactivating beyond the limit is refused
        self.assertEqual(self.client.delete(f'/api/v1/vehicles/{cars[2].pk}/').status_code, 204)
        react = self.client.post(f'/api/v1/vehicles/{cars[2].pk}/reactivate/')
        self.assertEqual(react.status_code, 403)
        self.assertEqual(react.json()['code'], 'limit_exceeded')

    def test_free_plan_gets_upgrade_prompt_for_pro_features(self):
        self.client.force_authenticate(self.user)
        res = self.client.get('/api/v1/dashboard/costs/')
        self.assertEqual(res.status_code, 403)
        self.assertEqual(res.json()['code'], 'plan_required')
        self.assertEqual(res.json()['permission'], 'costs.view')
        self.assertEqual(res.json()['required_plan'], 'personal-pro')


class SalesInquiryTests(APITestCase):
    URL = '/api/v1/billing/contact/'

    def setUp(self):
        self.staff = User.objects.create_user(username='sales', password='pw-12345678', is_staff=True)
        self.user = User.objects.create_user(username='cust', password='pw-12345678')
        self.plan = Plan.objects.first()

    def send(self, **over):
        body = {'name': 'Amina', 'email': 'a@x.io', 'message': 'We run 40 trucks.', 'preferred_channel': 'email'}
        body.update(over)
        return self.client.post(self.URL, body, format='json')

    def test_public_form_saves_and_alerts_staff(self):
        from django.core import mail
        from notifications.models import Notification
        r = self.send(plan=self.plan.key, fleet_size=40)
        self.assertEqual(r.status_code, 201, r.content)
        from .models import SalesInquiry
        i = SalesInquiry.objects.get()
        self.assertEqual(i.plan, self.plan)
        self.assertTrue(Notification.objects.filter(user=self.staff, data__inquiry_id=str(i.id)).exists())
        self.assertTrue(any('received your enquiry' in m.subject for m in mail.outbox))

    def test_needs_a_way_to_reach_them_and_the_chosen_channel(self):
        self.assertEqual(self.send(email='').status_code, 400)
        self.assertEqual(self.send(preferred_channel='whatsapp').status_code, 400)
        self.assertEqual(self.send(email='nope').status_code, 400)
        self.assertEqual(self.send(email='', phone='0700123456', preferred_channel='whatsapp').status_code, 201)

    def test_honeypot_saves_nothing(self):
        from .models import SalesInquiry
        self.assertEqual(self.send(website='http://spam').status_code, 201)
        self.assertFalse(SalesInquiry.objects.exists())

    def test_queue_is_staff_only(self):
        self.send()
        self.assertEqual(self.client.get('/api/v1/billing/admin/inquiries/').status_code, 401)
        self.client.force_authenticate(self.user)
        self.assertEqual(self.client.get('/api/v1/billing/admin/inquiries/').status_code, 403)
        self.client.force_authenticate(self.staff)
        rows = self.client.get('/api/v1/billing/admin/inquiries/').data
        self.assertEqual(rows['counts']['new'], 1)

    def test_staff_reply_emails_and_marks_contacted(self):
        from django.core import mail
        self.send()
        self.client.force_authenticate(self.staff)
        pk = self.client.get('/api/v1/billing/admin/inquiries/').data['results'][0]['id']
        self.assertEqual(self.client.post(f'/api/v1/billing/admin/inquiries/{pk}/reply/', {'message': ''}, format='json').status_code, 400)
        mail.outbox.clear()
        r = self.client.post(f'/api/v1/billing/admin/inquiries/{pk}/reply/', {'message': 'Call you tomorrow.'}, format='json')
        self.assertEqual(r.status_code, 200, r.content)
        self.assertEqual(r.data['status'], 'contacted')
        self.assertEqual(mail.outbox[0].to, ['a@x.io'])
        r = self.client.patch(f'/api/v1/billing/admin/inquiries/{pk}/', {'status': 'closed', 'note': 'won'}, format='json')
        self.assertEqual(r.data['status'], 'closed')
