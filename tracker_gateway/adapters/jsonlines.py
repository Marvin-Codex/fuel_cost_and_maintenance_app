"""Reference adapter: one JSON object per line over TCP. Used by the simulator and in tests, and
handy for custom firmware (ESP32 + GPS module) that can write its own protocol.

    {"id": "356307042441013"}                                   <- identify (first line)
    {"lat": 0.3476, "lon": 32.5825, "time": "2026-12-22T10:00:00Z", "speed": 42, "ignition": true}

Replies "OK\\n" to every line so the sender knows it was received.
"""
from .base import Adapter, Result

FIELD_MAP = {
    'lat': 'latitude', 'lon': 'longitude', 'time': 'observed_at', 'speed': 'speed_kmh',
    'heading': 'heading', 'alt': 'altitude_m', 'sats': 'satellites', 'hdop': 'hdop',
    'ignition': 'ignition', 'odometer': 'odometer_m', 'battery': 'battery_v',
}


class JsonLinesAdapter(Adapter):
    name = 'jsonlines'

    def __init__(self):
        self._buffer = b''

    def feed(self, data: bytes) -> Result:
        import json
        self._buffer += data
        result = Result()
        *lines, self._buffer = self._buffer.split(b'\n')
        if len(self._buffer) > 65536:  # a line that never ends is not a device we want
            raise ValueError('line too long')
        for raw in lines:
            raw = raw.strip()
            if not raw:
                continue
            try:
                obj = json.loads(raw)
            except ValueError:
                result.reply += b'ERR\n'
                continue
            if 'id' in obj:
                result.identifier = str(obj['id'])
            if 'lat' in obj and 'lon' in obj:
                result.positions.append({FIELD_MAP[k]: v for k, v in obj.items() if k in FIELD_MAP})
            result.reply += b'OK\n'
        return result
