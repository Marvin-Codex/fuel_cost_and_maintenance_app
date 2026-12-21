"""Place search for trip planning: community places first, then OpenStreetMap (Nominatim).

One endpoint so every client (web, Flutter) searches the same way and nobody needs a
client-side OSM proxy. Community results are live from our own database; OSM results are
fetched with a proper User-Agent, biased to Uganda and its neighbours (not restricted to
them, so cross-border trips still work), and cached. If OSM is down the community results
are still returned.
"""
import hashlib
import json
import os
import urllib.error
import urllib.parse
import urllib.request

from django.core.cache import cache
from django.db import models
from rest_framework.permissions import AllowAny
from rest_framework.response import Response
from rest_framework.throttling import ScopedRateThrottle
from rest_framework.views import APIView

from .models import Place

NOMINATIM_URL = os.environ.get('NOMINATIM_URL', 'https://nominatim.openstreetmap.org').rstrip('/')
USER_AGENT = os.environ.get('NOMINATIM_USER_AGENT', 'FuelMaintenanceApp/1.0 (trip planner)')
TIMEOUT = float(os.environ.get('NOMINATIM_TIMEOUT', '4'))
CACHE_TTL = int(os.environ.get('NOMINATIM_CACHE_TTL', '86400'))
# west, north, east, south: Uganda and its neighbours. A bias, not a limit.
VIEWBOX = '29.0,4.8,35.5,-2.0'
MIN_CHARS = 2
OSM_MIN_CHARS = 3
MAX_RESULTS = 8
COMMUNITY_MAX = 5
OSM_MAX = 5


def community_matches(query, limit=COMMUNITY_MAX):
    """Approved places whose name or address matches; names that start with the query first."""
    qs = Place.objects.filter(status=Place.Status.APPROVED).filter(
        models.Q(name__icontains=query) | models.Q(address_text__icontains=query)
    ).select_related('category')
    ranked = qs.annotate(
        rank=models.Case(
            models.When(name__istartswith=query, then=0),
            models.When(name__icontains=query, then=1),
            default=2,
            output_field=models.IntegerField(),
        )
    ).order_by('rank', '-verified', 'name')[:limit]
    return [
        {
            'source': 'community',
            'id': str(p.pk),
            'primary': p.name,
            'secondary': p.address_text,
            'kind': p.category.name,
            'lat': p.latitude,
            'lng': p.longitude,
        }
        for p in ranked
    ]


def _shape_osm(item):
    parts = [x.strip() for x in str(item.get('display_name', '')).split(',') if x.strip()]
    primary = str(item.get('name') or (parts[0] if parts else '')).strip()
    rest = parts[1:] if parts and parts[0] == primary else parts
    try:
        lat, lng = float(item['lat']), float(item['lon'])
    except (KeyError, TypeError, ValueError):
        return None
    if not primary:
        return None
    return {
        'source': 'osm',
        'id': str(item.get('place_id', '')),
        'primary': primary,
        'secondary': ' · '.join(rest),
        'kind': str(item.get('type') or item.get('category') or '').replace('_', ' ').title(),
        'lat': lat,
        'lng': lng,
    }


def osm_matches(query):
    """Nominatim results, cached. Returns [] when OSM cannot be reached."""
    key = 'geocode:' + hashlib.sha1(query.lower().encode()).hexdigest()
    cached = cache.get(key)
    if cached is not None:
        return cached
    params = urllib.parse.urlencode({
        'format': 'jsonv2', 'limit': OSM_MAX, 'q': query,
        'viewbox': VIEWBOX, 'accept-language': 'en',
    })
    request = urllib.request.Request(
        f'{NOMINATIM_URL}/search?{params}', headers={'User-Agent': USER_AGENT})
    try:
        with urllib.request.urlopen(request, timeout=TIMEOUT) as response:  # noqa: S310 - fixed https host
            data = json.loads(response.read().decode('utf-8'))
    except (urllib.error.URLError, TimeoutError, ValueError, OSError):
        return []  # not cached: try again next time
    shaped = [s for s in (_shape_osm(i) for i in data if isinstance(i, dict)) if s]
    cache.set(key, shaped, CACHE_TTL)
    return shaped


def _near_duplicate(osm, community):
    """An OSM hit that is the same named thing as a community place is noise."""
    for c in community:
        if (abs(c['lat'] - osm['lat']) < 0.0015 and abs(c['lng'] - osm['lng']) < 0.0015
                and c['primary'].lower() == osm['primary'].lower()):
            return True
    return False


class PlaceSearchView(APIView):
    """GET /api/v1/place-search/?q=  -> {results: [{source, id, primary, secondary, kind, lat, lng}]}"""

    permission_classes = [AllowAny]
    throttle_classes = [ScopedRateThrottle]
    throttle_scope = 'places_read'

    def get(self, request):
        query = ' '.join(request.query_params.get('q', '').split())[:100]
        if len(query) < MIN_CHARS:
            return Response({'results': []})
        community = community_matches(query)
        osm = []
        if len(query) >= OSM_MIN_CHARS:
            osm = [o for o in osm_matches(query) if not _near_duplicate(o, community)]
        return Response({'results': (community + osm)[:MAX_RESULTS]})
