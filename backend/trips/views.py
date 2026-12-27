from datetime import timedelta

from django.db import transaction
from django.db.models import Avg, DurationField, ExpressionWrapper, F, Q, Sum
from django.utils import timezone
from rest_framework import serializers
from rest_framework.decorators import action
from rest_framework.exceptions import NotFound, PermissionDenied, ValidationError
from rest_framework.permissions import AllowAny
from rest_framework.response import Response
from rest_framework.throttling import ScopedRateThrottle
from rest_framework.views import APIView

from vehicles.resource_api import VehicleScopedViewSet
from vehicles.models import Vehicle
from vehicles.odometer import add_estimated_distance, record_reading
from vehicles.resource_scoping import vehicles_visible_to_request

from .models import Trip, GpsPoint, TripShare
from .serializers import TripSerializer, GpsPointSerializer
from .fuel_efficiency import trip_fuel
from .insights import driving_insights
from access.drf import require_permission
from access.services import check_limit
from .sharing import MAX_ACTIVE_PER_TRIP, MAX_HOURS, create_share, find_active, public_payload, share_url
from .track import track_stats


class TripViewSet(VehicleScopedViewSet):
    queryset = Trip.objects.all()
    serializer_class = TripSerializer
    resource_name = 'trip'

    def get_queryset(self):
        _, vehicles = vehicles_visible_to_request(self.request)
        # Trips in an unknown vehicle belong to the person who recorded them, and to nobody else.
        queryset = Trip.objects.filter(
            Q(vehicle__in=vehicles) | Q(vehicle__isnull=True, owner=self.request.user)
        )
        vehicle_id = self.request.query_params.get('vehicle')
        if vehicle_id == 'none':
            queryset = queryset.filter(vehicle__isnull=True)
        elif vehicle_id:
            queryset = queryset.filter(vehicle_id=vehicle_id)
        date_from = self.request.query_params.get('date_from')
        date_to = self.request.query_params.get('date_to')
        if date_from:
            try:
                date_from = serializers.DateField().run_validation(date_from)
            except ValidationError as exc:
                raise ValidationError({'date_from': exc.detail}) from exc
            queryset = queryset.filter(started_at__date__gte=date_from)
        if date_to:
            try:
                date_to = serializers.DateField().run_validation(date_to)
            except ValidationError as exc:
                raise ValidationError({'date_to': exc.detail}) from exc
            queryset = queryset.filter(started_at__date__lte=date_to)
        if date_from and date_to and date_from > date_to:
            raise ValidationError({
                'date_to': 'End date must be on or after the start date.'
            })
        return queryset

    def save_record(self, serializer):
        vehicle = serializer.validated_data.get('vehicle', getattr(serializer.instance, 'vehicle', None))
        if vehicle is None:
            # Someone assigned to specific vehicles may only record trips in those vehicles.
            if getattr(self.request.access, 'vehicle_scope', 'all') != 'all':
                raise PermissionDenied('You can only record trips in the vehicles assigned to you.')
            if serializer.instance is not None and serializer.instance.owner_id != self.request.user.id:
                raise PermissionDenied('You cannot change this trip.')
            serializer.save(owner=serializer.instance.owner if serializer.instance else self.request.user)
            return
        super().save_record(serializer)

    def perform_create(self, serializer):
        with transaction.atomic():
            super().perform_create(serializer)
            trip = serializer.instance
            if trip.ended_at is None or trip.vehicle_id is None:
                return
            vehicle = Vehicle.objects.select_for_update().get(pk=trip.vehicle_id)
            if trip.end_odometer_km is not None:
                if trip.end_odometer_km < vehicle.odometer_confirmed_km:
                    raise ValidationError({
                        'end_odometer_km': (
                            'Ending odometer cannot be lower than the last reading '
                            f'confirmed for this vehicle ({vehicle.odometer_confirmed_km} km).'
                        )
                    })
                # A start reading noted by the driver is a real reading too: calibrate on it first.
                noted_start = self.request.data.get('start_odometer_km')
                if trip.start_odometer_km is not None and str(noted_start) == str(trip.start_odometer_km):
                    record_reading(vehicle, trip.start_odometer_km)
                record_reading(vehicle, trip.end_odometer_km)
            else:
                # No reading: keep the vehicle's odometer moving by the distance driven.
                add_estimated_distance(vehicle, trip.distance_km)

    def perform_update(self, serializer):
        if serializer.instance.vehicle_id is None:
            return self.save_record(serializer)
        with transaction.atomic():
            vehicle_id = serializer.instance.vehicle_id
            vehicle = Vehicle.objects.select_for_update().get(pk=vehicle_id)
            end_reading = serializer.validated_data.get(
                'end_odometer_km', serializer.instance.end_odometer_km
            )
            ending_at = serializer.validated_data.get(
                'ended_at', serializer.instance.ended_at
            )
            if (
                serializer.instance.ended_at is None
                and ending_at is not None
                and end_reading is not None
                and end_reading < vehicle.odometer_confirmed_km
            ):
                raise ValidationError({
                    'end_odometer_km': (
                        'Ending odometer cannot be lower than the last reading '
                        f'confirmed for this vehicle ({vehicle.odometer_confirmed_km} km).'
                    )
                })
            super().perform_update(serializer)
            if serializer.instance.ended_at is not None and end_reading is not None:
                record_reading(vehicle, end_reading)

    @action(detail=False, methods=['get'])
    def summary(self, _request):
        queryset = self.get_queryset()
        today = timezone.localdate()
        week_start = today - timedelta(days=today.weekday())
        month_start = today.replace(day=1)
        completed = queryset.filter(ended_at__isnull=False)
        today_trips = completed.filter(started_at__date=today)
        week_trips = completed.filter(
            started_at__date__gte=week_start,
            started_at__date__lte=today,
        )
        month_trips = completed.filter(
            started_at__date__gte=month_start,
            started_at__date__lte=today,
        )

        def summarize(records):
            aggregates = records.aggregate(
                distance_km=Sum('distance_km'),
                duration=Sum(
                    ExpressionWrapper(
                        F('ended_at') - F('started_at'),
                        output_field=DurationField(),
                    )
                ),
                fuel_used_liters=Sum('fuel_consumed_liters'),
                fuel_cost=Sum('fuel_cost'),
            )
            return {
                'trip_count': records.count(),
                'distance_km': aggregates['distance_km'] or 0,
                'duration_seconds': int(aggregates['duration'].total_seconds())
                if aggregates['duration'] else 0,
                'fuel_used_liters': aggregates['fuel_used_liters'] or 0,
                'fuel_cost': aggregates['fuel_cost'] or 0,
            }

        most_fuel_used = completed.exclude(
            fuel_consumed_liters__isnull=True
        ).order_by('-fuel_consumed_liters', '-started_at').first()
        return Response({
            'today': summarize(today_trips),
            'this_week': summarize(week_trips),
            'this_month': summarize(month_trips),
            'totals': {
                'trip_count': completed.count(),
                'distance_km': completed.aggregate(
                    value=Sum('distance_km')
                )['value'] or 0,
                'fuel_cost': completed.aggregate(
                    value=Sum('fuel_cost')
                )['value'] or 0,
                'average_distance_km': completed.aggregate(
                    value=Avg('distance_km')
                )['value'] or 0,
            },
            'most_fuel_used': TripSerializer(
                most_fuel_used,
                context=self.get_serializer_context(),
            ).data if most_fuel_used else None,
        })

    def _can_see_fuel(self, trip):
        """Refill history is fuel data: only use it for people who may see this vehicle's fuel."""
        try:
            _, vehicles = vehicles_visible_to_request(self.request, 'fuel.view')
        except PermissionDenied:
            return False
        return trip.vehicle_id is not None and vehicles.filter(pk=trip.vehicle_id).exists()

    @staticmethod
    def _share_json(share):
        return {
            'id': str(share.id), 'created_at': share.created_at, 'expires_at': share.expires_at,
            'revoked': share.revoked_at is not None, 'active': share.is_active,
            'trim_ends': share.trim_ends, 'show_places': share.show_places, 'view_count': share.view_count,
        }

    @action(detail=True, methods=['get', 'post'], url_path='shares')
    def shares(self, request, pk=None):
        """List this trip's links, or make a new one. The link itself is shown once, at creation."""
        trip = self.get_object()
        if request.method == 'GET':
            return Response([self._share_json(s) for s in trip.shares.all()[:50]])
        require_permission(request, 'trips.share')
        try:
            hours = int(request.data.get('expires_in_hours', 24))
        except (TypeError, ValueError):
            raise ValidationError({'expires_in_hours': 'Enter a whole number of hours.'})
        if not 1 <= hours <= MAX_HOURS:
            raise ValidationError({'expires_in_hours': f'Choose between 1 hour and {MAX_HOURS // 24} days.'})
        if not trip.gps_points.exists():
            raise ValidationError({'detail': 'This trip has no recorded trail to share.'})
        if sum(1 for s in trip.shares.all() if s.is_active) >= MAX_ACTIVE_PER_TRIP:
            raise ValidationError({'detail': 'Too many active links for this trip. Revoke one first.'})
        check_limit(request.workspace, 'share_links')
        flag = lambda key, default: str(request.data.get(key, default)).lower() in ('1', 'true', 'yes')  # noqa: E731
        share, token = create_share(
            trip, request.user, hours, trim_ends=flag('trim_ends', True), show_places=flag('show_places', False))
        return Response({**self._share_json(share), 'url': share_url(token)}, status=201)

    @action(detail=True, methods=['delete'], url_path=r'shares/(?P<share_id>[0-9a-f-]{36})', url_name='revoke-share')
    def revoke_share(self, request, pk=None, share_id=None):
        trip = self.get_object()
        share = trip.shares.filter(pk=share_id).first()
        if share is None:
            raise NotFound('Link not found.')
        if share.revoked_at is None:
            share.revoked_at = timezone.now()
            share.save(update_fields=['revoked_at'])
        return Response(status=204)

    @action(detail=True, methods=['get'], url_path='fuel-status')
    def fuel_status(self, request, pk=None):
        """Refills attached to the trip, refills that could be attached, and what the system
        expects right now (fuel used for `distance_km` so far, cost, tank level)."""
        from datetime import timedelta
        from django.utils import timezone
        from fuel.models import FuelRecord
        from . import fuel_model
        trip = self.get_object()
        if trip.vehicle_id is None:
            return Response({'attached': [], 'attachable': [], 'estimate': None})
        can_predict = request.access.can('predictions.use')
        try:
            distance = float(request.query_params.get('distance_km') or trip.distance_km or 0)
        except ValueError:
            return Response({'detail': 'distance_km must be a number.'}, status=400)

        def row(r):
            return {'id': str(r.id), 'purchased_at': fuel_model.purchase_time(r), 'liters': float(r.quantity_liters),
                    'unit_price': float(r.unit_price), 'total_cost': float(r.total_cost), 'is_full_tank': r.is_full_tank}

        since = (trip.started_at or timezone.now()) - timedelta(days=3)
        candidates = FuelRecord.objects.filter(vehicle=trip.vehicle, trip__isnull=True, date__gte=since.date()).order_by('-date', '-created_at')[:10]
        return Response({
            'attached': [row(r) for r in trip.fuel_records.order_by('purchased_at', 'created_at')],
            'attachable': [row(r) for r in candidates],
            'estimate': fuel_model.estimate_live(trip, distance) if can_predict else None,
            'estimate_locked': not can_predict,
        })

    @action(detail=True, methods=['get'], url_path='track')
    def track(self, request, pk=None):
        """The recorded trail of a trip (every point, oldest first) with its statistics."""
        trip = self.get_object()
        rows = list(
            trip.gps_points.order_by('timestamp').values(
                'latitude', 'longitude', 'timestamp', 'speed_kmh', 'heading', 'altitude', 'odometer'
            )
        )
        points = [
            {
                'latitude': float(r['latitude']), 'longitude': float(r['longitude']),
                'timestamp': r['timestamp'],
                'speed_kmh': None if r['speed_kmh'] is None else float(r['speed_kmh']),
                'heading': None if r['heading'] is None else float(r['heading']),
                'altitude': None if r['altitude'] is None else float(r['altitude']),
                'odometer': r['odometer'],
            }
            for r in rows
        ]
        stats = track_stats(points)
        return Response({
            'trip': TripSerializer(trip, context=self.get_serializer_context()).data,
            'points': points,
            'stats': stats,
            'insights': driving_insights(points, stats['distance_km']),
            'fuel': trip_fuel(trip, stats['distance_km'], self._can_see_fuel(trip)),
        })

    @action(detail=True, methods=['post'], url_path='gps-points/batch')
    def gps_points_batch(self, request, pk=None):
        """Batch upload GPS points for a trip."""
        trip = self.get_object()
        points_data = request.data.get('points')
        if not isinstance(points_data, list):
            raise ValidationError({'points': 'Expected a list of GPS point objects under key "points".'})
        
        created_count = 0
        duplicates = 0
        errors = []
        # A client that retries after a dropped connection must not double the trail.
        seen = set(trip.gps_points.values_list('timestamp', flat=True))
        with transaction.atomic():
            for index, item in enumerate(points_data):
                if not isinstance(item, dict):
                    errors.append({'index': index, 'error': 'Invalid point format.'})
                    continue
                data = dict(item)
                data['trip'] = str(trip.id)
                data['vehicle'] = str(trip.vehicle_id) if trip.vehicle_id else None
                serializer = GpsPointSerializer(data=data)
                if serializer.is_valid():
                    stamp = serializer.validated_data.get('timestamp')
                    if stamp is not None and stamp in seen:
                        duplicates += 1
                        continue
                    serializer.save(trip=trip, vehicle=trip.vehicle)
                    if stamp is not None:
                        seen.add(stamp)
                    created_count += 1
                else:
                    errors.append({'index': index, 'errors': serializer.errors})
        
        if errors and created_count == 0 and duplicates == 0:
            return Response({'errors': errors}, status=400)
        return Response({
            'success': True,
            'created_count': created_count,
            'duplicate_count': duplicates,
            'errors': errors,
        }, status=201 if created_count > 0 else 200)


class SharedTripView(APIView):
    """Public, read-only view of one shared trip. A bad, expired or revoked link is a plain 404."""

    authentication_classes = []
    permission_classes = [AllowAny]
    throttle_classes = [ScopedRateThrottle]
    throttle_scope = 'shared_trip'

    def get(self, request, token):
        share = find_active(token)
        if share is None:
            raise NotFound('This link is no longer available.')
        rows = share.trip.gps_points.order_by('timestamp').values('latitude', 'longitude', 'timestamp', 'speed_kmh')
        points = [
            {'latitude': float(r['latitude']), 'longitude': float(r['longitude']), 'timestamp': r['timestamp'],
             'speed_kmh': None if r['speed_kmh'] is None else float(r['speed_kmh'])}
            for r in rows
        ]
        TripShare.objects.filter(pk=share.pk).update(view_count=F('view_count') + 1)
        response = Response(public_payload(share, points))
        response['Cache-Control'] = 'no-store'
        response['Referrer-Policy'] = 'no-referrer'
        response['X-Robots-Tag'] = 'noindex'
        return response
