"""Fuel anomaly detection (an ESTIMATE): a refill far above what the distance driven can explain.

Not every refill is a full tank and the app does not need to know which are, so this cuts the fuel
logged against the distance logged on trips of every kind (GPS, odometer, manual) for the vehicle:

  logged   litres bought over a window that ends at the refill being checked
  driven   km of the vehicle's trips over the same window
  allowed  tank capacity + driven x usual consumption x tolerance
           (the tank can have gone from empty to full inside the window, so its capacity is
           allowed on top of what the distance burns)

A refill is flagged when logged > allowed. The window is the shortest stretch of history that
covers MIN_WINDOW_RANGES tank-ranges (3), so a single big refill after a long gap is not flagged just
because the tank was low. "Usual" is the vehicle's own record (once it has OWN_MIN_KM of history),
otherwise the manufacturer's rating with a looser tolerance. Two simpler checks run too:
over_capacity (litres that do not fit in the tank) and volume_high (far above its usual refill).
Anyone who does not log all their trips will see false alarms; every message says it is an estimate.
"""
from bisect import bisect_right
from statistics import median

OWN_TOLERANCE = 1.2
RATED_TOLERANCE = 1.5
SEVERE_EXTRA = 0.4          # logged beyond tolerance + this much is "high"
MIN_WINDOW_RANGES = 3       # window must cover this many tank-ranges of driving
DEFAULT_RANGE_KM = 500.0    # tank range when the tank size is unknown
DEFAULT_CONSUMPTION = 9.0   # L/100km assumed for sizing the window when no rating is known
OWN_MIN_KM = 1000.0         # own history needed before it replaces the rated figure
OWN_MIN_REFILLS = 3
VOLUME_RATIO = 1.6
MIN_HISTORY_FILLS = 4
CAPACITY_SLACK = 1.05


def _f(value):
    return float(value) if value is not None else None


def _order_key(r):
    return (r.date, r.purchased_at or r.created_at)


def detect_for_vehicle(vehicle, records, trips=()):
    """Anomaly dicts for a vehicle's FuelRecords (any order), oldest first.

    `trips` is an iterable of (date, km) for the vehicle's finished trips.
    """
    records = sorted(records, key=_order_key)
    capacity = _f(vehicle.tank_capacity_liters) or 0.0
    rated = _f(vehicle.combined_fuel_consumption_l_100km) or 0.0

    trip_days = sorted((d, float(km or 0)) for d, km in trips)
    days = [d for d, _ in trip_days]
    cumulative = []
    running = 0.0
    for _, km in trip_days:
        running += km
        cumulative.append(running)

    def cum_km(day):  # km of trips on or before `day`
        i = bisect_right(days, day)
        return cumulative[i - 1] if i else 0.0

    litres = [_f(r.quantity_liters) or 0.0 for r in records]
    prefix = [0.0]
    for amount in litres:
        prefix.append(prefix[-1] + amount)
    cum = [cum_km(r.date) for r in records]  # non-decreasing, records are in date order

    found = []
    volumes = []
    for i, r in enumerate(records):
        amount = litres[i]
        issues = []

        if capacity and amount > capacity * CAPACITY_SLACK:
            issues.append({
                'code': 'over_capacity', 'severity': 'high',
                'message': f'{amount:g} L is more than the {capacity:g} L tank can hold. Check the amount, or a refill for a can.',
            })

        if i >= 1:
            # The window ends at this refill and starts at the latest earlier refill j that leaves at
            # least min_km of trips in between. min_km comes from the tank and the rated figure only,
            # so it does not move with the thing being measured.
            tank_range = capacity / (rated or DEFAULT_CONSUMPTION) * 100 if capacity else DEFAULT_RANGE_KM
            min_km = max(100.0, MIN_WINDOW_RANGES * tank_range)
            j = bisect_right(cum, cum[i] - min_km, 0, i) - 1
            if j >= 0:
                # Usual consumption: the vehicle's own record before the window (so a leak inside
                # the window cannot raise its own yardstick), else the manufacturer's rating.
                baseline, tolerance, basis = None, RATED_TOLERANCE, 'its rated'
                history_km = cum[j] - cum[0]
                if j >= OWN_MIN_REFILLS and history_km >= OWN_MIN_KM:
                    baseline = (prefix[j + 1] - prefix[1]) / history_km * 100
                    tolerance, basis = OWN_TOLERANCE, 'its usual'
                elif rated:
                    baseline = rated
                if baseline:
                    driven = cum[i] - cum[j]
                    logged = prefix[i + 1] - prefix[j + 1]  # refills after j up to and including i
                    expected = driven * baseline / 100
                    if logged > capacity + expected * tolerance:
                        high = logged > capacity + expected * (tolerance + SEVERE_EXTRA)
                        issues.append({
                            'code': 'consumption_high', 'severity': 'high' if high else 'medium',
                            'estimate': True,
                            'message': (
                                f'Estimate: {logged:.0f} L logged over {driven:.0f} km of trips '
                                f'(about {logged / driven * 100:.1f} L/100km) against {basis} {baseline:.1f}'
                                f'{f", with a {capacity:g} L tank" if capacity else ""}. '
                                'Could be a leak, fuel theft or a missed log, or trips that were not recorded.'
                            ),
                            'logged_liters': round(logged, 1), 'distance_km': round(driven, 1),
                            'est_l_per_100km': round(logged / driven * 100, 2), 'usual_l_per_100km': round(baseline, 2),
                        })

        if not issues and len(volumes) >= MIN_HISTORY_FILLS:
            usual = median(volumes)
            if usual > 0 and amount > usual * VOLUME_RATIO:
                issues.append({
                    'code': 'volume_high', 'severity': 'medium',
                    'message': f'{amount:g} L is {amount / usual:.1f}x the usual refill of about {usual:.0f} L.',
                })
        volumes.append(amount)

        for issue in issues:
            found.append({
                'record_id': str(r.id), 'vehicle_id': str(vehicle.id),
                'vehicle': vehicle.name or vehicle.license_plate,
                'date': r.date.isoformat(), 'liters': amount,
                'total_cost': _f(r.total_cost), 'odometer_km': r.odometer_km, **issue,
            })
    return found


_RECORD_FIELDS = ('id', 'date', 'purchased_at', 'created_at', 'quantity_liters', 'total_cost', 'odometer_km')


def load_for_vehicle(vehicle):
    """(records, trips) for detect_for_vehicle, fetching only the columns it needs."""
    from django.utils import timezone

    from trips.models import Trip

    from .models import FuelRecord

    records = list(FuelRecord.objects.filter(vehicle=vehicle).only(*_RECORD_FIELDS))
    trips = [
        (timezone.localtime(started).date(), km)
        for started, km in Trip.objects.filter(vehicle=vehicle, ended_at__isnull=False)
        .values_list('started_at', 'distance_km').iterator()
    ]
    return records, trips


def anomalies_for_record(record):
    """Anomalies raised by exactly this refill (used when it is saved)."""
    records, trips = load_for_vehicle(record.vehicle)
    return [a for a in detect_for_vehicle(record.vehicle, records, trips) if a['record_id'] == str(record.id)]
