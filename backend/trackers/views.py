import hashlib
import secrets
from datetime import datetime, timedelta, timezone as dt_timezone

from django.db.models import Q
from django.utils import timezone
from django.utils.dateparse import parse_datetime
from rest_framework import serializers, status
from rest_framework.exceptions import NotFound, PermissionDenied, ValidationError
from rest_framework.permissions import AllowAny, BasePermission
from rest_framework.response import Response
from rest_framework.throttling import ScopedRateThrottle
from rest_framework.views import APIView

from access.drf import WorkspacePermission
from vehicles.resource_scoping import vehicles_visible_to_request

from .authentication import GatewayAuth, TrackerIngestAuthentication, tracker_for_token
from .ingest import store_positions
from .models import Tracker, TrackerPosition
from .serializers import PositionBatchSerializer, PositionSerializer

ONLINE_WINDOW = timedelta(minutes=10)
MOVING_KMH = 3
HISTORY_MAX = 5000


def tracker_state(tracker, now=None):
    """offline (not heard from lately) / moving / idle."""
    now = now or timezone.now()
    if tracker.last_seen_at is None or now - tracker.last_seen_at > ONLINE_WINDOW:
        return 'offline'
    return 'moving' if (tracker.last_speed_kmh or 0) >= MOVING_KMH else 'idle'


def tracker_json(tracker, now=None):
    return {
        'id': str(tracker.id),
        'name': tracker.name,
        'identifier': tracker.identifier,
        'protocol': tracker.protocol,
        'vehicle': str(tracker.vehicle_id) if tracker.vehicle_id else None,
        'vehicle_name': tracker.vehicle.name if tracker.vehicle_id else None,
        'vehicle_plate': tracker.vehicle.license_plate if tracker.vehicle_id else None,
        'created_at': tracker.created_at,
        'revoked_at': tracker.revoked_at,
        'last_seen_at': tracker.last_seen_at,
        'state': tracker_state(tracker, now),
        'last': None if tracker.last_observed_at is None else {
            'latitude': tracker.last_latitude,
            'longitude': tracker.last_longitude,
            'speed_kmh': tracker.last_speed_kmh,
            'heading': tracker.last_heading,
            'ignition': tracker.last_ignition,
            'battery_v': tracker.last_battery_v,
            'odometer_m': tracker.last_odometer_m,
            'observed_at': tracker.last_observed_at,
        },
    }


def _visible_vehicle(request, vehicle_id):
    try:
        parsed = serializers.UUIDField().run_validation(vehicle_id)
    except ValidationError as error:
        raise ValidationError({'vehicle': error.detail}) from error
    _, vehicles = vehicles_visible_to_request(request)
    vehicle = vehicles.filter(pk=parsed).first()
    if vehicle is None:
        raise PermissionDenied('You cannot use this vehicle.')
    return vehicle


def _visible_trackers(request):
    """Workspace trackers; a vehicle-scoped member only sees trackers on vehicles they can see."""
    _, vehicles = vehicles_visible_to_request(request)
    return Tracker.objects.filter(workspace=request.workspace, revoked_at__isnull=True).select_related(
        'vehicle').filter(vehicle__in=vehicles)


# ---- management (signed-in users) ---------------------------------------------------------

def one_device_per_kind(vehicle, kind):
    """A vehicle can carry one GPS tracker AND one OBD/telemetry gateway, but not two of a kind.
    That keeps devices tied to the vehicle count: revoke the old one to fit a replacement."""
    from telemetry.models import TelemetryDevice

    model = Tracker if kind == 'tracker' else TelemetryDevice
    if model.objects.filter(vehicle=vehicle, revoked_at__isnull=True).exists():
        label = 'GPS tracker' if kind == 'tracker' else 'OBD gateway'
        raise ValidationError({'vehicle': f'This vehicle already has a {label}. Revoke it first to fit another.'})


class TrackerListView(APIView):
    permission_classes = [WorkspacePermission]
    permission_map = {'get': 'analytics.view', 'post': 'telemetry.manage'}

    def get(self, request):
        _, vehicles = vehicles_visible_to_request(request)
        qs = Tracker.objects.filter(workspace=request.workspace, revoked_at__isnull=True).select_related('vehicle')
        visible = Q(vehicle__in=vehicles)
        # A tracker not yet fitted to a vehicle has nothing to scope by: only people who can
        # manage trackers see it.
        if request.access.can('telemetry.manage'):
            visible |= Q(vehicle__isnull=True)
        now = timezone.now()
        return Response([tracker_json(t, now) for t in qs.filter(visible)])

    def post(self, request):
        name = serializers.CharField(max_length=100).run_validation(request.data.get('name', '')).strip()
        if not name:
            raise ValidationError({'name': 'Enter a name for the tracker.'})
        identifier = serializers.CharField(max_length=64).run_validation(
            request.data.get('identifier', '')).strip()
        if len(identifier) < 4:
            raise ValidationError({'identifier': 'Enter the tracker IMEI or serial number.'})
        protocol = serializers.CharField(max_length=30, allow_blank=True, required=False).run_validation(
            request.data.get('protocol', '')).strip().lower()
        if not request.data.get('vehicle'):
            raise ValidationError({'vehicle': 'Choose the vehicle this device is fitted to.'})
        vehicle = _visible_vehicle(request, request.data.get('vehicle'))
        one_device_per_kind(vehicle, 'tracker')
        if Tracker.objects.filter(identifier=identifier).exists():
            raise ValidationError({'identifier': 'This tracker is already registered.'})
        token = secrets.token_urlsafe(32)
        tracker = Tracker.objects.create(
            workspace=request.workspace, vehicle=vehicle, created_by=request.user, name=name,
            identifier=identifier, protocol=protocol,
            token_digest=hashlib.sha256(token.encode('utf-8')).hexdigest(),
        )
        return Response({'tracker': tracker_json(tracker), 'token': token}, status=status.HTTP_201_CREATED)


class TrackerDetailView(APIView):
    permission_classes = [WorkspacePermission]
    permission_map = {'patch': 'telemetry.manage'}

    def patch(self, request, tracker_id):
        tracker = Tracker.objects.filter(
            pk=tracker_id, workspace=request.workspace, revoked_at__isnull=True).first()
        if tracker is None:
            raise NotFound('Tracker not found.')
        changed = []
        if 'name' in request.data:
            name = serializers.CharField(max_length=100).run_validation(request.data['name']).strip()
            if not name:
                raise ValidationError({'name': 'Enter a name for the tracker.'})
            tracker.name = name
            changed.append('name')
        if 'vehicle' in request.data:
            if not request.data['vehicle']:
                raise ValidationError({'vehicle': 'A device must stay on a vehicle. Move it to another vehicle, or revoke it.'})
            vehicle = _visible_vehicle(request, request.data['vehicle'])
            if vehicle.pk != tracker.vehicle_id:
                one_device_per_kind(vehicle, 'tracker')
            tracker.vehicle = vehicle
            changed.append('vehicle')
        if changed:
            tracker.save(update_fields=changed)
        return Response(tracker_json(tracker))


class TrackerRevokeView(APIView):
    permission_classes = [WorkspacePermission]
    permission_map = {'post': 'telemetry.manage'}

    def post(self, request, tracker_id):
        tracker = Tracker.objects.filter(
            pk=tracker_id, workspace=request.workspace, revoked_at__isnull=True).first()
        if tracker is None:
            raise NotFound('Tracker not found.')
        tracker.revoked_at = timezone.now()
        tracker.save(update_fields=['revoked_at'])
        return Response(status=status.HTTP_204_NO_CONTENT)


class FleetView(APIView):
    """Latest position of every tracker the caller can see: the remote-monitoring map."""

    permission_classes = [WorkspacePermission]
    permission_map = {'get': 'analytics.view'}

    def get(self, request):
        now = timezone.now()
        trackers = _visible_trackers(request).filter(last_observed_at__isnull=False)
        return Response([tracker_json(t, now) for t in trackers])


class HistoryView(APIView):
    """Positions of one vehicle between `from` and `to` (default: last 24 h), oldest first."""

    permission_classes = [WorkspacePermission]
    permission_map = {'get': 'analytics.view'}

    def get(self, request):
        vehicle = _visible_vehicle(request, request.query_params.get('vehicle'))
        now = timezone.now()
        end = _parse_time(request.query_params.get('to'), 'to') or now
        start = _parse_time(request.query_params.get('from'), 'from') or end - timedelta(hours=24)
        if start >= end:
            raise ValidationError({'from': 'from must be before to.'})
        if end - start > timedelta(days=31):
            raise ValidationError({'from': 'Choose a range of 31 days or less.'})
        try:
            limit = min(int(request.query_params.get('limit', HISTORY_MAX)), HISTORY_MAX)
        except ValueError as error:
            raise ValidationError({'limit': 'limit must be a number.'}) from error
        qs = TrackerPosition.objects.filter(vehicle=vehicle, observed_at__gte=start, observed_at__lte=end)
        total = qs.count()
        rows = list(qs.order_by('observed_at')[:limit])
        return Response({
            'count': len(rows), 'total': total, 'truncated': total > len(rows),
            'positions': [
                {
                    'latitude': r.latitude, 'longitude': r.longitude, 'speed_kmh': r.speed_kmh,
                    'heading': r.heading, 'ignition': r.ignition, 'observed_at': r.observed_at,
                }
                for r in rows
            ],
        })


def _parse_time(raw, name):
    if not raw:
        return None
    value = parse_datetime(raw)
    if value is None:
        raise ValidationError({name: 'Use an ISO 8601 date and time.'})
    if timezone.is_naive(value):
        value = timezone.make_aware(value, dt_timezone.utc)
    return value


# ---- ingest (gateway or device) ------------------------------------------------------------

class IngestPermission(BasePermission):
    def has_permission(self, request, view):
        return isinstance(request.auth, (GatewayAuth, Tracker))


class TrackerIngestView(APIView):
    """POST /trackers/ingest/ {identifier?, positions: [...]}: the protocol-neutral contract."""

    authentication_classes = [TrackerIngestAuthentication]
    permission_classes = [IngestPermission]
    throttle_classes = [ScopedRateThrottle]
    throttle_scope = 'tracker_ingest'

    def post(self, request):
        auth = request.auth
        if isinstance(auth, Tracker):
            tracker = auth  # a device can only ever write for itself
        else:
            identifier = str(request.data.get('identifier', '')).strip()
            tracker = Tracker.objects.select_related('vehicle').filter(
                identifier=identifier, revoked_at__isnull=True).first() if identifier else None
            if tracker is None:
                # 404 tells the gateway to drop the connection / stop acking this device.
                raise NotFound('Unknown or revoked tracker.')
        serializer = PositionBatchSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)
        accepted, duplicates = store_positions(tracker, serializer.validated_data['positions'])
        return Response({'accepted': accepted, 'duplicates': duplicates})


class OsmAndIngestView(APIView):
    """GET /trackers/osmand/?id=&token=&lat=&lon=&timestamp=&speed=&bearing=...

    The de-facto "simple HTTP" tracking protocol (OsmAnd, Traccar Client, many trackers).
    Speed is in knots there. `token` is the tracker's registration token.
    """

    authentication_classes = []
    permission_classes = [AllowAny]
    throttle_classes = [ScopedRateThrottle]
    throttle_scope = 'tracker_ingest'

    def get(self, request):
        return self._handle(request, request.query_params)

    def post(self, request):
        return self._handle(request, request.query_params or request.data)

    def _handle(self, request, params):
        tracker = tracker_for_token(str(params.get('token', '')))
        if tracker is None or str(params.get('id', '')).strip() != tracker.identifier:
            raise NotFound('Unknown or revoked tracker.')

        def num(key):
            try:
                return float(params[key]) if params.get(key) not in (None, '') else None
            except (TypeError, ValueError):
                raise ValidationError({key: 'Must be a number.'})

        stamp = params.get('timestamp')
        if stamp in (None, ''):
            observed = timezone.now()
        elif str(stamp).isdigit():
            seconds = int(stamp)
            if seconds > 10_000_000_000:  # milliseconds
                seconds //= 1000
            observed = datetime.fromtimestamp(seconds, tz=dt_timezone.utc)
        else:
            observed = _parse_time(str(stamp), 'timestamp')
        knots = num('speed')
        body = {
            'latitude': num('lat'), 'longitude': num('lon'), 'observed_at': observed,
            'speed_kmh': None if knots is None else round(knots * 1.852, 1),
            'heading': num('bearing') if num('bearing') is not None else num('heading'),
            'altitude_m': num('altitude'), 'hdop': num('hdop'), 'battery_v': None,
        }
        body = {k: v for k, v in body.items() if v is not None}
        if body.get('heading') is not None:
            body['heading'] %= 360
        serializer = PositionSerializer(data=body)
        serializer.is_valid(raise_exception=True)
        store_positions(tracker, [serializer.validated_data])
        return Response({'status': 'ok'})
