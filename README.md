# DSpot 🌍

> _Discover where you at._

A local discovery app for **places** and **events** — a community-curated Yelp + Eventbrite for
the Habesha (Ethiopian/Eritrean) market and diaspora. Built with **Flutter + Supabase**.

> The product is **DSpot** (package `dspot`). It was formerly "Habesha Spots" — that name only
> survives as the repo folder and the root `HabeshaSpots` widget class.

## Quick Start

### 1. Supabase setup
1. Create a project at [supabase.com](https://supabase.com).
2. Open the **SQL Editor** and paste + run `supabase/schema.sql` (full schema: tables, enums, RLS,
   triggers, RPCs, storage buckets — mirrors the live DB).
3. Copy your **Project URL** and **anon (publishable) key** from Project Settings → API.
4. Enable **Auth → Email → Confirm email**, and edit the **"Confirm signup"** email template to
   include the code `{{ .Token }}` (the app verifies a code, not a magic link). Set the OTP length
   (default 6; the app's code field accepts up to 8 — keep them consistent). **Set up custom SMTP**
   (Auth → SMTP Settings) before real traffic — the built-in mailer is limited to a few emails/hour
   and will throw "rate limit exceeded" during testing.

### 2. Firebase (push notifications)
- `android/app/google-services.json` must be present (it is, in-repo).
- Set the Edge Function secrets in Supabase: `FIREBASE_SERVICE_ACCOUNT` (JSON), `SB_URL`,
  `SB_SERVICE_ROLE_KEY`.
- Deploy the function: `supabase functions deploy send-notification`.

### 3. Run the app
Credentials are passed at build time via `--dart-define` (NOT hardcoded in `main.dart`):
```bash
flutter pub get
flutter run \
  --dart-define=SUPABASE_URL=<your-project-url> \
  --dart-define=SUPABASE_ANON_KEY=<your-anon-key>
```
> After changing routes or `main.dart`, do a full restart (re-run `flutter run`), not hot reload.

### Release build (distributed via Telegram, not app stores)
```bash
flutter build apk --release \
  --dart-define=SUPABASE_URL=... --dart-define=SUPABASE_ANON_KEY=...
```

## Features
- 🔐 **Auth** — email/password (with **email confirmation** + **password reset**, both via in-app
  code), Google Sign-In, phone OTP, onboarding, role selection (Explorer / Business Owner / Organizer).
- 🏪 **Places** — categories, photos, reviews, map location, create/edit/manage.
- 🌟 **Reviews** — 1–5 stars (auto-averaged) + body + optional photo.
- 🎉 **Events** — categories, dates, venue, registration links.
- ✅ **RSVP ("Going")** — headcount + on-device reminder ~3h before start.
- 🧭 **Get directions** — hands off to Google Maps.
- 🔗 **Share** — formatted text for places & events.
- 📍 **Nearby** — radius search via geolocation, shown on a map.
- 🔖 **Saved/bookmarks**, 🚩 **reporting**, 🏷️ **business claims**.
- 🔔 **Push notifications** (FCM) + in-app notification center.
- 🛡️ **Admin** — moderate listings, review claims/reports, broadcast announcements.

## Admin usage
Admins are created **only** via the SQL Editor (the app cannot self-promote — a DB trigger blocks
role changes by non-admins):
```sql
-- Make a user admin (run in Supabase SQL Editor; it bypasses the role-guard trigger)
update profiles set role = 'admin'
where id = (select id from auth.users where email = 'someone@email.com');
```
Approving/rejecting listings and reviewing claims/reports is done in-app on the admin screens.

## Tech stack
- Flutter 3+ / Dart 3 · Riverpod (state) · GoRouter (navigation)
- Supabase (Auth, Postgres + RLS, Storage, Edge Functions)
- Firebase Cloud Messaging (push) · flutter_local_notifications + timezone (local reminders)
- flutter_map + latlong2 + geolocator (maps/location) · OSM/CARTO tiles + Nominatim geocoding

## Project structure
```
lib/
  main.dart           ← Firebase + Supabase init (--dart-define), FCM background handler
  app/                ← router (+ redirect guard), theme, nav shell
  core/
    models/           ← Place, Event, Review, UserProfile, AppNotification
    repositories/     ← the ONLY layer that touches Supabase (place, event, profile, bookmark,
                        rsvp, claim, report, notification)
    utils/            ← notification_service (FCM + RSVP reminders), maps_launcher, constants,
                        geocoding_service, refresh_utils
    widgets/          ← bookmark_button, going_button, report_button, map_picker, category_marker
  features/           ← vertical slices: auth, places, events, profile, search, notifications, admin
supabase/
  schema.sql          ← full DB schema + RLS + triggers + RPCs (mirrors live DB)
  functions/send-notification/  ← Deno edge function (admin-gated; inserts notifications + FCM push)
```

## Documentation
- **`AI_CONTEXT.md`** — the most complete, current source of truth (architecture, business logic,
  security model, roadmap, handoff notes). Start there.
- **`PROJECT_CONTEXT.md`** — architectural deep-dive.

## Notes
- **No in-app payments/ticketing** yet (deferred until ~500 users).
- **Not targeting app stores** yet — distribution is via a Telegram channel + landing page.
- iOS is under-configured relative to Android; **Android is the primary target**.
