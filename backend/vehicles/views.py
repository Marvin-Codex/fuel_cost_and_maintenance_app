from rest_framework import status, viewsets
from rest_framework.decorators import action
from rest_framework.exceptions import PermissionDenied, ValidationError
from rest_framework.response import Response

from preferences.models import UserPreference
from django.db import transaction

from access.drf import WorkspacePermission
from access.models import Workspace
from access.services import LimitExceeded, check_limit, get_limit, get_usage

from .models import Vehicle
from .odometer import record_reading
from .plan import ensure_writable
from .scoping import vehicles_for
from .serializers import VehicleSerializer


class VehicleViewSet(viewsets.ModelViewSet):
    serializer_class = VehicleSerializer
    permission_classes = [WorkspacePermission]
    permission_map = {
        'list': 'vehicles.view',
        'retrieve': 'vehicles.view',
        'create': 'vehicles.add',
        'update': 'vehicles.edit',
        'partial_update': 'vehicles.edit',
        'destroy': 'vehicles.delete',
        'deactivate': 'vehicles.delete',
        'reactivate': 'vehicles.edit',
        'activate': 'vehicles.view',
        'hard_delete': 'vehicles.delete',
        # Whoever may record trips may also tell us what the dashboard says.
        'odometer': 'trips.add',
    }

    def get_queryset(self):
        queryset = vehicles_for(self.request.access)
        action_can_include_inactive = self.action in {'deactivate', 'reactivate', 'hard_delete'}
        requested_inactive = self.request.query_params.get('include_inactive') == 'true'
        if action_can_include_inactive:
            return queryset
        if requested_inactive:
            if not (
                self.request.access.can('vehicles.delete')
                or self.request.access.can('vehicles.edit')
            ):
                raise PermissionDenied('You cannot manage inactive vehicles.')
            return queryset
        return queryset.filter(is_active=True)

    def check_object_permissions(self, request, obj):
        super().check_object_permissions(request, obj)
        # Editing a read-only vehicle is blocked; removing it (frees a slot) is not.
        if self.action in {'update', 'partial_update', 'odometer'} and request.method != 'GET':
            ensure_writable(obj)

    def perform_update(self, serializer):
        was_active = serializer.instance.is_active
        with transaction.atomic():
            if not was_active:
                # Flipping a deactivated vehicle back on through a normal edit takes a slot too.
                Workspace.objects.select_for_update().get(pk=self.request.workspace.pk)
            saved = serializer.save()
            if not was_active and saved.is_active and saved.workspace_id is not None:
                ws = self.request.workspace
                limit, used = get_limit(ws, 'vehicles'), get_usage(ws, 'vehicles')
                if limit is not None and used > limit:
                    raise LimitExceeded('vehicles', limit, used - 1)  # rolls the save back

    def create(self, request, *args, **kwargs):
        # A phone retrying a push must not create the vehicle twice: answer with the one it
        # already made (200) so the phone can learn the server's id.
        client_id = str(request.data.get('client_id') or '').strip()
        if client_id:
            existing = vehicles_for(request.access).filter(
                owner=request.user, client_id=client_id).first()
            if existing is not None:
                return Response(self.get_serializer(existing).data, status=status.HTTP_200_OK)
        return super().create(request, *args, **kwargs)

    def perform_create(self, serializer):
        ws = self.request.workspace
        with transaction.atomic():
            Workspace.objects.select_for_update().get(pk=ws.pk)  # serialise concurrent adds
            check_limit(ws, 'vehicles')
            serializer.save(owner=self.request.user, workspace=ws)

    @action(detail=True, methods=['get', 'post'], url_path='odometer')
    def odometer(self, request, pk=None):
        """GET the tracked odometer; POST {reading} to confirm what the dashboard shows."""
        vehicle = self.get_object()
        summary = None
        if request.method == 'POST':
            try:
                reading = int(request.data.get('reading'))
            except (TypeError, ValueError):
                raise ValidationError({'reading': 'Enter the odometer as a whole number.'})
            if not 0 <= reading <= 9_999_999:
                raise ValidationError({'reading': 'That odometer reading does not look right.'})
            summary = record_reading(vehicle, reading)
            if summary is None:
                raise ValidationError({'reading': (
                    f'That is lower than the last reading you confirmed ({vehicle.odometer_confirmed_km} km).')})
            vehicle.refresh_from_db()
        return Response({
            'odometer_km': vehicle.odometer_km,
            'confirmed_km': vehicle.odometer_confirmed_km,
            'is_estimated': vehicle.odometer_km > vehicle.odometer_confirmed_km,
            'updated_at': vehicle.odometer_updated_at,
            'calibration': summary,
        })

    def destroy(self, request, *args, **kwargs):
        vehicle = self.get_object()
        self._deactivate_vehicle(vehicle)
        return Response(status=status.HTTP_204_NO_CONTENT)

    def _deactivate_vehicle(self, vehicle):
        if vehicle.is_active or vehicle.status != 'inactive':
            vehicle.is_active = False
            # Keep the status in step with the legacy flag (the serializer maps the two).
            vehicle.status = 'inactive'
            vehicle.save(update_fields=['is_active', 'status', 'updated_at'])
        UserPreference.objects.filter(active_vehicle=vehicle).update(active_vehicle=None)

    @action(detail=True, methods=['post'])
    def deactivate(self, request, pk=None):
        vehicle = self.get_object()
        self._deactivate_vehicle(vehicle)
        return Response(self.get_serializer(vehicle).data)

    @action(detail=True, methods=['post'])
    def reactivate(self, request, pk=None):
        vehicle = self.get_object()
        if not vehicle.is_active or vehicle.status == 'inactive':
            with transaction.atomic():
                Workspace.objects.select_for_update().get(pk=request.workspace.pk)
                if vehicle.workspace_id is not None:
                    check_limit(request.workspace, 'vehicles')
            vehicle.is_active = True
            if vehicle.status == 'inactive':
                vehicle.status = 'active'
            vehicle.save(update_fields=['is_active', 'status', 'updated_at'])
        return Response(self.get_serializer(vehicle).data)

    @action(detail=True, methods=['post'])
    def hard_delete(self, request, pk=None):
        vehicle = self.get_object()
        confirm = str(request.data.get('confirm', '')).strip().casefold()
        identifiers = {
            identifier.strip().casefold()
            for identifier in (vehicle.license_plate, vehicle.name)
            if identifier and identifier.strip()
        }
        if not confirm or confirm not in identifiers:
            return Response(
                {
                    'detail': (
                        'Type the vehicle name or license plate exactly to '
                        'permanently delete it and all related records.'
                    )
                },
                status=status.HTTP_400_BAD_REQUEST,
            )
        with transaction.atomic():
            vehicle.fuel_records.all().delete()
            vehicle.trips.all().delete()
            vehicle.maintenance_records.all().delete()
            for relation_name in ('maintenance_reminders', 'service_reminders'):
                related_records = getattr(vehicle, relation_name, None)
                if related_records is not None:
                    related_records.all().delete()
            vehicle.delete()
        return Response(status=status.HTTP_204_NO_CONTENT)

    @action(detail=True, methods=['post'])
    def activate(self, request, pk=None):
        vehicle = self.get_object()
        UserPreference.objects.update_or_create(
            user=request.user,
            defaults={'active_vehicle': vehicle},
        )
        return Response(self.get_serializer(vehicle).data)

    def permission_for_action(self):
        """Lets WorkspacePermission derive the code when it probes the view."""
        action = getattr(self, 'action', '') or 'list'
        return self.permission_map.get(action, 'vehicles.view')
