# AI_CONTEXT.md

> **Purpose:** Complete onboarding document for a future AI assistant (or developer) who has
> never seen this project. It is intentionally exhaustive. Where something differs between the
> committed `schema.sql`/`PROJECT_CONTEXT.md` and the **actual live state**, this document is the
> tiebreaker — it was written after a full live-database audit and a security-hardening pass.
>
> Last updated: 2026-06-16.

---

## Project Overview

### What the project does
**DSpot** (package name `dspot`, tagline _"Discover where you at."_, **formerly "Habesha Spots"**)
is a **Flutter + Supabase mobile app** for discovering local **places** (restaurants, cafés,
lounges, salons, gyms, hotels, etc.) and **events** — a community-curated **Yelp + Eventbrite**
aimed at the Habesha (Ethiopian/Eritrean) market and diaspora.

Core capabilities:
- Browse/search a directory of **places** by category, with star ratings + reviews (with photos).
- Browse **events** by category and date.
- **Nearby** discovery via device geolocation, shown on a map (OpenStreetMap tiles).
- **RSVP ("Going")** to events, with an on-device reminder ~3h before start.
- **Get directions** to a place/event (hands off to Google Maps).
- **Share** places/events as formatted text.
- User **profiles** with roles: regular user, business owner, organizer, admin.
- Business owners/organizers **create & manage listings**; admins **moderate** (approve/reject).
- **Claim** flow: a business owner/organizer claims an existing listing; an admin approves.
- **Bookmarks/saved**, **reviews**, and **reporting** of bad content.
- **Push notifications** (Firebase Cloud Messaging) + an in-app notification center.

### Target users
- **Explorers** (regular users): discover places/events, write reviews, save, RSVP.
- **Business owners**: list/claim and manage a business.
- **Event organizers**: post and manage events.
- **Admins**: moderate listings, review claims/reports, broadcast announcements.
- Geographic focus: **Ethiopia** (e.g. phone defaults to `+251`, reminders use the
  `Africa/Addis_Ababa` timezone) and the broader Habesha diaspora.

### Core business goals
- Become the default discovery app for Habesha places & events.
- **Growth first.** Initial launch is **NOT via app stores** — the founder distributes the APK
  through a **dedicated Telegram channel + a landing page**, promoted on LinkedIn/Instagram/TikTok
  with AI-generated video ads. So Play Store / App Store readiness is explicitly **out of scope**
  for now (don't propose keystore/`com.example`-package fixes as launch blockers).
- **No in-app payments/ticketing yet.** Payment integration is hard in Ethiopia; it's deferred
  until the app has a solid user base (~500+ users). Keep all feature ideas **payment-free**
  (RSVP headcounts, share links, directions, reminders are all fine; ticket *purchasing* is not).

---

## Current State

### Features completed (working)
- **Auth**: email/password register + login, Google Sign-In, phone OTP. Onboarding gate.
  **Email confirmation via 6-digit code** (in-app verify screen) — see Auth section.
  **Password reset** via recovery code (`/auth/forgot`). Resend buttons use a client-side cooldown
  (`ResendCodeButton`) so users can't spam the email endpoint / hit the rate limit.
- **Role selection** post-signup (Explorer / Business Owner / Organizer).
- **Places**: list, featured (by rating), search, detail, create (with multi-photo upload + map
  pin), edit, my-listings, nearby (radius RPC). Detail-screen photo gallery is split into
  **Menu** (food-type categories only: food/cafe/lounge/club/bar) and **Highlights** (all places),
  each with its own owner-only "Add" button — backed by `place_photos.category`
  (`'menu' | 'highlight'`, default `'highlight'`).
- **Events**: list, detail, create, my-events, nearby.
- **Reviews**: 1–5 stars + body + optional photo; one per (place, user); average auto-maintained.
- **Bookmarks/Saved**: places & events.
- **RSVP ("Going")** on events + on-device reminder (~3h before, `flutter_local_notifications`).
- **Get directions** button on both place & event detail (Google Maps handoff via `url_launcher`).
- **Manual lat/lng entry** (`LatLngFields` widget) on create-place, create-event, and edit-place —
  a fallback to the map picker / geocoding; stays in sync with the picker on the create screens.
- **Reverse geocoding** (`GeocodingService.reverseGeocode`, Nominatim): pinning a location
  auto-fills empty City/Address, and a "Fill address from location" button fills them from the
  current pin/coordinates on create-place, create-event, and edit-place. Best-effort (editable).
- **Share** on both detail screens (formatted text, no deep links).
- **Coordinate row** (tap-to-copy lat/lng) on both place & event detail.
- **Claims**: submit (user) + approve/reject (admin), with notifications.
- **Reports**: submit (user) + review (admin).
- **Notifications**: FCM push + in-app center (list, unread count, mark read/all, clear, delete).
- **Admin**: claims/reports moderation screen, announcement broadcast.
- **Security hardening** (done this cycle — see Design Decisions): role-escalation guard,
  admin-gated edge function, owner-only photo/storage deletes, closed notification-insert hole.
- `flutter analyze`: **0 issues** as of last edit.

### Features partially completed
- **Email confirmation**: code is **done and analyzer-clean** (verify screen scrolls; the code
  field accepts up to 8 digits), but requires **Supabase Dashboard config** to fully work in
  production (see "AI Handoff Notes → Outstanding manual steps"): enable "Confirm email", edit the
  "Confirm signup" email template to include the code `{{ .Token }}`, set the OTP length, and set
  up **custom SMTP** (the built-in mailer is rate-limited — a few emails/hour — and will throw
  "rate limit exceeded" during testing).
- **Register screen polish**: lacks a centered heading/subtitle that the login screen has
  (cosmetic; offered but not yet applied).
- **iOS**: under-configured vs Android (launcher icons/splash are `ios: false`; no push
  entitlements). Android is the primary/only target for now.

### Features not yet implemented
- In-app payments / ticket purchasing (deliberately deferred — see business goals).
- User blocking/suspension (only content deletion exists; a banned user can re-register).
- ~~Password reset~~ — DONE: `/auth/forgot` (`forgot_password_screen.dart`) sends a recovery code
  via `resetPasswordForEmail`, then verifyOTP(recovery) + updateUser(password). Linked from login.
- Review moderation beyond delete (no flag/hide-before-delete).
- Photo/content auto-moderation.
- Crash reporting / analytics (no Sentry/Crashlytics).
- Deep links / app links (deliberately deferred; share is plain text, email confirm is a code).
- `fcm_token` is still world-readable (low risk; proper fix = move to its own table).

---

## Architecture

### Frontend stack
| Concern | Choice |
|---|---|
| Framework | Flutter (Dart SDK `>=3.2.0 <4.0.0`) |
| State management / DI | `flutter_riverpod` (Provider-based throughout) |
| Routing | `go_router` (declarative, with an auth/role redirect guard) |
| Maps & location | `flutter_map` + `latlong2` + `geolocator`; OpenStreetMap & CARTO tiles |
| Images | `image_picker`, `cached_network_image` |
| Notifications (device) | `firebase_messaging` + `flutter_local_notifications` + `timezone` |
| UX polish | `shimmer`, `smooth_page_indicator`, `gap`, `flutter_rating_bar`, `timeago` |
| Misc | `share_plus`, `url_launcher`, `google_sign_in`, `uuid`, `intl`, `equatable`, `http`, `shared_preferences` |
| Branding | `flutter_launcher_icons`, `flutter_native_splash` (black `#000000` splash, green primary) |

### Backend stack
- **Supabase**: Postgres + Auth + Storage + Edge Functions (Deno).
- **Firebase Cloud Messaging**: push delivery (the Edge Function mints an FCM v1 token by signing
  a JWT with the Firebase service account — no Firebase Admin SDK).

### Database structure
Postgres on Supabase. **`supabase/schema.sql` is now an exact mirror of the live DB** (it was
rewritten from a live audit on 2026-06-16; previously it was stale/partial). 10 tables, 8 enums,
2 distance RPCs, 3 triggers, storage buckets + policies. Full detail in the
"Important Business Logic → Data model" section.

### Authentication system
- **Browse-first model:** guests can use the app without an account — onboarding lands them on
  Home (`/`), and they can browse places/events, search, view details, see the map/nearby. The
  router only gates **personal** routes (`/profile`, `/saved`, `/notifications`, `/my-*`,
  `/*/create`, `/*/edit`, `/admin/*`). Personal **actions** inside browse screens (save, RSVP,
  write review, claim, report, add place/event) call `ensureSignedIn(ctx, action:)` first, which
  shows a "sign in to continue" sheet for guests. RLS already allows the `anon` role to read
  `status='approved'` rows, so guest browsing works at the DB layer.
- Supabase Auth. Methods: **email/password**, **Google Sign-In**, **phone OTP**.
- **Email confirmation is ON** (enabled at launch prep). `signUp` returns **no session** until the
  email is confirmed. Confirmation is a **numeric code** entered in-app (`/auth/verify`), verified
  via `supabase.auth.verifyOTP(type: OtpType.signup)`. The code length is configured in Supabase
  (default 6; the verify field accepts up to 8 — keep them consistent).
- Client only ever uses the **anon/publishable key** (compile-time `--dart-define`). The
  **service-role key is never in the Flutter app** — only in the Edge Function's secrets.
- Authorization is enforced **server-side via RLS**. The client-side route guard and UI checks are
  defense-in-depth only.

### Third-party services
- **Supabase** (project URL + anon key via dart-define; service-role + Firebase service account as
  Edge Function secrets).
- **Firebase** (`android/app/google-services.json` in-repo; FCM for push).
- **Google Sign-In** (OAuth client id is embedded in `login_screen.dart`/`register_screen.dart` —
  this is public by design and fine).
- **OpenStreetMap / CARTO** tiles + **OSM Nominatim** geocoding (no API key).
- **Google Maps** (via URL handoff for directions — not an SDK).

### Deployment setup
- **App**: built as an APK and distributed via **Telegram + landing page** (not app stores).
- **Edge Function**: `supabase functions deploy send-notification`. **CRITICAL:** the function is
  only live after deploy — editing `index.ts` does nothing until redeployed.
- **DB**: apply `supabase/schema.sql` in the SQL Editor (or run targeted SQL). No migration tool;
  schema is paste-and-run style.
- **Secrets** (Supabase Edge Function): `FIREBASE_SERVICE_ACCOUNT` (JSON), `SB_URL`,
  `SB_SERVICE_ROLE_KEY`.

---

## Directory Structure

```
lib/
  main.dart                      ← entry: Firebase init, FCM background handler, Supabase init
                                   (compile-time SUPABASE_URL/ANON_KEY), splash, custom error
                                   handlers (⚠ swallow RenderFlex/overflow/image errors silently),
                                   root widget `HabeshaSpots` (legacy class name; app is DSpot).
  app/
    router.dart                  ← go_router config + redirect guard (onboarding/auth/role/admin).
    shell_screen.dart            ← bottom-nav scaffold for the 4 tab routes.
    theme.dart                   ← AppTheme. Material 3, primary green #1DB954, accent #FF6B35.
  core/
    supabase_client.dart         ← global `supabase` client singleton.
    models/                      ← plain data classes w/ fromJson: place, event, profile,
                                   review, notification_model.
    repositories/                ← THE data-access boundary (UI never touches Supabase directly):
      place_repository.dart        list/search/featured/nearby(RPC)/reviews/photos/uploads.
      event_repository.dart        list/getById/create/my-events/nearby(RPC).
      profile_repository.dart      getProfile/getMyProfile/updateProfile/updateRole/uploadAvatar.
      bookmark_repository.dart     isBookmarked/bookmark/removeBookmark/getSaved*.
      rsvp_repository.dart         isGoing/goingCount/rsvp/removeRsvp + goingCountProvider.  (NEW)
      claim_repository.dart        submit/approve/reject + status updates + edge-fn notifications.
      report_repository.dart       submit + admin review/dismiss/delete.
      notification_repository.dart list/unread/mark/clear/delete + sendAnnouncement (admin).
    utils/
      notification_service.dart   ← FCM perms + dspot_notifications channel + token persistence;
                                   ALSO scheduleEventReminder/cancelEventReminder (timezone-aware,
                                   Africa/Addis_Ababa) for RSVP reminders.  (EXTENDED)
      maps_launcher.dart          ← openDirections(lat,lng) → Google Maps URL.  (NEW)
      error_messages.dart         ← friendlyError(e): maps any exception to a user-safe message.
                                    USE THIS for every user-facing error; never show raw `$e`.  (NEW)
      resend_code_button.dart     ← "Resend code" button w/ client-side cooldown timer.  (NEW)
    utils/auth_guard.dart         ← ensureSignedIn(ctx, action:): true if signed in, else shows a
                                    "sign in to continue" sheet. Gates personal actions for guests. (NEW)
      constants.dart              ← canonical place/event category lists (value/label/emoji).
      geocoding_service.dart      ← OSM Nominatim forward-geocode (address→lat/lng), best-effort.
      refresh_utils.dart          ← pull-to-refresh / provider invalidation helpers.
    widgets/
      bookmark_button.dart        ← optimistic save toggle.
      going_button.dart           ← optimistic RSVP toggle + schedules reminder.  (NEW)
      latlng_fields.dart          ← reusable manual latitude/longitude inputs (range-validated).  (NEW)
      report_button.dart          ← report dialog.
      map_picker_screen.dart      ← location picker for create/edit (pre-drops pin if given latlng).
      category_marker.dart        ← map pin glyph by category (green=place, orange=event).
  features/                      ← vertical slices; depend on core/, never each other:
    auth/screens/                login, register, role_select, phone_auth, onboarding,
                                 verify_email_screen (6-digit email confirmation),
                                 forgot_password_screen (NEW — recovery-code password reset).
    places/screens/              home, nearby, place_detail, create_place, edit_place, my_listings.
    events/screens/              events, event_detail, create_event, my_events.
    profile/screens/             profile, edit_profile, my_reviews, saved.
    search/                      search_screen.
    notifications/               notifications_screen.
    admin/                       admin_screen, claims_screen, announcement_screen.
supabase/
  schema.sql                     ← full DB schema (now mirrors live DB exactly).
  config.toml                    ← Edge Function config (verify_jwt = true).
  functions/send-notification/index.ts  ← Deno edge fn: admin-gated; inserts notifications +
                                          sends FCM v1 push.
android/  ios/  web/             ← platform shells (Android is primary; iOS under-configured).
test/widget_test.dart           ← default smoke test (untouched).
PROJECT_CONTEXT.md               ← older auto-generated summary (PARTLY STALE — see note below).
README.md                        ← original quick-start (STALE: claims hardcoded keys in main.dart;
                                   the app actually uses --dart-define).
AI_CONTEXT.md                    ← this file (the current source of truth).
```

> **Staleness note:** `README.md` and `PROJECT_CONTEXT.md` predate this cycle. They still describe
> `schema.sql` as "partial", omit RSVP/directions/verify-email/security work, and README's
> credential instructions are wrong (it says edit `main.dart`; reality is `--dart-define`). Trust
> **this file** over them.

---

## Important Business Logic

### Data model (live DB — mirrored in `supabase/schema.sql`)

**Enums**
- `user_role`: `user | business_owner | organizer | admin`
- `listing_status`: `pending | approved | rejected`
- `claim_status`: `pending | approved | rejected`
- `report_status`: `pending | reviewed | dismissed`
- `report_type`: `place | event | review`
- `place_category`: food, cafe, lounge, club, bar, apparel, salon, spa, gym, hotel, supermarket,
  pharmacy, hospital, bank, services, other
- `event_category`: music, art, food, sports, business, education, community, nightlife, other
- `notification_type`: place_approved, place_rejected, event_approved, event_rejected,
  claim_approved, claim_rejected, new_place, new_event, **report_action**, announcement
  - ⚠️ It's a Postgres enum. To add a kind you MUST run
    `alter type notification_type add value if not exists '<new>';` **on its own, before** any
    insert using it, or the edge function's insert fails (and it then returns 500 + skips push).

**Tables** (all have RLS enabled)
- `profiles` — 1:1 with `auth.users` (FK, on delete cascade). `display_name, avatar_url, role,
  phone, bio, fcm_token, created_at, updated_at`. Auto-created on signup by `handle_new_user`.
- `places` — `owner_id`, name/description/category, `address/city/lat/lng`, `phone/website`,
  `cover_image_url`, `status`, denormalized `avg_rating`/`review_count`, `claimed_by`
  (FK→profiles, on delete set null).
- `place_photos` — gallery photos (`place_id`, `uploaded_by`, `url`, **`category`** =
  `'menu' | 'highlight'`, default `'highlight'`). The detail screen renders Menu (food-type places
  only) + Highlights sections from this.
- `reviews` — `unique(place_id, user_id)`, `rating` 1–5 (check), `body`, `photo_url`.
- `events` — `organizer_id`, title/desc/category, venue/address/city/lat/lng,
  `starts_at`/`ends_at`, `is_free`/`price_label`/`registration_url`, `status`, `claimed_by`.
- `notifications` — `user_id`, title/body, `type` (enum), `place_id`/`event_id` (FK on delete set
  null), `is_read`. **NO insert policy** (only the service-role edge fn writes).
- `claims` — `place_id`/`event_id`, `claimant_id`, `status`, `message`. Unique
  `(place_id, claimant_id)` and `(event_id, claimant_id)` with NULLS NOT DISTINCT.
- `reports` — `reporter_id`, `type`, `place_id`/`event_id`/`review_id`, `reason`, `status`.
- `bookmarks` — `user_id`, `place_id`/`event_id`, unique `(user_id, place_id)` and
  `(user_id, event_id)`.
- `event_rsvps` — `user_id`, `event_id`, unique `(user_id, event_id)`. Public read (for counts).

**Triggers**
- `on_auth_user_created` → `handle_new_user()` — auto-creates the profile row (name/avatar from
  OAuth metadata).
- `on_review_change` → `update_place_rating()` — recomputes `avg_rating`/`review_count`.
- `guard_profile_role` → `prevent_role_change()` — **security**: silently reverts any `role` change
  attempted by a non-admin. (SQL Editor / service role bypasses it — that's how admins are minted.)

**RPCs** (Haversine radius search, km): `get_nearby_places(lat,lng,radius_km)`,
`get_nearby_events(lat,lng,radius_km)` — both filter `status='approved'` + non-null geo; events
also require `starts_at >= now()`.

**Storage buckets** (public read, authenticated write, **owner-only delete**): `place-photos`,
`event-covers`, `avatars`.

### Key workflows
1. **Onboarding → Auth**: first run forces `/onboarding` (until `shared_preferences['onboarding_done']`).
   Unauthenticated users → `/auth/login`.
2. **Register (email)**: `signUp` → because confirmation is ON, **no session** → push
   `/auth/verify?email=…` → user enters 6-digit code → `verifyOTP(signup)` creates the session →
   `/auth/role` → pick role (upsert into `profiles`) → `/`.
3. **Login (email)**: `signInWithPassword`. If it throws `email_not_confirmed`, the user is routed
   to `/auth/verify` instead of seeing an error. Otherwise the new-user heuristic
   (profile `created_at` within 30s) routes new users to `/auth/role`, else `/`.
4. **Google sign-in**: pre-verified email; same new-user heuristic → `/auth/role` or `/`.
5. **Create listing**: owner/organizer fills form (optional geocode → map picker to confirm pin) →
   inserts with `status='pending'` → invisible to public until an admin approves.
6. **Moderation**: admin approves/rejects in the claims/admin screen → status update → the edge
   function notifies the owner/organizer (push + in-app row).
7. **Claim**: user submits a claim (insert into `claims`) → admin approves → `claimed_by` set on the
   listing + claimant notified.
8. **RSVP**: tap "Going" → insert into `event_rsvps` (optimistic) → schedule a local notification
   ~3h before `starts_at` (skipped if <3h away). Un-RSVP deletes + cancels the reminder.
9. **Notifications**: edge function inserts in-app rows + sends FCM; device shows foreground via
   `flutter_local_notifications`, background via the top-level handler in `main.dart`.

### Data flow
`UI (features/**/screens)` → watches Riverpod providers → `Repositories (core/repositories)` →
Supabase (Postgres + RLS / RPC / Storage) → (for push) `send-notification` Edge Function → FCM.
**Rule: UI never touches Supabase directly. All data access goes through a repository exposed as a
Riverpod provider.**

### Permission model (authoritative = server-side RLS)
- **Profiles**: world-readable; users insert/update only their own row; **role cannot be
  self-changed** (trigger). Admins are created **only via SQL Editor**.
- **Places/Events**: public read only when `status='approved'` (owner/organizer sees own
  regardless); **admins can read ALL** (incl. any user's pending — needed for the admin panel +
  "Preview full listing"); owners/organizers write their own; **admins** can update/delete any +
  set `claimed_by`.
- **Reviews**: public read; author writes/updates/deletes own; admins can delete.
- **Bookmarks / RSVPs / Notifications**: own-row only (RSVPs are public-read for counts).
- **Claims/Reports**: a user submits their own; **only admins** read all + update status.
- **Notifications insert**: none (service-role edge fn only).
- **Edge function `send-notification`**: verifies caller JWT + requires `role='admin'`
  (401/403 otherwise). `config.toml` has `verify_jwt = true`.
- **Storage**: public read; authenticated upload; **owner-only delete**.

### Error messaging
All user-facing errors go through `friendlyError(e)` (`lib/core/utils/error_messages.dart`):
Supabase `AuthException` messages pass through (already readable), network/timeout get a clear
hint, everything else falls back to a generic "Something went wrong. Please try again." (or a
context-specific fallback like "Couldn't load events. Pull down to refresh."). **Never render raw
`$e` to the user** — every `Text('Error: $e')` / `SnackBar(Text('$e'))` was replaced.

### Validation rules (current)
- Register requires a non-empty name; **no password-strength or email-format validation yet**
  (relies on Supabase defaults). Email confirmation now gates fake emails.
- Review rating constrained 1–5 by a DB check.
- Uniqueness: one review/bookmark/RSVP/claim per (user, target) via DB constraints; repositories
  also pre-check to avoid 409s.
- RSVP reminder is skipped if the event starts in <3h.

---

## Current Priorities

### Actively working on
- **Email confirmation rollout** (code done; needs Supabase Dashboard config + SMTP).
- Stabilizing the post-confirmation auth flow (the role-select null-crash was just fixed).

### Known bugs / gotchas
- **(FIXED)** `role_select_screen` did `currentUser!.id`; with confirmation ON a user could
  reach it without a session → "Null check operator used on a null value" when tapping a role.
  Now guarded: it bounces to `/auth/login` if there's no session.
- **(FIXED)** Bottom overflow on `verify_email_screen` and `phone_auth_screen` when the keyboard
  opened — both were `Column` in `Padding` with no scroll; now `SingleChildScrollView`. Remember
  `main.dart` silently swallows overflow errors, so these only showed in the debug console.
- **Built-in email rate limit**: Supabase's default mailer sends only a few emails/hour, so repeated
  signup/resend tests hit "rate limit exceeded". Fix = configure custom SMTP (see manual steps).
- After changing **routes**, do a full rebuild (`flutter run`), not hot reload.
- **(FIXED, pre-launch audit 2026-06-18)** role-select showed the old "Habesha Spots" name → now
  "DSpot"; create-place/create-event/edit-place leaked `TextEditingController`s (no `dispose`) →
  disposed; my-listings/my-events/my-reviews `Image.network` lacked `errorBuilder` → added.
- **Admin moderation needs the `Admins read all places/events` SELECT policies** (run the SQL): they
  also make the embedded joins (`places(name)`, `events(title)`) resolve for admins on PENDING rows.
- **Global error suppression** in `main.dart` silently swallows `RenderFlex`/overflow/image errors.
  If UI is mysteriously blank, suspect a swallowed overflow.
- New-user detection is a **30-second `created_at` heuristic**, not a dedicated flag — fragile but
  functional. A `role_selected`/`onboarding_completed` boolean would be more robust.

### Technical debt
- `README.md` + `PROJECT_CONTEXT.md` are partly stale (see staleness note above).
- `fcm_token` is world-readable (low risk; move to a `user_push_tokens` table to fix properly).
- ~25 analyzer `info` lints historically (`use_build_context_synchronously`,
  `deprecated_member_use`) — non-blocking; current edits keep `flutter analyze` at 0 issues.
- Legacy naming: repo folder `habesha_spots` + root class `HabeshaSpots` (app is **DSpot**).
- No password-reset flow; no user ban/suspension; no crash reporting.

### Upcoming milestones
- Finish email-confirmation config + SMTP → **soft launch via Telegram + landing page**.
- Build the landing page (info + APK download link pointing to Telegram).
- Post-launch: password reset, user moderation, fcm_token hardening, iOS config.

---

## Design Decisions

- **Repositories as the only Supabase boundary.** Keeps UI declarative and data access testable.
- **Server-side RLS is the real security boundary**; client guards are defense-in-depth. Decided
  after a live audit found client-only checks insufficient.
- **Admins only via SQL Editor** (enforced by `guard_profile_role` trigger). Alternative considered:
  an in-app "promote to admin" — rejected (privilege-escalation risk). Tradeoff: founder must run a
  one-line SQL to mint each admin (`update profiles set role='admin' where id=(select id from
  auth.users where email='…')`). SQL Editor bypasses the trigger, so the first admin is mintable.
- **Notifications inserted only by the service-role edge function** (no public insert policy).
  Closed a hole where any user could write fake notifications. The edge function is **admin-gated**
  (JWT + role check) because every legitimate caller (approvals, announcements) is an admin action;
  user actions like submitting a claim only *insert a row*, they don't call the function.
- **Email confirmation = 6-digit code, not magic link.** Chosen because deep links were deferred;
  a code stays fully in-app (mirrors the existing phone-OTP screen) with no browser handoff.
  Requires the Supabase "Confirm signup" template to emit `{{ .Token }}`.
- **RSVP reminders are on-device** (`flutter_local_notifications` + `timezone`), not server push.
  Zero server/cron/enum work; reminder pinned to `Africa/Addis_Ababa`; inexact schedule mode (no
  exact-alarm permission needed). Tradeoff: reminders are lost if the app is uninstalled, and the
  timezone is hardcoded to Ethiopia. A boot receiver was added so reminders survive reboot.
- **Get directions = URL handoff to Google Maps** (universal `?api=1&destination=` URL via
  `url_launcher`), not an embedded Maps SDK — no API key, works Android/iOS/web.
- **Share = plain formatted text, no links** — deep links deferred until there's a domain.
- **No app-store targeting / no payments** — explicit founder decisions (see business goals).
- **OSM/CARTO tiles + Nominatim geocoding** — no API key, fits the no-cost-infra early phase;
  Ethiopian addresses geocode unreliably, so geocoding is best-effort and always confirmed via the
  map picker.

---

## Development Workflow

### Run locally
The app needs Supabase credentials passed as compile-time defines (the README's "edit main.dart"
instruction is outdated):
```bash
flutter pub get
flutter run \
  --dart-define=SUPABASE_URL=<your-project-url> \
  --dart-define=SUPABASE_ANON_KEY=<your-anon-key>
```
- `android/app/google-services.json` must be present (it is, in-repo).
- After changing **routes** or anything in `main.dart`, do a **full restart** (`flutter run` again),
  not hot reload.

### Build commands
```bash
flutter analyze            # keep this at 0 issues before considering work done
flutter build apk --release \
  --dart-define=SUPABASE_URL=... --dart-define=SUPABASE_ANON_KEY=...
```
(The release APK is what gets distributed via Telegram.)

### Deployment commands
```bash
# Edge function (MUST run after editing supabase/functions/**):
supabase functions deploy send-notification

# Database: paste supabase/schema.sql into the Supabase SQL Editor, or run targeted SQL there.
```
Edge-function secrets (set in Supabase dashboard): `FIREBASE_SERVICE_ACCOUNT`, `SB_URL`,
`SB_SERVICE_ROLE_KEY`.

### Testing process
- Primary gate is **`flutter analyze`** (the AI assistant runs this after edits; target 0 issues).
- `test/widget_test.dart` is the default smoke test (essentially untouched) — there is **no real
  automated test suite**. Verification is manual on-device for flows (auth, RSVP, reminders, etc.).
- The AI assistant cannot run the app or the database; the human applies SQL in the dashboard and
  smoke-tests on a device.

---

## Future Roadmap

### Short-term (pre/at launch)
- Enable email confirmation in Supabase + edit the "Confirm signup" template to include the code +
  configure custom SMTP. Then redeploy/rebuild and smoke-test the full register→verify→role flow.
- Build a simple **landing page** (app info + Telegram download link).
- Optional polish: centered heading on the register screen; password/email validation.

### Medium-term (post-launch, growing toward ~500 users)
- Password reset ("forgot password") + standalone resend-confirmation.
- User moderation: block/suspend, not just content deletion.
- Harden `fcm_token` (move to `user_push_tokens` with own-row RLS).
- iOS configuration (icons, splash, push entitlements) if iOS demand appears.
- Crash reporting/analytics (Sentry or Crashlytics).
- Replace the 30s new-user heuristic with a real `onboarding_completed` flag.

### Long-term (after solid user base)
- **In-app payments / ticketing** (the deferred big one — only once payment rails in Ethiopia are
  viable and there's a ~500+ user base).
- Richer discovery: trending/"what's hot", follow-a-business, owner replies to reviews.
- App-store distribution (would then need a non-`com.example` package id + release keystore).

---

## AI Handoff Notes

### Everything a new AI must know before changing code
1. **`flutter analyze` is the gate.** Run it after edits; keep it at **0 issues**. You cannot run
   the app or the DB — the human does device + dashboard testing.
2. **Repositories are the only place that talks to Supabase.** New data access → add a repository
   method, expose it as a Riverpod provider, consume from the screen. Don't query Supabase in a
   widget.
3. **RLS is the real security model.** Don't rely on hiding a button; assume any authenticated user
   can call the API directly. The current policies are correct and were just audited — don't loosen
   them. In particular: **never add a public insert policy to `notifications`**, and **never** make
   `role` user-writable (the `guard_profile_role` trigger protects it).
4. **The edge function must be redeployed to take effect** (`supabase functions deploy
   send-notification`). It is **admin-gated** — don't call it from non-admin user flows.
5. **Email confirmation is ON.** `signUp` returns no session. Any screen reached post-signup must
   tolerate `currentUser == null` (the verify step creates the session). Never write
   `supabase.auth.currentUser!` without a null check on auth-adjacent screens.
6. **Business constraints:** no in-app payments/ticketing; not targeting app stores yet. Don't
   propose those as work. Keep features payment-free.
7. **Naming:** the product is **DSpot**. `habesha_spots` (folder) and `HabeshaSpots` (root class)
   are harmless legacy — don't "fix" them blindly (renaming the package/class is risky churn).
8. **`schema.sql` now mirrors the live DB** — but there is **no migration system**. If you change
   schema, give the human exact SQL to paste in the dashboard AND update `schema.sql` to match.

### Areas where mistakes are likely
- **Auth/session assumptions.** With confirmation ON, the "logged-in user always exists" assumption
  is false on register/role/verify paths. This already caused one crash.
- **Enum drift on notifications.** Adding a `notification_type` without `ALTER TYPE` first makes the
  edge insert fail (500 + no push). Always alter the enum first.
- **Global error suppression** masking layout bugs — a broken layout can render as a blank space.
- **`Clipboard`/`services.dart` imports**, `flutter/foundation` for `kIsWeb`, etc. — keep imports in
  sync when copying patterns between screens (e.g. event_detail mirrors place_detail).
- **RLS vs `SELECT *`.** Column-level `REVOKE` (e.g. to hide a column) **breaks `.select()`** which
  expands to all columns — a previous attempt to hide `fcm_token` this way spun the profile screen
  forever. Don't hide columns via grants; use a separate table instead.
- **Stale docs.** Don't trust README/PROJECT_CONTEXT over this file or the live DB.

### Files to modify carefully
- `lib/app/router.dart` — the redirect guard governs onboarding/auth/role/admin gating; a wrong
  edit can lock users out or expose admin screens. Route changes need a full app restart.
- `lib/core/utils/notification_service.dart` — FCM init + token persistence + RSVP reminder
  scheduling + timezone init. Shared by push and local reminders.
- `supabase/functions/send-notification/index.ts` — admin-gated, signs FCM JWTs; redeploy required;
  don't leak the service-role key or remove the auth check.
- `supabase/schema.sql` — the live-DB mirror; keep it in lockstep with any dashboard SQL you have
  the human run.
- `lib/main.dart` — Firebase/Supabase init + error handlers; subtle, easy to break startup.
- Auth screens (`login`, `register`, `role_select`, `verify_email`) — the confirmation flow threads
  through all of them.

### Recommended next steps (in order)
1. **Finish email confirmation config** (human, in Supabase): enable "Confirm email"; edit the
   "Confirm signup" template to show the code `{{ .Token }}` (not a link); set the OTP length
   (default 6; the app's field accepts up to 8 — keep them consistent); and **set up custom SMTP**
   (Auth → SMTP Settings — Resend/Brevo/Mailgun/SendGrid all have free tiers) so you stop hitting
   the built-in mailer's "rate limit exceeded". Then full-rebuild and test register → verify(code)
   → role → home, plus the resend button and the "login while unconfirmed → verify" path.
2. **Verify the security work is live**: confirm `send-notification` was redeployed; as a normal
   user, `update profiles set role='admin' where id=auth.uid();` should "succeed" but leave role
   unchanged.
3. **Landing page** with the Telegram APK link.
4. Optional polish: register-screen centered heading; basic email/password validation.
5. Medium-term: password reset, user moderation, `fcm_token` table, iOS config, crash reporting.
```
