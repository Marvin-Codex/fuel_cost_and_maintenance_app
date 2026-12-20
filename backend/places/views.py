from django.db import models
from django.utils import timezone
from rest_framework import mixins, status, viewsets
from rest_framework.decorators import action
from rest_framework.exceptions import ValidationError
from rest_framework.permissions import AllowAny, IsAuthenticated
from rest_framework.response import Response
from rest_framework.throttling import ScopedRateThrottle

from .geo import bounding_box, haversine_m
from . import moderation
from .models import AuditLog, Category, Flag, Place, Review, ReportVote, RoadReport
from .permissions import CommunityPermission, IsModerator
from .serializers import (
    AuditLogSerializer, CategorySerializer, FlagCreateSerializer, FlagSerializer,
    PlaceSerializer, ReviewSerializer, RoadReportSerializer,
)

DEFAULT_RADIUS_M = 5_000
MAX_RADIUS_M = 50_000
DEFAULT_LIMIT = 50
MAX_LIMIT = 100
DUPLICATE_RADIUS_M = 100


def _float_param(params, name, lo, hi):
    raw = params.get(name)
    try:
        value = float(raw)
    except (TypeError, ValueError):
        raise ValidationError({name: 'A number is required.'})
    if not lo <= value <= hi:
        raise ValidationError({name: f'Must be between {lo} and {hi}.'})
    return value


class ScopedThrottleMixin:
    """Reads and writes get separate throttle scopes (see REST_FRAMEWORK in settings)."""

    throttle_classes = [ScopedRateThrottle]

    def get_throttles(self):
        self.throttle_scope = 'places_read' if self.request.method in ('GET', 'HEAD', 'OPTIONS') else 'places_write'
        return super().get_throttles()


class CategoryViewSet(ScopedThrottleMixin, viewsets.ReadOnlyModelViewSet):
    queryset = Category.objects.filter(is_active=True)
    serializer_class = CategorySerializer
    permission_classes = [AllowAny]
    pagination_class = None
    lookup_field = 'slug'


class PlaceViewSet(
    ScopedThrottleMixin,
    mixins.ListModelMixin,
    mixins.RetrieveModelMixin,
    mixins.CreateModelMixin,
    mixins.UpdateModelMixin,
    mixins.DestroyModelMixin,
    viewsets.GenericViewSet,
):
    serializer_class = PlaceSerializer
    permission_classes = [CommunityPermission]
    http_method_names = ['get', 'post', 'patch', 'delete', 'head', 'options']

    # ---- queryset --------------------------------------------------------
    def _is_staff(self):
        u = self.request.user
        return bool(u.is_authenticated and (u.is_staff or u.is_superuser))

    def get_queryset(self):
        qs = Place.objects.select_related('category', 'created_by')
        user = self.request.user
        if self._is_staff():
            status_filter = self.request.query_params.get('status')
            return qs.filter(status=status_filter) if status_filter else qs
        if self.action == 'list' and self.request.query_params.get('mine') == 'true':
            return qs.filter(created_by=user) if user.is_authenticated else qs.none()
        visible = models.Q(status=Place.Status.APPROVED)
        if user.is_authenticated:
            visible |= models.Q(created_by=user, status=Place.Status.PENDING)
        return qs.filter(visible)

    def _context_with_my_reviews(self, places):
        ctx = self.get_serializer_context()
        user = self.request.user
        if user.is_authenticated and places:
            ctx['my_reviews'] = {
                r.place_id: {'id': str(r.id), 'rating': r.rating, 'text': r.text}
                for r in Review.objects.filter(user=user, place__in=[p.pk for p in places])
            }
        return ctx

    # ---- read ------------------------------------------------------------
    def list(self, request, *args, **kwargs):
        qs = self.filter_queryset(self.get_queryset())
        params = request.query_params

        slugs = [s for s in params.get('category', '').split(',') if s]
        if slugs:
            qs = qs.filter(category__slug__in=slugs)
        q = params.get('q', '').strip()
        if q:
            qs = qs.filter(models.Q(name__icontains=q) | models.Q(address_text__icontains=q))

        if 'lat' in params or 'lng' in params:
            return self._nearby(qs, params)

        page = self.paginate_queryset(qs.order_by('name'))
        ctx = self._context_with_my_reviews(page)
        return self.get_paginated_response(PlaceSerializer(page, many=True, context=ctx).data)

    def _nearby(self, qs, params):
        lat = _float_param(params, 'lat', -90, 90)
        lng = _float_param(params, 'lng', -180, 180)
        radius = _float_param(params, 'radius', 1, MAX_RADIUS_M) if 'radius' in params else DEFAULT_RADIUS_M
        limit = int(_float_param(params, 'limit', 1, MAX_LIMIT)) if 'limit' in params else DEFAULT_LIMIT

        min_lat, max_lat, min_lng, max_lng = bounding_box(lat, lng, radius)
        candidates = qs.filter(
            latitude__gte=min_lat, latitude__lte=max_lat,
            longitude__gte=min_lng, longitude__lte=max_lng,
        )
        found = []
        for place in candidates:
            d = haversine_m(lat, lng, place.latitude, place.longitude)
            if d <= radius:
                place.distance_m = d
                found.append(place)
        found.sort(key=lambda p: p.distance_m)
        found = found[:limit]
        ctx = self._context_with_my_reviews(found)
        return Response({
            'count': len(found), 'next': None, 'previous': None,
            'results': PlaceSerializer(found, many=True, context=ctx).data,
        })

    def retrieve(self, request, *args, **kwargs):
        place = self.get_object()
        ctx = self._context_with_my_reviews([place])
        return Response(PlaceSerializer(place, context=ctx).data)

    # ---- write -----------------------------------------------------------
    def perform_create(self, serializer):
        data = serializer.validated_data
        lat, lng = data['latitude'], data['longitude']
        min_lat, max_lat, min_lng, max_lng = bounding_box(lat, lng, DUPLICATE_RADIUS_M)
        nearby_same_name = Place.objects.filter(
            category=data['category'], name__iexact=data['name'],
            latitude__gte=min_lat, latitude__lte=max_lat,
            longitude__gte=min_lng, longitude__lte=max_lng,
        ).exclude(status=Place.Status.HIDDEN)
        if any(haversine_m(lat, lng, p.latitude, p.longitude) <= DUPLICATE_RADIUS_M for p in nearby_same_name):
            raise ValidationError({'name': 'This place already exists here.', 'code': 'duplicate_place'})

        staff = self._is_staff()
        serializer.save(
            created_by=self.request.user,
            status=Place.Status.APPROVED if staff else Place.Status.PENDING,
            verified=staff,
        )

    @action(detail=True, methods=['post'])
    def approve(self, request, pk=None):
        place = self.get_object()
        place.status = Place.Status.APPROVED
        place.save(update_fields=['status', 'updated_at'])
        moderation.record(request.user, 'place.approve', 'place', place.pk, place.name)
        return Response(PlaceSerializer(place, context=self.get_serializer_context()).data)

    @action(detail=True, methods=['post'])
    def hide(self, request, pk=None):
        place = self.get_object()
        place.status = Place.Status.HIDDEN
        place.save(update_fields=['status', 'updated_at'])
        moderation.record(request.user, 'place.hide', 'place', place.pk, place.name)
        return Response(PlaceSerializer(place, context=self.get_serializer_context()).data)

    # ---- reviews ---------------------------------------------------------
    @action(detail=True, methods=['get', 'post', 'delete'])
    def reviews(self, request, pk=None):
        place = self.get_object()

        if request.method == 'GET':
            qs = place.reviews.filter(status=Review.Status.PUBLISHED).select_related('user')
            page = self.paginate_queryset(qs)
            ctx = self.get_serializer_context()
            return self.get_paginated_response(ReviewSerializer(page, many=True, context=ctx).data)

        if request.method == 'DELETE':
            deleted, _ = Review.objects.filter(place=place, user=request.user).delete()
            if not deleted:
                return Response({'detail': 'You have not reviewed this place.'}, status=status.HTTP_404_NOT_FOUND)
            return Response(status=status.HTTP_204_NO_CONTENT)

        # POST: create, or update the caller's existing review (one per user per place).
        if place.status != Place.Status.APPROVED:
            raise ValidationError({'detail': 'Only approved places can be reviewed.'})
        serializer = ReviewSerializer(data=request.data, context=self.get_serializer_context())
        serializer.is_valid(raise_exception=True)
        review, created = Review.objects.update_or_create(
            place=place, user=request.user, defaults=serializer.validated_data,
        )
        out = ReviewSerializer(review, context=self.get_serializer_context()).data
        return Response(out, status=status.HTTP_201_CREATED if created else status.HTTP_200_OK)


REPORT_DUPLICATE_RADIUS_M = 150
REPORT_MAX_RADIUS_M = 25_000


class RoadReportViewSet(
    ScopedThrottleMixin,
    mixins.ListModelMixin,
    mixins.RetrieveModelMixin,
    mixins.CreateModelMixin,
    viewsets.GenericViewSet,
):
    """Live road conditions. Public read, signed-in write, staff may hide."""

    serializer_class = RoadReportSerializer
    permission_classes = [CommunityPermission]
    http_method_names = ['get', 'post', 'head', 'options']

    def _is_staff(self):
        u = self.request.user
        return bool(u.is_authenticated and (u.is_staff or u.is_superuser))

    def get_queryset(self):
        qs = RoadReport.objects.select_related('created_by')
        if self.action in ('hide',) and self._is_staff():
            return qs
        return qs.filter(status=RoadReport.Status.ACTIVE, expires_at__gt=timezone.now())

    def _context(self, reports):
        ctx = self.get_serializer_context()
        user = self.request.user
        if user.is_authenticated and reports:
            ctx['my_votes'] = {
                v.report_id: v.value
                for v in ReportVote.objects.filter(user=user, report__in=[r.pk for r in reports])
            }
        return ctx

    def list(self, request, *args, **kwargs):
        qs = self.get_queryset()
        params = request.query_params
        kinds = [k for k in params.get('kind', '').split(',') if k]
        if kinds:
            qs = qs.filter(kind__in=kinds)
        if 'lat' not in params and 'lng' not in params:
            raise ValidationError({'lat': 'lat, lng and radius are required.'})
        lat = _float_param(params, 'lat', -90, 90)
        lng = _float_param(params, 'lng', -180, 180)
        radius = _float_param(params, 'radius', 1, REPORT_MAX_RADIUS_M) if 'radius' in params else DEFAULT_RADIUS_M
        limit = int(_float_param(params, 'limit', 1, MAX_LIMIT)) if 'limit' in params else DEFAULT_LIMIT
        min_lat, max_lat, min_lng, max_lng = bounding_box(lat, lng, radius)
        found = []
        for r in qs.filter(latitude__gte=min_lat, latitude__lte=max_lat,
                           longitude__gte=min_lng, longitude__lte=max_lng):
            d = haversine_m(lat, lng, r.latitude, r.longitude)
            if d <= radius:
                r.distance_m = d
                found.append(r)
        found.sort(key=lambda r: r.distance_m)
        found = found[:limit]
        return Response({
            'count': len(found), 'next': None, 'previous': None,
            'results': RoadReportSerializer(found, many=True, context=self._context(found)).data,
        })

    def retrieve(self, request, *args, **kwargs):
        report = self.get_object()
        return Response(RoadReportSerializer(report, context=self._context([report])).data)

    def perform_create(self, serializer):
        data = serializer.validated_data
        lat, lng = data['latitude'], data['longitude']
        min_lat, max_lat, min_lng, max_lng = bounding_box(lat, lng, REPORT_DUPLICATE_RADIUS_M)
        live = RoadReport.objects.filter(
            kind=data['kind'], status=RoadReport.Status.ACTIVE, expires_at__gt=timezone.now(),
            latitude__gte=min_lat, latitude__lte=max_lat,
            longitude__gte=min_lng, longitude__lte=max_lng,
        )
        for existing in live:
            if haversine_m(lat, lng, existing.latitude, existing.longitude) <= REPORT_DUPLICATE_RADIUS_M:
                raise ValidationError({
                    'detail': 'This was already reported here. Confirm the existing report instead.',
                    'code': 'duplicate_report',
                    'existing_id': str(existing.pk),
                })
        now = timezone.now()
        serializer.save(created_by=self.request.user, expires_at=now + RoadReport.ttl_for(data['kind']))

    @action(detail=True, methods=['post'])
    def vote(self, request, pk=None):
        """Body: {"value": "confirm" | "clear"}. One vote per user, changeable."""
        report = self.get_object()
        value = request.data.get('value')
        if value not in ReportVote.Value.values:
            raise ValidationError({'value': 'Must be "confirm" or "clear".'})
        if report.created_by_id == request.user.pk:
            raise ValidationError({'detail': 'You cannot vote on your own report. Use resolve instead.'})
        ReportVote.objects.update_or_create(report=report, user=request.user, defaults={'value': value})
        report.recount_votes()
        report.refresh_from_db()
        return Response(RoadReportSerializer(report, context=self._context([report])).data)

    @action(detail=True, methods=['post'])
    def resolve(self, request, pk=None):
        """The author (or staff) can mark their own report as cleared."""
        report = self.get_object()
        if not (report.created_by_id == request.user.pk or self._is_staff()):
            return Response({'detail': 'Only the author or a moderator can do that.'},
                            status=status.HTTP_403_FORBIDDEN)
        report.status = RoadReport.Status.RESOLVED
        report.save(update_fields=['status'])
        return Response(RoadReportSerializer(report, context=self._context([report])).data)

    @action(detail=True, methods=['post'])
    def hide(self, request, pk=None):
        report = self.get_object()
        report.status = RoadReport.Status.HIDDEN
        report.save(update_fields=['status'])
        moderation.record(request.user, 'road_report.hide', 'road_report', report.pk, report.get_kind_display())
        return Response(RoadReportSerializer(report, context=self._context([report])).data)


class FlagViewSet(ScopedThrottleMixin, mixins.ListModelMixin, mixins.CreateModelMixin, viewsets.GenericViewSet):
    """Anyone signed in can flag; only moderators can see or resolve flags."""

    serializer_class = FlagSerializer
    http_method_names = ['get', 'post', 'head', 'options']

    def get_permissions(self):
        if self.action == 'create':
            return [IsAuthenticated()]
        return [IsModerator()]

    def get_queryset(self):
        qs = Flag.objects.select_related('created_by')
        if self.action == 'resolve':
            return qs  # handled flags answer 400 "already handled", not 404
        wanted = self.request.query_params.get('status', Flag.Status.OPEN)
        return qs if wanted == 'all' else qs.filter(status=wanted)

    def list(self, request, *args, **kwargs):
        qs = self.get_queryset()
        target_type = request.query_params.get('target_type')
        if target_type:
            qs = qs.filter(target_type=target_type)
        page = self.paginate_queryset(qs)
        counts = {
            (row['target_type'], row['target_id']): row['n']
            for row in Flag.objects.filter(status=Flag.Status.OPEN)
            .values('target_type', 'target_id').annotate(n=models.Count('id'))
        }
        ctx = {**self.get_serializer_context(), 'open_counts': counts}
        return self.get_paginated_response(FlagSerializer(page, many=True, context=ctx).data)

    def create(self, request, *args, **kwargs):
        ser = FlagCreateSerializer(data=request.data)
        ser.is_valid(raise_exception=True)
        data = ser.validated_data
        target = moderation.get_target(data['target_type'], data['target_id'])
        # Anything the caller could not see publicly is reported as not found, so flagging
        # cannot be used to probe for hidden or pending content.
        if target is None or not moderation.is_visible_to_public(target):
            return Response({'detail': 'Not found.'}, status=status.HTTP_404_NOT_FOUND)
        if moderation.author_id(target) == request.user.pk:
            raise ValidationError({'detail': 'You cannot flag your own content.'})
        flag, created = Flag.objects.get_or_create(
            created_by=request.user, target_type=data['target_type'], target_id=data['target_id'],
            defaults={'reason': data['reason'], 'note': data['note']},
        )
        if not created:
            raise ValidationError({'detail': 'You already flagged this.', 'code': 'already_flagged'})
        moderation.maybe_autohide(data['target_type'], data['target_id'])
        return Response({'id': str(flag.pk), 'status': 'received'}, status=status.HTTP_201_CREATED)

    @action(detail=True, methods=['post'])
    def resolve(self, request, pk=None):
        """Body: {"action": "hide" | "dismiss"}. Applies to every open flag on the same item."""
        flag = self.get_object()
        choice = request.data.get('action')
        if choice not in ('hide', 'dismiss'):
            raise ValidationError({'action': 'Must be "hide" or "dismiss".'})
        if flag.status != Flag.Status.OPEN:
            raise ValidationError({'detail': 'This flag was already handled.'})
        n = moderation.resolve_flags(request.user, flag.target_type, flag.target_id, hide=choice == 'hide')
        return Response({'resolved': n, 'action': choice})


class AuditLogViewSet(ScopedThrottleMixin, mixins.ListModelMixin, viewsets.GenericViewSet):
    """Read-only trail of moderator actions. Moderators only."""

    serializer_class = AuditLogSerializer
    permission_classes = [IsModerator]

    def get_queryset(self):
        qs = AuditLog.objects.all()
        p = self.request.query_params
        if p.get('target_type'):
            qs = qs.filter(target_type=p['target_type'])
        if p.get('target_id'):
            qs = qs.filter(target_id=p['target_id'])
        return qs
