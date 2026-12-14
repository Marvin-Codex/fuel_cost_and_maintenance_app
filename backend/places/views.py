import math

from django.db.models import Q
from django.utils import timezone
from rest_framework import status, viewsets, filters
from rest_framework.decorators import action
from rest_framework.response import Response
from rest_framework.throttling import UserRateThrottle
from rest_framework.permissions import IsAuthenticated


class PlacesReviewThrottle(UserRateThrottle):
    """Rate limit: 20 reviews per day per user."""
    scope = 'places_review'


class PlacesSuggestThrottle(UserRateThrottle):
    """Rate limit: 10 place suggestions per day per user."""
    scope = 'places_suggest'


class FlagsThrottle(UserRateThrottle):
    """Rate limit: 30 flags per day per user."""
    scope = 'flags'

from places.models import (
    Category, Specialization, Place, Review, ReviewVote,
    FuelPriceReport, PlaceEditProposal, Flag, UserTrust
)
from places.permissions import (
    PublishPlacePermission, ManageTaxonomyPermission,
    ModerateContentPermission, PERMISSION_CODES
)
from places.filters import PlaceFilterSet
from places.serializers import (
    PlaceSerializer, PlaceNestedSerializer, ReviewSerializer, ReviewCreateSerializer,
    ReviewVoteSerializer, FuelPriceReportSerializer, PlaceEditProposalSerializer,
    FlagSerializer, CategorySerializer, UserTrustSerializer
)
from access.drf import canonical_code


class CategoryViewSet(viewsets.ReadOnlyModelViewSet):
    """
    API endpoint to retrieve place categories and specializations.
    Cached, etag-supported.
    """
    queryset = Category.objects.all()
    serializer_class = CategorySerializer
    permission_classes = [IsAuthenticated]

    @action(detail=False)
    def specialize(self, request, pk=None):
        """Get specializations for a category"""
        category = Category.objects.get(pk=pk)
        specializations = category.specializations.all()
        return Response({
            'category': CategorySerializer(category).data,
            'specializations': [
                {'id': s.id, 'name': s.name}
                for s in specializations
            ]
        })


class PlaceViewSet(viewsets.ModelViewSet):
    """
    API endpoint for places with nearby and sync actions.
    """
    queryset = Place.objects.select_related('category').prefetch_related('specializations')
    serializer_class = PlaceSerializer
    filterset_class = PlaceFilterSet
    permission_classes = [IsAuthenticated]
    throttle_classes = [PlacesSuggestThrottle]

    def get_queryset(self):
        queryset = self.queryset.filter(status=Place.STATUS_APPROVED)
        return queryset.filter(deleted_at__isnull=True)

    def perform_create(self, serializer):
        user_trust = UserTrust.objects.get_or_create(user=self.request.user)[0]
        if user_trust.level < UserTrust.LEVEL_EXPERT:
            # Non-expert users submit for moderation
            serializer.save(status=Place.STATUS_PENDING)
        else:
            serializer.save(status=Place.STATUS_APPROVED)

    def get_serializer_class(self):
        if self.action == 'nearby':
            return PlaceNestedSerializer
        return self.serializer_class

    @action(detail=False, methods=['get'])
    def nearby(self, request):
        """
        GET /api/v1/places/nearby/
        Find places near a location, sorted by distance and rank.
        Query params: lat, lng, radius (meters), category, spec
        """
        lat = request.query_params.get('lat')
        lng = request.query_params.get('lng')
        radius = request.query_params.get('radius', '5000')

        if not lat or not lng:
            return Response(
                {'detail': 'lat and lng required'},
                status=status.HTTP_400_BAD_REQUEST
            )

        lat = float(lat)
        lng = float(lng)
        radius_m = float(radius)

        # Storage-agnostic proximity search: cheap bounding-box prefilter on
        # indexed lat/lng columns, then exact haversine ranking in Python.
        lat_delta = radius_m / 111_320.0  # ~meters per degree of latitude
        lng_delta = radius_m / (111_320.0 * max(abs(math.cos(math.radians(lat))), 0.01))
        queryset = Place.objects.filter(
            status=Place.STATUS_APPROVED,
            deleted_at__isnull=True,
            lat__gte=lat - lat_delta,
            lat__lte=lat + lat_delta,
            lng__gte=lng - lng_delta,
            lng__lte=lng + lng_delta,
        )

        # Apply filters
        category = request.query_params.get('category')
        if category:
            queryset = queryset.filter(category__id=category)

        spec = request.query_params.get('spec')
        if spec:
            queryset = queryset.filter(specializations__id__in=spec.split(','))

        queryset = queryset.select_related('category').prefetch_related('specializations')

        # Exact distance in Python, sorted nearest-first.
        places = list(queryset)
        for place in places:
            place.distance = place.distance_to(lat, lng)
        places = [p for p in places if p.distance <= radius_m]
        places.sort(key=lambda p: p.distance)

        page = self.paginate_queryset(places)
        if page is not None:
            return self.get_paginated_response(page)

        serializer = self.get_serializer(places, many=True)
        return Response(serializer.data)

    @action(detail=False, methods=['get'])
    def sync(self, request):
        """
        GET /api/v1/places/sync/
        Delta sync for offline packs.
        Query params: cells (comma-separated geohash cells), since (ISO timestamp)
        """
        from places.services.geohash import cells_to_bbox_union

        cells = request.query_params.get('cells', '')
        since = request.query_params.get('since')

        if not cells:
            return Response(
                {'detail': 'cells parameter required'},
                status=status.HTTP_400_BAD_REQUEST
            )

        cell_list = [c.strip() for c in cells.split(',') if c.strip()][:50]
        bboxes = cells_to_bbox_union(cell_list)

        since_dt = None
        if since:
            from datetime import datetime
            try:
                since_dt = datetime.fromisoformat(since.replace('Z', '+00:00'))
            except ValueError:
                return Response(
                    {'detail': 'invalid since timestamp'},
                    status=status.HTTP_400_BAD_REQUEST
                )

        # Places inside any of the requested cells, approved, not deleted.
        queryset = Place.objects.filter(status=Place.STATUS_APPROVED, deleted_at__isnull=True)
        bbox_q = Q()
        for (min_lat, min_lng, max_lat, max_lng) in bboxes:
            bbox_q |= Q(lat__gte=min_lat, lat__lte=max_lat, lng__gte=min_lng, lng__lte=max_lng)
        if bboxes:
            queryset = queryset.filter(bbox_q)
        if since_dt:
            queryset = queryset.filter(server_updated_at__gte=since_dt)

        serializer = self.get_serializer(queryset, many=True)

        # Tombstones for places deleted since the last sync.
        deleted_places = Place.objects.filter(deleted_at__isnull=False)
        if bboxes:
            deleted_q = Q()
            for (min_lat, min_lng, max_lat, max_lng) in bboxes:
                deleted_q |= Q(lat__gte=min_lat, lat__lte=max_lat, lng__gte=min_lng, lng__lte=max_lng)
            deleted_places = deleted_places.filter(deleted_q)
        if since_dt:
            deleted_places = deleted_places.filter(deleted_at__gte=since_dt)

        return Response({
            'upserts': serializer.data,
            'deleted': [str(p.id) for p in deleted_places],
            'next_since': timezone.now().isoformat()
        })

    @action(detail=True, methods=['post'])
    def proposals(self, request, pk=None):
        """
        POST /api/v1/places/{id}/proposals/
        Submit an edit proposal for a place.
        """
        place = self.get_object()
        serializer = PlaceEditProposalSerializer(data=request.data, context={'request': request})
        if serializer.is_valid():
            serializer.save(place=place)
            return Response(serializer.data, status=status.HTTP_201_CREATED)
        return Response(serializer.errors, status=status.HTTP_400_BAD_REQUEST)

    @action(detail=True, methods=['get', 'post'])
    def reviews(self, request, pk=None):
        """
        GET /api/v1/places/{id}/reviews/ - List reviews
        POST /api/v1/places/{id}/reviews/ - Create review
        """
        place = self.get_object()

        if request.method == 'GET':
            reviews = place.reviews.filter(status=Review.STATUS_PUBLISHED)
            serializer = ReviewSerializer(reviews, many=True)
            return Response(serializer.data)

        if request.method == 'POST':
            serializer = ReviewCreateSerializer(data=request.data, context={'request': request})
            if serializer.is_valid():
                review = serializer.save(place=place)
                return Response(ReviewSerializer(review).data, status=status.HTTP_201_CREATED)
            return Response(serializer.errors, status=status.HTTP_400_BAD_REQUEST)

    @action(detail=True, methods=['post'])
    def prices(self, request, pk=None):
        """
        POST /api/v1/places/{id}/prices/
        Submit a fuel price report.
        """
        place = self.get_object()
        if place.category.id != 'fuel':
            return Response(
                {'detail': 'Price reporting only allowed for fuel stations'},
                status=status.HTTP_400_BAD_REQUEST
            )
        serializer = FuelPriceReportSerializer(data=request.data, context={'request': request})
        if serializer.is_valid():
            serializer.save(place=place)
            return Response(serializer.data, status=status.HTTP_201_CREATED)
        return Response(serializer.errors, status=status.HTTP_400_BAD_REQUEST)


class ReviewViewSet(viewsets.ModelViewSet):
    """
    API endpoint for reviews.
    """
    queryset = Review.objects.select_related('place', 'user')
    permission_classes = [IsAuthenticated]
    throttle_classes = [PlacesReviewThrottle]

    @action(detail=True, methods=['post'])
    def helpful(self, request, pk=None):
        """
        POST /api/v1/reviews/{id}/helpful/
        Vote on a review's helpfulness.
        """
        review = self.get_object()
        vote, created = ReviewVote.objects.get_or_create(
            review=review,
            user=request.user,
            defaults={'helpful': True}
        )
        if not created:
            vote.helpful = not vote.helpful
            vote.save()
        return Response({'helpful': vote.helpful})


class PlaceEditProposalViewSet(viewsets.ModelViewSet):
    """
    API endpoint for place edit proposals.
    """
    queryset = PlaceEditProposal.objects.select_related('place', 'proposed_by')
    serializer_class = PlaceEditProposalSerializer
    permission_classes = [IsAuthenticated]

    def get_queryset(self):
        user_trust = UserTrust.objects.get(user=self.request.user)
        if user_trust.level >= UserTrust.LEVEL_EXPERT:
            return self.queryset.filter(status=PlaceEditProposal.STATUS_PENDING)
        return self.queryset.filter(proposed_by=self.request.user)


class FlagViewSet(viewsets.ModelViewSet):
    """
    API endpoint for flagging content.
    POST /api/v1/flags/
    """
    queryset = Flag.objects.select_related('flagged_by')
    serializer_class = FlagSerializer
    permission_classes = [IsAuthenticated]
    throttle_classes = [FlagsThrottle]

    def create(self, request, *args, **kwargs):
        serializer = self.get_serializer(data=request.data, context={'request': request})
        if serializer.is_valid():
            flag = serializer.save()
            return Response(serializer.data, status=status.HTTP_201_CREATED)
        return Response(serializer.errors, status=status.HTTP_400_BAD_REQUEST)