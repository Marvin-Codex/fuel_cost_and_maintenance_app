# Trips: trails, replay, insights, fuel, sharing

- **Trail:** every point (time, position, speed, heading, altitude) is saved when a trip stops
  (`POST /trips/{id}/gps-points/batch/`, idempotent by timestamp). `GET /trips/{id}/track/` returns
  `points`, `stats`, `insights` and `fuel`.
- **Replay:** web `TripReplay.jsx`, Flutter `trip_replay_page.dart` (play, pause, reverse, ±10 s, 1-60x, seek, point table).
- **Insights:** rules live in three places and must stay in step: `backend/trips/insights.py`,
  `frontend/.../utils/drivingInsights.js`, `lib/features/trips/driving_insights.dart`.
  Saved trips use the backend; live trips and trackers compute on the client. Thresholds: harsh braking
  <= -3.0 m/s2, harsh acceleration >= +2.8 m/s2, speeding > 100 km/h, idle >= 120 s; only fixes 0.5-10 s apart count.
- **Fuel:** `backend/trips/fuel_efficiency.py`. Measured when the trip recorded fuel; otherwise estimated from the
  vehicle's last 5 full-tank refill intervals (only for people with `fuel.view`), else its measured trips. Always labelled.
- **Sharing:** `trips.edit` is needed to create/list/revoke links (`/trips/{id}/shares/`). Only a SHA-256 of the token is
  stored, so a link is shown once. Public read: `GET /api/v1/shared-trips/<token>/` (no login, throttled `shared_trip`,
  `no-store`). A link shows time, position and speed only: never plate, vehicle, driver, fuel or insights. By default the
  first/last 250 m are trimmed and place names are hidden. Max 30 days, 10 active links per trip. Expired, revoked and
  unknown links all return the same 404. Set `FRONTEND_URL` so links point at the deployed web app.
