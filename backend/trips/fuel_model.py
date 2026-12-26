"""Trip fuel estimates: fuel used from distance covered, trip cost, and tank level.

Refills can be attached to a trip (bought just before, or during it). From the vehicle's own
history the system learns litres per 100 km, then for each completed trip stores:
  fuel used = distance x consumption, cost = fuel used x price, and the tank level at the start
  and end (a full-tank refill is the anchor; later refills add, trips subtract).
Estimates are stored on the trip (est_* fields) and refreshed whenever the trip or its refills
change. Measured values the person typed are never overwritten.
"""
from datetime import datetime, time
from decimal import Decimal

from django.utils import timezone

from .fuel_efficiency import vehicle_baseline

DEFAULT_L100 = 10.0
Q2 = Decimal('0.01')
Q3 = Decimal('0.001')


def _d(value):
    return Decimal(str(value))


def purchase_time(record):
    if record.purchased_at:
        return record.purchased_at
    return timezone.make_aware(datetime.combine(record.date, time(12, 0)))


def consumption_rate(vehicle, trip=None):
    """(litres per 100 km, basis) from the vehicle's own history, else its spec, else a default."""
    from trips.models import Trip
    baseline = vehicle_baseline(vehicle, trip or Trip(vehicle=vehicle), True)
    if baseline:
        return baseline[0], baseline[1]
    spec = vehicle.combined_fuel_consumption_l_100km
    if spec:
        return float(spec), 'vehicle'
    return DEFAULT_L100, 'default'


def trip_consumption_liters(trip, rate):
    """Litres a completed trip used: measured if typed, else stored estimate, else rate x km."""
    if trip.fuel_consumed_liters is not None:
        return _d(trip.fuel_consumed_liters)
    if trip.est_fuel_used_liters is not None:
        return _d(trip.est_fuel_used_liters)
    if trip.distance_km:
        return (_d(trip.distance_km) * _d(rate) / 100).quantize(Q3)
    return Decimal('0')


def tank_level_at(vehicle, moment, exclude_trip=None, rate=None):
    """Estimated litres in the tank at `moment`, or None without a full-tank anchor and capacity."""
    from fuel.models import FuelRecord
    from trips.models import Trip
    if not vehicle.tank_capacity_liters:
        return None
    capacity = _d(vehicle.tank_capacity_liters)
    refills = [r for r in FuelRecord.objects.filter(vehicle=vehicle) if purchase_time(r) <= moment]
    anchors = [r for r in refills if r.is_full_tank]
    if not anchors:
        return None
    anchor = max(anchors, key=purchase_time)
    start = purchase_time(anchor)
    rate = rate if rate is not None else consumption_rate(vehicle)[0]
    events = [(purchase_time(r), 'refill', r) for r in refills if r.pk != anchor.pk and purchase_time(r) > start]
    trips = Trip.objects.filter(vehicle=vehicle, ended_at__isnull=False, ended_at__lte=moment, ended_at__gt=start)
    if exclude_trip is not None:
        trips = trips.exclude(pk=exclude_trip.pk)
    events += [(t.ended_at, 'trip', t) for t in trips]
    level = capacity
    for _, kind, obj in sorted(events, key=lambda e: e[0]):
        if kind == 'refill':
            level = min(capacity, level + _d(obj.quantity_liters))
        else:
            level = max(Decimal('0'), level - trip_consumption_liters(obj, rate))
    return level


def refill_price(trip):
    """Weighted price of the refills attached to the trip, if any."""
    rows = list(trip.fuel_records.all())
    litres = sum((_d(r.quantity_liters) for r in rows), Decimal('0'))
    if litres <= 0:
        return None
    return (sum((_d(r.unit_price) * _d(r.quantity_liters) for r in rows), Decimal('0')) / litres).quantize(Q2)


def price_for(trip):
    from fuel.models import FuelPrice, FuelRecord
    attached = refill_price(trip)
    if attached is not None:
        return attached
    if trip.fuel_price_per_liter:
        return _d(trip.fuel_price_per_liter)
    known = FuelPrice.price_at(trip.owner, trip.vehicle.fuel_type, trip.started_at)
    if known is not None:
        return _d(known)
    last = FuelRecord.objects.filter(vehicle=trip.vehicle).order_by('-date', '-created_at').first()
    return _d(last.unit_price) if last else None


def estimate_live(trip, distance_km):
    if trip.vehicle_id is None:  # an unknown vehicle: nothing about it is stored, so nothing is estimated
        return None
    """What the system expects right now for a trip still in progress (not stored)."""
    rate, basis = consumption_rate(trip.vehicle, trip)
    used = (_d(distance_km) * _d(rate) / 100).quantize(Q3)
    start = tank_level_at(trip.vehicle, trip.started_at, exclude_trip=trip, rate=rate)
    during = sum((_d(r.quantity_liters) for r in trip.fuel_records.all()
                  if purchase_time(r) >= trip.started_at), Decimal('0'))
    level = None
    if start is not None:
        level = max(Decimal('0'), min(_d(trip.vehicle.tank_capacity_liters), start + during - used))
    price = price_for(trip)
    return {
        'distance_km': float(distance_km), 'consumption_l100': round(rate, 2), 'basis': basis,
        'fuel_used_liters': float(used), 'price_per_liter': float(price) if price is not None else None,
        'fuel_cost': float((used * price).quantize(Q2)) if price is not None else None,
        'tank_start_liters': float(start) if start is not None else None,
        'tank_now_liters': float(level.quantize(Q2)) if level is not None else None,
        'refilled_liters': float(sum((_d(r.quantity_liters) for r in trip.fuel_records.all()), Decimal('0'))),
    }


def refresh_trip_estimates(trip):
    if trip.vehicle_id is None:  # an unknown vehicle: nothing about it is stored, so nothing is estimated
        return None
    """Recompute and store the estimates of a completed trip (queryset.update: no save side effects)."""
    from trips.models import Trip
    if trip.ended_at is None or not trip.distance_km:
        return None
    rate, basis = consumption_rate(trip.vehicle, trip)
    used = _d(trip.fuel_consumed_liters) if trip.fuel_consumed_liters is not None else (
        _d(trip.distance_km) * _d(rate) / 100).quantize(Q3)
    actual_rate = float(used) / float(trip.distance_km) * 100 if trip.distance_km else rate
    price = price_for(trip)
    start = tank_level_at(trip.vehicle, trip.started_at, exclude_trip=trip, rate=rate)
    refilled = sum((_d(r.quantity_liters) for r in trip.fuel_records.all()
                    if purchase_time(r) >= trip.started_at), Decimal('0'))
    end = None
    if start is not None:
        cap = _d(trip.vehicle.tank_capacity_liters)
        end = max(Decimal('0'), min(cap, start + refilled - used))
    fields = {
        'est_fuel_used_liters': used,
        'est_consumption_l100': Decimal(str(round(actual_rate, 2))),
        'est_price_per_liter': price,
        'est_fuel_cost': (used * price).quantize(Q2) if price is not None else None,
        'est_tank_start_liters': start.quantize(Q2) if start is not None else None,
        'est_tank_end_liters': end.quantize(Q2) if end is not None else None,
        'est_basis': 'measured' if trip.fuel_consumed_liters is not None else basis,
        'est_updated_at': timezone.now(),
    }
    Trip.objects.filter(pk=trip.pk).update(**fields)
    for k, v in fields.items():
        setattr(trip, k, v)
    return fields


def refresh_vehicle_trips_after(vehicle, moment, limit=50):
    """A refill changed: re-estimate trips that ended after it (their tank levels shift)."""
    from trips.models import Trip
    for trip in Trip.objects.filter(vehicle=vehicle, ended_at__isnull=False, ended_at__gte=moment).order_by('ended_at')[:limit]:
        refresh_trip_estimates(trip)
