def compute_bayesian_average(rating_count, rating_avg, global_mean=3.8, c=5):
    """
    Bayesian average formula: score = (C * m + sum) / (C + n)
    where:
      C = confidence parameter (5)
      m = global mean rating (~3.8)
      sum = rating_avg * rating_count
      n = rating_count
    """
    if rating_count == 0:
        return global_mean

    total_score = rating_avg * rating_count
    return (c * global_mean + total_score) / (c + rating_count)


def check_verified_visit(user, place, gps_point_model=None):
    """
    Server checks if user had GPS fix within 200m in 6h before submit.
    Queries telemetry GpsPoint records for the user.
    Returns True when a qualifying fix exists.
    """
    from django.utils import timezone
    from datetime import timedelta
    from places.services.geohash import haversine_m

    if place is None or place.lat is None or place.lng is None:
        return False

    cutoff = timezone.now() - timedelta(hours=6)
    kwargs = {'timestamp__gte': cutoff}
    if user is not None:
        kwargs['user'] = user

    try:
        from telemetry.models import GpsPoint
    except Exception:
        return False

    try:
        fixes = GpsPoint.objects.filter(**kwargs).order_by('-timestamp')[:200]
    except Exception:
        return False

    for fix in fixes:
        try:
            if haversine_m(fix.lat, fix.lng, place.lat, place.lng) <= 200:
                return True
        except (TypeError, ValueError):
            continue
    return False
