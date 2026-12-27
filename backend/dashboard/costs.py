"""Per-vehicle running costs and the "which car is cheapest to run" comparison.

GET /api/v1/dashboard/costs/   from, to (ISO dates), vehicle (comma separated ids)
Each vehicle: fuel + service cost, distance, cost per km, cost of an average trip, and a monthly series.
Distance comes from recorded trips; with none, the odometer span of its refills and services is used.
Only vehicles with at least MIN_COMPARE_KM of distance are ranked, so a car with one short trip
cannot win on a meaningless number. Needs analytics.view.

GET /api/v1/dashboard/fuel-anomalies/   vehicle, days (default 90)
Refills that look wrong (see fuel.anomalies). Needs fuel.view.
"""
from collections import defaultdict
from datetime import timedelta

from django.db.models import Count, Max, Min, Sum
from django.db.models.functions import TruncMonth
from django.utils import timezone
from rest_framework.response import Response
from rest_framework.views import APIView

from access.drf import WorkspacePermission
from fuel.anomalies import detect_for_vehicle, load_for_vehicle
from fuel.models import FuelRecord
from maintenance.models import MaintenanceRecord
from trips.models import Trip
from vehicles.resource_scoping import vehicles_visible_to_request

from .analytics import _f, _parse_date

MIN_COMPARE_KM = 50.0


def _month(day):
    return f'{day.year}-{day.month:02d}'


def _ratio(cost, km):
    return round(cost / km, 2) if km else None


class _Vehicle:
    def __init__(self, vehicle):
        self.vehicle = vehicle
        self.fuel = self.service = self.trip_km = 0.0
        self.trips = 0
        self.odometers = []  # lowest and highest reading seen
        self.months = defaultdict(lambda: {'fuel': 0.0, 'maintenance': 0.0, 'distance_km': 0.0, 'trips': 0})

    def result(self):
        total = self.fuel + self.service
        if self.trip_km > 0:
            km, basis = self.trip_km, 'trips'
        elif len(self.odometers) >= 2 and max(self.odometers) > min(self.odometers):
            km, basis = float(max(self.odometers) - min(self.odometers)), 'odometer'
        else:
            km, basis = 0.0, None
        per_km = _ratio(total, km)
        avg_trip_km = round(self.trip_km / self.trips, 2) if self.trips else None
        monthly = []
        for key in sorted(self.months):
            m = self.months[key]
            spent = m['fuel'] + m['maintenance']
            monthly.append({
                'month': key, 'fuel_cost': round(m['fuel'], 2), 'maintenance_cost': round(m['maintenance'], 2),
                'total_cost': round(spent, 2), 'distance_km': round(m['distance_km'], 2), 'trip_count': m['trips'],
                'cost_per_km': _ratio(spent, m['distance_km']),
            })
        v = self.vehicle
        return {
            'id': str(v.id), 'name': v.name, 'license_plate': v.license_plate, 'fuel_type': v.fuel_type,
            'fuel_cost': round(self.fuel, 2), 'maintenance_cost': round(self.service, 2),
            'total_cost': round(total, 2), 'distance_km': round(km, 2), 'distance_basis': basis,
            'trip_count': self.trips, 'avg_trip_km': avg_trip_km,
            'cost_per_km': per_km, 'fuel_cost_per_km': _ratio(self.fuel, km),
            'cost_per_trip': round(per_km * avg_trip_km, 2) if per_km is not None and avg_trip_km else None,
            'avg_monthly_cost': round(total / len(self.months), 2) if self.months else None,
            'comparable': km >= MIN_COMPARE_KM, 'monthly': monthly,
        }


class VehicleCostsView(APIView):
    permission_classes = [WorkspacePermission]

    def permission_for_action(self):
        return 'analytics.view'

    def get(self, request):
        q = request.query_params
        _, vehicles = vehicles_visible_to_request(request)
        ids = [v.strip() for v in (q.get('vehicle') or '').split(',') if v.strip()]
        if ids:
            vehicles = vehicles.filter(pk__in=ids)
        start, end = _parse_date(q.get('from')), _parse_date(q.get('to'))
        vehicles = list(vehicles.order_by('name'))
        rows = {v.id: _Vehicle(v) for v in vehicles}

        fuel = FuelRecord.objects.filter(vehicle__in=vehicles)
        services = MaintenanceRecord.objects.filter(vehicle__in=vehicles)
        trips = Trip.objects.filter(vehicle__in=vehicles, ended_at__isnull=False)
        if start:
            fuel, services = fuel.filter(date__gte=start), services.filter(service_date__gte=start)
            trips = trips.filter(started_at__date__gte=start)
        if end:
            fuel, services = fuel.filter(date__lte=end), services.filter(service_date__lte=end)
            trips = trips.filter(started_at__date__lte=end)

        # The database does the adding up: one row per vehicle and month, never one per record.
        def monthly(queryset, date_field, amount_field):
            return (queryset.annotate(m=TruncMonth(date_field)).values('vehicle_id', 'm')
                    .annotate(total=Sum(amount_field)))

        def readings(queryset):
            return (queryset.filter(odometer_km__isnull=False).values('vehicle_id')
                    .annotate(lo=Min('odometer_km'), hi=Max('odometer_km')))

        for r in monthly(fuel, 'date', 'total_cost'):
            row = rows[r['vehicle_id']]
            amount = _f(r['total'])
            row.fuel += amount
            row.months[_month(r['m'])]['fuel'] += amount
        for r in monthly(services, 'service_date', 'cost'):
            row = rows[r['vehicle_id']]
            amount = _f(r['total'])
            row.service += amount
            row.months[_month(r['m'])]['maintenance'] += amount
        for queryset in (fuel, services):
            for r in readings(queryset):
                rows[r['vehicle_id']].odometers += [r['lo'], r['hi']]
        for r in (trips.annotate(m=TruncMonth('started_at')).values('vehicle_id', 'm')
                  .annotate(km=Sum('distance_km'), n=Count('id'))):
            row = rows[r['vehicle_id']]
            km = _f(r['km'])
            row.trips += r['n']
            row.trip_km += km
            month = row.months[_month(r['m'])]
            month['distance_km'] += km
            month['trips'] += r['n']

        results = [row.result() for row in rows.values()]
        ranked = sorted((r for r in results if r['comparable'] and r['cost_per_km'] is not None),
                        key=lambda r: r['cost_per_km'])
        for position, r in enumerate(ranked, start=1):
            r['rank'] = position
        for r in results:
            r.setdefault('rank', None)
        cheapest, dearest = (ranked[0], ranked[-1]) if ranked else (None, None)
        comparison = None
        if cheapest and len(ranked) > 1:
            comparison = {
                'cheapest_id': cheapest['id'], 'cheapest_name': cheapest['name'],
                'cheapest_cost_per_km': cheapest['cost_per_km'],
                'dearest_id': dearest['id'], 'dearest_name': dearest['name'],
                'dearest_cost_per_km': dearest['cost_per_km'],
                'saving_per_100km': round((dearest['cost_per_km'] - cheapest['cost_per_km']) * 100, 2),
            }
        elif cheapest:
            comparison = {'cheapest_id': cheapest['id'], 'cheapest_name': cheapest['name'],
                          'cheapest_cost_per_km': cheapest['cost_per_km']}
        return Response({
            'filters': {'from': start.isoformat() if start else None, 'to': end.isoformat() if end else None},
            'min_compare_km': MIN_COMPARE_KM,
            'vehicles': sorted(results, key=lambda r: (r['rank'] is None, r['rank'] or 0, r['name'] or '')),
            'comparison': comparison,
        })


class FuelAnomaliesView(APIView):
    permission_classes = [WorkspacePermission]

    def permission_for_action(self):
        return 'fuel.view'

    def get(self, request):
        q = request.query_params
        _, vehicles = vehicles_visible_to_request(request)
        ids = [v.strip() for v in (q.get('vehicle') or '').split(',') if v.strip()]
        if ids:
            vehicles = vehicles.filter(pk__in=ids)
        try:
            days = max(1, min(int(q.get('days') or 90), 3650))
        except ValueError:
            days = 90
        since = (timezone.now() - timedelta(days=days)).date()
        found = []
        for vehicle in vehicles:
            records, trips = load_for_vehicle(vehicle)
            found += [a for a in detect_for_vehicle(vehicle, records, trips) if a['date'] >= since.isoformat()]
        found.sort(key=lambda a: (a['date'], a['severity'] == 'high'), reverse=True)
        return Response({'days': days, 'count': len(found), 'anomalies': found})
