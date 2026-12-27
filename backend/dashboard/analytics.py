"""Analytics report: every total in one place, with filters, grouping and sorting.

GET /api/v1/dashboard/analytics/
  from, to         ISO dates (inclusive); default: all time
  vehicle          one or more vehicle ids, comma separated; default: every accessible vehicle
  fuel_type        limit fuel records (and trips of vehicles on that fuel) to one fuel type
  group_by         day | week | month | year | vehicle | fuel_type | service_type  (default month)
  sort             a metric key (e.g. total_expense, distance_km); default: the group label
  order            asc | desc (default asc for time groups, desc otherwise)
Needs analytics.view; the vehicle scope is the person's workspace scope.
"""
from collections import defaultdict
from datetime import date, datetime, timedelta
from decimal import Decimal

from django.utils import timezone
from rest_framework.response import Response
from rest_framework.views import APIView

from access.drf import WorkspacePermission
from fuel.models import FuelRecord
from maintenance.models import MaintenanceRecord
from trips.models import Trip
from vehicles.resource_scoping import vehicles_visible_to_request

GROUPS = {'day', 'week', 'month', 'year', 'vehicle', 'fuel_type', 'service_type'}
TIME_GROUPS = {'day', 'week', 'month', 'year'}
SORT_KEYS = {
    'label', 'total_expense', 'fuel_cost', 'maintenance_cost', 'fuel_liters', 'fuel_fill_ups',
    'maintenance_count', 'trip_count', 'distance_km', 'duration_seconds', 'avg_speed_kmh',
    'max_speed_kmh', 'cost_per_km',
}


def _f(value):
    return float(value) if value is not None else 0.0


def _parse_date(raw):
    try:
        return date.fromisoformat(raw) if raw else None
    except ValueError:
        return None


def _period_key(day, group_by):
    if group_by == 'day':
        return day.isoformat()
    if group_by == 'week':
        monday = day - timedelta(days=day.weekday())
        return monday.isoformat()
    if group_by == 'month':
        return f'{day.year}-{day.month:02d}'
    return str(day.year)


class _Bucket:
    def __init__(self, label):
        self.label = label
        self.fuel_cost = 0.0
        self.fuel_liters = 0.0
        self.fuel_fill_ups = 0
        self.maintenance_cost = 0.0
        self.maintenance_count = 0
        self.trip_count = 0
        self.distance_km = 0.0
        self.duration_seconds = 0.0
        self.timed_distance_km = 0.0  # distance of trips that also have a duration
        self.trip_fuel_liters = 0.0
        self.distance_with_fuel_km = 0.0
        self.max_speed_kmh = 0.0
        self.overspeed_events = 0
        self.hard_braking_events = 0
        self.idling_seconds = 0
        self.longest_trip_km = 0.0
        self.price_weight = 0.0  # sum(price * litres) for the weighted average price

    def add_fuel(self, r):
        self.fuel_cost += _f(r.total_cost)
        litres = _f(r.quantity_liters)
        self.fuel_liters += litres
        self.price_weight += _f(r.unit_price) * litres
        self.fuel_fill_ups += 1

    def add_service(self, r):
        self.maintenance_cost += _f(r.cost)
        self.maintenance_count += 1

    def add_trip(self, t):
        self.trip_count += 1
        km = _f(t.distance_km)
        self.distance_km += km
        self.longest_trip_km = max(self.longest_trip_km, km)
        if t.ended_at and t.started_at and km > 0:
            seconds = (t.ended_at - t.started_at).total_seconds()
            if seconds > 0:
                self.duration_seconds += seconds
                self.timed_distance_km += km
        if t.fuel_consumed_liters and km > 0:
            self.trip_fuel_liters += _f(t.fuel_consumed_liters)
            self.distance_with_fuel_km += km
        self.max_speed_kmh = max(self.max_speed_kmh, _f(t.max_speed_kmh))
        self.overspeed_events += t.overspeed_events or 0
        self.hard_braking_events += t.hard_braking_events or 0
        self.idling_seconds += t.excessive_idling_seconds or 0

    def metrics(self):
        expense = self.fuel_cost + self.maintenance_cost
        hours = self.duration_seconds / 3600
        return {
            'label': self.label,
            'total_expense': round(expense, 2),
            'fuel_cost': round(self.fuel_cost, 2),
            'maintenance_cost': round(self.maintenance_cost, 2),
            'fuel_liters': round(self.fuel_liters, 2),
            'fuel_fill_ups': self.fuel_fill_ups,
            'avg_fuel_price': round(self.price_weight / self.fuel_liters, 2) if self.fuel_liters else None,
            'maintenance_count': self.maintenance_count,
            'avg_service_cost': round(self.maintenance_cost / self.maintenance_count, 2) if self.maintenance_count else None,
            'trip_count': self.trip_count,
            'distance_km': round(self.distance_km, 2),
            'avg_trip_km': round(self.distance_km / self.trip_count, 2) if self.trip_count else None,
            'longest_trip_km': round(self.longest_trip_km, 2) or None,
            'duration_seconds': int(self.duration_seconds),
            'avg_trip_seconds': int(self.duration_seconds / self.trip_count) if self.trip_count and self.duration_seconds else None,
            'avg_speed_kmh': round(self.timed_distance_km / hours, 1) if hours > 0 else None,
            'max_speed_kmh': round(self.max_speed_kmh, 1) or None,
            'trip_fuel_liters': round(self.trip_fuel_liters, 2),
            'avg_consumption_l100': round(self.trip_fuel_liters / self.distance_with_fuel_km * 100, 2)
            if self.distance_with_fuel_km else None,
            'cost_per_km': round(expense / self.distance_km, 2) if self.distance_km else None,
            'fuel_cost_per_km': round(self.fuel_cost / self.distance_km, 2) if self.distance_km else None,
            'overspeed_events': self.overspeed_events,
            'hard_braking_events': self.hard_braking_events,
            'idling_seconds': self.idling_seconds,
        }


class AnalyticsReportView(APIView):
    permission_classes = [WorkspacePermission]

    def permission_for_action(self):
        return 'analytics.view'

    def get(self, request):
        data = self.build(request)
        return data if isinstance(data, Response) else Response(data)

    def build(self, request):
        """The report dict (shared with the PDF export), or an error Response."""
        q = request.query_params
        _, vehicles = vehicles_visible_to_request(request)
        ids = [v.strip() for v in (q.get('vehicle') or '').split(',') if v.strip()]
        if ids:
            try:
                vehicles = vehicles.filter(pk__in=ids)
            except Exception:
                return Response({'detail': 'Invalid vehicle id.'}, status=400)
        start, end = _parse_date(q.get('from')), _parse_date(q.get('to'))
        fuel_type = (q.get('fuel_type') or '').strip().lower()
        group_by = q.get('group_by') if q.get('group_by') in GROUPS else 'month'
        sort = q.get('sort') if q.get('sort') in SORT_KEYS else 'label'
        if q.get('order') in ('asc', 'desc'):
            order = q.get('order')
        else:  # time groups read oldest first; everything else, biggest first
            order = 'asc' if sort == 'label' else 'desc'
            if sort == 'label' and group_by not in TIME_GROUPS:
                order = 'asc'

        fuel = FuelRecord.objects.filter(vehicle__in=vehicles).select_related('vehicle')
        services = MaintenanceRecord.objects.filter(vehicle__in=vehicles).select_related('vehicle')
        trips = Trip.objects.filter(vehicle__in=vehicles, ended_at__isnull=False).select_related('vehicle')
        if not ids:  # trips in an unknown vehicle are the recorder's own, and only show when no vehicle is picked
            unknown = Trip.objects.filter(vehicle__isnull=True, owner=request.user, ended_at__isnull=False)
            trips = trips | unknown
        if start:
            fuel, services = fuel.filter(date__gte=start), services.filter(service_date__gte=start)
            trips = trips.filter(started_at__date__gte=start)
        if end:
            fuel, services = fuel.filter(date__lte=end), services.filter(service_date__lte=end)
            trips = trips.filter(started_at__date__lte=end)
        if fuel_type:
            fuel = fuel.filter(fuel_type=fuel_type)
            services = services.filter(vehicle__fuel_type=fuel_type)
            trips = trips.filter(vehicle__fuel_type=fuel_type)

        total = _Bucket('Total')
        groups = {}
        breakdown_fuel = defaultdict(lambda: _Bucket(''))
        breakdown_service = defaultdict(lambda: _Bucket(''))

        def bucket(label):
            if label not in groups:
                groups[label] = _Bucket(label)
            return groups[label]

        def label_for(day, vehicle, kind_value):
            if group_by in TIME_GROUPS:
                return _period_key(day, group_by)
            if group_by == 'vehicle':
                return (vehicle.name or str(vehicle.id)) if vehicle else 'Unknown vehicle'
            return kind_value or 'unknown'

        for r in fuel:
            total.add_fuel(r)
            bucket(label_for(r.date, r.vehicle, r.fuel_type)).add_fuel(r)
            breakdown_fuel[r.fuel_type].add_fuel(r)
        for r in services:
            total.add_service(r)
            # service_type grouping buckets by the service; fuel_type by the vehicle's fuel.
            kind = r.service_type if group_by == 'service_type' else r.vehicle.fuel_type
            bucket(label_for(r.service_date, r.vehicle, kind)).add_service(r)
            breakdown_service[r.service_type].add_service(r)
        for t in trips:
            total.add_trip(t)
            day = timezone.localtime(t.started_at).date()
            kind = (t.vehicle.fuel_type if t.vehicle else 'unknown') if group_by == 'fuel_type' else 'trips'
            if group_by == 'service_type':
                continue  # trips have no service type
            bucket(label_for(day, t.vehicle, kind)).add_trip(t)

        rows = [b.metrics() for b in groups.values()]
        present = [r for r in rows if r.get(sort) is not None]
        missing = [r for r in rows if r.get(sort) is None]
        present.sort(key=lambda r: str(r['label']) if sort == 'label' else r[sort], reverse=(order == 'desc'))
        rows = present + missing

        def share(buckets):
            items = [b.metrics() | {'label': k} for k, b in buckets.items()]
            return sorted(items, key=lambda m: m['total_expense'], reverse=True)

        return {
            'filters': {
                'from': start.isoformat() if start else None,
                'to': end.isoformat() if end else None,
                'vehicles': [str(v.id) for v in vehicles] if ids else 'all',
                'fuel_type': fuel_type or None,
                'group_by': group_by, 'sort': sort, 'order': order,
            },
            'vehicles': [
                {'id': str(v.id), 'name': v.name, 'fuel_type': v.fuel_type, 'license_plate': v.license_plate}
                for v in vehicles.order_by('name')
            ],
            'totals': total.metrics(),
            'groups': rows,
            'fuel_by_type': share(breakdown_fuel),
            'service_by_type': share(breakdown_service),
        }
