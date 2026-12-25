from decimal import ROUND_HALF_UP, Decimal

from django.utils import timezone
from rest_framework import serializers

from vehicles.models import Vehicle
from vehicles.resource_api import VehicleScopedSerializerMixin
from trips.models import Trip
from vehicles.scoping import vehicles_for

from .models import FuelPrice, FuelRecord


class FuelRecordSerializer(VehicleScopedSerializerMixin, serializers.ModelSerializer):
    date = serializers.DateField(required=False)
    purchased_at = serializers.DateTimeField(required=False, allow_null=True)
    # Optional on input: the exact total paid. Without it the total is litres x unit price.
    total_cost = serializers.DecimalField(
        max_digits=14, decimal_places=2, required=False, min_value=0
    )
    unit_price = serializers.DecimalField(
        max_digits=12, decimal_places=2, required=False, min_value=0
    )
    odometer_km = serializers.IntegerField(required=False, allow_null=True, min_value=0)
    trip = serializers.PrimaryKeyRelatedField(queryset=Trip.objects.all(), required=False, allow_null=True)
    # Offline apps know a trip only by the client id they gave it.
    trip_client_id = serializers.UUIDField(write_only=True, required=False, allow_null=True)

    class Meta:
        model = FuelRecord
        fields = [
            'id', 'vehicle', 'date', 'purchased_at', 'odometer_km', 'quantity_liters',
            'unit_price', 'total_cost', 'fuel_type', 'station', 'notes',
            'receipt_reference', 'is_full_tank', 'trip', 'trip_client_id', 'client_id', 'created_at',
            'updated_at',
        ]
        read_only_fields = ['id', 'created_at', 'updated_at']

    def validate(self, attrs):
        attrs = self._resolve_trip(attrs)
        attrs = self._resolve_price_and_total(attrs)
        return self._validate_record(attrs)

    def _resolve_trip(self, attrs):
        request = self.context.get('request')
        client_trip = attrs.pop('trip_client_id', None)
        if client_trip and not attrs.get('trip') and request:
            attrs['trip'] = Trip.objects.filter(owner=request.user, client_id=client_trip).first()
        trip = attrs.get('trip')
        if trip is not None:
            vehicle = attrs.get('vehicle', getattr(self.instance, 'vehicle', None))
            if vehicle is not None and trip.vehicle_id != vehicle.pk:
                raise serializers.ValidationError({'trip': 'That trip belongs to a different vehicle.'})
            if request and not vehicles_for(request.access).filter(pk=trip.vehicle_id).exists():
                raise serializers.ValidationError({'trip': 'Trip not found.'})
        return attrs

    def _resolve_price_and_total(self, attrs):
        """Accept a unit price, a total, or both; keep the total the person typed."""
        quantity = attrs.get('quantity_liters', getattr(self.instance, 'quantity_liters', None))
        total = attrs.pop('total_cost', None)
        if self.instance is None and 'fuel_type' not in attrs and attrs.get('vehicle'):
            attrs['fuel_type'] = attrs['vehicle'].fuel_type  # the vehicle's own fuel
        if total is not None:
            if 'unit_price' not in attrs:
                if not quantity:
                    raise serializers.ValidationError({'quantity_liters': 'Enter the litres.'})
                attrs['unit_price'] = (Decimal(total) / Decimal(quantity)).quantize(
                    Decimal('0.01'), rounding=ROUND_HALF_UP
                )
            attrs['_explicit_total'] = total
        elif self.instance is None and 'unit_price' not in attrs:
            # Fall back to the price the person had set for this fuel type at that time.
            vehicle = attrs.get('vehicle')
            request = self.context.get('request')
            fuel_type = attrs.get('fuel_type') or getattr(vehicle, 'fuel_type', None)
            known = FuelPrice.price_at(
                request.user, fuel_type, attrs.get('purchased_at')
            ) if request and fuel_type else None
            if known is not None:
                attrs['unit_price'] = known
                return attrs
            raise serializers.ValidationError({
                'unit_price': 'Enter the unit price or the total cost.'
            })
        return attrs

    def _apply_explicit_total(self, instance, explicit):
        # The model recomputes the total from litres x price; re-save with the typed total.
        if explicit is not None:
            instance._explicit_total = explicit
            instance.save()
        return instance

    def create(self, validated_data):
        explicit = validated_data.pop('_explicit_total', None)
        return self._apply_explicit_total(super().create(validated_data), explicit)

    def update(self, instance, validated_data):
        explicit = validated_data.pop('_explicit_total', None)
        return self._apply_explicit_total(super().update(instance, validated_data), explicit)

    def _validate_record(self, attrs):
        vehicle = attrs.get('vehicle', getattr(self.instance, 'vehicle', None))
        purchased_at = attrs.get(
            'purchased_at', getattr(self.instance, 'purchased_at', None)
        )
        purchase_date = attrs.get('date', getattr(self.instance, 'date', None))
        if purchased_at is not None:
            timestamp_date = timezone.localtime(purchased_at).date()
            if 'date' in attrs and purchase_date != timestamp_date:
                raise serializers.ValidationError({
                    'date': 'Purchase date must match the supplied purchase timestamp.'
                })
            purchase_date = timestamp_date
            attrs['date'] = purchase_date
        elif purchase_date is None and self.instance is None:
            raise serializers.ValidationError({
                'purchased_at': 'Enter the purchase date and time.'
            })
        odometer = attrs.get(
            'odometer_km', getattr(self.instance, 'odometer_km', None)
        )
        if vehicle is None or purchase_date is None or odometer is None:
            return attrs
        records = FuelRecord.objects.filter(
            vehicle=vehicle, odometer_km__isnull=False
        ).exclude(
            pk=getattr(self.instance, 'pk', None)
        )
        previous = records.filter(date__lte=purchase_date).order_by(
            '-date', '-odometer_km'
        ).first()
        following = records.filter(date__gte=purchase_date).order_by(
            'date', 'odometer_km'
        ).first()
        if previous and odometer < previous.odometer_km:
            raise serializers.ValidationError({
                'odometer_km': 'Odometer cannot be lower than an earlier fuel record.'
            })
        if following and odometer > following.odometer_km:
            raise serializers.ValidationError({
                'odometer_km': 'Odometer cannot be higher than a later fuel record.'
            })

        vehicle_record = Vehicle.objects.filter(pk=vehicle.pk).first()
        if vehicle_record is None:
            raise serializers.ValidationError({'vehicle': 'Vehicle is unavailable.'})
        if (
            self.instance is None
            and purchase_date >= timezone.localdate()
            and odometer < vehicle_record.odometer_km
        ):
            raise serializers.ValidationError({
                'odometer_km': 'Odometer cannot be lower than the vehicle odometer.'
            })
        return attrs
