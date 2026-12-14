import django_filters
from django.db import models
from places.models import Place, Review, Category


class BboxFilter(django_filters.Filter):
    """Filter by bounding box bbox=minlat,minlng,maxlat,maxlng"""

    def filter(self, qs, value):
        try:
            min_lat, min_lng, max_lat, max_lng = map(float, value.split(','))
        except (ValueError, AttributeError):
            return qs

        return qs.filter(
            lat__gte=min_lat,
            lat__lte=max_lat,
            lng__gte=min_lng,
            lng__lte=max_lng,
        )


class SpecFilter(django_filters.Filter):
    """Filter by specialization ids (comma-separated)"""

    def filter(self, qs, value):
        if value in (None, '', []):
            return qs
        specs = value.split(',') if isinstance(value, str) else value
        # Specialization PK is `id` (a SlugField), not `slug`.
        return qs.filter(specializations__id__in=specs).distinct()


class PlaceFilterSet(django_filters.FilterSet):
    bbox = BboxFilter()
    category = django_filters.ModelMultipleChoiceFilter(
        field_name='category',
        queryset=Category.objects.all(),
    )
    spec = SpecFilter()
    q = django_filters.CharFilter(method='search')

    class Meta:
        model = Place
        fields = ['status']

    def search(self, qs, name, value):
        return qs.filter(
            models.Q(name__icontains=value) |
            models.Q(description__icontains=value) |
            models.Q(address_text__icontains=value)
        )


class ReviewFilterSet(django_filters.FilterSet):
    class Meta:
        model = Review
        fields = ['status']
