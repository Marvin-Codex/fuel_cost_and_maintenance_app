"""The only thing a new tracker model needs: an Adapter subclass.

An adapter is created per TCP connection and fed the raw bytes as they arrive (frames can be
split or glued together by TCP, so keep a buffer). It returns what it understood and any bytes
to send back to the device (login ack, position ack...). It never talks to the network or to
Django: the gateway does that. To add a model, subclass, implement `feed`, and register it in
adapters/__init__.py. See docs/TRACKERS.md for the position fields.
"""
from dataclasses import dataclass, field


@dataclass
class Result:
    identifier: str | None = None          # set when the device identifies itself (IMEI / serial)
    positions: list[dict] = field(default_factory=list)   # normalized positions (see docs)
    reply: bytes = b''                     # bytes to write back to the device, if any


class Adapter:
    name = 'base'

    def feed(self, data: bytes) -> Result:  # pragma: no cover - interface
        raise NotImplementedError
