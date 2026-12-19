from django.db import models
from rest_framework import mixins, status, viewsets
from rest_framework.decorators import action
from rest_framework.exceptions import ValidationError
from rest_framework.permissions import AllowAny
from rest_framework.response import Response
from rest_framework.throttling import ScopedRateThrottle

from .geo import bounding_box, haversine_m
from .models import Category, Place, Review
from .permissions import CommunityPermission
from .serializers import CategorySerializer, PlaceSerializer, ReviewSerializer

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
        return Response(PlaceSerializer(place, context=self.get_serializer_context()).data)

    @action(detail=True, methods=['post'])
    def hide(self, request, pk=None):
        place = self.get_object()
        place.status = Place.Status.HIDDEN
        place.save(update_fields=['status', 'updated_at'])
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
