"""Public fuel price = median of the latest few reports in a recent window."""
import statistics
from collections import defaultdict
from datetime import timedelta

from django.utils import timezone

from .models import FuelPrice

WINDOW = timedelta(hours=72)
MAX_REPORTS = 5
REPORT_COOLDOWN = timedelta(hours=6)  # one report per user, station and fuel type per window


def summarize(place_ids):
    """{place_id: [{fuel_type, price_ugx, reports, updated_at}, ...]} for the given places."""
    since = timezone.now() - WINDOW
    grouped = defaultdict(list)
    rows = FuelPrice.objects.filter(place_id__in=list(place_ids), created_at__gte=since).order_by('-created_at')
    for row in rows:
        grouped[(row.place_id, row.fuel_type)].append(row)
    out = defaultdict(list)
    for (place_id, fuel_type), reports in grouped.items():
        used = reports[:MAX_REPORTS]
        out[place_id].append({
            'fuel_type': fuel_type,
            'price_ugx': round(statistics.median(r.price_ugx for r in used)),
            'reports': len(used),
            'updated_at': used[0].created_at,
        })
    for place_id in out:
        out[place_id].sort(key=lambda item: item['fuel_type'])
    return out
