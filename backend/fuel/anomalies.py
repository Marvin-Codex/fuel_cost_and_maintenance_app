"""Fuel anomaly detection: a refill far above the vehicle's usual consumption.

Per vehicle, refills are replayed oldest first. A refill is flagged when:
  consumption_high  the litres burnt since the previous full tank (full tank to full tank, both with an
                    odometer) work out to well above this vehicle's usual l/100km (median of its earlier
                    intervals; the manufacturer's rating when there is not enough history yet);
  volume_high       the refill is far larger than the vehicle's usual refill;
  over_capacity     the litres do not fit in the tank.
A leak, theft or a refill that was never logged all show up as the first of these.
"""
from decimal import Decimal
from statistics import median

HIGH_RATIO = 1.35          # above 135 % of usual consumption is suspicious
SEVERE_RATIO = 1.7
RATED_RATIO = 1.6          # vs the rating alone, which is looser than a vehicle's own history
VOLUME_RATIO = 1.6
MIN_HISTORY_INTERVALS = 3
MIN_HISTORY_FILLS = 4
CAPACITY_SLACK = 1.05


def _f(value):
    return float(value) if value is not None else None


def _order_key(r):
    return (r.date, r.odometer_km if r.odometer_km is not None else -1, r.purchased_at or r.created_at)


def detect_for_vehicle(vehicle, records):
    """Anomaly dicts for `records` (a vehicle's FuelRecords, any order), oldest first."""
    records = sorted(records, key=_order_key)
    capacity = _f(vehicle.tank_capacity_liters)
    rated = _f(vehicle.combined_fuel_consumption_l_100km)
    found = []
    intervals = []       # l/100km of earlier full-to-full intervals
    volumes = []         # earlier refill sizes
    anchor = None        # previous full-tank record with an odometer
    litres_since = 0.0   # litres added since the anchor, excluding the anchor itself

    for r in records:
        litres = _f(r.quantity_liters) or 0.0
        issues = []

        if capacity and litres > capacity * CAPACITY_SLACK:
            issues.append({
                'code': 'over_capacity', 'severity': 'high',
                'message': f'{litres:g} L is more than the {capacity:g} L tank can hold. Check the amount, or a refill for a can.',
            })

        litres_since += litres
        if r.is_full_tank and r.odometer_km is not None:
            if anchor is not None and r.odometer_km > anchor.odometer_km:
                km = r.odometer_km - anchor.odometer_km
                l100 = litres_since / km * 100
                if len(intervals) >= MIN_HISTORY_INTERVALS:
                    usual, limit, basis = median(intervals), HIGH_RATIO, 'its usual'
                elif rated:
                    usual, limit, basis = rated, RATED_RATIO, 'its rated'
                else:
                    usual = None
                if usual and l100 > usual * limit:
                    ratio = l100 / usual
                    issues.append({
                        'code': 'consumption_high',
                        'severity': 'high' if ratio >= _severe_ratio(basis) else 'medium',
                        'message': (
                            f'{l100:.1f} L/100km over the last {km} km, {ratio:.1f}x {basis} {usual:.1f}. '
                            'Could be a leak, fuel theft or a missed log.'
                        ),
                        'l_per_100km': round(l100, 2), 'usual_l_per_100km': round(usual, 2), 'distance_km': km,
                    })
                intervals.append(l100)
            anchor, litres_since = r, 0.0
        elif r.is_full_tank:
            # A full tank without an odometer breaks the chain: later intervals cannot start here.
            anchor, litres_since = None, 0.0

        if not issues and len(volumes) >= MIN_HISTORY_FILLS:
            usual = median(volumes)
            if usual > 0 and litres > usual * VOLUME_RATIO:
                issues.append({
                    'code': 'volume_high', 'severity': 'medium',
                    'message': f'{litres:g} L is {litres / usual:.1f}x the usual refill of about {usual:.0f} L.',
                })
        volumes.append(litres)
        for issue in issues:
            found.append({
                'record_id': str(r.id), 'vehicle_id': str(vehicle.id),
                'vehicle': vehicle.name or vehicle.license_plate,
                'date': r.date.isoformat(), 'liters': litres,
                'total_cost': _f(r.total_cost), 'odometer_km': r.odometer_km, **issue,
            })
    return found


def _severe_ratio(basis):
    return SEVERE_RATIO if basis == 'its usual' else SEVERE_RATIO + 0.2


def anomalies_for_record(record):
    """Anomalies raised by exactly this refill (used when it is saved)."""
    from .models import FuelRecord

    siblings = FuelRecord.objects.filter(vehicle=record.vehicle, fuel_type=record.fuel_type)
    return [a for a in detect_for_vehicle(record.vehicle, siblings) if a['record_id'] == str(record.id)]
