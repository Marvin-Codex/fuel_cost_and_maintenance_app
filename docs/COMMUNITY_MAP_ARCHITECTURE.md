# Community Map: Architecture & Implementation Spec

For Claude Code (or any AI) working in `backend/` and the Flutter app. Read the root `README.md` and `ACCESS_CONTROL_SPEC.md` first.

**Status:** design proposal. Nothing here is implemented or tested yet. Treat names, thresholds and TTLs as editable defaults.

---

## 1. Scope

A map where drivers can find and rate **mechanics** (with specializations and descriptions), **fuel stations** (with prices), **EV charging and battery-swap points**, and **places to rest or sleep**. They can also see crowd-reported **danger zones, traffic and roadworks**.

Content comes from three sources:
1. **Seed data** imported from OpenStreetMap / Open Charge Map.
2. **Staff** (you, curators), who add and edit places, specializations and descriptions.
3. **Users**, who suggest places, propose edits, rate, review, report prices and hazards, and flag bad content.

Staff review everything that is flagged, and can remove or restore anything.

**Non-goals for v1:** live traffic feeds, turn-by-turn navigation (hand off to the phone's maps app), payments, business-owner accounts, photo uploads.

**Hard rules**
- Offline-first: the map, nearby search, place details and reviews already downloaded work with no network. Writes queue and sync.
- Community data is **platform-level**, not workspace-level. Vehicles and fuel logs stay workspace-scoped (see the access spec); places, reviews and reports belong to no workspace.
- The server is the authority on moderation state. The client only displays it.

---

## 2. Actors and permissions

Community permissions are **platform-level** and are separate from the workspace roles in `ACCESS_CONTROL_SPEC.md`. Do not add them to workspace roles.

| Actor | How they are represented | Can do |
|---|---|---|
| Anonymous | no token | read cached data only (the app is usable offline with a cached area) |
| User | any registered account | suggest places, propose edits, review, report prices and hazards, vote, flag |
| Trusted user | `UserTrust.level >= 2` (earned) | same, but contributions are published without waiting |
| Curator | Django Group `Map Curators` (`is_staff`) | add, edit and approve places; manage specializations and categories; import data |
| Moderator | Django Group `Map Moderators` (`is_staff`) | review flags, hide or restore reviews, reports and places, suspend contributors |
| Superuser | `is_superuser` | everything, plus edit groups and trust thresholds |

Custom permissions on the `places` app (checked with `user.has_perm`):
`places.publish_place`, `places.manage_taxonomy`, `places.moderate_content`, `places.suspend_contributor`, `places.import_data`.

Suspended contributors can still read. Their writes return `403` with code `contributor_suspended`.

---

## 3. Data model

Two Django apps: **`places`** (long-lived things) and **`reports`** (short-lived things). Both use PostGIS (`django.contrib.gis`).

### 3.1 Taxonomy (database-driven, editable in admin)

```python
class Category(models.Model):             # mechanic, fuel, ev_charging, battery_swap, lodging...
    key = SlugField(unique=True)          # fixed identifier used by clients
    name = CharField(max_length=60)       # editable label
    icon = CharField(max_length=40)       # icon key the client maps to an icon
    color = CharField(max_length=9)
    attribute_schema = JSONField(default=dict)   # JSON Schema for Place.attributes
    is_active = BooleanField(default=True)
    sort_order = PositiveSmallIntegerField(default=0)

class Specialization(models.Model):       # filterable tags, scoped to a category
    category = ForeignKey(Category, related_name="specializations")
    key = SlugField()                     # unique together with category
    name = CharField(max_length=60)       # "Engine overhaul", "Auto electrical", "Motorcycles"...
    description = TextField(blank=True)
    is_active = BooleanField(default=True)
```

Mechanic specializations to seed: engine, transmission/gearbox, auto electrical, diagnostics (OBD), suspension and steering, brakes, tyres and wheel alignment, air conditioning, body work and panel beating, spraying, exhaust, motorcycles, trucks and buses, hybrid/EV, towing and recovery, mobile mechanic. Add more in admin without a release.

### 3.2 Place

```python
class Place(models.Model):
    id = UUIDField(primary_key=True, default=uuid4)
    category = ForeignKey(Category, on_delete=PROTECT)
    name = CharField(max_length=160)
    description = TextField(blank=True)            # staff-written or user-suggested, moderated
    location = PointField(geography=True)          # GiST index
    address_text = CharField(max_length=240, blank=True)
    phone = CharField(max_length=32, blank=True)
    whatsapp = CharField(max_length=32, blank=True)
    email = EmailField(blank=True)
    hours = JSONField(default=dict, blank=True)    # {"mon": ["08:00","18:00"], ..., "24h": false}
    specializations = ManyToManyField(Specialization, blank=True)
    attributes = JSONField(default=dict, blank=True)   # validated against category.attribute_schema
    source = CharField(choices=[("osm","OSM"),("ocm","Open Charge Map"),("staff","Staff"),("user","User")])
    external_id = CharField(max_length=40, null=True, blank=True)   # e.g. "node/123"; unique with source
    status = CharField(choices=[("pending","Pending"),("approved","Approved"),("hidden","Hidden")], default="pending", db_index=True)
    verified = BooleanField(default=False)         # a curator confirmed it exists and the contacts work
    rating_avg = FloatField(default=0)             # denormalized, updated on review write
    rating_count = PositiveIntegerField(default=0)
    created_by = ForeignKey(User, null=True, on_delete=SET_NULL)
    created_at, updated_at = DateTimeField(...)    # updated_at drives delta sync
    deleted_at = DateTimeField(null=True, blank=True)   # soft delete; clients receive it as a tombstone
```

Category-specific data lives in `attributes`, validated against the category's schema:

| Category | Attributes |
|---|---|
| mechanic | `vehicle_types[]`, `brands[]`, `services[]`, `price_band` (1-3), `mobile_service` (bool), `accepts_mobile_money` (bool), `languages[]`, `years_operating`, `staff_count` |
| fuel | `brand`, `fuel_types[]`, `has_shop`, `has_air`, `open_24h` |
| ev_charging | `connectors[]` (type, kW), `network`, `fee_note` |
| battery_swap | `operator`, `battery_types[]`, `swap_price` |
| lodging | `kind` (hotel, guest_house, rest_stop), `price_band`, `secure_parking`, `truck_parking`, `has_meals` |

Specializations are a real table because users filter and search by them. Everything else is JSON so a new attribute never needs a migration.

### 3.3 Community contributions

```python
class Review(models.Model):                  # unique(place, user)
    id = UUIDField(primary_key=True, default=uuid4)
    place, user, rating = PositiveSmallIntegerField()   # 1..5
    text = TextField(max_length=1500, blank=True)
    visited_verified = BooleanField(default=False)      # see section 6
    status = CharField(choices=[("published","Published"),("pending","Pending"),("hidden","Hidden")])
    client_id = CharField(max_length=64)                # idempotency
    created_at, edited_at

class ReviewVote(models.Model):              # "helpful"; unique(review, user)

class FuelPriceReport(models.Model):         # place(category=fuel), fuel_type, price, currency,
    ...                                      # reported_by, reported_at, client_id
class PlaceEditProposal(models.Model):       # a user's suggested change to an existing place
    place, proposed_by, changes = JSONField()   # {"phone": "...", "specializations": [ids]}
    status = pending | accepted | rejected; reviewed_by, reviewed_at, reason
```

`FuelPriceReport` rows are append-only. A current price per station and fuel type is the **median of reports from the last 72 hours** (needs at least 1; show "N reports, updated X ago"). Do not trust a single outlier.

### 3.4 Reports (hazards, traffic, roadworks)

```python
class Report(models.Model):
    id = UUIDField(primary_key=True, default=uuid4)
    type = CharField(choices=[("danger","Danger"),("accident","Accident"),("traffic","Traffic"),
                              ("roadwork","Road works"),("closure","Road closed"),("flood","Flooding"),
                              ("police","Checkpoint"),("hazard","Road hazard")])
    location = PointField(geography=True)
    radius_m = PositiveIntegerField(default=200)
    note = CharField(max_length=240, blank=True)
    severity = PositiveSmallIntegerField(default=1)       # 1..3
    created_by = ForeignKey(User, null=True, on_delete=SET_NULL)
    source = CharField(choices=[("user","User"),("staff","Staff")])   # staff can add official roadworks
    created_at = DateTimeField()
    expires_at = DateTimeField(db_index=True)
    confirmations = PositiveIntegerField(default=0)
    dismissals = PositiveIntegerField(default=0)
    status = CharField(choices=[("active","Active"),("expired","Expired"),("hidden","Hidden")], db_index=True)

class ReportVote(models.Model):    # unique(report, user); value = confirm | dismiss
```

Default lifetimes (editable in admin as `ReportTypeConfig`):

| Type | TTL | Notes |
|---|---|---|
| traffic | 3 h | extended by each confirmation |
| accident, hazard, police | 6 h | |
| flood, closure | 24 h | |
| danger | 7 d | show the age on screen and require a category, not free-text names |
| roadwork | 30 d | staff can enter these with an end date |

A confirmation extends `expires_at` by half the TTL. If `dismissals >= confirmations + 3`, the report goes to `hidden` automatically and appears in the moderation queue.

### 3.5 Moderation and trust

```python
class Flag(models.Model):                    # any user can flag any content
    target_type = CharField()                # place | review | report | proposal
    target_id = UUIDField()
    reason = CharField(choices=[("spam","Spam"),("wrong","Wrong or outdated"),("abusive","Abusive"),
                                ("unsafe","Unsafe or defamatory"),("duplicate","Duplicate"),("other","Other")])
    note = CharField(max_length=300, blank=True)
    flagged_by = ForeignKey(User); created_at
    status = CharField(choices=[("open","Open"),("upheld","Upheld"),("dismissed","Dismissed")])
    handled_by = ForeignKey(User, null=True); handled_at; resolution_note

class ModerationAction(models.Model):        # append-only audit log
    actor, action (hide|restore|approve|reject|edit|suspend), target_type, target_id,
    before = JSONField(), after = JSONField(), reason, created_at

class UserTrust(models.Model):
    user = OneToOneField(User)
    level = PositiveSmallIntegerField(default=0)    # 0 new, 1 basic, 2 trusted
    approved_count, rejected_count, upheld_flags_against
    suspended_until = DateTimeField(null=True)
```

Trust levels (editable):
- **0 (new):** places, edits and reviews wait in `pending`. Reports are published immediately (hazards are time-sensitive) but rate-limited.
- **1:** after 3 approved contributions: reviews publish immediately.
- **2:** after 20 approved contributions, 30-day-old account and no upheld flags: place suggestions and edits publish immediately.
- A staff action on a contribution (`reject`, upheld flag) lowers the author's level and can suspend them.

---

## 4. Moderation workflow

```
User suggests place ─▶ Place(status=pending) ─▶ curator queue ─▶ approve ─▶ approved (visible)
                                                  │                         ▲
                                                  └▶ reject ─▶ hidden       │ restore
Any content ─▶ Flag(open) ──▶ moderator queue ──▶ upheld  ─▶ hide + log + trust penalty
                              (N open flags auto-hide a    └▶ dismissed ─▶ no change
                               review or report pending review)
```

- **Auto-hide:** content with 3 open flags from distinct users is hidden until a moderator decides. This protects people without waiting for staff.
- **Staff can always** edit, hide, restore, merge duplicates and delete. Every action writes a `ModerationAction` row with the before and after values and a reason.
- **Soft delete only.** Removed content keeps its row, so clients receive a tombstone and delete their local copy.
- **Contributor feedback:** when a suggestion is rejected, the contributor sees the reason on their next sync ("Not accepted: duplicate of X").
- **v1 console is Django admin:** queues as filtered list views (`Place` pending, `Flag` open, `PlaceEditProposal` pending), bulk actions for approve and hide, an inline `ModerationAction` log, and a "merge duplicate" action. A React staff console comes later.

---

## 5. API (`/api/v1/`)

All write endpoints take a `client_id` for idempotency. Every refusal is HTTP 403/400 with a machine-readable `code`.

| Method and path | Who | Notes |
|---|---|---|
| `GET /places/?bbox=&category=&spec=&q=` | any | approved only; paginated |
| `GET /places/nearby/?lat=&lng=&radius=&category=&spec=` | any | `dwithin`; sorted by distance or rank |
| `GET /places/sync/?cells=&since=` | any | delta feed for offline packs (section 7) |
| `GET /places/{id}/` | any | includes `specializations`, `attributes`, current fuel prices |
| `POST /places/` | user | creates `pending`, or `approved` for trust 2 or staff |
| `POST /places/{id}/proposals/` | user | suggest an edit |
| `GET/POST /places/{id}/reviews/` | read: any; write: user | one per user; `PATCH` own within 30 days |
| `POST /reviews/{id}/helpful/` | user | |
| `POST /places/{id}/prices/` | user | fuel price report |
| `GET /reports/?bbox=&since=` | any | active only |
| `POST /reports/` | user | rate limit 10 per hour per user |
| `POST /reports/{id}/vote/` | user | `confirm` or `dismiss` |
| `POST /flags/` | user | |
| `GET /taxonomy/` | any | categories and specializations; cached by the client, with an `etag` |
| `/admin/...` | staff | Django admin: queues, merge, import |

Rating aggregates are updated in the same transaction as the review write (`select_for_update` on the place row).

---

## 6. Search, ranking and anti-abuse rules

**Spatial:** `Place.objects.filter(location__dwithin=(point, D(km=r)))` annotated with `Distance`; GiST index on `location`; composite index on `(category, status)`.

**Text:** `pg_trgm` on `name` plus a `SearchVector` over name, description and specialization names. Filters on specialization are exact (`specializations__key__in`).

**Ranking** (for "best near me"): a Bayesian average so one 5-star review does not beat 80 reviews:

```
score = (C * m + sum_of_ratings) / (C + n)      # C = 5 (confidence), m = global mean (≈3.8), n = review count
```
Sort by `score` within a distance band, then by distance. Verified places get a small boost.

**Verified visit:** a review is marked `visited_verified` if the device sent a location within 200 m of the place in the 6 hours before submitting. The app attaches the last known fix and its timestamp. The server checks it. Unverified reviews are allowed but shown with less weight (count at 0.5 in the aggregate).

**Rules**
- One review per user per place. Rating is required, text optional. Edits keep the original `created_at`, and the latest edit is shown.
- Duplicate detection when a place is suggested: same category within 50 m and fuzzy name match returns `possible_duplicate` with the existing place so the user can confirm or cancel.
- Rate limits (DRF throttles): reviews 20 per day, place suggestions 10 per day, reports 10 per hour, flags 30 per day.
- Phone numbers are business contacts only. Never store or show another user's location.
- Danger reports use a type and an optional short note. Never accept or show names of people. Staff can edit or hide a note.

---

## 7. Offline-first design (Flutter + Drift)

### 7.1 Local tables
`places`, `place_specializations`, `taxonomy_categories`, `taxonomy_specializations`, `reviews`, `fuel_prices`, `reports`, `map_packs` (which areas are downloaded, and when), `outbox` (queued writes). Every row carries `server_updated_at`. Local-only rows carry `sync_state` (`pending`, `accepted`, `rejected` + `reject_code`).

### 7.2 Area packs
- Divide the map into **geohash cells (precision 5, about 5 km)**. The home pack covers the cells around the user's last location and the cells along a planned route.
- `GET /places/sync/?cells=kyhd6,kyhd7&since=<cursor>` returns `{ upserts: [...], deleted: [ids], next_since }`. The first call has no `since` and returns a full pack. Later calls return only changes.
- Budget: about 1.5 MB per 20 cells without photos. The user can see and delete downloaded areas in Settings.
- Reports use the same pattern but are cached for minutes, not days. Clients delete reports locally when `expires_at` has passed, even offline.

### 7.3 Queries on device
"Nearby" is a bounding-box query on indexed `lat/lng` columns, then an exact Haversine distance sort in Dart. Specialization and category filters are local SQL joins. Search by name is local `LIKE` or FTS5 over the cached rows.

### 7.4 Outbox record types
`place.suggest`, `place.proposal`, `review.create`, `review.update`, `price.report`, `report.create`, `report.vote`, `flag.create`. These go through the existing `POST /api/v1/sync/` contract. Each item returns `accepted`, `pending_moderation` or `rejected(code)`. The UI shows a pending or rejected badge on the item. A rejected item is never dropped silently: the user can edit and resend it, or delete it.

### 7.5 Conflict rules
- Review: the server's `unique(place, user)` plus `client_id` makes creates idempotent. A second `review.create` for the same place is treated as an update.
- Place edits: last accepted proposal wins. Curators see a diff.
- Votes: idempotent by `(report, user)`.

### 7.6 Maps
Cache tiles for downloaded packs (`flutter_map_tile_caching`). Use a tile provider with a usage-friendly licence (MapTiler, Stadia, or self-hosted) instead of `tile.openstreetmap.org`, whose policy as far as I know doesn't allow heavy app traffic. Show the required "© OpenStreetMap contributors" attribution.

---

## 8. Data seeding

`python manage.py import_osm --bbox=<Uganda or city> --categories=fuel,mechanic,lodging,ev_charging`

- Source: the Overpass API with tags `amenity=fuel`, `shop=car_repair`, `shop=tyres`, `amenity=charging_station`, `tourism=hotel|guest_house|motel`.
- Idempotent: match on `(source, external_id)`; update the fields OSM owns, never overwrite staff edits (keep an `edited_by_staff` flag per place or per field).
- Imported rows start `approved` but `verified=False`. Curators verify the ones that matter.
- Licence: OpenStreetMap data is ODbL, so attribution is required. Open Charge Map has its own terms; check them before importing. Keep a `LICENSES.md` in the repo.
- Run as a management command (cron) first. Move it to a task queue only if it becomes slow.

---

## 9. Backend structure

```
backend/
├── places/
│   ├── models.py  serializers.py  views.py  filters.py  permissions.py
│   ├── services/      ranking.py  prices.py  moderation.py  trust.py  geohash.py
│   ├── management/commands/   import_osm.py  import_ocm.py  recompute_ratings.py  expire_reports.py
│   ├── admin.py       # queues, bulk actions, merge, audit inline
│   └── tests/
└── reports/           # Report, ReportVote, expiry job (same layout)
```

- Business logic in `services/`, never in views or serializers (the project convention).
- `expire_reports` runs every 5 minutes (cron). It sets `status=expired` where `expires_at < now`.
- Every endpoint needs tests for: the happy path, trust-level behaviour, permission refusal, idempotent retry, and soft-delete tombstones.

## 10. Flutter structure

```
lib/features/map/
├── data/        map_dao.dart (Drift)  map_repository.dart  pack_sync_service.dart  outbox.dart
├── domain/      place.dart  review.dart  report.dart  specialization.dart
├── ui/          map_page.dart  place_sheet.dart  category_chips.dart  filter_sheet.dart
│                review_sheet.dart  add_place_sheet.dart  report_sheet.dart  packs_page.dart
└── state/       map_controller.dart (ChangeNotifier/Riverpod, your choice)
```

Packages: `flutter_map`, `flutter_map_marker_cluster`, `flutter_map_tile_caching`, `url_launcher` (call, WhatsApp, open in maps), `geolocator` (already used).

UI notes: category chips along the top; marker colour by category; a bottom sheet for details (name, rating, specialization chips, description, Call, WhatsApp, Directions, Review, Report problem); a banner showing pending or rejected contributions; hazard markers show their age.

---

## 11. Phases and acceptance criteria

| # | Deliver | Done when |
|---|---|---|
| 1 | Models, taxonomy, admin, OSM import, `nearby` and `sync` APIs, map page with chips and place sheet, offline packs | with airplane mode on, the map shows nearby mechanics and fuel stations with Call and Directions |
| 2 | Reviews, ratings, ranking, verified visit, flags, moderation queues, trust levels | a staff user can hide a flagged review and the client removes it on next sync |
| 3 | Suggest place, edit proposals, specializations and descriptions managed by staff | a curator approves a suggestion and it appears on other phones after sync |
| 4 | Fuel price reports and medians, linked into the fuel-cost features | the Plan trip screen can use the nearest station price |
| 5 | Hazard and road reports with TTL, votes and auto-hide, plus hazards along a planned route | a report expires on its own and appears on a planned route |
| 6 | EV charging and battery-swap attributes, lodging filters | filters and attribute schemas work for those categories |
| 7 | Staff console in React, then traffic feeds if a provider is chosen | out of scope until the earlier phases are stable |

## 12. Open decisions

- **Tile provider:** which one and which plan? Needed before launch.
- **Moderation capacity:** who reviews the queues daily? If nobody does, set the trust thresholds stricter, because pending content will pile up.
- **Reviews without GPS:** allow with lower weight (assumed here), or require a verified visit?
- **Business claims:** let owners claim and edit their place later? It would need a new role and a verification process.
- **Language:** English only at first, or Swahili and Luganda labels for taxonomy names?
