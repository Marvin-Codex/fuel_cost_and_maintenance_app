# Places API (community map, phase 1)

Global community data: **not** workspace-scoped, no `X-Workspace` needed. Reads are public;
writes need a JWT; curation needs `is_staff`/`is_superuser`. Base: `/api/v1/`.

| Method & path | Who | Notes |
|---|---|---|
| `GET place-categories/` | anyone | unpaginated list |
| `GET places/` | anyone | paginated, name order. Filters: `category=slug[,slug]`, `q=`, `mine=true` (login) |
| `GET places/?lat=&lng=&radius=&limit=` | anyone | nearby: radius metres (default 5000, max 50000), limit (default 50, max 200). Sorted by `distance_m`. Same `{count,next,previous,results}` envelope, never more pages |
| `GET places/{id}/` | anyone | approved only; creator also sees own pending; staff sees all |
| `POST places/` | login | user -> `pending`; staff -> `approved` + `verified`. 400 `duplicate_place` if same name+category within 100 m |
| `PATCH places/{id}/`, `DELETE` | staff | |
| `POST places/{id}/approve/`, `/hide/` | staff | |
| `GET places/{id}/reviews/` | anyone | published, newest first, paginated |
| `POST places/{id}/reviews/` | login | `{rating 1-5, text}`; creates (201) or updates own (200). Approved places only |
| `DELETE places/{id}/reviews/` | login | removes own review |

Throttles (settings `DEFAULT_THROTTLE_RATES`): `places_read` 120/min, `places_write` 30/hour
(env `PLACES_READ_RATE` / `PLACES_WRITE_RATE`). 429 includes `Retry-After`.

Setup: `python manage.py migrate && python manage.py seed_places [--demo]`.
Tests: `python manage.py test places`.

## Place search (trip planning)

`GET /api/v1/place-search/?q=<text>` — public, throttled with `places_read`.

Returns `{results: [{source, id, primary, secondary, kind, lat, lng}]}` (max 8): approved community
places whose name or address matches (names starting with the query first), followed by
OpenStreetMap/Nominatim results biased to Uganda and its neighbours. Needs 2+ characters
(OSM results from 3+). OSM answers are cached (`NOMINATIM_CACHE_TTL`, default 1 day); if OSM is
unreachable only community results are returned. Env: `NOMINATIM_URL`, `NOMINATIM_USER_AGENT`,
`NOMINATIM_TIMEOUT`.
