"""Public, expiring trip links: token handling and the privacy-trimmed payload."""
import hashlib
import secrets
from datetime import timedelta

from django.conf import settings
from django.utils import timezone

from .models import TripShare
from .track import haversine_m, track_stats

MAX_HOURS = 24 * 30
MAX_ACTIVE_PER_TRIP = 10
TRIM_METERS = 250


def hash_token(token):
    return hashlib.sha256(token.encode()).hexdigest()


def create_share(trip, user, hours, trim_ends=True, show_places=False):
    token = secrets.token_urlsafe(32)
    share = TripShare.objects.create(
        trip=trip, created_by=user, token_hash=hash_token(token),
        expires_at=timezone.now() + timedelta(hours=hours), trim_ends=trim_ends, show_places=show_places)
    return share, token


def share_url(token):
    return f"{settings.FRONTEND_URL.rstrip('/')}/shared/trip/{token}"


def find_active(token):
    if not token or len(token) > 100:
        return None
    share = TripShare.objects.select_related('trip').filter(token_hash=hash_token(token)).first()
    return share if share and share.is_active else None


def trim_ends(points, meters=TRIM_METERS):
    """Drop the points within `meters` of where the trip began and ended."""
    if len(points) < 3:
        return []
    a, b = points[0], points[-1]
    lo, hi = 0, len(points)
    while lo < hi and haversine_m(a['latitude'], a['longitude'], points[lo]['latitude'], points[lo]['longitude']) < meters:
        lo += 1
    while hi > lo and haversine_m(b['latitude'], b['longitude'], points[hi - 1]['latitude'], points[hi - 1]['longitude']) < meters:
        hi -= 1
    return points[lo:hi]


def public_payload(share, points):
    shown = trim_ends(points) if share.trim_ends else points
    trip = share.trip
    return {
        'trip': {
            'start_location': trip.start_location if share.show_places else '',
            'destination': trip.destination if share.show_places else '',
            'started_at': trip.started_at,
            'ended_at': trip.ended_at,
        },
        'points': [
            {'latitude': p['latitude'], 'longitude': p['longitude'], 'timestamp': p['timestamp'], 'speed_kmh': p['speed_kmh']}
            for p in shown
        ],
        'stats': track_stats(shown),
        'trimmed': bool(share.trim_ends),
        'expires_at': share.expires_at,
    }
