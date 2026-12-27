"""Training data and an honesty check for the fuel model.

`trip_rows` flattens trips into one row each, with no names, plates, places or notes, only vehicle
specs and driving behaviour, so the file is safe to take into a notebook. `accuracy_report` asks
the question that decides whether a model is worth building: how close are the system's own
per-trip estimates to what the tank actually shows between two full fills?
"""
import csv
import io
from statistics import mean

from fuel.models import FuelRecord

from .fuel_model import purchase_time
from .models import Trip

COLUMNS = [
    'trip_id', 'vehicle_id', 'vehicle_known', 'started_at', 'start_hour', 'weekday', 'duration_s', 'distance_km',
    'avg_speed_kmh', 'max_speed_kmh', 'overspeed_events', 'hard_braking_events', 'idle_seconds',
    'start_odometer_km', 'make', 'model', 'year', 'fuel_type', 'engine_cc', 'cylinders',
    'transmission', 'body_type', 'curb_weight_kg', 'power_kw',
    'label_source', 'measured_fuel_l', 'measured_l100',
    'est_fuel_l', 'est_l100', 'est_basis', 'est_tank_start_l', 'est_tank_end_l', 'est_price_per_l',
    'refills_attached', 'refilled_l',
]


def _num(value, digits=3):
    return None if value is None else round(float(value), digits)


def _row(trip):
    vehicle = trip.vehicle  # None for a trip in an unknown vehicle
    attr = lambda name: getattr(vehicle, name, None) if vehicle else None  # noqa: E731
    duration = int((trip.ended_at - trip.started_at).total_seconds()) if trip.ended_at else None
    distance = _num(trip.distance_km, 2)
    hours = duration / 3600 if duration else None
    measured = _num(trip.fuel_consumed_liters)
    refills = list(trip.fuel_records.all())
    return {
        'trip_id': str(trip.id), 'vehicle_id': str(vehicle.id) if vehicle else None, 'vehicle_known': vehicle is not None,
        'started_at': trip.started_at.isoformat(), 'start_hour': trip.started_at.hour,
        'weekday': trip.started_at.weekday(), 'duration_s': duration, 'distance_km': distance,
        'avg_speed_kmh': round(distance / hours, 1) if distance and hours else None,
        'max_speed_kmh': _num(trip.max_speed_kmh, 1),
        'overspeed_events': trip.overspeed_events, 'hard_braking_events': trip.hard_braking_events,
        'idle_seconds': trip.excessive_idling_seconds, 'start_odometer_km': trip.start_odometer_km,
        'make': attr('make'), 'model': attr('model'), 'year': attr('year'), 'fuel_type': attr('fuel_type'),
        'engine_cc': attr('engine_capacity_cc'), 'cylinders': attr('cylinders'),
        'transmission': attr('transmission'), 'body_type': attr('body_type'),
        'curb_weight_kg': _num(attr('curb_weight_kg'), 0), 'power_kw': _num(attr('power_kw'), 1),
        'label_source': 'measured' if measured is not None else 'estimated',
        'measured_fuel_l': measured,
        'measured_l100': round(measured / distance * 100, 2) if measured is not None and distance else None,
        'est_fuel_l': _num(trip.est_fuel_used_liters), 'est_l100': _num(trip.est_consumption_l100, 2),
        'est_basis': trip.est_basis or None, 'est_tank_start_l': _num(trip.est_tank_start_liters, 2),
        'est_tank_end_l': _num(trip.est_tank_end_liters, 2), 'est_price_per_l': _num(trip.est_price_per_liter, 2),
        'refills_attached': len(refills), 'refilled_l': _num(sum((r.quantity_liters for r in refills), 0)),
    }


def trip_queryset():
    return (Trip.objects.filter(ended_at__isnull=False, distance_km__gt=0)
            .select_related('vehicle').prefetch_related('fuel_records').order_by('started_at'))


def trip_rows(queryset=None):
    return [_row(t) for t in (queryset if queryset is not None else trip_queryset())]


def trips_csv(queryset=None):
    out = io.StringIO()
    writer = csv.DictWriter(out, fieldnames=COLUMNS)
    writer.writeheader()
    writer.writerows(trip_rows(queryset))
    return out.getvalue()


def _intervals(vehicle):
    """Consecutive full-tank refills (with odometer) and the litres bought between them."""
    records = sorted(FuelRecord.objects.filter(vehicle=vehicle), key=purchase_time)
    full = [i for i, r in enumerate(records) if r.is_full_tank and r.odometer_km is not None]
    for a, b in zip(full, full[1:]):
        km = records[b].odometer_km - records[a].odometer_km
        if km <= 0:
            continue
        litres = float(sum((r.quantity_liters for r in records[a + 1:b + 1]), 0))
        yield purchase_time(records[a]), purchase_time(records[b]), km, litres


def accuracy_report():
    """Compare estimated fuel for the trips inside each full-tank interval with what the tank used."""
    rows, by_basis = [], {}
    for vehicle_id in Trip.objects.filter(vehicle__isnull=False).order_by().values_list('vehicle', flat=True).distinct():
        trips = list(Trip.objects.filter(vehicle_id=vehicle_id, ended_at__isnull=False, distance_km__gt=0,
                                         est_fuel_used_liters__isnull=False).order_by('started_at'))
        if not trips:
            continue
        for start, end, km, litres in _intervals(trips[0].vehicle):
            inside = [t for t in trips if start <= t.started_at <= end]
            trip_km = float(sum((t.distance_km for t in inside), 0))
            if not inside or trip_km <= 0 or litres <= 0:
                continue
            predicted = float(sum((t.est_fuel_used_liters for t in inside), 0)) / trip_km * 100
            actual = litres / km * 100
            error = (predicted - actual) / actual * 100
            basis = max({t.est_basis or 'unknown' for t in inside}, key=lambda b: sum(1 for t in inside if (t.est_basis or 'unknown') == b))
            by_basis.setdefault(basis, []).append(error)
            rows.append({'vehicle_id': str(vehicle_id), 'trips': len(inside), 'trip_km': round(trip_km, 1),
                         'interval_km': km, 'actual_l100': round(actual, 2), 'estimated_l100': round(predicted, 2),
                         'error_percent': round(error, 1), 'basis': basis})
    errors = [r['error_percent'] for r in rows]
    summary = {
        'intervals': len(rows),
        'mean_abs_error_percent': round(mean(abs(e) for e in errors), 1) if errors else None,
        'bias_percent': round(mean(errors), 1) if errors else None,
        'by_basis': {b: {'intervals': len(v), 'mean_abs_error_percent': round(mean(abs(e) for e in v), 1)}
                     for b, v in by_basis.items()},
    }
    total = Trip.objects.filter(ended_at__isnull=False, distance_km__gt=0).count()
    measured = Trip.objects.filter(ended_at__isnull=False, distance_km__gt=0, fuel_consumed_liters__isnull=False).count()
    summary['trips'] = {'total': total, 'with_measured_fuel': measured, 'estimated_only': total - measured}
    return {'summary': summary, 'intervals': rows}
