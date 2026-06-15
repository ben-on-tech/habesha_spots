-- ============================================================
-- HABESHA SPOTS — Paste & run this in Supabase SQL Editor
-- ============================================================
create extension if not exists "uuid-ossp";
create type user_role as enum ('user','business_owner','organizer','admin');
create type listing_status as enum ('pending','approved','rejected');
create type place_category as enum ('food','cafe','lounge','club','bar','apparel','salon','spa','gym','hotel','supermarket','pharmacy','hospital','bank','services','other');
create type event_category as enum ('music','art','food','sports','business','education','community','nightlife','other');

create table profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  display_name text not null default '',
  avatar_url text,
  role user_role not null default 'user',
  phone text, bio text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
alter table profiles enable row level security;
create policy "Profiles public" on profiles for select using (true);
create policy "Users insert own" on profiles for insert with check (auth.uid()=id);
create policy "Users update own" on profiles for update using (auth.uid()=id);

create or replace function handle_new_user() returns trigger language plpgsql security definer set search_path=public as $$
begin
  insert into public.profiles(id,display_name,avatar_url)
  values(new.id,coalesce(new.raw_user_meta_data->>'full_name',split_part(new.email,'@',1)),new.raw_user_meta_data->>'avatar_url');
  return new;
end;$$;
create trigger on_auth_user_created after insert on auth.users for each row execute procedure handle_new_user();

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
  updated_at timestamptz not null default now()
);
alter table places enable row level security;
create policy "Approved places public" on places for select using (status='approved' or auth.uid()=owner_id);
create policy "Auth create places" on places for insert with check (auth.uid()=owner_id);
create policy "Owners update own" on places for update using (auth.uid()=owner_id);
create policy "Admins update any place" on places for update using (exists(select 1 from profiles where id=auth.uid() and role='admin'));
create index places_category_idx on places(category);
create index places_status_idx on places(status);

create table place_photos (
  id uuid primary key default uuid_generate_v4(),
  place_id uuid not null references places(id) on delete cascade,
  uploaded_by uuid not null references profiles(id) on delete cascade,
  url text not null, created_at timestamptz not null default now()
);
alter table place_photos enable row level security;
create policy "Photos public" on place_photos for select using (true);
create policy "Auth upload photos" on place_photos for insert with check (auth.uid()=uploaded_by);

create table reviews (
  id uuid primary key default uuid_generate_v4(),
  place_id uuid not null references places(id) on delete cascade,
  user_id uuid not null references profiles(id) on delete cascade,
  rating smallint not null check(rating between 1 and 5),
  body text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique(place_id,user_id)
);
alter table reviews enable row level security;
create policy "Reviews public" on reviews for select using (true);
create policy "Auth write reviews" on reviews for insert with check (auth.uid()=user_id);
create policy "Users update own review" on reviews for update using (auth.uid()=user_id);
create policy "Users delete own review" on reviews for delete using (auth.uid()=user_id);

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
  updated_at timestamptz not null default now()
);
alter table events enable row level security;
create policy "Approved events public" on events for select using (status='approved' or auth.uid()=organizer_id);
create policy "Auth create events" on events for insert with check (auth.uid()=organizer_id);
create policy "Organizers update own" on events for update using (auth.uid()=organizer_id);
create policy "Admins update any event" on events for update using (exists(select 1 from profiles where id=auth.uid() and role='admin'));
create index events_status_idx on events(status);
create index events_starts_at_idx on events(starts_at);

-- Notifications (in-app center + FCM push via the send-notification Edge Function).
-- `type` is an enum: adding a new kind requires `alter type notification_type add
-- value if not exists '<new_type>';` run on its own, BEFORE any insert that uses it.
create type notification_type as enum (
  'place_approved','place_rejected','event_approved','event_rejected',
  'claim_approved','claim_rejected','new_place','new_event','announcement'
);
create table notifications (
  id uuid primary key default uuid_generate_v4(),
  user_id uuid not null references profiles(id) on delete cascade,
  title text not null,
  body text not null,
  type notification_type not null,
  place_id uuid references places(id) on delete cascade,
  event_id uuid references events(id) on delete cascade,
  is_read boolean not null default false,
  created_at timestamptz not null default now()
);
alter table notifications enable row level security;
-- Users only ever see/manage their own. Inserts come from the Edge Function using
-- the service role key, which bypasses RLS (so no insert policy is needed here).
create policy "Users read own notifications" on notifications for select using (auth.uid()=user_id);
create policy "Users update own notifications" on notifications for update using (auth.uid()=user_id);
create policy "Users delete own notifications" on notifications for delete using (auth.uid()=user_id);
create index notifications_user_id_idx on notifications(user_id, created_at desc);

-- Event RSVPs ("Going"). Reminders are scheduled on-device, so no enum/edge work here.
create table if not exists event_rsvps (
  id uuid primary key default uuid_generate_v4(),
  user_id uuid not null references profiles(id) on delete cascade,
  event_id uuid not null references events(id) on delete cascade,
  created_at timestamptz not null default now(),
  unique(user_id, event_id)
);
alter table event_rsvps enable row level security;
-- Counts are public (anyone can see how many are going); writes are own-row only.
create policy "RSVPs public read" on event_rsvps for select using (true);
create policy "Users rsvp themselves" on event_rsvps for insert with check (auth.uid()=user_id);
create policy "Users un-rsvp themselves" on event_rsvps for delete using (auth.uid()=user_id);
create index event_rsvps_event_id_idx on event_rsvps(event_id);

-- Storage buckets (also create via Supabase Dashboard > Storage if these fail)
insert into storage.buckets(id,name,public) values('place-photos','place-photos',true),('event-covers','event-covers',true),('avatars','avatars',true) on conflict do nothing;
create policy "Public read place-photos" on storage.objects for select using (bucket_id='place-photos');
create policy "Auth upload place-photos" on storage.objects for insert with check (bucket_id='place-photos' and auth.role()='authenticated');
create policy "Public read event-covers" on storage.objects for select using (bucket_id='event-covers');
create policy "Auth upload event-covers" on storage.objects for insert with check (bucket_id='event-covers' and auth.role()='authenticated');
create policy "Public read avatars" on storage.objects for select using (bucket_id='avatars');
create policy "Auth upload avatars" on storage.objects for insert with check (bucket_id='avatars' and auth.role()='authenticated');
