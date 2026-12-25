"""Vehicle odometer tracking.

`odometer_km` is always the best current figure. It moves in two ways:
  * a person reads the dashboard (`record_reading`): exact, may correct the estimate up or down, and teaches
    `distance_factor` how far the trip distances we add up drift from the truth;
  * a trip finishes with no reading (`add_estimated_distance`): its distance (scaled by the factor) is added.
Service reminders compare `odometer_km` with each reminder's due reading, so it has to keep moving.
"""
from decimal import Decimal

from django.db import transaction
from django.utils import timezone

from .models import Vehicle

MIN_ESTIMATE_FOR_LEARNING_KM = 20
FACTOR_MIN, FACTOR_MAX = Decimal('0.8'), Decimal('1.25')


def record_reading(vehicle, reading):
    """Store a real dashboard reading. Returns a summary dict, or None if it is below the last real reading."""
    if reading is None:
        return None
    with transaction.atomic():
        v = Vehicle.objects.select_for_update().get(pk=getattr(vehicle, 'pk', vehicle))
        if reading < v.odometer_confirmed_km:
            return None
        estimated_since = v.odometer_km - v.odometer_confirmed_km
        actual_since = reading - v.odometer_confirmed_km
        factor = v.distance_factor
        if estimated_since >= MIN_ESTIMATE_FOR_LEARNING_KM:
            ratio = min(max(Decimal(actual_since) / Decimal(estimated_since), FACTOR_MIN), FACTOR_MAX)
            factor = (v.distance_factor / 2 + ratio / 2).quantize(Decimal('0.0001'))
        summary = {
            'previous_km': v.odometer_km, 'reading_km': reading, 'drift_km': reading - v.odometer_km,
            'was_estimate': v.odometer_km > v.odometer_confirmed_km,
        }
        Vehicle.objects.filter(pk=v.pk).update(
            odometer_km=reading, odometer_confirmed_km=reading, distance_factor=factor,
            odometer_updated_at=timezone.now(), updated_at=timezone.now())
        return summary


def advance_odometer(vehicle, reading):
    """A reading from a dated record (fuel, service). Only ever moves the odometer forward, so a
    back-dated record cannot pull it down."""
    if reading is None:
        return
    current = Vehicle.objects.filter(pk=getattr(vehicle, 'pk', vehicle)).values_list('odometer_km', flat=True).first()
    if current is not None and reading > current:
        record_reading(vehicle, reading)


def add_estimated_distance(vehicle, distance_km):
    """A trip finished without any reading: add its distance, scaled by what past readings taught us."""
    if not distance_km or float(distance_km) <= 0:
        return 0
    with transaction.atomic():
        v = Vehicle.objects.select_for_update().get(pk=getattr(vehicle, 'pk', vehicle))
        added = int(round(float(distance_km) * float(v.distance_factor)))
        if added > 0:
            Vehicle.objects.filter(pk=v.pk).update(
                odometer_km=v.odometer_km + added, odometer_updated_at=timezone.now(), updated_at=timezone.now())
        return added
