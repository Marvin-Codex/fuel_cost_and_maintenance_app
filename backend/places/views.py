import uuid

from django.db import models
from django.utils import timezone
from rest_framework import mixins, status, viewsets
from rest_framework.decorators import action
from rest_framework.exceptions import ValidationError
from rest_framework.permissions import AllowAny, IsAuthenticated
from rest_framework.response import Response
from rest_framework.throttling import ScopedRateThrottle
from rest_framework.views import APIView

from .geo import bounding_box, haversine_m
from . import alerts, moderation, prices
from .models import (
    AuditLog, Category, Flag, FuelPrice, Place, PlaceEdit, Review, ReportVote, RoadReport, Specialization,
)
from .paging import ModerationPagination, matches, page_of, paged_response
from .permissions import CommunityPermission, IsModerator
from .serializers import (
    AuditLogSerializer, CategorySerializer, FlagCreateSerializer, FlagSerializer,
    FuelPriceCreateSerializer, PlaceEditSerializer, PlaceSerializer, ReviewSerializer,
    RoadReportSerializer, SpecializationSerializer,
)

DEFAULT_RADIUS_M = 5_000
MAX_RADIUS_M = 50_000
DEFAULT_LIMIT = 50
MAX_LIMIT = 200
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


class SpecializationViewSet(ScopedThrottleMixin, viewsets.ReadOnlyModelViewSet):
    queryset = Specialization.objects.filter(is_active=True)
    serializer_class = SpecializationSerializer
    permission_classes = [AllowAny]
    pagination_class = None
    lookup_field = 'slug'


def _photo_summary(request, place_ids):
    """{place_id: {'count': n, 'cover': thumb_url}} for approved pictures, in one query."""
    from gallery.models import Media
    from gallery.views import file_url
    out = {}
    rows = Media.objects.filter(
        purpose=Media.Purpose.PLACE, status=Media.Status.APPROVED, kind=Media.Kind.IMAGE,
        target_id__in=[str(i) for i in place_ids],
    ).order_by('created_at')
    for m in rows:
        entry = out.setdefault(m.target_id, {'count': 0, 'cover': None})
        entry['count'] += 1
        if entry['cover'] is None:
            entry['cover'] = file_url(request, m.thumb)
    return out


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
        qs = Place.objects.select_related('category', 'created_by').prefetch_related('specializations')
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
        if places:
            ctx['fuel_prices'] = prices.summarize([p.pk for p in places])
            ctx['photos'] = _photo_summary(self.request, [p.pk for p in places])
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
        specs = [x for x in params.get('specialization', '').split(',') if x]
        for spec in specs:  # must have ALL requested specializations
            qs = qs.filter(specializations__slug=spec)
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
        _tell_author(place, request.user, 'Your place was approved', f'{place.name} is now on the community map.')
        return Response(PlaceSerializer(place, context=self.get_serializer_context()).data)

    @action(detail=True, methods=['post'])
    def hide(self, request, pk=None):
        place = self.get_object()
        place.status = Place.Status.HIDDEN
        place.review_note = str(request.data.get('reason') or '')[:280]
        place.save(update_fields=['status', 'review_note', 'updated_at'])
        moderation.record(request.user, 'place.hide', 'place', place.pk, place.name, reason=place.review_note)
        if place.created_by_id and place.created_by_id != request.user.pk:
            moderation.tell_author_hidden(place)
        return Response(PlaceSerializer(place, context=self.get_serializer_context()).data)

    # ---- fuel prices -----------------------------------------------------
    @action(detail=True, methods=['post'], url_path='fuel-prices')
    def fuel_prices(self, request, pk=None):
        """Report today's pump price. Body: {"fuel_type": "petrol", "price_ugx": 5200}."""
        place = self.get_object()
        if place.category.slug != 'fuel_station' or place.status != Place.Status.APPROVED:
            raise ValidationError({'detail': 'Prices can only be reported for approved fuel stations.'})
        ser = FuelPriceCreateSerializer(data=request.data)
        ser.is_valid(raise_exception=True)
        data = ser.validated_data
        recent = FuelPrice.objects.filter(
            place=place, fuel_type=data['fuel_type'], reported_by=request.user,
            created_at__gte=timezone.now() - prices.REPORT_COOLDOWN,
        ).exists()
        if recent:
            raise ValidationError({'detail': 'You already reported this price recently. Thanks!', 'code': 'price_cooldown'})
        FuelPrice.objects.create(place=place, reported_by=request.user, **data)
        summary = prices.summarize([place.pk]).get(place.pk, [])
        return Response({'fuel_prices': summary}, status=status.HTTP_201_CREATED)

    # ---- edit proposals --------------------------------------------------
    @action(detail=True, methods=['post'])
    def edits(self, request, pk=None):
        """Propose changes to an approved place. A moderator must accept them."""
        place = self.get_object()
        if place.status != Place.Status.APPROVED:
            raise ValidationError({'detail': 'Only approved places can be edited.'})
        incoming = {k: v for k, v in request.data.items() if k in PlaceEdit.EDITABLE}
        if not incoming:
            raise ValidationError({'detail': 'Nothing to change.'})
        ser = PlaceSerializer(place, data=incoming, partial=True, context=self.get_serializer_context())
        ser.is_valid(raise_exception=True)
        changes = {}
        for key in incoming:
            new = ser.validated_data.get(key)
            if key == 'specializations':
                new_slugs = sorted(s.slug for s in new)
                if new_slugs != moderation.snapshot_fields(place, [key])[key]:
                    changes[key] = new_slugs
            elif new != getattr(place, key):
                changes[key] = new
        if not changes:
            raise ValidationError({'detail': 'That is already how it is.'})
        if PlaceEdit.objects.filter(place=place, proposed_by=request.user, status=PlaceEdit.Status.PENDING).exists():
            raise ValidationError({'detail': 'You already have a pending suggestion for this place.', 'code': 'edit_pending'})
        edit = PlaceEdit.objects.create(
            place=place, proposed_by=request.user, changes=changes,
            note=str(request.data.get('note', ''))[:280].strip(),
        )
        alerts.tell_owner(place, request.user, 'Someone suggested an edit to your place',
                          f'A community member suggested changes to {alerts.place_name(place)}. A moderator will review it.',
                          f'edit-{edit.pk}')
        return Response({'id': str(edit.pk), 'status': edit.status}, status=status.HTTP_201_CREATED)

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
        if created:
            alerts.tell_owner(place, request.user, 'New review on your place',
                              f'{alerts.place_name(place)} got a {review.rating}★ review.',
                              f'review-{place.pk}-{request.user.pk}')
            alerts.tell_staff(request.user, 'New review to look at',
                              f'A {review.rating}★ review was posted on {alerts.place_name(place)}.',
                              f'staff-review-{review.pk}', 'place', place.pk)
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
        extra = {}
        # An app that was offline picks the id itself, so videos recorded meanwhile can point at
        # the report before it reaches the server. Only a fresh, valid UUID is honoured.
        wanted = self.request.data.get('id')
        if wanted:
            try:
                wanted = uuid.UUID(str(wanted))
            except ValueError:
                raise ValidationError({'id': 'Not a valid id.'})
            if not RoadReport.objects.filter(pk=wanted).exists():
                extra['id'] = wanted
        serializer.save(created_by=self.request.user, expires_at=now + RoadReport.ttl_for(data['kind']), **extra)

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
        if value == 'confirm':
            alerts.tell_owner(report, request.user, 'Someone confirmed your report',
                              f'Your {report.get_kind_display().lower()} report was confirmed by another driver.',
                              f'vote-{report.pk}-{request.user.pk}')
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
        report.review_note = str(request.data.get('reason') or '')[:280]
        report.save(update_fields=['status', 'review_note'])
        moderation.record(request.user, 'road_report.hide', 'road_report', report.pk, report.get_kind_display(), reason=report.review_note)
        moderation.tell_author_hidden(report)
        return Response(RoadReportSerializer(report, context=self._context([report])).data)


class FlagViewSet(ScopedThrottleMixin, mixins.ListModelMixin, mixins.CreateModelMixin, viewsets.GenericViewSet):
    """Anyone signed in can flag; only moderators can see or resolve flags."""

    serializer_class = FlagSerializer
    pagination_class = ModerationPagination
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
        p = request.query_params
        if p.get('target_type'):
            qs = qs.filter(target_type=p['target_type'])
        if p.get('reason'):
            qs = qs.filter(reason=p['reason'])
        for word in (p.get('q') or '').split()[:5]:
            qs = qs.filter(models.Q(note__icontains=word) | models.Q(created_by__username__icontains=word)
                           | models.Q(target_id__icontains=word) | models.Q(reason__icontains=word))
        qs = qs.order_by('created_at' if p.get('sort') == 'oldest' else '-created_at')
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
    pagination_class = ModerationPagination

    def get_queryset(self):
        qs = AuditLog.objects.all()
        p = self.request.query_params
        if p.get('action'):
            qs = qs.filter(action__startswith=p['action'])
        for word in (p.get('q') or '').split()[:5]:
            qs = qs.filter(models.Q(target_label__icontains=word) | models.Q(actor_name__icontains=word)
                           | models.Q(action__icontains=word))
        qs = qs.order_by('created_at' if p.get('sort') == 'oldest' else '-created_at')
        if p.get('target_type'):
            qs = qs.filter(target_type=p['target_type'])
        if p.get('target_id'):
            qs = qs.filter(target_id=p['target_id'])
        return qs


class PlaceEditViewSet(ScopedThrottleMixin, mixins.ListModelMixin, viewsets.GenericViewSet):
    """Moderator queue of proposed place edits."""

    serializer_class = PlaceEditSerializer
    permission_classes = [IsModerator]
    pagination_class = ModerationPagination

    def get_queryset(self):
        qs = PlaceEdit.objects.select_related('place', 'proposed_by')
        if self.action in ('accept', 'reject'):
            return qs
        p = self.request.query_params
        wanted = p.get('status', PlaceEdit.Status.PENDING)
        qs = qs if wanted == 'all' else qs.filter(status=wanted)
        for word in (p.get('q') or '').split()[:5]:
            qs = qs.filter(models.Q(place__name__icontains=word) | models.Q(proposed_by__username__icontains=word)
                           | models.Q(note__icontains=word))
        return qs.order_by('-created_at' if p.get('sort') == 'newest' else 'created_at')

    def _review(self, request, accept):
        edit = self.get_object()
        if edit.status != PlaceEdit.Status.PENDING:
            raise ValidationError({'detail': 'This suggestion was already handled.'})
        place = edit.place
        if accept:
            ser = PlaceSerializer(place, data=edit.changes, partial=True,
                                  context={**self.get_serializer_context()})
            ser.is_valid(raise_exception=True)
            ser.save()
        edit.status = PlaceEdit.Status.ACCEPTED if accept else PlaceEdit.Status.REJECTED
        edit.reviewed_by = request.user
        edit.reviewed_at = timezone.now()
        edit.save(update_fields=['status', 'reviewed_by', 'reviewed_at'])
        if edit.proposed_by_id:
            from notifications.service import notify
            notify(edit.proposed_by, 'moderation',
                   'Your suggested edit was ' + ('accepted' if accept else 'declined'),
                   f'Your suggestion for {alerts.place_name(place)} was reviewed by the moderation team.',
                   {'screen': 'contributions', 'target_type': 'place', 'target_id': str(place.pk)},
                   dedupe_key=f'edit-decided-{edit.pk}')
        if accept:
            alerts.tell_owner(place, request.user, 'Your place was updated',
                              f'The moderation team applied a community edit to {alerts.place_name(place)}.',
                              f'edit-applied-{edit.pk}')
        moderation.record(
            request.user, 'place.edit_accept' if accept else 'place.edit_reject',
            'place', place.pk, place.name, fields=sorted(edit.changes.keys()),
        )
        return Response(PlaceEditSerializer(edit, context=self.get_serializer_context()).data)

    @action(detail=True, methods=['post'])
    def accept(self, request, pk=None):
        return self._review(request, True)

    @action(detail=True, methods=['post'])
    def reject(self, request, pk=None):
        return self._review(request, False)


def _tell_author(place, actor, title, body):
    if place.created_by_id and place.created_by_id != actor.pk:
        from notifications.service import notify
        notify(place.created_by, 'moderation', title, body, {'screen': 'map', 'place_id': str(place.pk)}, push=True)


class HiddenContentView(APIView):
    """GET  /community-hidden/                      -> everything a moderator has hidden.
    POST /community-hidden/ {target_type, target_id} -> puts one item back (and is audited)."""

    permission_classes = [IsModerator]
    LIMIT = 500

    def get(self, request):
        """?q= search, ?type= place|review|road_report, ?sort= newest|oldest|label, ?page=, ?page_size="""
        p = request.query_params
        want = p.get('type')
        items = []
        if want in (None, '', 'place'):
            for pl in Place.objects.filter(status=Place.Status.HIDDEN, author_deactivated=False).select_related('category').order_by('-updated_at')[:self.LIMIT]:
                items.append({'target_type': 'place', 'target_id': str(pl.pk), 'label': pl.name,
                              'detail': pl.category.name, 'note': pl.review_note, 'at': pl.updated_at})
        if want in (None, '', 'review'):
            for r in Review.objects.filter(status=Review.Status.HIDDEN).select_related('place').order_by('-updated_at')[:self.LIMIT]:
                items.append({'target_type': 'review', 'target_id': str(r.pk), 'label': moderation.label_for(r),
                              'detail': (r.text or '')[:120], 'note': '', 'at': r.updated_at})
        if want in (None, '', 'road_report'):
            for r in RoadReport.objects.filter(status=RoadReport.Status.HIDDEN, author_deactivated=False).order_by('-created_at')[:self.LIMIT]:
                items.append({'target_type': 'road_report', 'target_id': str(r.pk), 'label': r.get_kind_display(),
                              'detail': (r.note or '')[:120], 'note': r.review_note, 'at': r.created_at,
                              'expired': r.expires_at <= timezone.now()})
        if want in (None, '', 'media'):
            from gallery.models import Media
            from gallery.views import file_url
            rows = list(Media.objects.filter(status__in=[Media.Status.HIDDEN, Media.Status.REJECTED],
                                             purpose__in=[Media.Purpose.PLACE, Media.Purpose.REPORT])
                        .select_related('owner').order_by('-created_at')[:self.LIMIT])
            parents = {}
            pl = {str(x.pk): x.name for x in Place.objects.filter(pk__in=[m.target_id for m in rows if m.purpose == 'place'])}
            rp = {str(x.pk): x.get_kind_display() for x in RoadReport.objects.filter(pk__in=[m.target_id for m in rows if m.purpose == 'report'])}
            parents.update({('place', k): v for k, v in pl.items()})
            parents.update({('report', k): f'Road report: {v}' for k, v in rp.items()})
            for m in rows:
                noun = 'video' if m.kind == Media.Kind.VIDEO else 'picture'
                parent = parents.get((m.purpose, m.target_id), 'Deleted item')
                items.append({'target_type': 'media', 'target_id': str(m.pk),
                              'label': f'{m.get_status_display()} {noun}', 'parent': parent, 'parent_id': m.target_id,
                              'parent_type': 'place' if m.purpose == 'place' else 'road_report',
                              'detail': f'from {m.owner.get_username()}', 'note': m.review_note,
                              'uploaded_at': m.created_at, 'decided_at': m.reviewed_at,
                              'at': m.reviewed_at or m.created_at, 'thumb_url': file_url(request, m.thumb),
                              'url': file_url(request, m.file), 'kind': m.kind})
        items = [i for i in items if matches(p.get('q'), i['label'], i['detail'], i['note'], i.get('parent'))]
        sort = p.get('sort')
        if sort == 'label':
            items.sort(key=lambda i: i['label'].lower())
        else:
            items.sort(key=lambda i: i['at'], reverse=sort != 'oldest')
        meta, rows = page_of(request, items)
        return paged_response(meta, rows)

    def post(self, request):
        if request.data.get('target_type') == 'media':
            from gallery.models import Media
            m = Media.objects.filter(pk=str(request.data.get('target_id')),
                                     status__in=[Media.Status.HIDDEN, Media.Status.REJECTED]).first()
            if m is None:
                return Response({'detail': 'That is not hidden.'}, status=400)
            m.status = Media.Status.APPROVED
            m.review_note = ''
            m.save(update_fields=['status', 'review_note'])
            moderation.record(request.user, 'media.restore', 'media', m.pk, f'{m.kind} on {m.purpose}')
            return Response({'restored': True})
        target = moderation.get_target(request.data.get('target_type'), request.data.get('target_id'))
        if target is None:
            return Response({'detail': 'Not found.'}, status=status.HTTP_404_NOT_FOUND)
        hidden = (
            getattr(target, 'status', None) == 'hidden'
        )
        if not hidden:
            return Response({'detail': 'That is not hidden.'}, status=400)
        moderation.unhide_target(target)
        ttype = request.data.get('target_type')
        moderation.record(request.user, f'{ttype}.restore', ttype, target.pk, moderation.label_for(target))
        return Response({'restored': True})
