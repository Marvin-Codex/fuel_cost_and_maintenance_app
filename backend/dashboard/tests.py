from django.urls import reverse
from rest_framework import status
from rest_framework.test import APITestCase

from access.services import access_snapshot
from accounts.models import User
from vehicles.test_helpers import make_vehicle


class DashboardSummaryTests(APITestCase):
    def setUp(self):
        self.owner = User.objects.create_user(
            username='dashboard-owner', password='test-pass-123'
        )
        self.vehicle = make_vehicle(
            self.owner, name='Premio', license_plate='DASH1', odometer_km=42580,
        )
        self.client.force_authenticate(user=self.owner)

    def test_summary_returns_vehicle_and_empty_resource_totals(self):
        response = self.client.get(reverse('dashboard:summary'))

        self.assertEqual(response.status_code, status.HTTP_200_OK, response.data)
        self.assertEqual(response.data['vehicle']['odometer_km'], 42580)
        self.assertEqual(response.data['fuel']['record_count'], 0)
        self.assertEqual(response.data['maintenance']['record_count'], 0)
        self.assertEqual(response.data['trips']['today_count'], 0)

    def test_summary_uses_selected_vehicle_when_no_filter_is_given(self):
        from preferences.models import UserPreference

        selected = make_vehicle(
            self.owner, name='Hilux', license_plate='DASH2', odometer_km=1000,
        )
        UserPreference.objects.create(user=self.owner, active_vehicle=selected)

        response = self.client.get(reverse('dashboard:summary'))

        self.assertEqual(response.status_code, status.HTTP_200_OK)
        self.assertEqual(response.data['vehicle']['id'], str(selected.id))

    def test_summary_accepts_a_vehicle_filter(self):
        response = self.client.get(
            reverse('dashboard:summary'), {'vehicle': str(self.vehicle.id)}
        )

        self.assertEqual(response.status_code, status.HTTP_200_OK)
        self.assertEqual(response.data['vehicle']['id'], str(self.vehicle.id))
    def test_snapshot_reports_personal_workspace(self):
        snapshot = access_snapshot(self.owner)
        self.assertEqual(len(snapshot), 1)
        self.assertEqual(snapshot[0]['limits']['vehicles']['limit'], 1)
        self.assertIn('analytics.view', snapshot[0]['permissions'])


class AnalyticsReportTests(APITestCase):
    def setUp(self):
        from datetime import date, datetime, timedelta, timezone as tz
        from decimal import Decimal
        from fuel.models import FuelRecord
        from maintenance.models import MaintenanceRecord
        from trips.models import Trip

        self.owner = User.objects.create_user(username='analytics-owner', password='test-pass-123')
        self.petrol = make_vehicle(self.owner, name='Premio', license_plate='AN1', odometer_km=1000)
        self.diesel = make_vehicle(self.owner, name='Hilux', license_plate='AN2', odometer_km=1000)
        self.diesel.fuel_type = 'diesel'
        self.diesel.save()
        self.client.force_authenticate(user=self.owner)
        for veh, d, litres, price in [(self.petrol, date(2026, 1, 5), 10, 5000), (self.petrol, date(2026, 2, 5), 20, 5200),
                                      (self.diesel, date(2026, 2, 6), 30, 4800)]:
            FuelRecord.objects.create(owner=self.owner, vehicle=veh, date=d, quantity_liters=Decimal(litres),
                                      unit_price=Decimal(price), fuel_type=veh.fuel_type)
        MaintenanceRecord.objects.create(owner=self.owner, vehicle=self.petrol, service_type='Oil Change',
                                         service_date=date(2026, 2, 10), cost=Decimal('100000'), odometer_km=1100)
        start = datetime(2026, 2, 7, 8, 0, tzinfo=tz.utc)
        Trip.objects.create(owner=self.owner, vehicle=self.petrol, start_location='A', destination='B',
                            started_at=start, ended_at=start + timedelta(hours=1),
                            distance_km=Decimal('60'), fuel_consumed_liters=Decimal('6'))

    def get(self, **params):
        response = self.client.get(reverse('dashboard:analytics'), params)
        self.assertEqual(response.status_code, 200, response.data)
        return response.data

    def test_totals_combine_fuel_maintenance_and_trips(self):
        t = self.get()['totals']
        self.assertEqual(t['fuel_cost'], 50000 + 104000 + 144000)
        self.assertEqual(t['maintenance_cost'], 100000)
        self.assertEqual(t['total_expense'], 298000 + 100000)
        self.assertEqual(t['trip_count'], 1)
        self.assertEqual(t['distance_km'], 60)
        self.assertEqual(t['avg_speed_kmh'], 60.0)
        self.assertEqual(t['avg_consumption_l100'], 10.0)
        self.assertEqual(t['fuel_fill_ups'], 3)

    def test_date_vehicle_and_fuel_type_filters(self):
        self.assertEqual(self.get(**{'from': '2026-02-01'})['totals']['fuel_fill_ups'], 2)
        self.assertEqual(self.get(vehicle=str(self.diesel.id))['totals']['fuel_cost'], 144000)
        self.assertEqual(self.get(fuel_type='diesel')['totals']['trip_count'], 0)

    def test_group_by_month_and_sorting(self):
        groups = self.get(group_by='month')['groups']
        self.assertEqual([g['label'] for g in groups], ['2026-01', '2026-02'])
        by_exp = self.get(group_by='month', sort='total_expense')['groups']
        self.assertEqual(by_exp[0]['label'], '2026-02')
        asc = self.get(group_by='vehicle', sort='fuel_cost', order='asc')['groups']
        self.assertEqual([g['label'] for g in asc], ['Hilux', 'Premio'])  # 144k then 154k

    def test_group_by_fuel_type_and_breakdowns(self):
        data = self.get(group_by='fuel_type')
        self.assertEqual({g['label'] for g in data['groups']}, {'petrol', 'diesel'})
        self.assertEqual(data['service_by_type'][0]['label'], 'Oil Change')
        self.assertEqual(len(data['fuel_by_type']), 2)

    def test_requires_analytics_permission_and_login(self):
        self.client.force_authenticate(user=None)
        self.assertIn(self.client.get(reverse('dashboard:analytics')).status_code, (401, 403))


class AnalyticsPdfTests(AnalyticsReportTests):
    def test_free_plan_cannot_export(self):
        self.assertEqual(self.client.get(reverse('dashboard:analytics-pdf')).status_code, 403)

    def test_pdf_export_returns_a_pdf_and_respects_filters(self):
        from access.models import Plan, Workspace
        Workspace.objects.filter(kind='personal', memberships__user=self.owner).update(
            plan=Plan.objects.get(key='personal-pro'))
        response = self.client.get(reverse('dashboard:analytics-pdf'), {'group_by': 'vehicle', 'units': 'imperial'})
        self.assertEqual(response.status_code, 200, getattr(response, 'data', ''))
        self.assertEqual(response['Content-Type'], 'application/pdf')
        self.assertTrue(response.content.startswith(b'%PDF'))

    def test_pdf_export_needs_login(self):
        self.client.force_authenticate(user=None)
        self.assertIn(self.client.get(reverse('dashboard:analytics-pdf')).status_code, (401, 403))
