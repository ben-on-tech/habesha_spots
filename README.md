# Habesha Spots 🌍

A local discovery app for places and events — built with Flutter + Supabase.

## Quick Start

### 1. Supabase Setup
1. Create a project at [supabase.com](https://supabase.com)
2. Go to **SQL Editor** and paste + run `supabase/schema.sql`
3. Copy your **Project URL** and **anon key** from Project Settings > API

### 2. Add Your Credentials
Open `lib/main.dart` and replace:
```dart
url: 'YOUR_SUPABASE_URL',
anonKey: 'YOUR_SUPABASE_ANON_KEY',
```

### 3. Run the App
```bash
flutter pub get
flutter run
```

## Features (MVP)
- 🔐 Email auth + role selection (Explorer / Business Owner / Organizer)
- 🏪 Place listings with categories, photos, and reviews
- 🌟 Star ratings (auto-calculated average)
- 🎉 Event listings with registration links
- 🔍 Search places by name
- 👤 User profiles with avatar upload
- ✅ Admin approval flow (via Supabase dashboard)

## Admin Usage
To approve submitted places/events, run in Supabase SQL editor:
```sql
-- Approve a place
UPDATE places SET status = 'approved' WHERE id = 'PLACE_ID';

-- Approve an event  
UPDATE events SET status = 'approved' WHERE id = 'EVENT_ID';

-- Make a user admin
UPDATE profiles SET role = 'admin' WHERE id = 'USER_ID';
```

## Tech Stack
- Flutter 3+ / Dart 3
- Supabase (Auth, PostgreSQL, Storage, RLS)
- Riverpod (state management)
- GoRouter (navigation)

## Project Structure
```
lib/
  main.dart
  app/           ← router, theme, shell
  core/
    models/      ← Place, Event, Review, UserProfile
    repositories/← PlaceRepository, EventRepository, ProfileRepository
    utils/       ← constants (categories)
  features/
    auth/        ← login, register, role select
    places/      ← home, detail, create
    events/      ← list, detail, create
    search/      ← search screen
    profile/     ← profile, edit profile
supabase/
  schema.sql     ← full DB schema + RLS + triggers
```
