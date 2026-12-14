from django.utils import timezone
from datetime import timedelta
from django.db.models import Median, Avg
from places.models import FuelPriceReport

def compute_median_price(place, fuel_type, window_hours=72):
    """
    Compute median fuel price from reports in the last 72h window.
    """
    cutoff = timezone.now() - timedelta(hours=window_hours)
    reports = FuelPriceReport.objects.filter(
        place=place,
        fuel_type=fuel_type,
        reported_at__gte=cutoff
    ).order_by('price')

    count = reports.count()
    if count == 0:
        return None, 0, None

    prices = list(reports.values_list('price', flat=True))
    median_price = prices[count // 2] if count % 2 != 0 else (prices[(count - 1) // 2] + prices[count // 2]) / 2

    latest_report = reports.order_by('-reported_at').first()

    return median_price, count, latest_report.reported_at
