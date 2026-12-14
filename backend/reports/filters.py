import django_filters
from places.models import Flag
from reports.models import Report


class ReportFilterSet(django_filters.FilterSet):
    bbox = django_filters.Filter(method='filter_bbox')
    since = django_filters.IsoDateTimeFilter(method='filter_since')

    class Meta:
        model = Report
        fields = ['status']

    def filter_bbox(self, qs, name, value):
        try:
            min_lat, min_lng, max_lat, max_lng = map(float, value.split(','))
        except (ValueError, AttributeError):
            return qs

        return qs.filter(
            status=Report.STATUS_ACTIVE,
            lat__gte=min_lat,
            lat__lte=max_lat,
            lng__gte=min_lng,
            lng__lte=max_lng,
        )

    def filter_since(self, qs, name, value):
        return qs.filter(server_updated_at__gte=value)


class FlagFilterSet(django_filters.FilterSet):
    class Meta:
        model = Flag
        fields = ['status']