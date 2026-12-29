# Security notes

`backend/accounts/test_security.py` is the automated attack suite. It sweeps every URL the project exposes, so new endpoints are covered automatically. It checks:

- anonymous callers get 401/403 on every non-public endpoint;
- one user can never list, read, edit or delete another user's objects (every list endpoint is crawled as the owner, then each returned id is attacked as a stranger);
- profile / registration / workspace edits cannot grant staff, superuser or a paid plan;
- forged, unsigned, refresh-as-access and deactivated-user tokens are rejected; sessions of other users cannot be revoked;
- sign-in is rate limited per address and per username; sign-up is rate limited.

Run it: `python manage.py test accounts.test_security`.

## Production checklist
- `DEBUG` is off unless `DEBUG=True` is set. Set `SECRET_KEY` (50+ random chars), `ALLOWED_HOSTS`, `CORS_ALLOWED_ORIGINS`.
- Behind HTTPS: `SECURE_PROXY_SSL=1`, then `SECURE_SSL_REDIRECT=1`, then `SECURE_HSTS_SECONDS=31536000`.
- `/api/schema/` and `/api/docs/` are staff-only unless `DEBUG` is on.
- Keep dependencies patched: `pip-audit -r backend/requirements.txt` and `npm audit --omit=dev`. Pillow has an advisory with no fixed release yet; payment images are re-encoded after validation, which limits exposure.
- The MapTiler key in `frontend/fuelmaintenance/.env` ships to browsers by design; restrict it by domain in the MapTiler dashboard.

## Incident history
Road reports are never deleted when they expire, are cleared or hidden; `purge_road_reports` does nothing unless `--days N` (N >= 365) is passed. `GET /api/v1/incident-stats/?period=week|month|3months|6months|year[&kind=][&status=]` (staff/superuser only) returns totals, ~1 km hotspot cells with repeat counts, per-day counts and up to 2,000 points. The web page lives at `/super-admin/incidents` and in the staff sidebar as INCIDENTS.

## Pictures

Uploads go through `gallery/processing.py`: the bytes must decode as JPEG/PNG/WebP (SVG and anything else is refused, 12 MB / 50 MP caps), then are re-encoded to WebP, which strips EXIF so no photo leaks its location. Public pictures live on Cloudflare R2 (or locally under `MEDIA_ROOT/avatars|places|reports|vehicles`, served at `/media/<folder>/...`; only those folders are ever served). Payment proofs stay private on default storage and are never reachable through the public picture storage. Uploads are rate limited (`media_upload`) and deletable by their owner or staff only.

### Setting up R2
1. Create a bucket in Cloudflare R2 and an API token with Object Read & Write for it.
2. Enable public access (a custom domain such as `media.<your domain>` is best) and note the host.
3. Set `R2_BUCKET`, `R2_ENDPOINT`, `R2_ACCESS_KEY_ID`, `R2_SECRET_ACCESS_KEY`, `R2_PUBLIC_DOMAIN` on the server and restart.

### Place and report pictures
`POST /api/v1/media/` (purpose `place` or `report`): signed-in users only, 5 pictures per person per place (3 per report), 30 per place. Pictures added by regular users to a place start as `pending` and only the uploader and moderators can see them until a moderator approves (web: Moderation > Photos; Flutter: Moderation > Photos). Moderators' own pictures publish immediately, as do report pictures (reports already have flags and auto-hide). "Taken on site" is set only when the photo's own GPS EXIF is within 300 m of the place, read before the EXIF is stripped.
