-- ============================================================
-- DSpot — full database schema (mirrors the live Supabase DB)
-- Paste & run in the Supabase SQL Editor to recreate from scratch.
-- Kept in sync with production as of 2026-06-16, including the
-- security hardening (role-change guard, admin-gated writes,
-- owner-only photo/storage deletes, no public notifications insert).
-- ============================================================
create extension if not exists "uuid-ossp";

-- ---------- Enums ----------
create type user_role       as enum ('user','business_owner','organizer','admin');
create type listing_status  as enum ('pending','approved','rejected');
create type claim_status    as enum ('pending','approved','rejected');
create type report_status   as enum ('pending','reviewed','dismissed');
create type report_type     as enum ('place','event','review');
create type place_category  as enum ('food','cafe','lounge','club','bar','apparel','salon','spa','gym','hotel','supermarket','pharmacy','hospital','bank','services','other');
create type event_category  as enum ('music','art','food','sports','business','education','community','nightlife','other');
create type notification_type as enum (
  'place_approved','place_rejected','event_approved','event_rejected',
  'claim_approved','claim_rejected','new_place','new_event',
  'report_action','announcement'
);
-- NOTE: notification_type is an enum. To add a new kind, run
--   alter type notification_type add value if not exists '<new_type>';
-- on its own, BEFORE any insert that uses it.

-- ---------- profiles ----------
create table profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  display_name text not null default '',
  avatar_url text,
  role user_role not null default 'user',
  phone text, bio text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  fcm_token text
);
alter table profiles enable row level security;
create policy "Profiles public"   on profiles for select using (true);
create policy "Users insert own"  on profiles for insert with check (auth.uid()=id);
create policy "Users update own"  on profiles for update using (auth.uid()=id);

-- Auto-create a profile row when a new auth user signs up.
create or replace function handle_new_user() returns trigger language plpgsql security definer set search_path=public as $$
begin
  insert into public.profiles(id,display_name,avatar_url)
  values(new.id,coalesce(new.raw_user_meta_data->>'full_name',split_part(new.email,'@',1)),new.raw_user_meta_data->>'avatar_url');
  return new;
end;$$;
create trigger on_auth_user_created after insert on auth.users for each row execute procedure handle_new_user();

-- SECURITY: stop users from changing their own role (e.g. to admin).
-- Any role change by a non-admin is silently reverted to the old value.
create or replace function prevent_role_change() returns trigger language plpgsql security definer set search_path=public as $$
begin
  if new.role is distinct from old.role
     and not exists (select 1 from profiles where id = auth.uid() and role = 'admin') then
    new.role := old.role;
  end if;
  return new;
end;$$;
create trigger guard_profile_role before update on profiles for each row execute procedure prevent_role_change();

-- ---------- places ----------
create table places (
  id uuid primary key default uuid_generate_v4(),
  owner_id uuid not null references profiles(id) on delete cascade,
  name text not null, description text,
  category place_category not null default 'other',
  address text, city text not null default '',
  lat double precision, lng double precision,
  phone text, website text, cover_image_url text,
  status listing_status not null default 'pending',
  avg_rating numeric(3,2) default 0, review_count int default 0,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  claimed_by uuid references profiles(id) on delete set null
);
alter table places enable row level security;
create policy "Approved places public"        on places for select using (status='approved' or auth.uid()=owner_id);
create policy "Admins read all places"        on places for select using (exists(select 1 from profiles where id=auth.uid() and role='admin'));
create policy "Auth create places"            on places for insert with check (auth.uid()=owner_id);
create policy "Owners update own"             on places for update using (auth.uid()=owner_id);
create policy "Admins update any place"       on places for update using (exists(select 1 from profiles where id=auth.uid() and role='admin'));
create policy "Admins set claimed_by on places" on places for update using (exists(select 1 from profiles where id=auth.uid() and role='admin'));
create policy "Admins delete places"          on places for delete using (exists(select 1 from profiles where id=auth.uid() and role='admin'));
create index places_category_idx on places(category);
create index places_status_idx   on places(status);

-- ---------- place_photos ----------
create table place_photos (
  id uuid primary key default uuid_generate_v4(),
  place_id uuid not null references places(id) on delete cascade,
  uploaded_by uuid not null references profiles(id) on delete cascade,
  url text not null, created_at timestamptz not null default now(),
  -- 'menu' (food-type places only) or 'highlight' (general gallery, the default).
  category text not null default 'highlight'
);
alter table place_photos enable row level security;
create policy "Photos public"                 on place_photos for select using (true);
create policy "Auth upload photos"            on place_photos for insert with check (auth.uid()=uploaded_by);
create policy "Owners delete own place photos" on place_photos for delete using (auth.uid()=uploaded_by);

-- ---------- reviews ----------
create table reviews (
  id uuid primary key default uuid_generate_v4(),
  place_id uuid not null references places(id) on delete cascade,
  user_id uuid not null references profiles(id) on delete cascade,
  rating smallint not null check(rating between 1 and 5),
  body text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  photo_url text,
  unique(place_id,user_id)
);
alter table reviews enable row level security;
create policy "Reviews public"            on reviews for select using (true);
create policy "Auth write reviews"        on reviews for insert with check (auth.uid()=user_id);
create policy "Users update own review"   on reviews for update using (auth.uid()=user_id);
create policy "Users delete own review"   on reviews for delete using (auth.uid()=user_id);
create policy "Admins delete reviews"     on reviews for delete using (exists(select 1 from profiles where id=auth.uid() and role='admin'));

-- Keep places.avg_rating / review_count in sync with reviews.
create or replace function update_place_rating() returns trigger language plpgsql as $$
begin
  update places set
    avg_rating=(select coalesce(avg(rating),0) from reviews where place_id=coalesce(new.place_id,old.place_id)),
    review_count=(select count(*) from reviews where place_id=coalesce(new.place_id,old.place_id)),
    updated_at=now()
  where id=coalesce(new.place_id,old.place_id);
  return new;
end;$$;
create trigger on_review_change after insert or update or delete on reviews for each row execute procedure update_place_rating();

-- ---------- events ----------
create table events (
  id uuid primary key default uuid_generate_v4(),
  organizer_id uuid not null references profiles(id) on delete cascade,
  title text not null, description text,
  category event_category not null default 'other',
  cover_image_url text, venue_name text, address text,
  city text not null default '',
  lat double precision, lng double precision,
  starts_at timestamptz not null, ends_at timestamptz,
  registration_url text, is_free boolean default true,
  price_label text,
  status listing_status not null default 'pending',
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  claimed_by uuid references profiles(id) on delete set null
);
alter table events enable row level security;
create policy "Approved events public"          on events for select using (status='approved' or auth.uid()=organizer_id);
create policy "Admins read all events"          on events for select using (exists(select 1 from profiles where id=auth.uid() and role='admin'));
create policy "Auth create events"              on events for insert with check (auth.uid()=organizer_id);
create policy "Organizers update own"           on events for update using (auth.uid()=organizer_id);
create policy "Admins update any event"         on events for update using (exists(select 1 from profiles where id=auth.uid() and role='admin'));
create policy "Admins set claimed_by on events" on events for update using (exists(select 1 from profiles where id=auth.uid() and role='admin'));
create policy "Admins delete events"            on events for delete using (exists(select 1 from profiles where id=auth.uid() and role='admin'));
create index events_status_idx    on events(status);
create index events_starts_at_idx on events(starts_at);

-- ---------- notifications ----------
-- In-app center + FCM push via the send-notification Edge Function.
-- There is intentionally NO insert policy: inserts come only from the Edge
-- Function using the service-role key (which bypasses RLS). This prevents
-- ordinary users from writing fake/spoofed notifications.
create table notifications (
  id uuid primary key default uuid_generate_v4(),
  user_id uuid not null references profiles(id) on delete cascade,
  title text not null,
  body text not null,
  type notification_type not null,
  place_id uuid references places(id) on delete set null,
  event_id uuid references events(id) on delete set null,
  is_read boolean default false,
  created_at timestamptz not null default now()
);
alter table notifications enable row level security;
create policy "Users see own notifications"    on notifications for select using (auth.uid()=user_id);
create policy "Users update own notifications" on notifications for update using (auth.uid()=user_id);
create policy "Users delete own notifications" on notifications for delete using (auth.uid()=user_id);

-- ---------- claims (business/event ownership requests) ----------
create table claims (
  id uuid primary key default uuid_generate_v4(),
  place_id uuid references places(id) on delete cascade,
  event_id uuid references events(id) on delete cascade,
  claimant_id uuid not null references profiles(id) on delete cascade,
  status claim_status not null default 'pending',
  message text,
  created_at timestamptz not null default now(),
  constraint claims_place_id_claimant_id_key unique nulls not distinct (place_id, claimant_id),
  constraint claims_event_id_claimant_id_key unique nulls not distinct (event_id, claimant_id)
);
alter table claims enable row level security;
create policy "Auth users submit claims" on claims for insert with check (auth.uid()=claimant_id);
create policy "Users see own claims"     on claims for select using (auth.uid()=claimant_id);
create policy "Admins see all claims"    on claims for select using (exists(select 1 from profiles where id=auth.uid() and role='admin'));
create policy "Admins update claims"     on claims for update using (exists(select 1 from profiles where id=auth.uid() and role='admin'));

-- ---------- reports (user-flagged content) ----------
create table reports (
  id uuid primary key default uuid_generate_v4(),
  reporter_id uuid not null references profiles(id) on delete cascade,
  type report_type not null,
  place_id uuid references places(id) on delete cascade,
  event_id uuid references events(id) on delete cascade,
  review_id uuid references reviews(id) on delete cascade,
  reason text not null,
  status report_status not null default 'pending',
  created_at timestamptz not null default now()
);
alter table reports enable row level security;
create policy "Users submit reports"   on reports for insert with check (auth.uid()=reporter_id);
create policy "Admins see all reports" on reports for select using (exists(select 1 from profiles where id=auth.uid() and role='admin'));
create policy "Admins update reports"  on reports for update using (exists(select 1 from profiles where id=auth.uid() and role='admin'));

-- ---------- bookmarks (saved places & events) ----------
create table bookmarks (
  id uuid primary key default uuid_generate_v4(),
  user_id uuid not null references profiles(id) on delete cascade,
  place_id uuid references places(id) on delete cascade,
  event_id uuid references events(id) on delete cascade,
  created_at timestamptz not null default now(),
  constraint bookmarks_place_unique unique (user_id, place_id),
  constraint bookmarks_event_unique unique (user_id, event_id)
);
alter table bookmarks enable row level security;
create policy "Users see own bookmarks"    on bookmarks for select using (auth.uid()=user_id);
create policy "Users create bookmarks"     on bookmarks for insert with check (auth.uid()=user_id);
create policy "Users delete own bookmarks" on bookmarks for delete using (auth.uid()=user_id);

-- ---------- event_rsvps ("Going") ----------
-- Reminders are scheduled on-device, so no enum/edge work is needed here.
create table event_rsvps (
  id uuid primary key default uuid_generate_v4(),
  user_id uuid not null references profiles(id) on delete cascade,
  event_id uuid not null references events(id) on delete cascade,
  created_at timestamptz not null default now(),
  unique(user_id, event_id)
);
alter table event_rsvps enable row level security;
create policy "RSVPs public read"        on event_rsvps for select using (true);
create policy "Users rsvp themselves"    on event_rsvps for insert with check (auth.uid()=user_id);
create policy "Users un-rsvp themselves" on event_rsvps for delete using (auth.uid()=user_id);
create index event_rsvps_event_id_idx on event_rsvps(event_id);

-- ---------- Distance search RPCs (Haversine, km) ----------
create or replace function get_nearby_places(user_lat double precision, user_lng double precision, radius_km double precision)
returns table(id uuid, owner_id uuid, name text, description text, category place_category, address text, city text, lat double precision, lng double precision, phone text, website text, cover_image_url text, status listing_status, avg_rating numeric, review_count integer, created_at timestamptz, updated_at timestamptz, claimed_by uuid)
language plpgsql as $$
begin
  return query
  select
    p.id, p.owner_id, p.name, p.description, p.category,
    p.address, p.city, p.lat, p.lng,
    p.phone, p.website, p.cover_image_url, p.status,
    p.avg_rating, p.review_count, p.created_at, p.updated_at, p.claimed_by
  from places p
  where p.status = 'approved'
    and p.lat is not null and p.lng is not null
    and (6371 * acos(least(1.0, cos(radians(user_lat)) * cos(radians(p.lat)) *
         cos(radians(p.lng) - radians(user_lng)) +
         sin(radians(user_lat)) * sin(radians(p.lat))))) <= radius_km
  order by (6371 * acos(least(1.0, cos(radians(user_lat)) * cos(radians(p.lat)) *
           cos(radians(p.lng) - radians(user_lng)) +
           sin(radians(user_lat)) * sin(radians(p.lat))))) asc;
end;$$;

create or replace function get_nearby_events(user_lat double precision, user_lng double precision, radius_km double precision)
returns table(id uuid, organizer_id uuid, title text, description text, category event_category, cover_image_url text, venue_name text, address text, city text, lat double precision, lng double precision, starts_at timestamptz, ends_at timestamptz, registration_url text, is_free boolean, price_label text, status listing_status, created_at timestamptz, updated_at timestamptz, claimed_by uuid)
language plpgsql as $$
begin
  return query
  select
    e.id, e.organizer_id, e.title, e.description, e.category,
    e.cover_image_url, e.venue_name, e.address, e.city, e.lat, e.lng,
    e.starts_at, e.ends_at, e.registration_url, e.is_free,
    e.price_label, e.status, e.created_at, e.updated_at, e.claimed_by
  from events e
  where e.status = 'approved'
    and e.lat is not null and e.lng is not null
    and e.starts_at >= now()
    and (6371 * acos(least(1.0, cos(radians(user_lat)) * cos(radians(e.lat)) *
         cos(radians(e.lng) - radians(user_lng)) +
         sin(radians(user_lat)) * sin(radians(e.lat))))) <= radius_km
  order by e.starts_at asc;
end;$$;

-- ---------- Storage buckets + policies ----------
insert into storage.buckets(id,name,public) values
  ('place-photos','place-photos',true),
  ('event-covers','event-covers',true),
  ('avatars','avatars',true)
on conflict do nothing;

create policy "Public read place-photos"   on storage.objects for select using (bucket_id='place-photos');
create policy "Auth upload place-photos"   on storage.objects for insert with check (bucket_id='place-photos' and auth.role()='authenticated');
create policy "Owners delete place-photos" on storage.objects for delete using (bucket_id='place-photos' and auth.uid()=owner);

create policy "Public read event-covers"   on storage.objects for select using (bucket_id='event-covers');
create policy "Auth upload event-covers"   on storage.objects for insert with check (bucket_id='event-covers' and auth.role()='authenticated');
create policy "Owners delete event-covers" on storage.objects for delete using (bucket_id='event-covers' and auth.uid()=owner);

create policy "Public read avatars"   on storage.objects for select using (bucket_id='avatars');
create policy "Auth upload avatars"   on storage.objects for insert with check (bucket_id='avatars' and auth.role()='authenticated');
create policy "Owners delete avatars" on storage.objects for delete using (bucket_id='avatars' and auth.uid()=owner);
