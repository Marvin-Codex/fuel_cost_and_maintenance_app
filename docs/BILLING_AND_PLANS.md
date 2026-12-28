# Packages, limits and manual billing

One permission system: `backend/access/` (the old `accounts` organization/subscription permission code and its endpoints are removed; the legacy tables remain only as unused history).

## What a package decides
`allowed = (role permissions + member grants) ∩ package ceiling − member denies`. A role that is allowed something the package lacks gets `403 {"code":"plan_required","permission","feature","required_plan"}`; both apps turn that into an upgrade prompt. A plain role denial stays `permission_denied`.

| Package | Vehicles | Members | Share links | Drivers | Features |
|---|---|---|---|---|---|
| Personal (free) | 1 | 1 | 0 | 0 | core logging, basic analytics, local reminders |
| Personal Pro | 5 | 1 | 10 | 0 | + costs.view, fuel.alerts, trips.share, reminders.push, predictions.use, analytics.export, telemetry.manage |
| Group | 5 | 3 | 25 | 3 | Pro + members |
| Enterprise | unlimited | unlimited | unlimited | unlimited | everything (contact sales, granted by admin) |

Prices live in `Plan.price_config` (`{"monthly": 10000, "currency": "UGX"}`; Superadmin can edit). Defaults were seeded by migration `access.0006`.

## Vehicle limit rules
* Only **active** vehicles use a slot; deactivating/deleting frees it. Reactivating (button or editing status back to active) re-checks the limit.
* Over the limit (expiry/downgrade) nothing is deleted. The oldest `limit` active vehicles stay editable; the rest are **read-only** (`plan_read_only` on the vehicle, `403 vehicle_read_only` on any write to it, listed in `read_only_vehicles` of `/auth/me/access/`).
* Offline-created vehicles the server refuses stay on the phone and in the sync queue; the app says so once and they upload after an upgrade.

## Billing flow (manual mobile money)
1. Set `BILLING_PAY_NUMBER` (and `BILLING_PAY_NAME`, `BILLING_CURRENCY`) in the backend environment.
2. Customer (needs `billing.manage`) opens **Billing**, picks a package + months, pays that number, then submits payer phone, transaction reference and up to 5 screenshots (`POST /api/v1/billing/requests/`, multipart). Images are re-encoded and stored in the database; only the sender and staff can fetch them.
3. Staff or superuser opens **Payments** (dashboard sidebar for staff, `/super-admin/payments`) and approves, or rejects with a **required message**. The customer gets a push and sees the result in Billing.
4. Approval starts a 30-day × months period (same package = extends the current period). When it ends the workspace falls back to the free package (lazily on each request, and by `python manage.py expire_plans`, schedule it daily).
5. **Downgrade**: Billing → "Downgrade to Free" schedules it for the end of the paid period (cancellable); history shows every upgrade, renewal, downgrade and expiry.
6. Superusers can set a package directly: `POST /api/v1/billing/admin/workspaces/<id>/grant/ {plan, months, note}` (months 0 = no expiry).

Sign-up never grants a paid package; the chosen plan only opens the payment form after first login.

## Operations
* `pip install -r requirements.txt && python manage.py migrate`
* Schedule hourly `send_reminder_pushes` and daily `expire_plans`.
* Flutter: `flutter pub get` (adds `image_picker`), `flutter analyze`, `flutter test`.

Devices are tied to vehicles: every GPS tracker / OBD gateway must be fitted to a vehicle, and a vehicle can carry one GPS tracker and one OBD gateway (not two of a kind). Revoke a device to fit a replacement.

## Amount paid and expiry

- The payment form asks for the amount the customer sent (`amount_paid`); staff see it next to the expected amount and a mismatch is flagged.
- Expiry is applied inside `resolve_access`, so every server path (API, push jobs) sees an expired plan as Free.
- The Flutter app also judges expiry on the device clock (`Access.isExpired`): once `plan_expires_at` has passed, even offline, permissions fall back to the Free set, limits to Free limits, and vehicles beyond the Free limit become read-only.
- Run `python manage.py migrate` for `billing.0002_amount_paid` and `0003_proofs_as_files`.

## 30-day online check-in (Flutter)

The phone records the last time it reached the server (`last_online_check`, updated whenever an access snapshot is fetched). After 30 days without one:
- **Paid packages**: the app shows a "Go online to continue" screen until a sync succeeds (offline records stay on the phone).
- **Free package**: only a "You haven't synced in N days" banner with a Sync now button.

### Clock tampering

`TrustedClock` (Flutter) keeps a high-water mark of the latest time seen; expiry and the 30-day check-in use it, so it never runs backwards. If the device clock reads earlier than the mark (5 min tolerance), paid packages are locked until an online sync, which re-anchors to the `server_time` returned by `/api/me/access/`.

## Rooted / jailbroken phones

In release builds the app checks the phone at startup (native `fuelapp/integrity` channel: `su`/Magisk files and test-keys on Android; jailbreak files and a sandbox write test on iOS). If it looks compromised the app shows "This device is not supported" and starts nothing (no push, no background sync). This is app-side only; nothing is sent to the server. Debug builds and emulators are exempt. Hidden root (e.g. Magisk DenyList) can bypass it.

## Signed-in sessions

Each login creates an `accounts.UserSession` and puts its id in the JWTs (`sid` claim). Revoking the session (`DELETE /api/v1/auth/sessions/<id>/`, `POST .../sessions/revoke-others/`) ends both its access and refresh tokens. Changing the password revokes every other session, voids older tokens that have no `sid` (`User.tokens_valid_after`), and returns a fresh token pair for the current device. Run `python manage.py migrate` for `accounts.0006`.

## Payment screenshots (files under MEDIA_ROOT)

Proofs are recompressed JPEGs saved as files at `MEDIA_ROOT/payment_proofs/YYYY/MM/<random>.jpg` (`MEDIA_ROOT` env var, default `backend/media/`; mount a persistent disk there in production and back it up). They are deliberately **not** served from `MEDIA_URL`: the authenticated endpoint `/api/v1/billing/requests/<id>/proofs/<n>/` streams them only to the customer who sent them or platform staff. Deleting a request deletes its files. Migration `0003` moves any proofs already stored in the database into files.
