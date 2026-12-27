import hashlib
import secrets
from datetime import timedelta

from django.conf import settings
from django.db import transaction
from django.db.models import OuterRef, Subquery
from django.utils import timezone
from rest_framework import serializers, status
from rest_framework.exceptions import NotFound, PermissionDenied, ValidationError
from rest_framework.permissions import BasePermission, IsAuthenticated
from rest_framework.response import Response
from rest_framework.throttling import ScopedRateThrottle
from rest_framework.views import APIView

from access.drf import WorkspacePermission
from vehicles.resource_scoping import vehicles_visible_to_request

from .authentication import TelemetryDeviceTokenAuthentication
from .models import TelemetryDevice, TelemetryReading
from .serializers import TelemetryBatchSerializer, TelemetryReadingSerializer
from .signals import SIGNAL_DEFINITIONS


def _vehicle_for_request(request, vehicle_id):
    if not vehicle_id:
        raise ValidationError({'vehicle': 'Select a vehicle.'})
    try:
        parsed_id = serializers.UUIDField().run_validation(vehicle_id)
    except ValidationError as error:
        raise ValidationError({'vehicle': error.detail}) from error
    _, vehicles = vehicles_visible_to_request(request)
    vehicle = vehicles.filter(pk=parsed_id).first()
    if vehicle is None:
        raise PermissionDenied('You cannot access telemetry for this vehicle.')
    return vehicle


class TelemetryDeviceView(APIView):
    permission_classes = [WorkspacePermission]
    permission_map = {'get': 'analytics.view', 'post': 'telemetry.manage'}

    def get(self, request):
        vehicle = _vehicle_for_request(request, request.query_params.get('vehicle'))
        devices = TelemetryDevice.objects.filter(
            workspace=request.workspace, vehicle=vehicle
        ).order_by('-created_at')
        return Response([
            {
                'id': str(device.id),
                'name': device.name,
                'created_at': device.created_at,
                'last_seen_at': device.last_seen_at,
                'revoked_at': device.revoked_at,
            }
            for device in devices
        ])

    def post(self, request):
        vehicle = _vehicle_for_request(request, request.data.get('vehicle'))
        name = serializers.CharField(max_length=100).run_validation(
            request.data.get('name', 'Vehicle gateway')
        ).strip()
        if not name:
            raise ValidationError({'name': 'Enter a device name.'})
        from trackers.views import one_device_per_kind

        one_device_per_kind(vehicle, 'obd')
        token = secrets.token_urlsafe(32)
        device = TelemetryDevice.objects.create(
            vehicle=vehicle,
            workspace=request.workspace,
            created_by=request.user,
            name=name,
            token_digest=hashlib.sha256(token.encode('utf-8')).hexdigest(),
        )
        return Response(
            {
                'device': {
                    'id': str(device.id),
                    'name': device.name,
                    'created_at': device.created_at,
                    'last_seen_at': device.last_seen_at,
                },
                'token': token,
                'authorization_scheme': 'Telemetry',
            },
            status=status.HTTP_201_CREATED,
        )


class TelemetryDeviceRevokeView(APIView):
    permission_classes = [WorkspacePermission]
    permission_map = {'post': 'telemetry.manage'}

    def post(self, request, device_id):
        _, vehicles = vehicles_visible_to_request(request)
        device = TelemetryDevice.objects.filter(
            pk=device_id,
            workspace=request.workspace,
            vehicle__in=vehicles,
            revoked_at__isnull=True,
        ).first()
        if device is None:
            raise NotFound('Active telemetry device not found.')
        device.revoked_at = timezone.now()
        device.save(update_fields=['revoked_at'])
        return Response(status=status.HTTP_204_NO_CONTENT)


class TelemetryReadPermission(BasePermission):
    def has_permission(self, request, view):
        device = request.auth
        return isinstance(device, TelemetryDevice) and device.revoked_at is None


class TelemetryIngestView(APIView):
    authentication_classes = [TelemetryDeviceTokenAuthentication]
    permission_classes = [IsAuthenticated, TelemetryReadPermission]
    throttle_classes = [ScopedRateThrottle]
    throttle_scope = 'telemetry_ingest'

    @transaction.atomic
    def post(self, request):
        serializer = TelemetryBatchSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)
        device = request.auth
        samples = serializer.validated_data['readings']
        event_ids = [sample['event_id'] for sample in samples]
        if len(event_ids) != len(set(event_ids)):
            raise ValidationError({'readings': 'Each event_id must be unique in a batch.'})
        TelemetryReading.objects.bulk_create(
            [
                TelemetryReading(
                    device=device,
                    vehicle=device.vehicle,
                    event_id=sample['event_id'],
                    code=sample['code'],
                    value=sample['value'],
                    observed_at=sample['observed_at'],
                )
                for sample in samples
            ],
            ignore_conflicts=True,
        )
        device.last_seen_at = timezone.now()
        device.save(update_fields=['last_seen_at'])
        return Response(
            {'accepted': len(samples)}, status=status.HTTP_202_ACCEPTED
        )


class TelemetryLatestView(APIView):
    permission_classes = [WorkspacePermission]
    permission_map = {'get': 'analytics.view'}

    def get(self, request):
        vehicle = _vehicle_for_request(request, request.query_params.get('vehicle'))
        latest_reading = TelemetryReading.objects.filter(
            vehicle=OuterRef('vehicle'), code=OuterRef('code')
        ).order_by('-observed_at', '-id').values('id')[:1]
        readings = TelemetryReading.objects.filter(
            vehicle=vehicle, id=Subquery(latest_reading)
        ).order_by('code')
        device = TelemetryDevice.objects.filter(
            workspace=request.workspace, vehicle=vehicle, revoked_at__isnull=True
        ).order_by('-last_seen_at', '-created_at').first()
        freshness_seconds = getattr(settings, 'TELEMETRY_STALE_AFTER_SECONDS', 45)
        online = bool(
            device
            and device.last_seen_at
            and timezone.now() - device.last_seen_at
            <= timedelta(seconds=freshness_seconds)
        )
        return Response(
            {
                'vehicle': str(vehicle.pk),
                'connection_status': (
                    'online'
                    if online
                    else 'awaiting_data'
                    if device and device.last_seen_at is None
                    else 'disconnected'
                    if device
                    else 'not_paired'
                ),
                'freshness_seconds': freshness_seconds,
                'supported_signals': [
                    {'code': code, **definition}
                    for code, definition in SIGNAL_DEFINITIONS.items()
                ],
                'device': None if device is None else {
                    'id': str(device.pk),
                    'name': device.name,
                    'last_seen_at': device.last_seen_at,
                },
                'readings': [
                    {
                        **reading_data,
                        'stale': timezone.now() - reading.observed_at
                        > timedelta(seconds=freshness_seconds),
                    }
                    for reading, reading_data in zip(
                        readings,
                        TelemetryReadingSerializer(readings, many=True).data,
                    )
                ],
            }
        )


class TelemetryHistoryView(APIView):
    permission_classes = [WorkspacePermission]
    permission_map = {'get': 'analytics.view'}

    def get(self, request):
        vehicle = _vehicle_for_request(request, request.query_params.get('vehicle'))
        now = timezone.now()
        since = self._date_query(request.query_params.get('since'), 'since')
        until = self._date_query(request.query_params.get('until'), 'until')
        since = since or now - timedelta(hours=1)
        until = until or now
        if since > until:
            raise ValidationError({'until': 'Must be on or after since.'})
        queryset = TelemetryReading.objects.filter(
            vehicle=vehicle, observed_at__gte=since, observed_at__lte=until
        )
        code = request.query_params.get('code')
        if code:
            code = serializers.ChoiceField(
                choices=tuple(SIGNAL_DEFINITIONS)
            ).run_validation(code)
            queryset = queryset.filter(code=code)
        limit = serializers.IntegerField(min_value=1, max_value=1000, default=500).run_validation(
            request.query_params.get('limit', 500)
        )
        rows = queryset.order_by('-observed_at', '-id')[:limit]
        return Response({
            'vehicle': str(vehicle.pk),
            'since': since,
            'until': until,
            'results': TelemetryReadingSerializer(rows, many=True).data,
        })

    @staticmethod
    def _date_query(value, field):
        if value is None:
            return None
        try:
            return serializers.DateTimeField().run_validation(value)
        except ValidationError as error:
            raise ValidationError({field: error.detail}) from error