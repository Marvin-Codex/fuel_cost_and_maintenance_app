from django.db.models.signals import post_delete, post_save, pre_delete
from django.dispatch import receiver

from fuel.models import FuelRecord

from . import fuel_model
from .models import Trip


@receiver(post_save, sender=Trip)
def trip_saved(sender, instance, **kwargs):
    if instance.ended_at and instance.distance_km:
        fuel_model.refresh_trip_estimates(instance)


@receiver(post_save, sender=FuelRecord)
def refill_saved(sender, instance, **kwargs):
    if instance.trip_id and instance.trip and instance.trip.ended_at:
        fuel_model.refresh_trip_estimates(instance.trip)
    fuel_model.refresh_vehicle_trips_after(instance.vehicle, fuel_model.purchase_time(instance))


@receiver(pre_delete, sender=FuelRecord)
def refill_removing(sender, instance, **kwargs):
    instance._vehicle_for_refresh = instance.vehicle
    instance._time_for_refresh = fuel_model.purchase_time(instance)


@receiver(post_delete, sender=FuelRecord)
def refill_deleted(sender, instance, **kwargs):
    vehicle = getattr(instance, '_vehicle_for_refresh', None)
    if vehicle is not None:
        fuel_model.refresh_vehicle_trips_after(vehicle, instance._time_for_refresh)
