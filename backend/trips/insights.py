"""Driving insights from a recorded trail: harsh braking/acceleration, speeding, idling, a score.

Pure functions over the same point dicts as `track_stats`, so web and mobile show the same results.
Acceleration is only judged between fixes 0.5-10 s apart; sparser trails cannot show it reliably.
"""
from .track import STOPPED_KMH, haversine_m

HARSH_ACCEL_MS2 = 2.8
HARSH_BRAKE_MS2 = -3.0
MAX_PLAUSIBLE_MS2 = 10.0  # beyond this it is a GPS glitch, not driving
MIN_DT, MAX_DT = 0.5, 10.0
SPEEDING_KMH = 100.0
IDLE_MIN_SECONDS = 120
MERGE_WITHIN_SECONDS = 3


def _speeds_kmh(points):
    """Per point: the device's reading, else the speed of the segment arriving at it."""
    out = []
    for i, p in enumerate(points):
        v = p.get('speed_kmh')
        if v is None and i > 0:
            a = points[i - 1]
            dt = (p['timestamp'] - a['timestamp']).total_seconds()
            if dt > 0:
                v = haversine_m(a['latitude'], a['longitude'], p['latitude'], p['longitude']) / dt * 3.6
        out.append(v if v is not None else (0.0 if i == 0 else None))
    return out


def _event(kind, point, start, **extra):
    return {
        'type': kind,
        'timestamp': point['timestamp'],
        'offset_seconds': round((point['timestamp'] - start).total_seconds(), 1),
        'latitude': point['latitude'],
        'longitude': point['longitude'],
        **extra,
    }


def driving_insights(points, distance_km=None):
    result = {
        'events': [], 'harsh_braking': 0, 'harsh_acceleration': 0, 'speeding': 0,
        'idle_seconds': 0, 'idle_stops': 0, 'score': None,
    }
    if len(points) < 2:
        return result
    start = points[0]['timestamp']
    speeds = _speeds_kmh(points)
    events = []

    # Harsh braking / acceleration.
    for i in range(1, len(points)):
        v1, v2 = speeds[i - 1], speeds[i]
        dt = (points[i]['timestamp'] - points[i - 1]['timestamp']).total_seconds()
        if v1 is None or v2 is None or not (MIN_DT <= dt <= MAX_DT):
            continue
        a = (v2 - v1) / 3.6 / dt
        if abs(a) > MAX_PLAUSIBLE_MS2:
            continue
        kind = 'harsh_acceleration' if a >= HARSH_ACCEL_MS2 else 'harsh_braking' if a <= HARSH_BRAKE_MS2 else None
        if not kind:
            continue
        ev = _event(kind, points[i], start, value=round(a, 2), speed_kmh=round(v2, 1))
        last = next((e for e in reversed(events) if e['type'] == kind), None)
        if last and (ev['timestamp'] - last['timestamp']).total_seconds() <= MERGE_WITHIN_SECONDS:
            if abs(ev['value']) > abs(last['value']):
                events[events.index(last)] = ev  # one manoeuvre, keep its strongest moment
            continue
        events.append(ev)

    # Speeding: each continuous run above the limit is one event.
    run = None
    for p, v in zip(points, speeds):
        if v is not None and v > SPEEDING_KMH:
            if run is None:
                run = {'first': p, 'max': v, 'at': p, 'last': p}
            else:
                run['last'] = p
                if v > run['max']:
                    run['max'], run['at'] = v, p
        elif run is not None:
            events.append(_event('speeding', run['at'], start, speed_kmh=round(run['max'], 1),
                                 limit_kmh=SPEEDING_KMH,
                                 duration_seconds=int((run['last']['timestamp'] - run['first']['timestamp']).total_seconds())))
            run = None
    if run is not None:
        events.append(_event('speeding', run['at'], start, speed_kmh=round(run['max'], 1), limit_kmh=SPEEDING_KMH,
                             duration_seconds=int((run['last']['timestamp'] - run['first']['timestamp']).total_seconds())))

    # Idling: stationary stretches of at least IDLE_MIN_SECONDS.
    idle_total, idle_stops, since, first_i = 0.0, 0, None, None

    def close(end_i):
        nonlocal idle_total, idle_stops
        secs = (points[end_i]['timestamp'] - points[first_i]['timestamp']).total_seconds()
        if secs >= IDLE_MIN_SECONDS:
            idle_total += secs
            idle_stops += 1
            events.append(_event('idle', points[first_i], start, duration_seconds=int(secs)))

    for i in range(1, len(points)):
        a, b = points[i - 1], points[i]
        dt = (b['timestamp'] - a['timestamp']).total_seconds()
        kmh = haversine_m(a['latitude'], a['longitude'], b['latitude'], b['longitude']) / dt * 3.6 if dt > 0 else 0
        if kmh < STOPPED_KMH:
            if first_i is None:
                first_i = i - 1
        elif first_i is not None:
            close(i - 1)
            first_i = None
    if first_i is not None:
        close(len(points) - 1)

    events.sort(key=lambda e: e['timestamp'])
    count = lambda kind: sum(1 for e in events if e['type'] == kind)  # noqa: E731
    result.update(
        events=events, harsh_braking=count('harsh_braking'), harsh_acceleration=count('harsh_acceleration'),
        speeding=count('speeding'), idle_seconds=int(idle_total), idle_stops=idle_stops,
    )
    if distance_km is not None and distance_km >= 0.2:
        weighted = 3 * result['harsh_braking'] + 2 * result['harsh_acceleration'] + 2 * result['speeding']
        per_10km = weighted / max(distance_km / 10, 1)
        result['score'] = max(0, round(100 - 10 * per_10km))
    return result
