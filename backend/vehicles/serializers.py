from rest_framework import serializers

from preferences.models import UserPreference

from .models import Vehicle
from .odometer import record_reading
from .plan import read_only_vehicle_ids
from .scoping import vehicles_for


class VehicleScopedSerializerMixin:
    """Limits the `vehicle` dropdown to vehicles visible in this workspace."""

    def get_fields(self):
        fields = super().get_fields()
        request = self.context.get('request')
        if request is not None and 'vehicle' in fields and hasattr(request, 'access'):
            fields['vehicle'].queryset = vehicles_for(request.access)
        return fields


class VehicleSerializer(serializers.ModelSerializer):
    workspace = serializers.PrimaryKeyRelatedField(read_only=True)
    is_selected = serializers.SerializerMethodField()

    def __init__(self, *args, **kwargs):
        super().__init__(*args, **kwargs)
        request = self.context.get('request')
        self.active_vehicle_id = None
        if request and request.user.is_authenticated:
            self.active_vehicle_id = UserPreference.objects.filter(
                user=request.user
            ).values_list('active_vehicle_id', flat=True).first()
    plan_read_only = serializers.SerializerMethodField()
    photo_url = serializers.SerializerMethodField()
    photos = serializers.SerializerMethodField()

    def _vehicle_photos(self, vehicle):
        """{vehicle_id: [{'id', 'url', 'thumb_url'}, ...]} for the workspace, newest last."""
        request = self.context.get('request')
        cache = self.context.setdefault('_vehicle_photos', {})
        if vehicle.workspace_id not in cache:
            from gallery.models import Media
            from gallery.views import file_url
            ids = [str(i) for i in type(vehicle).objects.filter(
                workspace_id=vehicle.workspace_id).values_list('pk', flat=True)]
            out = {}
            rows = Media.objects.filter(
                purpose=Media.Purpose.VEHICLE, target_id__in=ids).order_by('created_at')
            for m in rows:
                out.setdefault(m.target_id, []).append({
                    'id': str(m.id), 'url': file_url(request, m.file),
                    'thumb_url': file_url(request, m.thumb),
                })
            cache[vehicle.workspace_id] = out
        return cache[vehicle.workspace_id].get(str(vehicle.pk), [])

    def get_photos(self, vehicle):
        return self._vehicle_photos(vehicle) if self.context.get('request') else []

    def get_photo_url(self, vehicle):
        photos = self.get_photos(vehicle)
        return photos[0]['url'] if photos else None

    def get_plan_read_only(self, vehicle):
        """True when the package allows fewer vehicles than are active: this one is view-only."""
        request = self.context.get('request')
        workspace = getattr(request, 'workspace', None)
        if workspace is None or not vehicle.is_active:
            return False
        cache = self.context.setdefault('_read_only_ids', {})
        if workspace.pk not in cache:
            cache[workspace.pk] = read_only_vehicle_ids(workspace)
        return str(vehicle.pk) in cache[workspace.pk]

    class Meta:
        model = Vehicle
        fields = [
            'id', 'owner', 'workspace', 'organization', 'assigned_drivers', 'name', 'make',
            'model', 'year', 'license_plate', 'vin', 'color', 'vehicle_type', 'body_type', 'doors', 'seats',
            'fuel_type', 'engine_capacity_cc', 'cylinders', 'transmission', 'drive_type',
            'power_hp', 'power_kw', 'torque_nm', 'top_speed_kmh', 'curb_weight_kg',
            'gross_weight_kg', 'tank_capacity_liters', 'combined_fuel_consumption_l_100km',
            'city_fuel_consumption_l_100km', 'highway_fuel_consumption_l_100km',
            'battery_capacity_kwh', 'electric_range_km',
            'odometer_km', 'odometer_confirmed_km', 'odometer_updated_at', 'odometer_is_estimated',
            'status', 'is_active', 'is_selected', 'plan_read_only', 'photo_url', 'photos', 'client_id', 'created_at',
            'updated_at',
        ]
        # owner/workspace are always set server-side from the authenticated
        # request (see VehicleViewSet.perform_create) — never from the client.
        read_only_fields = [
            'odometer_confirmed_km', 'odometer_updated_at',
            'id', 'owner', 'workspace', 'organization', 'assigned_drivers', 'created_at', 'updated_at'
        ]

    def validate_year(self, value):
        if value is not None and not (1900 <= value <= 2100):
            raise serializers.ValidationError('Year must be between 1900 and 2100.')
        return value

    def validate_odometer_km(self, value):
        if value < 0:
            raise serializers.ValidationError('Odometer cannot be negative.')
        if self.instance and value < self.instance.odometer_confirmed_km:
            raise serializers.ValidationError(
                'Odometer cannot be lower than the last reading you confirmed '
                f'({self.instance.odometer_confirmed_km} km).'
            )
        return value

    def validate_license_plate(self, value):
        value = value.strip().upper()
        request = self.context.get('request')
        if request and request.user.is_authenticated:
            duplicates = Vehicle.objects.filter(
                owner=request.user, license_plate__iexact=value
            )
            if self.instance:
                duplicates = duplicates.exclude(pk=self.instance.pk)
            if duplicates.exists():
                raise serializers.ValidationError(
                    'A vehicle with this registration number already exists.'
                )
        return value

    def validate(self, attrs):
        if self.instance is not None:
            requested_active = attrs.get('is_active', self.instance.is_active)
            requested_status = attrs.get('status', self.instance.status)
            if (
                requested_active != self.instance.is_active
                or (requested_status == 'inactive') != (self.instance.status == 'inactive')
            ):
                raise serializers.ValidationError(
                    'Use the deactivate or reactivate vehicle action to change vehicle status.'
                )
        capacity = attrs.get('engine_capacity_cc')
        if capacity is not None and capacity <= 0:
            raise serializers.ValidationError({
                'engine_capacity_cc': 'Engine capacity must be greater than zero.'
            })
        for field in ['power_hp', 'power_kw', 'torque_nm', 'top_speed_kmh',
                      'curb_weight_kg', 'gross_weight_kg', 'tank_capacity_liters',
                      'combined_fuel_consumption_l_100km', 'city_fuel_consumption_l_100km',
                      'highway_fuel_consumption_l_100km', 'battery_capacity_kwh']:
            val = attrs.get(field)
            if val is not None and val <= 0:
                raise serializers.ValidationError({
                    field: f'{field} must be greater than zero.'
                })
        if 'status' in self.initial_data and 'status' in attrs:
            attrs['is_active'] = attrs['status'] in {'active', 'simulation'}
        elif 'is_active' in self.initial_data and 'is_active' in attrs:
            attrs['status'] = 'active' if attrs['is_active'] else 'inactive'
        return attrs

    def get_is_selected(self, obj):
        return str(obj.pk) == str(self.active_vehicle_id)

    odometer_is_estimated = serializers.SerializerMethodField()

    def get_odometer_is_estimated(self, obj):
        return obj.odometer_km > obj.odometer_confirmed_km

    def update(self, instance, validated_data):
        reading = validated_data.pop('odometer_km', None)
        instance = super().update(instance, validated_data)
        if reading is not None and reading != instance.odometer_km:
            record_reading(instance, reading)
            instance.refresh_from_db()
        return instance

    def create(self, validated_data):
        if validated_data.get('odometer_km'):
            validated_data['odometer_confirmed_km'] = validated_data['odometer_km']
        if not validated_data.get('name'):
            name = ' '.join(
                part for part in (
                    validated_data.get('make', '').strip(),
                    validated_data.get('model', '').strip(),
                ) if part
            )
            validated_data['name'] = name or validated_data['license_plate']
        return super().create(validated_data)
