"""Tracker TCP gateway: accepts raw device connections, decodes them with an adapter, and
forwards normalized positions to the Django API. Standard library only.

    BACKEND_URL=https://api.example.com  GATEWAY_KEY=...  LISTEN=5023:jsonlines  python gateway.py

LISTEN is a comma list of port:adapter pairs, one port per tracker model/protocol.
"""
import asyncio
import json
import logging
import os
import urllib.error
import urllib.request

from adapters import ADAPTERS

log = logging.getLogger('gateway')
BATCH_SECONDS = float(os.environ.get('BATCH_SECONDS', '2'))
BATCH_MAX = 200
IDLE_TIMEOUT = float(os.environ.get('IDLE_TIMEOUT', '600'))


class Backend:
    def __init__(self, url, key, timeout=10):
        self.url, self.key, self.timeout = url.rstrip('/'), key, timeout

    def _post(self, identifier, positions):
        body = json.dumps({'identifier': identifier, 'positions': positions}).encode()
        request = urllib.request.Request(
            f'{self.url}/api/v1/trackers/ingest/', data=body, method='POST',
            headers={'Content-Type': 'application/json', 'Authorization': f'Gateway {self.key}'})
        try:
            with urllib.request.urlopen(request, timeout=self.timeout) as response:
                return response.status
        except urllib.error.HTTPError as error:
            return error.code
        except (urllib.error.URLError, TimeoutError, OSError):
            return None  # backend unreachable

    async def send(self, identifier, positions):
        """Returns 'ok', 'unknown' (backend does not know this tracker), 'rejected' (bad data,
        do not resend) or 'retry' (try again later)."""
        status = await asyncio.to_thread(self._post, identifier, positions)
        if status == 200:
            return 'ok'
        if status == 404:
            return 'unknown'
        if status in (400, 401, 403):
            return 'rejected'
        return 'retry'


async def handle(reader, writer, adapter_cls, backend):
    peer = writer.get_extra_info('peername')
    adapter = adapter_cls()
    identifier = None
    pending = []
    log.info('connected %s', peer)

    async def flush():
        nonlocal pending
        while pending and identifier:
            batch, rest = pending[:BATCH_MAX], pending[BATCH_MAX:]
            outcome = await backend.send(identifier, batch)
            if outcome == 'retry':
                return  # keep them and try on the next tick
            pending = rest
            if outcome == 'unknown':
                log.warning('unknown tracker %s, closing', identifier)
                raise ConnectionAbortedError

    try:
        while True:
            try:
                data = await asyncio.wait_for(reader.read(4096), timeout=BATCH_SECONDS)
            except asyncio.TimeoutError:
                await flush()
                continue
            if not data:
                break
            result = adapter.feed(data)
            if result.identifier:
                identifier = result.identifier
            pending.extend(result.positions)
            if result.reply:
                writer.write(result.reply)
                await writer.drain()
            if len(pending) >= BATCH_MAX:
                await flush()
    except (ConnectionAbortedError, ConnectionResetError, ValueError) as error:
        log.info('closing %s: %r', peer, error)
    finally:
        try:
            await flush()
        except ConnectionAbortedError:
            pass
        writer.close()
        log.info('disconnected %s', peer)


async def main():
    logging.basicConfig(level=os.environ.get('LOG_LEVEL', 'INFO'))
    backend = Backend(os.environ['BACKEND_URL'], os.environ['GATEWAY_KEY'])
    servers = []
    for entry in os.environ.get('LISTEN', '5023:jsonlines').split(','):
        port, _, name = entry.strip().partition(':')
        adapter_cls = ADAPTERS[name]
        servers.append(await asyncio.start_server(
            lambda r, w, c=adapter_cls: handle(r, w, c, backend), '0.0.0.0', int(port)))
        log.info('listening on %s with adapter %s', port, name)
    await asyncio.gather(*(s.serve_forever() for s in servers))


if __name__ == '__main__':
    asyncio.run(main())
