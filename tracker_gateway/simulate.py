"""Pretend to be a tracker: drives a short route through Kampala and sends it to the gateway.

    python simulate.py --identifier 356307042441013 --host localhost --port 5023
"""
import argparse
import json
import socket
import time
from datetime import datetime, timezone

ROUTE = [(0.3476, 32.5825), (0.3510, 32.5870), (0.3555, 32.5920), (0.3610, 32.5985), (0.3665, 32.6040)]


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('--identifier', required=True)
    parser.add_argument('--host', default='localhost')
    parser.add_argument('--port', type=int, default=5023)
    parser.add_argument('--interval', type=float, default=2)
    args = parser.parse_args()
    with socket.create_connection((args.host, args.port)) as sock:
        sock.sendall(json.dumps({'id': args.identifier}).encode() + b'\n')
        for lat, lon in ROUTE:
            fix = {'lat': lat, 'lon': lon, 'time': datetime.now(timezone.utc).isoformat(),
                   'speed': 35, 'ignition': True, 'battery': 12.6}
            sock.sendall(json.dumps(fix).encode() + b'\n')
            print('sent', fix, sock.recv(64))
            time.sleep(args.interval)


if __name__ == '__main__':
    main()
