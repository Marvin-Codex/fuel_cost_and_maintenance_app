import asyncio
import json
import os
import sys
import threading
import unittest
from http.server import BaseHTTPRequestHandler, HTTPServer

sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))

import gateway  # noqa: E402
from adapters import JsonLinesAdapter  # noqa: E402


class AdapterTests(unittest.TestCase):
    def test_identifies_and_parses_positions_split_across_packets(self):
        a = JsonLinesAdapter()
        r1 = a.feed(b'{"id": "abc123"}\n{"lat": 0.3, "lo')
        self.assertEqual(r1.identifier, 'abc123')
        self.assertEqual(r1.reply, b'OK\n')
        r2 = a.feed(b'n": 32.5, "speed": 40, "ignition": true}\n')
        self.assertEqual(r2.positions, [{'latitude': 0.3, 'longitude': 32.5, 'speed_kmh': 40, 'ignition': True}])

    def test_garbage_gets_an_error_reply_not_a_crash(self):
        r = JsonLinesAdapter().feed(b'not json\n')
        self.assertEqual((r.reply, r.positions), (b'ERR\n', []))

    def test_endless_line_is_refused(self):
        with self.assertRaises(ValueError):
            JsonLinesAdapter().feed(b'x' * 70000)


class FakeBackend:
    """Stands in for Django: records posts, answers with a scripted status."""

    def __init__(self):
        self.posts, self.status = [], 200

        outer = self

        class H(BaseHTTPRequestHandler):
            def do_POST(self):
                body = json.loads(self.rfile.read(int(self.headers['Content-Length'])))
                outer.posts.append((self.headers['Authorization'], body))
                self.send_response(outer.status)
                self.end_headers()
                self.wfile.write(b'{}')

            def log_message(self, *a):
                pass

        self.server = HTTPServer(('127.0.0.1', 0), H)
        threading.Thread(target=self.server.serve_forever, daemon=True).start()
        self.url = f'http://127.0.0.1:{self.server.server_port}'


class GatewayTests(unittest.IsolatedAsyncioTestCase):
    async def asyncSetUp(self):
        gateway.BATCH_SECONDS = 0.1
        self.fake = FakeBackend()
        backend = gateway.Backend(self.fake.url, 'KEY')
        self.server = await asyncio.start_server(
            lambda r, w: gateway.handle(r, w, JsonLinesAdapter, backend), '127.0.0.1', 0)
        self.port = self.server.sockets[0].getsockname()[1]

    async def asyncTearDown(self):
        self.server.close()
        self.fake.server.shutdown()

    async def talk(self, *lines, wait=0.5):
        reader, writer = await asyncio.open_connection('127.0.0.1', self.port)
        for line in lines:
            writer.write(json.dumps(line).encode() + b'\n')
        await writer.drain()
        await asyncio.sleep(wait)
        replies = await asyncio.wait_for(reader.read(1024), 1)
        writer.close()
        return replies

    async def test_forwards_positions_with_the_gateway_key(self):
        replies = await self.talk({'id': 'T-1'}, {'lat': 0.3, 'lon': 32.5, 'time': '2026-12-22T10:00:00Z'})
        self.assertEqual(replies, b'OK\nOK\n')
        auth, body = self.fake.posts[0]
        self.assertEqual(auth, 'Gateway KEY')
        self.assertEqual(body['identifier'], 'T-1')
        self.assertEqual(body['positions'][0]['latitude'], 0.3)

    async def test_positions_before_login_are_held_until_the_tracker_identifies(self):
        await self.talk({'lat': 0.3, 'lon': 32.5, 'time': '2026-12-22T10:00:00Z'}, {'id': 'T-2'})
        self.assertEqual(self.fake.posts[0][1]['identifier'], 'T-2')

    async def test_unknown_tracker_connection_is_closed_and_not_resent(self):
        self.fake.status = 404
        await self.talk({'id': 'nope'}, {'lat': 1, 'lon': 1, 'time': '2026-12-22T10:00:00Z'}, wait=0.6)
        self.assertEqual(len(self.fake.posts), 1)

    async def test_backend_outage_keeps_positions_for_a_later_retry(self):
        self.fake.status = 503
        reader, writer = await asyncio.open_connection('127.0.0.1', self.port)
        for line in ({'id': 'T-3'}, {'lat': 1, 'lon': 1, 'time': '2026-12-22T10:00:00Z'}):
            writer.write(json.dumps(line).encode() + b'\n')
        await writer.drain()
        await asyncio.sleep(0.4)
        self.fake.status = 200
        await asyncio.sleep(0.4)
        writer.close()
        self.assertEqual(self.fake.posts[-1][0], 'Gateway KEY')
        self.assertTrue(any(p[1]['positions'] for p in self.fake.posts if self.fake.status == 200))
        self.assertGreaterEqual(len(self.fake.posts), 2)


if __name__ == '__main__':
    unittest.main()
