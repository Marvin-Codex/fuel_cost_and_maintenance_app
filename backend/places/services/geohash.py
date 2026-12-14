BASE32 = '0123456789bcdefghjkmnpqrstuvwxyz'

EARTH_RADIUS_M = 6_371_008.8


def haversine_m(lat1, lng1, lat2, lng2):
    """Great-circle distance between two points in meters."""
    import math

    phi1, phi2 = math.radians(lat1), math.radians(lat2)
    dphi = math.radians(lat2 - lat1)
    dlam = math.radians(lng2 - lng1)
    a = math.sin(dphi / 2) ** 2 + math.cos(phi1) * math.cos(phi2) * math.sin(dlam / 2) ** 2
    return 2 * EARTH_RADIUS_M * math.asin(math.sqrt(a))


def encode_geohash(lat, lng, precision=5):
    """Encode lat/lng to a geohash string of the given precision."""
    lat_interval, lng_interval = [-90.0, 90.0], [-180.0, 180.0]
    bits = [16, 8, 4, 2, 1]
    bit = 0
    ch = 0
    even = True
    chars = []

    while len(chars) < precision:
        if even:
            mid = (lng_interval[0] + lng_interval[1]) / 2
            if lng > mid:
                ch |= bits[bit]
                lng_interval[0] = mid
            else:
                lng_interval[1] = mid
        else:
            mid = (lat_interval[0] + lat_interval[1]) / 2
            if lat > mid:
                ch |= bits[bit]
                lat_interval[0] = mid
            else:
                lat_interval[1] = mid

        even = not even
        if bit < 4:
            bit += 1
        else:
            chars.append(BASE32[ch])
            bit = 0
            ch = 0

    return ''.join(chars)


def decode_geohash_bounds(geohash):
    """Decode a geohash cell to (min_lat, min_lng, max_lat, max_lng)."""
    lat_interval, lng_interval = [-90.0, 90.0], [-180.0, 180.0]
    even = True
    for ch in geohash:
        idx = BASE32.index(ch)
        for bit in [16, 8, 4, 2, 1]:
            if even:
                mid = (lng_interval[0] + lng_interval[1]) / 2
                if idx & bit:
                    lng_interval[0] = mid
                else:
                    lng_interval[1] = mid
            else:
                mid = (lat_interval[0] + lat_interval[1]) / 2
                if idx & bit:
                    lat_interval[0] = mid
                else:
                    lat_interval[1] = mid
            even = not even
    return lat_interval[0], lng_interval[0], lat_interval[1], lng_interval[1]


def cells_to_bbox_union(cells):
    """
    Expand geohash cells to their union of bounding boxes.
    Returns a list of (min_lat, min_lng, max_lat, max_lng) tuples,
    merged where they overlap.
    """
    boxes = [decode_geohash_bounds(cell) for cell in cells if cell]
    if not boxes:
        return []

    # Greedy merge: sort by min_lat then min_lng, merge overlapping boxes.
    boxes.sort()
    merged = [list(boxes[0])]
    for box in boxes[1:]:
        last = merged[-1]
        if (box[0] <= last[2] and box[2] >= last[0] and
                box[1] <= last[3] and box[3] >= last[1]):
            last[0] = min(last[0], box[0])
            last[1] = min(last[1], box[1])
            last[2] = max(last[2], box[2])
            last[3] = max(last[3], box[3])
        else:
            merged.append(list(box))
    return [tuple(b) for b in merged]
