"""Statistics for a recorded trail. One implementation so web and mobile show the same numbers."""
from math import asin, cos, radians, sin, sqrt

STOPPED_KMH = 2.0  # slower than this between two fixes counts as stopped


def haversine_m(lat1, lng1, lat2, lng2):
    p1, p2 = radians(lat1), radians(lat2)
    a = sin((p2 - p1) / 2) ** 2 + cos(p1) * cos(p2) * sin(radians(lng2 - lng1) / 2) ** 2
    return 2 * 6371000 * asin(sqrt(a))


def track_stats(points):
    """`points`: dicts with latitude, longitude, timestamp (datetime), optional speed_kmh, ordered."""
    stats = {
        'point_count': len(points), 'distance_km': 0.0, 'duration_seconds': 0,
        'avg_speed_kmh': None, 'moving_speed_kmh': None, 'max_speed_kmh': None,
        'moving_seconds': 0, 'stopped_seconds': 0, 'started_at': None, 'ended_at': None,
    }
    if not points:
        return stats
    stats['started_at'], stats['ended_at'] = points[0]['timestamp'], points[-1]['timestamp']
    distance = moving_m = 0.0
    moving_s = stopped_s = 0.0
    segment_max = 0.0
    for a, b in zip(points, points[1:]):
        meters = haversine_m(a['latitude'], a['longitude'], b['latitude'], b['longitude'])
        seconds = (b['timestamp'] - a['timestamp']).total_seconds()
        distance += meters
        if seconds <= 0:
            continue
        kmh = meters / seconds * 3.6
        if kmh >= STOPPED_KMH:
            moving_m += meters
            moving_s += seconds
            segment_max = max(segment_max, kmh)
        else:
            stopped_s += seconds
    duration = (points[-1]['timestamp'] - points[0]['timestamp']).total_seconds()
    reported = [p['speed_kmh'] for p in points if p.get('speed_kmh') is not None]
    stats.update(
        distance_km=round(distance / 1000, 3),
        duration_seconds=int(max(duration, 0)),
        avg_speed_kmh=round(distance / duration * 3.6, 1) if duration > 0 else None,
        moving_speed_kmh=round(moving_m / moving_s * 3.6, 1) if moving_s > 0 else None,
        # The device's own speed readings are better than speed inferred between fixes.
        max_speed_kmh=round(max(reported), 1) if reported else (round(segment_max, 1) or None),
        moving_seconds=int(moving_s),
        stopped_seconds=int(stopped_s),
    )
    return stats
