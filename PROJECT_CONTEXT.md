# PROJECT_CONTEXT.md

> Auto-generated architectural summary of this repository. Describes what the app is,
> how it's structured, and how the pieces fit together. Inferred from source — where
> something is assumed rather than confirmed, it's flagged.

---

## 1. What this app is

**DSpot** (package `dspot`, _formerly "Habesha Spots"_, tagline _"Discover where you at."_) is a

**Flutter mobile app** for discovering Habesha (Ethiopian/Eritrean) **places** (restaurants,
cafes, lounges, salons, etc.) and **events** in a city. Think a community-curated Yelp +
Eventbrite for the Habesha diaspora.

Core user-facing capabilities:
- Browse / search a directory of **places** by category, with ratings & reviews.
- Browse **events** by category and date.
- **Nearby** discovery using device geolocation (map-based).
- User **profiles** with roles (regular user, business owner, organizer, admin).
- Business owners / organizers can **create & manage listings**; admins **moderate** them.
- **Claim** flow for businesses to claim an existing listing.
- **Bookmarks/saved**, **reviews** (1–5 stars + body + photo), and **reporting**.
- **Push notifications** (FCM) + in-app notification center.

Backend is **Supabase** (Postgres + Auth + Storage + Edge Functions) with **Firebase Cloud
Messaging** for push delivery.

---

## 2. Tech stack

| Concern | Choice |
|---|---|
| Framework | Flutter (Dart SDK `>=3.2.0 <4.0.0`) |
| State management | `flutter_riverpod` (Provider-based DI throughout) |
| Routing | `go_router` (declarative, with auth redirect guard) |
| Backend / DB / Auth / Storage | `supabase_flutter` (Postgres + RLS) |
| Push notifications | `firebase_core` + `firebase_messaging` + `flutter_local_notifications` |
| Maps & location | `flutter_map` + `latlong2` + `geolocator` |
| Images | `image_picker`, `cached_network_image` |
| UX polish | `shimmer` (skeletons), `smooth_page_indicator`, `gap`, `flutter_rating_bar`, `timeago` |
| Misc | `share_plus`, `url_launcher`, `google_sign_in`, `uuid`, `intl`, `equatable` |
| Local persistence | `shared_preferences` (onboarding flag, etc.) — now declared explicitly in `pubspec.yaml` |
| Branding | `flutter_launcher_icons`, `flutter_native_splash` (black `#000000` splash, green primary) |

> Note: the app was **renamed from "Habesha Spots" to DSpot**. The product name is **DSpot**
> (`pubspec.yaml` `name: dspot`), but legacy "habesha_spots" naming still lingers in the repo
> folder name and the root `HabeshaSpots` widget class — these are leftovers, not a second brand.

---

## 3. High-level architecture

**Feature-first + layered.** UI never touches Supabase directly; it goes through repositories.

```
UI (features/**/screens)
   ↓  watches Riverpod providers
Repositories (core/repositories)   ← the data-access boundary
   ↓  Supabase queries / RPC / Storage
Supabase (Postgres + RLS + Storage + Edge Function)
   ↘ Firebase Cloud Messaging (push)
```

- **`core/`** = shared, feature-agnostic (models, repositories, widgets, utils, supabase client).
- **`features/`** = vertical slices, each owning its own screens. Features depend on `core/`,
  never the reverse, and not on each other.
- **`app/`** = app-wide wiring (router, theme, nav shell).

---

## 4. Directory map

### `lib/main.dart` — entry point
- Inits Firebase, registers a **background FCM handler** (`firebaseMessagingBackgroundHandler`).
- Inits Supabase from **compile-time env**: `SUPABASE_URL` / `SUPABASE_ANON_KEY` via
  `String.fromEnvironment` → must be passed with `--dart-define` at build/run time.
- Preserves & removes the native splash.
- Installs **custom error handlers** that *silently swallow* layout overflow (`RenderFlex`,
  `overflowed`, `RenderBox`, `pixels`) and image/cache/404 errors, and shows a friendly
  fallback ErrorWidget for everything else. ⚠️ This hides real layout bugs in release — worth
  knowing when debugging "invisible" UI issues.
- Root widget `HabeshaSpots` → `MaterialApp.router`, light/dark themes, follows system theme.
  ⚠️ Legacy class name — the app is now **DSpot**; this class wasn't renamed during the rebrand.

### `lib/app/`
- **`router.dart`** — `go_router` config behind a Riverpod `routerProvider`. Contains the
  **redirect guard** (see §6). Defines all routes; the 4 bottom-nav tabs live inside a
  `ShellRoute`.
- **`shell_screen.dart`** — bottom-nav scaffold hosting the tabbed routes (`/`, `/events`,
  `/search`, `/profile`).
- **`theme.dart`** — `AppTheme`. Material 3, seeded from primary green **`#1DB954`** (Spotify
  green), accent orange `#FF6B35`, gold `#FFC107`. Dark + light variants, rounded cards/inputs,
  fixed bottom nav.

### `lib/core/`
- **`supabase_client.dart`** — exposes the global `supabase` client singleton.
- **`models/`** — plain data classes with `fromJson`/`toJson` (likely `equatable`):
  `place`, `event`, `profile`, `review`, `notification_model` (`AppNotification`).
- **`repositories/`** — the data layer. Each is exposed as a Riverpod `Provider` and wraps
  Supabase calls for one domain:
  - `place_repository` — list/search/filter places, get-by-id, my places, featured (by rating),
    **nearby via `get_nearby_places` RPC**, reviews CRUD (`upsert`/delete), place photos,
    cover/review image uploads to Storage.
  - `event_repository`, `profile_repository`, `bookmark_repository`,
    `claim_repository`, `report_repository`, `notification_repository`
    (list/unread-count/mark-read/mark-all/clear-all/delete).
- **`utils/`**
  - `notification_service.dart` — `NotificationService`: requests FCM permission, sets up the
    `dspot_notifications` Android channel, handles foreground messages, and **persists the FCM
    token to `profiles.fcm_token`** (+ refresh listener).
  - `constants.dart` — `AppConstants`: the canonical **place** & **event** category lists
    (value/label/emoji) used for filters/pickers.
  - `refresh_utils.dart` — shared pull-to-refresh / invalidation helpers.
  - `geocoding_service.dart` — `GeocodingService`: forward-geocodes a typed `address`+`city`
    to `lat/lng` via **OSM Nominatim** (no API key; matches the OSM tile stack). Used by the
    "Locate on map from address" button on both create screens. Best-effort (Ethiopian
    addresses are unreliable) → always opens `map_picker_screen` for the user to confirm/adjust.
- **`widgets/`** — reusable UI: `bookmark_button`, `report_button`, `map_picker_screen`
  (location picker used when creating places/events; pre-drops the pin when given an
  initial lat/lng, e.g. a geocoded guess), `category_marker` (map pin whose glyph reflects
  the place/event category — green for places, orange for events; the category→icon map is
  the single source of truth, used by Nearby + both detail screens).

### `lib/features/` — vertical slices
| Feature | Screens | Purpose |
|---|---|---|
| `auth/` | login, register, role_select, phone_auth, onboarding | Auth flows (email + Google + phone), first-run onboarding, role choice |
| `places/` | home, nearby, place_detail, create_place, edit_place, my_listings | The places directory + listing management |
| `events/` | events, event_detail, create_event, my_events | The events directory + organizer management |
| `profile/` | profile, edit_profile, my_reviews, saved | User profile, saved/bookmarked, own reviews |
| `search/` | search | Cross-entity search |
| `notifications/` | notifications | In-app notification center |
| `admin/` | admin_screen, claims_screen | Moderation dashboard + business-claim approvals |

### `supabase/`
- **`schema.sql`** — DB bootstrap (paste-into-SQL-editor style). Defines enums, tables, RLS,
  triggers, storage buckets (see §5). ⚠️ Appears **partial** — see §5 note.
- **`config.toml`** — Supabase CLI local config.
- **`functions/send-notification/index.ts`** — Deno **Edge Function**. Accepts
  `{ tokens, title, body, type, userIds, placeId, eventId }`, **inserts rows into
  `notifications`** for the given users, then **sends FCM v1 push** to each token. Mints a
  Google OAuth access token by signing a JWT with the Firebase service account
  (`FIREBASE_SERVICE_ACCOUNT`) — fully self-contained, no Firebase Admin SDK.
- **`.temp/`** — CLI-generated linked-project state; ignore.

### Platform shells (mostly generated)
- `android/` — Gradle (Kotlin DSL), `MainActivity.kt`, `google-services.json` (Firebase),
  launcher/splash assets. Adaptive icon, min SDK 21.
- `ios/` — Xcode Runner, launch screen, generated plugin registrants. **Note:** launcher icons
  & native splash are configured **android-only** in `pubspec.yaml` (`ios: false`).
- `web/` — `index.html`, PWA `manifest.json`, icons.

### `test/`
- `widget_test.dart` — default Flutter smoke test (likely untouched).

---

## 5. Data model (from `supabase/schema.sql`)

**Enums**
- `user_role`: `user | business_owner | organizer | admin`
- `listing_status`: `pending | approved | rejected`
- `place_category`: food, cafe, lounge, club, bar, apparel, salon, spa, gym, hotel,
  supermarket, pharmacy, hospital, bank, services, other
- `event_category`: music, art, food, sports, business, education, community, nightlife, other

**Tables**
- `profiles` — 1:1 with `auth.users` (FK to `auth.users.id`). Holds `display_name`,
  `avatar_url`, `role`, `phone`, `bio`. Auto-created on signup via the `handle_new_user`
  trigger (pulls name/avatar from OAuth metadata).
- `places` — owner-scoped listing with category, geo (`lat`/`lng`), contact, `cover_image_url`,
  moderation `status`, and **denormalized `avg_rating` / `review_count`** maintained by trigger.
- `place_photos` — gallery photos per place. Added at **creation time** (multi-select, up to
  10, best-effort) in `create_place_screen`, or one-at-a-time later via the detail screen's
  `_PhotoGallery` (owner/claimant only). Cover photo is separate (`places.cover_image_url`).
- `reviews` — one per (place, user) (`unique(place_id,user_id)`), 1–5 rating + body. A trigger
  (`update_place_rating`) recomputes the place's `avg_rating`/`review_count` on any change.
- `events` — organizer-scoped, category, venue/geo, `starts_at`/`ends_at`, free/price,
  registration URL, moderation `status`.

**Triggers**
- `on_auth_user_created` → `handle_new_user()` (auto-profile).
- `on_review_change` → `update_place_rating()` (keeps rating aggregates fresh).

**RLS (the security model)** — enabled on every table:
- Profiles are publicly readable; users may only insert/update their own.
- Places/events: publicly readable **only when `status='approved'`** (owners see their own
  regardless); owners insert/update their own; **admins can update any** (moderation).
- Reviews: public read; users write/update/delete only their own.

**Storage buckets** (public read, authenticated write): `place-photos`, `event-covers`,
`avatars`.

> ⚠️ **Schema is partial.** Several things referenced in the Dart/Edge code are **not** in
> `schema.sql` and must exist via additional (uncommitted/separate) migrations:
> - `places.claimed_by` column + `claimed_by_profile` join (claim feature)
> - `profiles.fcm_token` column (push tokens)
> - `claims` / `reports` / `bookmarks` tables (implied by their repositories)
> - the **`get_nearby_places`** Postgres RPC (radius search used by Nearby)
>
> Keep this in mind: `schema.sql` is **not** the full source of truth for the DB.

---

## 6. Auth & navigation flow

Guard logic lives in `router.dart`'s `redirect`:
1. **Onboarding gate** — if `shared_preferences['onboarding_done'] != true` → force `/onboarding`.
2. **Auth gate** — unauthenticated users (no Supabase session) are sent to `/auth/login`
   (except auth/onboarding routes).
3. Authenticated users hitting an auth route are bounced to `/` (except `/auth/role`, the
   post-signup role picker).
4. On any authenticated navigation, **`NotificationService().initialize()`** is (re)invoked to
   ensure FCM is set up and the token is saved.

Auth methods supported: email/password (register/login), **Google Sign-In**, and **phone**
(`phone_auth_screen`).

**Route table** (notable):
- Tabs (in `ShellRoute`): `/` Home, `/events`, `/search`, `/profile`
- Places: `/place/create`, `/place/:id`, `/place/:id/edit`, `/my-listings`, `/nearby`
- Events: `/event/create`, `/event/:id`, `/my-events`
- Profile: `/profile/edit`, `/my-reviews`, `/saved`
- Notifications: `/notifications`
- Admin: `/admin/claims`, `/admin/announcement` (broadcast to all users)
- Auth: `/auth/login`, `/auth/register`, `/auth/role`, `/auth/phone`, `/onboarding`

---

## 7. Notifications pipeline (end-to-end)

1. App startup / auth → `NotificationService.initialize()` requests permission, registers the
   `dspot_notifications` channel, and **writes the device FCM token to `profiles.fcm_token`**.
2. A server-side trigger or app action calls the **`send-notification` Edge Function** with
   target `userIds` + `tokens` + payload.
3. The function **inserts notification rows** (powering the in-app center) **and** pushes via
   **FCM HTTP v1** (auth'd with a service-account-signed JWT). The insert is checked: if it
   fails (e.g. a `type` value missing from the `notification_type` enum) the function returns
   500 and skips the push, so the in-app row and push never silently diverge. `notifications.type`
   is a Postgres enum — adding a new kind needs `alter type notification_type add value …` first.
4. On device: foreground messages → shown via `flutter_local_notifications`; background/terminated
   → handled by the top-level `firebaseMessagingBackgroundHandler` in `main.dart`.
5. In-app: `notifications_screen` reads via `NotificationRepository`
   (list, unread count, mark-read, mark-all-read, clear-all, delete-one).

**Admin announcements:** admins can broadcast via `/admin/announcement`
(`announcement_screen`, linked from the Profile screen for `isAdmin` users).
`NotificationRepository.sendAnnouncement(title, body)` fetches all `profiles`,
then calls the same `send-notification` Edge Function with every user's id + token
and `type: 'announcement'` — so each user gets an in-app row (megaphone icon, accent
color) plus a push. No schema change; reuses the existing pipeline end-to-end.

---

## 8. Build / run notes

- **Required dart-defines** (app won't connect to Supabase without them):
  ```
  flutter run --dart-define=SUPABASE_URL=... --dart-define=SUPABASE_ANON_KEY=...
  ```
- **Firebase**: `android/app/google-services.json` must be present (it is, in-repo).
- **Edge function secrets** (set in Supabase): `FIREBASE_SERVICE_ACCOUNT` (JSON),
  `SB_URL`, `SB_SERVICE_ROLE_KEY`.
- **DB setup**: run `supabase/schema.sql` — but note it's still partial (§5); the
  `claims`, `reports`, `bookmarks` tables, the `claimed_by`/`fcm_token` columns, and the
  `get_nearby_places` RPC must be applied separately. (The `notifications` table +
  `notification_type` enum are now in `schema.sql`.)
- Branding/icons regenerate via `flutter_launcher_icons` / `flutter_native_splash`
  (Android-only as configured).

---

## 9. Conventions & gotchas worth knowing

- **Repositories are the only place that touches Supabase.** Add new data access there, expose a
  Riverpod provider, consume from screens.
- **Denormalized rating fields** (`avg_rating`, `review_count`) are trigger-maintained — don't
  write them by hand.
- **Moderation everywhere**: places/events default to `status='pending'` and are invisible to the
  public until an admin approves. RLS enforces this server-side.
- **Global error suppression in `main.dart`** hides layout-overflow and image errors. If UI is
  silently missing/blank, suspect a swallowed `RenderFlex` overflow.
- **Renamed app**: the product is **DSpot** (package `dspot`). It was formerly "Habesha Spots" —
  that old name survives only as the repo folder and the `HabeshaSpots` root widget class. Don't
  treat those leftovers as a live second brand.
- **iOS is under-configured** relative to Android (icons/splash skipped) — treat Android as the
  primary target.

---

## 10. Code health / analyzer baseline

`flutter analyze` baseline (as of 2026-06-12): **0 errors.** Lint count was reduced
**86 → 25** by applying only safe, automated fixes (`dart fix` on `curly_braces_in_flow_control_structures`,
`prefer_const_constructors`, `prefer_const_literals_to_create_immutables`,
`unnecessary_string_interpolations`, `missing_dependency`) plus two manual config fixes:
- `shared_preferences` added to `pubspec.yaml` dependencies (was only resolving transitively).
- Removed the non-existent `assets/icons/` entry from `pubspec.yaml` (cleared the one `warning`).

**25 remaining lints — all `info`, intentionally left for manual review:**
- **`use_build_context_synchronously` (11)** — `BuildContext` used after an `await` without a
  `mounted` guard. The only category with real bug potential. Files: `login_screen`,
  `register_screen`, `create_event_screen`, `event_detail_screen`, `notifications_screen`,
  `place_detail_screen`.
- **`deprecated_member_use` (14)** — `withOpacity` → `.withValues()`; `anonKey` → `publishableKey`
  (`main.dart`); Radio `groupValue`/`onChanged` → `RadioGroup` (`report_button.dart`); form field
  `value` → `initialValue` (`edit_place_screen.dart`). Still functional; will break on future
  major upgrades.

> Note: `shared_preferences` was added by `dart fix` as `any` — consider pinning to a caret range.

