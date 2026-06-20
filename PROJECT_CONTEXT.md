# PROJECT_CONTEXT.md

> Architectural summary of this repository. Describes what the app is, how it's structured, and
> how the pieces fit together.
>
> **Updated 2026-06-16** after a live-DB audit + security-hardening + feature pass. The previous
> "schema is partial" caveats are resolved — `supabase/schema.sql` now mirrors the live database.
> For the fullest, most current handoff (business constraints, security model, roadmap, AI
> gotchas), see **`AI_CONTEXT.md`**, which is the primary source of truth.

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
- **RSVP ("Going")** to events, with an on-device reminder ~3h before start.
- **Get directions** (Google Maps handoff) and **Share** (formatted text) on detail screens.
- User **profiles** with roles (regular user, business owner, organizer, admin).
- Business owners / organizers can **create & manage listings**; admins **moderate** them.
- **Claim** flow for businesses to claim an existing listing.
- **Bookmarks/saved**, **reviews** (1–5 stars + body + photo), and **reporting**.
- **Push notifications** (FCM) + in-app notification center.

> **Business constraints:** no in-app payments/ticketing yet (deferred until ~500 users); not
> targeting app stores yet (distribution via Telegram channel + landing page). Android is the
> primary target.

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
  - `rsvp_repository` — `isGoing`/`goingCount`/`rsvp`/`removeRsvp` for `event_rsvps`, plus a
    `goingCountProvider` family. Backs the **GoingButton** RSVP toggle.
- **`utils/`**
  - `notification_service.dart` — `NotificationService`: requests FCM permission, sets up the
    `dspot_notifications` Android channel, handles foreground messages, and **persists the FCM
    token to `profiles.fcm_token`** (+ refresh listener). Also **schedules on-device RSVP
    reminders** (`scheduleEventReminder`/`cancelEventReminder`) via `flutter_local_notifications`
    + `timezone` (pinned to `Africa/Addis_Ababa`, inexact schedule mode), fired ~3h before an
    event starts.
  - `maps_launcher.dart` — `openDirections(lat, lng)`: opens turn-by-turn directions in Google
    Maps via the universal `?api=1&destination=` URL (no Maps SDK/key).
  - `error_messages.dart` — `friendlyError(e)`: converts any exception into a user-safe message
    (passes through Supabase `AuthException`, friendly network/timeout text, generic fallback).
    Every user-facing error path uses this; raw `$e` is never shown to users.
  - `constants.dart` — `AppConstants`: the canonical **place** & **event** category lists
    (value/label/emoji) used for filters/pickers.
  - `refresh_utils.dart` — shared pull-to-refresh / invalidation helpers.
  - `geocoding_service.dart` — `GeocodingService`: **forward**-geocodes a typed `address`+`city`
    to `lat/lng`, and **reverse**-geocodes `lat/lng` → `{city, address}` (`reverseGeocode`), both
    via **OSM Nominatim** (no API key; matches the OSM tile stack). Forward backs the "Locate on
    map from address" button; reverse backs auto-fill-on-pin + the "Fill address from location"
    button on create-place/create-event/edit-place. Best-effort (Ethiopian addresses are
    unreliable) → results are always user-editable / confirmed on `map_picker_screen`.
- **`widgets/`** — reusable UI: `bookmark_button`, `going_button` (optimistic RSVP toggle that
  also schedules/cancels the reminder), `latlng_fields` (manual latitude/longitude inputs used on
  create-place/create-event/edit-place as a fallback to the map picker), `report_button`,
  `map_picker_screen`
  (location picker used when creating places/events; pre-drops the pin when given an
  initial lat/lng, e.g. a geocoded guess), `category_marker` (map pin whose glyph reflects
  the place/event category — green for places, orange for events; the category→icon map is
  the single source of truth, used by Nearby + both detail screens).

### `lib/features/` — vertical slices
| Feature | Screens | Purpose |
|---|---|---|
| `auth/` | login, register, role_select, phone_auth, onboarding, verify_email, forgot_password | Auth flows (email + Google + phone), onboarding, role choice, 6-digit email confirmation, recovery-code password reset |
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
- **`functions/send-notification/index.ts`** — Deno **Edge Function**. **Admin-gated:** it first
  verifies the caller's JWT and requires `role='admin'` (returns 401/403 otherwise), because every
  legitimate caller is an admin action. Then accepts
  `{ tokens, title, body, type, userIds, placeId, eventId }`, **inserts rows into `notifications`**
  for the given users (using the service-role key, which bypasses RLS), and **sends FCM v1 push** to
  each token. Mints a Google OAuth access token by signing a JWT with the Firebase service account
  (`FIREBASE_SERVICE_ACCOUNT`) — fully self-contained, no Firebase Admin SDK. `config.toml` sets
  `verify_jwt = true`. ⚠️ **Must be redeployed** (`supabase functions deploy send-notification`)
  for any change to take effect.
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

## 5. Data model (`supabase/schema.sql` — mirrors the live DB as of 2026-06-16)

**Enums**
- `user_role`: `user | business_owner | organizer | admin`
- `listing_status`: `pending | approved | rejected`
- `claim_status`: `pending | approved | rejected`
- `report_status`: `pending | reviewed | dismissed`
- `report_type`: `place | event | review`
- `place_category`: food, cafe, lounge, club, bar, apparel, salon, spa, gym, hotel,
  supermarket, pharmacy, hospital, bank, services, other
- `event_category`: music, art, food, sports, business, education, community, nightlife, other
- `notification_type`: place_approved, place_rejected, event_approved, event_rejected,
  claim_approved, claim_rejected, new_place, new_event, **report_action**, announcement
  - ⚠️ Postgres enum: add a new kind with `alter type notification_type add value if not exists
    '<new>';` **on its own, before** any insert using it, or the edge insert fails (500 + no push).

**Tables** (RLS enabled on every one)
- `profiles` — 1:1 with `auth.users` (FK, on delete cascade). `display_name`, `avatar_url`,
  `role`, `phone`, `bio`, **`fcm_token`**. Auto-created on signup via `handle_new_user` (name/avatar
  from OAuth metadata).
- `places` — owner-scoped; category, geo (`lat`/`lng`), contact, `cover_image_url`, moderation
  `status`, **denormalized `avg_rating`/`review_count`** (trigger-maintained), **`claimed_by`**
  (FK→profiles, on delete set null).
- `place_photos` — gallery photos per place (`place_id`, `uploaded_by`, `url`, **`category`** =
  `'menu' | 'highlight'`, default `'highlight'`). Added at creation (multi-select, best-effort) or
  one-at-a-time via the detail screen's `_PhotoGallery` (owner/claimant only), which splits photos
  into a **Menu** section (food-type categories: food/cafe/lounge/club/bar) and a **Highlights**
  section (all places). Cover photo is separate (`places.cover_image_url`).
- `reviews` — one per (place, user) (`unique(place_id,user_id)`), 1–5 rating (check) + body +
  **`photo_url`**. Trigger `update_place_rating` recomputes aggregates on change.
- `events` — organizer-scoped; category, venue/geo, `starts_at`/`ends_at`, free/price,
  registration URL, moderation `status`, **`claimed_by`**.
- `notifications` — `user_id`, title/body, `type` (enum), `place_id`/`event_id` (FK on delete set
  null), `is_read`. **No insert policy** — only the service-role edge function writes rows.
- `claims` — `place_id`/`event_id`, `claimant_id`, `status` (claim_status), `message`. Unique
  `(place_id, claimant_id)` and `(event_id, claimant_id)` (NULLS NOT DISTINCT).
- `reports` — `reporter_id`, `type` (report_type), `place_id`/`event_id`/`review_id`, `reason`,
  `status` (report_status).
- `bookmarks` — `user_id`, `place_id`/`event_id`; unique `(user_id, place_id)` and
  `(user_id, event_id)`.
- `event_rsvps` — `user_id`, `event_id`, unique `(user_id, event_id)`. **Public read** (for counts).

**Triggers**
- `on_auth_user_created` → `handle_new_user()` (auto-profile).
- `on_review_change` → `update_place_rating()` (keeps rating aggregates fresh).
- `guard_profile_role` → `prevent_role_change()` — **security**: silently reverts any `role` change
  by a non-admin (the SQL Editor / service role bypasses it — that's how admins are minted).

**RPCs** (Haversine radius search, km): `get_nearby_places(lat,lng,radius_km)` and
`get_nearby_events(lat,lng,radius_km)` — filter `status='approved'` + non-null geo (events also
require `starts_at >= now()`).

**RLS (server-side, the real security boundary)** — enabled on every table:
- Profiles: world-readable; users insert/update only their own; **`role` cannot be self-changed**
  (trigger). Admins created **only via SQL Editor**.
- Places/events: public read **only when `status='approved'`** (owners see own regardless);
  **admins read all** (incl. any user's pending — required for the admin panel + "Preview full
  listing"); owners insert/update own; **admins** update/delete any + set `claimed_by`.
- Reviews: public read; author writes/updates/deletes own; admins can delete.
- Bookmarks / RSVPs / notifications: own-row only (RSVPs are public-read for counts).
- Claims/reports: user submits own; **only admins** read all + update status.
- Notifications insert: none from clients (service-role edge fn only).

**Storage buckets** (public read, authenticated write, **owner-only delete**): `place-photos`,
`event-covers`, `avatars`.

> ✅ `schema.sql` is now the **full, accurate** schema (rewritten from a live-DB audit). The earlier
> "partial schema" caveat is resolved — `claims`/`reports`/`bookmarks`/`event_rsvps` tables, the
> `claimed_by`/`fcm_token`/`photo_url` columns, the nearby RPCs, and all RLS are included. There is
> **no migration tool**: schema changes are applied by pasting SQL in the dashboard, and `schema.sql`
> must be kept in lockstep.

---

## 6. Auth & navigation flow

**Browse-first:** guests use the app without an account. Onboarding lands them on Home; they can
browse places/events, search, view details, and use Nearby. Only **personal** routes require auth.
Personal **actions** in browse screens (save, RSVP, review, claim, report, add place/event) call
`ensureSignedIn(ctx, action:)` (`core/utils/auth_guard.dart`), which shows a sign-in sheet for
guests. RLS lets the `anon` role read `status='approved'` rows, so guest browsing works server-side.

Guard logic lives in `router.dart`'s `redirect`:
1. **Onboarding gate** — if `shared_preferences['onboarding_done'] != true` → force `/onboarding`.
2. **Auth gate (personal routes only)** — guests hitting `/profile`, `/profile/edit`, `/saved`,
   `/notifications`, `/my-*`, `/place/create`, `/event/create`, `/admin/*`, or any `*/edit` are
   sent to `/auth/login`. All browse routes are open to guests.
3. Authenticated users hitting an auth route are bounced to `/` (except `/auth/role`, the
   post-signup role picker).
4. **Admin gate** — `/admin/*` routes verify `role='admin'` (a DB read); non-admins are bounced to
   `/`. Defense-in-depth on top of RLS.
5. On any authenticated navigation, **`NotificationService().initialize()`** is (re)invoked to
   ensure FCM is set up and the token is saved.

Auth methods supported: email/password (register/login), **Google Sign-In**, and **phone**
(`phone_auth_screen`).

**Email confirmation is ON.** `signUp` returns **no session** until the email is confirmed. The app
uses a **numeric code** (not a magic link; length configured in Supabase, default 6, the verify
field accepts up to 8): register → `/auth/verify?email=…` → enter code →
`verifyOTP(type: OtpType.signup)` creates the session → `/auth/role`. Logging in with an
unconfirmed account catches `email_not_confirmed` and routes to `/auth/verify`. Google sign-in is
pre-verified and skips this. The verify (and phone) screens are `SingleChildScrollView` so the
keyboard never overflows them. **Password reset** (`/auth/forgot`) sends a recovery code via
`resetPasswordForEmail`, then `verifyOTP(type: recovery)` + `updateUser(password:)`. Resend buttons
use `ResendCodeButton` (client-side cooldown) to avoid spamming the email endpoint. ⚠️ Because of this, **any screen reached post-signup must tolerate
`currentUser == null`** — don't write `supabase.auth.currentUser!` on auth-adjacent screens.
⚠️ The built-in email mailer is rate-limited (a few/hour) — configure custom SMTP for real use.

**Route table** (notable):
- Tabs (in `ShellRoute`): `/` Home, `/events`, `/search`, `/profile`
- Places: `/place/create`, `/place/:id`, `/place/:id/edit`, `/my-listings`, `/nearby`
- Events: `/event/create`, `/event/:id`, `/my-events`
- Profile: `/profile/edit`, `/my-reviews`, `/saved`
- Notifications: `/notifications`
- Admin: `/admin/claims`, `/admin/announcement` (broadcast to all users) — guarded, admin-only
- Auth: `/auth/login`, `/auth/register`, `/auth/role`, `/auth/phone`, `/auth/verify`, `/auth/forgot`, `/onboarding`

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
  `SB_URL`, `SB_SERVICE_ROLE_KEY`. Deploy with `supabase functions deploy send-notification`
  (changes are not live until redeployed).
- **DB setup**: run `supabase/schema.sql` — it is now the **complete** schema (all tables, columns,
  RLS, triggers, RPCs, storage policies). No migration tool; apply SQL via the dashboard and keep
  `schema.sql` in sync.
- **Email confirmation (Supabase Dashboard)**: enable Auth → Email → "Confirm email", and edit the
  "Confirm signup" template to include the 6-digit code `{{ .Token }}` (the app verifies a code, not
  a link). Configure custom SMTP before real traffic (built-in mailer is rate-limited).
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
- **RLS is the real security boundary**; client route/UI guards are defense-in-depth. Never loosen
  the audited policies. In particular: **don't add a public insert policy to `notifications`**, and
  **never make `role` user-writable** (the `guard_profile_role` trigger protects it).
- **Admins are created only via the SQL Editor** (`update profiles set role='admin' …`), which
  bypasses the role-guard trigger. There is no in-app promotion path.
- **The `send-notification` edge function is admin-gated and must be redeployed** to take effect;
  don't call it from non-admin user flows.
- **Email confirmation is ON** → `signUp` returns no session → auth-adjacent screens must tolerate
  `currentUser == null` (don't use `currentUser!`). This caused a role-select crash that's now
  guarded.
- **Column-level `REVOKE` breaks `.select()`** (which expands to `SELECT *`). A past attempt to hide
  `fcm_token` via grants spun the profile screen forever — hide sensitive data with a separate
  table, not column grants.
- **`AI_CONTEXT.md` is the primary, most-current handoff doc** — consult it (and the live DB) over
  this file or `README.md` if anything conflicts.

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

