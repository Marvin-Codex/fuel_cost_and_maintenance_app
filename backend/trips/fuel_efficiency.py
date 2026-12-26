"""Per-trip fuel efficiency: measured when the trip recorded its fuel, otherwise estimated from the
vehicle's own baseline (recent full-tank refills, else its other measured trips). Always labelled."""
from decimal import Decimal

REFILL_INTERVALS = 5
TRIP_SAMPLE = 20


def _refill_baseline(vehicle):
    from fuel.models import FuelRecord
    purchases = list(FuelRecord.objects.filter(vehicle=vehicle).order_by('date', 'purchased_at')[:200])
    full = [i for i, p in enumerate(purchases) if p.is_full_tank and p.odometer_km is not None]
    liters, km = Decimal('0'), 0
    for a, b in list(zip(full, full[1:]))[-REFILL_INTERVALS:]:
        distance = purchases[b].odometer_km - purchases[a].odometer_km
        if distance <= 0:
            continue
        liters += sum((p.quantity_liters for p in purchases[a + 1:b + 1]), Decimal('0'))
        km += distance
    return (float(liters) / km * 100, 'refills') if km > 0 and liters > 0 else None


def _trip_baseline(vehicle, exclude_trip):
    from .models import Trip
    rows = (Trip.objects.filter(vehicle=vehicle, fuel_consumed_liters__isnull=False, distance_km__gt=0)
            .exclude(pk=exclude_trip.pk).order_by('-started_at')[:TRIP_SAMPLE])
    liters = sum((float(t.fuel_consumed_liters) for t in rows), 0.0)
    km = sum((float(t.distance_km) for t in rows), 0.0)
    return (liters / km * 100, 'trips') if km > 0 and liters > 0 else None


def vehicle_baseline(vehicle, exclude_trip, include_refills):
    """(l_per_100km, 'refills'|'trips') or None."""
    return (include_refills and _refill_baseline(vehicle)) or _trip_baseline(vehicle, exclude_trip) or None


def trip_fuel(trip, gps_distance_km, include_refills):
    distance = float(trip.distance_km) if trip.distance_km else (gps_distance_km or 0.0)
    out = {
        'basis': None, 'distance_km': round(distance, 2) if distance else None,
        'liters': None, 'l_per_100km': None, 'km_per_l': None,
        'cost': None, 'price_per_liter': None,
        'baseline_l_per_100km': None, 'baseline_source': None, 'vs_baseline_percent': None,
    }
    baseline = vehicle_baseline(trip.vehicle, trip, include_refills) if trip.vehicle_id else None
    if baseline:
        out['baseline_l_per_100km'], out['baseline_source'] = round(baseline[0], 2), baseline[1]
    if distance < 0.2:
        return out
    if trip.fuel_consumed_liters is not None:
        out['basis'] = 'measured'
        liters = float(trip.fuel_consumed_liters)
    elif baseline:
        out['basis'] = 'estimated'
        liters = baseline[0] * distance / 100
    else:
        return out
    out['liters'] = round(liters, 2)
    out['l_per_100km'] = round(liters / distance * 100, 2)
    out['km_per_l'] = round(distance / liters, 2) if liters > 0 else None
    if trip.fuel_price_per_liter is not None:
        out['price_per_liter'] = float(trip.fuel_price_per_liter)
        out['cost'] = round(liters * out['price_per_liter'], 2)
    if baseline and out['basis'] == 'measured':
        out['vs_baseline_percent'] = round((out['l_per_100km'] / baseline[0] - 1) * 100, 1)
    return out
