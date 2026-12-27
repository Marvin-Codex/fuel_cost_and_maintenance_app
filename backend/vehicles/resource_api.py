from django.core.exceptions import ValidationError as DjangoValidationError
from django.db import transaction
from rest_framework.response import Response
from rest_framework import viewsets
from rest_framework.exceptions import PermissionDenied
from rest_framework.exceptions import ValidationError

from .odometer import advance_odometer
from access.drf import WorkspacePermission

from .resource_scoping import vehicles_visible_to_request
from .plan import ensure_writable
from .scoping import vehicles_for


class VehicleScopedSerializerMixin:
    def get_fields(self):
        fields = super().get_fields()
        request = self.context.get('request')
        if request and 'vehicle' in fields and hasattr(request, 'access'):
            fields['vehicle'].queryset = vehicles_for(request.access)
        return fields


class VehicleScopedViewSet(viewsets.ModelViewSet):
    """CRUD base for records that belong to a vehicle and its workspace."""

    permission_classes = [WorkspacePermission]
    resource_name = ''  # e.g. 'fuel' | 'trip' | 'maintenance'
    # Suffixes the spec catalog uses per action.
    action_suffix = {
        'list': 'view',
        'retrieve': 'view',
        'create': 'add',
        'update': 'edit',
        'partial_update': 'edit',
        'destroy': 'delete',
        'summary': 'view',
        'upcoming': 'view',
        'complete': 'edit',
        'dismiss': 'edit',
        'track': 'view',
        'gps_points_batch': 'add',
        'shares': 'edit',
        'revoke_share': 'edit',
    }
    # Resource name as it appears in the permission catalog.
    catalog_resource = ''

    def _catalog_resource(self):
        if self.catalog_resource:
            return self.catalog_resource
        # Legacy names: trip -> trips, fuel/maintenance already canonical.
        return {'trip': 'trips'}.get(self.resource_name, self.resource_name)

    def permission_for_action(self, action=None):
        action = action or getattr(self, 'action', '')
        suffix = self.action_suffix.get(action, 'view')
        return f'{self._catalog_resource()}.{suffix}'

    # Actions that stay possible on a read-only vehicle (they only remove or revoke things).
    read_only_exempt_actions = {'revoke_share'}

    def get_queryset(self):
        _, vehicles = vehicles_visible_to_request(self.request)
        return self.queryset.model.objects.filter(vehicle__in=vehicles)

    def check_object_permissions(self, request, obj):
        super().check_object_permissions(request, obj)
        if request.method not in ('GET', 'HEAD', 'OPTIONS') and self.action not in self.read_only_exempt_actions:
            ensure_writable(getattr(obj, 'vehicle', None))

    @transaction.atomic
    def save_record(self, serializer):
        _, vehicles = vehicles_visible_to_request(self.request)
        vehicle = serializer.validated_data.get(
            'vehicle', getattr(serializer.instance, 'vehicle', None)
        )
        if vehicle is None or not vehicles.filter(pk=vehicle.pk).exists():
            raise PermissionDenied('You cannot add records for this vehicle.')
        ensure_writable(vehicle)
        if serializer.instance is None and not vehicle.is_active:
            raise ValidationError({
                'vehicle': 'This vehicle is inactive and cannot receive new records.'
            })
        serializer.save(owner=self.request.user)
        reading = serializer.validated_data.get('odometer_km')
        if reading is not None:
            advance_odometer(vehicle, reading)

    def create(self, request, *args, **kwargs):
        # A phone that retries a push must not create the record twice.
        client_id = request.data.get('client_id')
        model = self.queryset.model
        if client_id and hasattr(model, 'client_id'):
            try:
                existing = self.get_queryset().filter(
                    owner=request.user, client_id=client_id
                ).first()
            except (DjangoValidationError, ValueError):
                existing = None
            if existing is not None:
                return Response(self.get_serializer(existing).data, status=200)
        return super().create(request, *args, **kwargs)

    def perform_create(self, serializer):
        self.save_record(serializer)

    def perform_update(self, serializer):
        self.save_record(serializer)
