# GPS tracker integration

Protocol-neutral by design. Nothing in Django knows any tracker brand. Every device, whatever it
speaks, ends up calling **one normalized ingest API**.

```
tracker --raw TCP--> tracker_gateway (adapter per model) --HTTPS--> POST /api/v1/trackers/ingest/
tracker (HTTP/OsmAnd) -----------------------------------------------> GET  /api/v1/trackers/osmand/
tracker (own firmware, e.g. ESP32) ----------------------------------> POST /api/v1/trackers/ingest/  (Tracker token)
```

## Choosing your tracker later
1. Does it send **HTTP/OsmAnd-style** requests (Traccar Client, many Android apps, some trackers)?
   Nothing else is needed: point it at `/api/v1/trackers/osmand/`.
2. Does it send **raw TCP** (GT06/Concox, Teltonika, JT808...)? Run the gateway on a small VPS and
   add one adapter file for that model (see `tracker_gateway/adapters/base.py`). Trackers need a
   public IP and port, which ordinary HTTP-only hosts do not provide.
3. Your own firmware? Call the ingest API directly with the tracker's token.

## Register a tracker
`POST /api/v1/trackers/` (needs `telemetry.manage`): `{name, identifier, vehicle?, protocol?}`.
`identifier` is the device's IMEI/serial, unique across the system. The response includes `token`
**once** (only a hash is stored). `PATCH /trackers/<id>/` renames or (re)assigns the vehicle,
`POST /trackers/<id>/revoke/` disables it. Positions are stored against the vehicle the tracker was
on when they arrived.

## Normalized position
| field | notes |
|---|---|
| `latitude`, `longitude`, `observed_at` | required. `observed_at` ISO 8601, not >5 min in the future, not >30 days old |
| `speed_kmh`, `heading` (0-360), `altitude_m`, `satellites`, `hdop` | optional |
| `ignition` (bool), `odometer_m`, `battery_v` | optional |
| `extra` | optional object, max 2 KB, anything else the device reports |

## Ingest
`POST /api/v1/trackers/ingest/` with `{identifier, positions: [...]}`, 1-500 positions.
* Gateway: `Authorization: Gateway <TRACKER_GATEWAY_KEY>` (server env var; empty disables it).
* Device: `Authorization: Tracker <token>`. The identifier is taken from the token, never the body.

Response `{accepted, duplicates}`. Resending a fix (same `observed_at`) is a harmless duplicate.
`404` = unknown or revoked tracker (the gateway then drops the connection). `400` = bad data, do not resend.

### OsmAnd-style
`GET /api/v1/trackers/osmand/?id=<identifier>&token=<token>&lat=&lon=&timestamp=&speed=&bearing=&altitude=&hdop=`
`speed` is in **knots** there (converted to km/h). `timestamp` is unix seconds/ms or ISO 8601 (default: now).

## Monitoring
* `GET /trackers/` list (vehicle-scoped; unassigned trackers only for people who can manage them)
* `GET /trackers/fleet/` latest position + `state` per tracker: `moving` (>=3 km/h), `idle`, `offline` (silent >10 min)
* `GET /trackers/history/?vehicle=&from=&to=&limit=` oldest first, max 5000 points / 31 days

Retention: run `python manage.py purge_tracker_positions --days 90` daily.

## Gateway
`tracker_gateway/` (standard library only):
`BACKEND_URL=... GATEWAY_KEY=... LISTEN=5023:jsonlines python gateway.py`
`LISTEN` maps one port per protocol. `python simulate.py --identifier <imei>` plays a test route.
Add a model: write an `Adapter` (`feed(bytes) -> Result(identifier, positions, reply)`) and register it.
Tests: `cd tracker_gateway && python -m unittest discover -s tests`.

Deployment: a small VPS, open the chosen port(s), run under systemd/Docker, set the same
`TRACKER_GATEWAY_KEY` on the API and gateway, restrict `/ingest/` to HTTPS.

## In the apps
* **Web** (`TRACKING` tab): live fleet map, per-vehicle route trail (1/6/24 h), and, for people with
  `telemetry.manage`, add/assign/remove trackers. The tracker key is shown once on registration.
* **Flutter** (More > Vehicle tracking): read-only live map and route history.
* **Trips (Flutter):** when the selected vehicle's tracker has reported in the last 10 minutes, a
  trip is recorded from the tracker's positions instead of the phone's GPS (no location permission
  needed, works with the phone in a pocket). Otherwise it falls back to the phone as before.
