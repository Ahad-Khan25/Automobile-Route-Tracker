-- ============================================================================
-- Campus Navigator — Supabase Database Schema
-- Includes:
--   * Multi-University Isolation (universities, university_id scoping)
--   * Secure Admin Provisioning (003_admin_provisioning.sql — NO self-signup admins)
--   * On-Site Location Capture (002_location_capture.sql)
--   * Realtime Support Chat & Grounded RAG Knowledge Base (pgvector)
-- Run this script FIRST in the Supabase SQL Editor, then run supabase/seed.sql.
-- ============================================================================

create extension if not exists "pgcrypto";
create extension if not exists "vector";
create extension if not exists "pg_trgm";

-- Drop legacy admin_allowlist if upgrading from an older schema (D4)
drop table if exists public.admin_allowlist cascade;

-- ----------------------------------------------------------------------------
-- 1. Universities & Security Settings
-- ----------------------------------------------------------------------------
create table if not exists public.universities (
  id text primary key,
  name text unique not null,
  short_name text not null,
  domain text,
  center_lat double precision not null default 33.6844,
  center_lng double precision not null default 73.0479,
  created_at timestamptz not null default now()
);

-- Seed default universities immediately so foreign keys always resolve
insert into public.universities (id, name, short_name, domain, center_lat, center_lng)
values
  ('uni-fast-isb', 'FAST-NUCES Islamabad Campus', 'FAST-ISB', 'nu.edu.pk', 33.6844, 73.0479),
  ('uni-nust-isb', 'NUST H-12 Islamabad Campus', 'NUST-H12', 'nust.edu.pk', 33.6425, 72.9930),
  ('uni-comsats-isb', 'COMSATS University Islamabad', 'CUI-ISB', 'comsats.edu.pk', 33.6518, 73.1566)
on conflict (id) do update set
  name = excluded.name,
  short_name = excluded.short_name,
  domain = excluded.domain,
  center_lat = excluded.center_lat,
  center_lng = excluded.center_lng;

-- One-row security settings table for P1 Admin TOTP MFA gate
create table if not exists public.security_settings (
  id int primary key default 1 check (id = 1),
  require_admin_mfa boolean not null default false,
  updated_at timestamptz not null default now()
);

insert into public.security_settings (id, require_admin_mfa)
values (1, false)
on conflict (id) do nothing;

create or replace function public.admin_mfa_required()
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select coalesce(
    (select require_admin_mfa from public.security_settings where id = 1),
    false
  );
$$;

create or replace function public.passes_admin_mfa()
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select (not public.admin_mfa_required())
      or coalesce(auth.jwt()->>'aal', 'aal1') = 'aal2';
$$;

-- ----------------------------------------------------------------------------
-- 2. Admin Access Requests & Provisioning Audit Log (service_role only)
-- ----------------------------------------------------------------------------
create table if not exists public.admin_access_requests (
  id uuid primary key default gen_random_uuid(),
  university_name text not null check (char_length(trim(university_name)) between 2 and 120),
  focal_person_name text not null check (char_length(trim(focal_person_name)) between 2 and 80),
  designation text not null check (char_length(trim(designation)) between 2 and 80),
  official_email text not null check (char_length(trim(official_email)) between 5 and 254),
  phone text not null check (char_length(trim(phone)) between 7 and 20),
  message text check (message is null or char_length(message) <= 500),
  status text not null default 'new' check (status in ('new', 'verified', 'approved', 'rejected', 'provisioned')),
  ip_hash text,
  created_at timestamptz not null default now(),
  reviewed_by text,
  reviewed_at timestamptz,
  notes text
);

create index if not exists idx_admin_access_req_email_created
  on public.admin_access_requests (lower(official_email), created_at desc);
create index if not exists idx_admin_access_req_ip_created
  on public.admin_access_requests (ip_hash, created_at desc);

create table if not exists public.admin_provisioning_log (
  id uuid primary key default gen_random_uuid(),
  action text not null check (action in ('provision', 'revoke', 'reset_password', 'reactivate', 'role_change')),
  target_email text,
  target_user_id uuid,
  operator text not null default current_user,
  request_id uuid references public.admin_access_requests(id) on delete set null,
  at timestamptz not null default now()
);

-- ----------------------------------------------------------------------------
-- 3. Profiles, Authorization Helpers & Auth Triggers (D1, D2, D3, D4, D6)
-- ----------------------------------------------------------------------------
create table if not exists public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  email text,
  full_name text,
  avatar_url text,
  role text not null default 'user' check (role in ('user', 'admin', 'platform_admin')),
  university_id text not null references public.universities(id) default 'uni-fast-isb',
  is_active boolean not null default true,
  must_change_password boolean not null default false,
  temp_expires_at timestamptz,
  org_name text,
  provisioned_by text,
  provisioned_at timestamptz,
  provisioned_pwd_hash text,
  created_at timestamptz not null default now()
);

-- D3: Fresh DB authorization lookup — revocations, password-change gate, temp expiry,
-- email-only provider rule (D6), and optional MFA AAL2 gate (P1) take effect immediately.
create or replace function public.is_admin()
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select exists (
    select 1
    from public.profiles p
    where p.id = auth.uid()
      and p.role = 'admin'
      and p.is_active = true
      and p.must_change_password = false
      and not (p.must_change_password and coalesce(p.temp_expires_at, now() - interval '1 second') < now())
      and (p.temp_expires_at is null or p.temp_expires_at > now())
      and coalesce(auth.jwt()->'app_metadata'->>'provider', 'email') = 'email'
      and public.passes_admin_mfa()
  );
$$;

-- Helper: returns current user's university_id (defaults to 'uni-fast-isb')
create or replace function public.current_user_university_id()
returns text
language sql
stable
security definer
set search_path = public
as $$
  select coalesce(
    (select university_id from public.profiles where id = auth.uid()),
    'uni-fast-isb'
  );
$$;

-- Helper: returns TRUE only if current user is an active admin AND belongs to target_uni_id.
create or replace function public.is_university_admin(target_uni_id text)
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select public.is_admin() and exists (
    select 1
    from public.profiles p
    where p.id = auth.uid()
      and p.university_id = target_uni_id
  );
$$;

-- D2 & D4: Trigger on auth.users insert.
-- NEVER reads role from raw_user_meta_data. Only assigns 'admin' when service_role
-- sets raw_app_meta_data->>'role' = 'admin' on an email-provider user.
create or replace function public.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare
  v_full_name text;
  v_avatar text;
  v_role text := 'user';
  v_provider text;
  v_app_role text;
  v_must_change boolean := false;
  v_temp_expires timestamptz := null;
  v_org_name text := null;
  v_uni_id text := 'uni-fast-isb';
begin
  v_full_name := coalesce(
    nullif(trim(new.raw_user_meta_data->>'full_name'), ''),
    nullif(trim(new.raw_user_meta_data->>'name'), ''),
    split_part(coalesce(new.email, 'Campus User'), '@', 1)
  );
  v_avatar := new.raw_user_meta_data->>'avatar_url';

  v_provider := coalesce(new.raw_app_meta_data->>'provider', 'email');
  v_app_role := coalesce(new.raw_app_meta_data->>'role', 'user');

  if v_provider = 'email' and v_app_role in ('admin', 'platform_admin') then
    v_role := v_app_role;
    v_must_change := coalesce((new.raw_app_meta_data->>'must_change_password')::boolean, true);
    if new.raw_app_meta_data ? 'temp_expires_at' then
      v_temp_expires := (new.raw_app_meta_data->>'temp_expires_at')::timestamptz;
    end if;
    v_org_name := nullif(trim(new.raw_app_meta_data->>'org_name'), '');
    if new.raw_app_meta_data ? 'university_id' and exists (
      select 1 from public.universities where id = new.raw_app_meta_data->>'university_id'
    ) then
      v_uni_id := new.raw_app_meta_data->>'university_id';
    end if;
  else
    v_role := 'user';
  end if;

  insert into public.profiles (
    id, email, full_name, avatar_url, role, university_id,
    is_active, must_change_password, temp_expires_at, org_name,
    provisioned_pwd_hash, provisioned_at
  )
  values (
    new.id, new.email, v_full_name, v_avatar, v_role, v_uni_id,
    true, v_must_change, v_temp_expires, v_org_name,
    case when v_role = 'admin' then new.encrypted_password else null end,
    case when v_role = 'admin' then now() else null end
  )
  on conflict (id) do update set
    email = excluded.email,
    full_name = coalesce(public.profiles.full_name, excluded.full_name),
    avatar_url = coalesce(public.profiles.avatar_url, excluded.avatar_url);

  return new;
end;
$$;

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function public.handle_new_user();

-- Mirror server-side raw_app_meta_data changes into public.profiles
create or replace function public.sync_auth_app_metadata_to_profile()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare
  v_app_role text;
  v_provider text;
begin
  if new.raw_app_meta_data is distinct from old.raw_app_meta_data then
    v_provider := coalesce(new.raw_app_meta_data->>'provider', 'email');
    v_app_role := coalesce(new.raw_app_meta_data->>'role', 'user');
    if v_provider <> 'email' or v_app_role not in ('user', 'admin', 'platform_admin') then
      v_app_role := 'user';
    end if;

    update public.profiles
    set
      role = v_app_role,
      must_change_password = coalesce((new.raw_app_meta_data->>'must_change_password')::boolean, must_change_password),
      temp_expires_at = case
        when new.raw_app_meta_data ? 'temp_expires_at' and new.raw_app_meta_data->>'temp_expires_at' is not null
          then (new.raw_app_meta_data->>'temp_expires_at')::timestamptz
        when new.raw_app_meta_data ? 'temp_expires_at' and new.raw_app_meta_data->>'temp_expires_at' is null
          then null
        else temp_expires_at
      end
    where id = new.id;
  end if;
  return new;
end;
$$;

drop trigger if exists on_auth_user_app_meta_updated on auth.users;
create trigger on_auth_user_app_meta_updated
  after update of raw_app_meta_data on auth.users
  for each row execute function public.sync_auth_app_metadata_to_profile();

-- BEFORE UPDATE trigger on profiles: blocks clients from mutating privileged columns
-- and logs all role changes to admin_provisioning_log.
create or replace function public.protect_profile_role_and_university()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare
  v_jwt_role text := coalesce(current_setting('request.jwt.claim.role', true), '');
  v_is_service boolean := (
    auth.uid() is null
    or v_jwt_role = 'service_role'
    or current_user in ('postgres', 'supabase_admin', 'supabase_auth_admin')
  );
begin
  if not v_is_service then
    if new.role is distinct from old.role
       or new.is_active is distinct from old.is_active
       or new.must_change_password is distinct from old.must_change_password
       or new.temp_expires_at is distinct from old.temp_expires_at
       or new.org_name is distinct from old.org_name
       or new.provisioned_by is distinct from old.provisioned_by
       or new.provisioned_at is distinct from old.provisioned_at
       or new.provisioned_pwd_hash is distinct from old.provisioned_pwd_hash
    then
      raise exception 'Permission denied: privileged profile fields are immutable by clients.';
    end if;

    if old.role = 'admin' and new.university_id is distinct from old.university_id then
      raise exception 'Permission denied: admin accounts are locked to their assigned university.';
    end if;
  end if;

  if new.role is distinct from old.role then
    insert into public.admin_provisioning_log (action, target_email, target_user_id, operator, at)
    values ('role_change', new.email, new.id, coalesce(v_jwt_role, current_user), now());
  end if;

  return new;
end;
$$;

drop trigger if exists trg_protect_profile_role on public.profiles;
create trigger trg_protect_profile_role
  before update on public.profiles
  for each row execute function public.protect_profile_role_and_university();

-- RPC: complete_password_change() — verifies auth.users.encrypted_password <> provisioned_pwd_hash
create or replace function public.complete_password_change()
returns void
language plpgsql
security definer
set search_path = public, auth
as $$
declare
  v_uid uuid := auth.uid();
  v_profile public.profiles%rowtype;
  v_current_hash text;
begin
  if v_uid is null then
    raise exception 'Not authenticated';
  end if;

  select * into v_profile
  from public.profiles
  where id = v_uid
  for update;

  if not found then
    raise exception 'Profile not found';
  end if;

  if v_profile.role <> 'admin' or not v_profile.is_active then
    raise exception 'Permission denied';
  end if;

  if v_profile.temp_expires_at is not null and v_profile.temp_expires_at < now() then
    raise exception 'Temporary credentials have expired. Please contact support.';
  end if;

  select u.encrypted_password into v_current_hash
  from auth.users u
  where u.id = v_uid;

  if v_current_hash is null then
    raise exception 'Authentication record not found';
  end if;

  if v_profile.provisioned_pwd_hash is not null and v_current_hash = v_profile.provisioned_pwd_hash then
    raise exception 'Password has not been changed from the temporary password.';
  end if;

  update public.profiles
  set
    must_change_password = false,
    temp_expires_at = null,
    provisioned_pwd_hash = v_current_hash
  where id = v_uid;

  update auth.users
  set raw_app_meta_data = coalesce(raw_app_meta_data, '{}'::jsonb)
    || jsonb_build_object('must_change_password', false, 'temp_expires_at', null)
  where id = v_uid;
end;
$$;

-- ----------------------------------------------------------------------------
-- 4. Sections, Locations & Routes (Scoped by university_id)
-- ----------------------------------------------------------------------------
create table if not exists public.sections (
  id uuid primary key default gen_random_uuid(),
  university_id text not null references public.universities(id) on delete cascade default public.current_user_university_id(),
  name text not null,
  description text,
  icon text,
  sort_order int not null default 0,
  created_at timestamptz not null default now(),
  unique (university_id, name)
);

create index if not exists idx_sections_uni_sort on public.sections(university_id, sort_order);

create table if not exists public.locations (
  id uuid primary key default gen_random_uuid(),
  university_id text not null references public.universities(id) on delete cascade default public.current_user_university_id(),
  section_id uuid not null references public.sections(id) on delete cascade,
  name text not null check (char_length(trim(name)) between 1 and 100),
  building text,
  floor text,
  room_number text,
  description text check (description is null or char_length(description) <= 1000),
  image_url text,
  keywords text[] not null default '{}',
  lat double precision not null check (lat >= -90 and lat <= 90),
  lng double precision not null check (lng >= -180 and lng <= 180),
  accuracy_m real check (accuracy_m is null or (accuracy_m >= 0 and accuracy_m <= 10000)),
  capture_source text check (capture_source is null or capture_source in ('gps', 'maps_link', 'coordinates', 'map_pin', 'plus_code', 'import')),
  captured_by uuid references public.profiles(id) on delete set null,
  captured_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create index if not exists idx_locations_uni_section on public.locations(university_id, section_id);
create index if not exists idx_locations_name_trgm on public.locations using gin (name gin_trgm_ops);
create index if not exists idx_locations_building_trgm on public.locations using gin (building gin_trgm_ops);
create index if not exists idx_locations_room_trgm on public.locations using gin (room_number gin_trgm_ops);
create index if not exists idx_locations_keywords_gin on public.locations using gin (keywords);

-- Ensure locations.university_id always matches its parent section's university_id
-- and captured_by is always stamped from auth.uid()
create or replace function public.sync_location_university()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare
  v_sec_uni text;
begin
  select university_id into v_sec_uni from public.sections where id = new.section_id;
  if v_sec_uni is null then
    raise exception 'Parent section not found';
  end if;
  new.university_id := v_sec_uni;
  new.updated_at := now();
  if auth.uid() is not null then
    new.captured_by := auth.uid();
  end if;
  if new.capture_source is not null and new.captured_at is null then
    new.captured_at := now();
  end if;
  return new;
end;
$$;

drop trigger if exists trg_sync_location_university on public.locations;
create trigger trg_sync_location_university
  before insert or update on public.locations
  for each row execute function public.sync_location_university();

create table if not exists public.routes (
  id uuid primary key default gen_random_uuid(),
  university_id text not null references public.universities(id) on delete cascade default public.current_user_university_id(),
  location_id uuid unique not null references public.locations(id) on delete cascade,
  origin_label text not null default 'Main Campus Gate',
  waypoints jsonb not null default '[]'::jsonb,
  distance_m double precision not null default 0,
  method text not null default 'manual' check (method in ('gps', 'manual')),
  created_at timestamptz not null default now()
);

-- Ensure routes.university_id always matches its parent location's university_id
create or replace function public.sync_route_university()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare
  v_loc_uni text;
begin
  select university_id into v_loc_uni from public.locations where id = new.location_id;
  if v_loc_uni is null then
    raise exception 'Parent location not found';
  end if;
  new.university_id := v_loc_uni;
  return new;
end;
$$;

drop trigger if exists trg_sync_route_university on public.routes;
create trigger trg_sync_route_university
  before insert or update on public.routes
  for each row execute function public.sync_route_university();

-- ----------------------------------------------------------------------------
-- 5. Support Threads & Messages (Scoped by university_id)
-- ----------------------------------------------------------------------------
create table if not exists public.support_threads (
  id uuid primary key default gen_random_uuid(),
  university_id text not null references public.universities(id) on delete cascade default public.current_user_university_id(),
  user_id uuid not null references auth.users(id) on delete cascade,
  user_name text not null,
  subject text not null,
  status text not null default 'open' check (status in ('open', 'resolved')),
  last_message_at timestamptz not null default now(),
  created_at timestamptz not null default now()
);

create index if not exists idx_support_threads_uni_last_msg
  on public.support_threads(university_id, last_message_at desc);

create table if not exists public.support_messages (
  id uuid primary key default gen_random_uuid(),
  thread_id uuid not null references public.support_threads(id) on delete cascade,
  sender_id uuid not null references auth.users(id) on delete cascade,
  sender_role text not null check (sender_role in ('user', 'admin')),
  body text not null,
  read_at timestamptz,
  created_at timestamptz not null default now()
);

create index if not exists idx_support_messages_thread_created
  on public.support_messages(thread_id, created_at asc);

-- RPC: mark_thread_read(p_thread_id uuid) — marks messages from the OTHER party as read
create or replace function public.mark_thread_read(p_thread_id uuid)
returns void
language plpgsql
security definer
set search_path = public
as $$
declare
  v_is_admin boolean;
  v_thread_user uuid;
  v_thread_uni text;
begin
  select user_id, university_id into v_thread_user, v_thread_uni
  from public.support_threads
  where id = p_thread_id;

  if not found then
    return;
  end if;

  v_is_admin := public.is_university_admin(v_thread_uni);

  if not v_is_admin and v_thread_user <> auth.uid() then
    raise exception 'Permission denied';
  end if;

  update public.support_messages
  set read_at = now()
  where thread_id = p_thread_id
    and read_at is null
    and sender_role = case when v_is_admin then 'user' else 'admin' end;
end;
$$;

-- ----------------------------------------------------------------------------
-- 6. Knowledge Base Chunks (RAG) & Logs
-- ----------------------------------------------------------------------------
create table if not exists public.kb_chunks (
  id uuid primary key default gen_random_uuid(),
  doc_title text not null,
  heading text not null,
  content text not null,
  embedding vector(768) not null,
  created_at timestamptz not null default now()
);

create index if not exists idx_kb_chunks_embedding
  on public.kb_chunks using ivfflat (embedding vector_cosine_ops)
  with (lists = 10);

create or replace function public.match_kb_chunks(
  query_embedding vector(768),
  match_count int default 5,
  min_similarity float default 0.50
)
returns table (
  content text,
  doc_title text,
  heading text,
  similarity float
)
language sql
stable
security definer
set search_path = public
as $$
  select
    kb.content,
    kb.doc_title,
    kb.heading,
    1 - (kb.embedding <=> query_embedding) as similarity
  from public.kb_chunks kb
  where 1 - (kb.embedding <=> query_embedding) >= min_similarity
  order by kb.embedding <=> query_embedding
  limit match_count;
$$;

create table if not exists public.navigator_logs (
  id uuid primary key default gen_random_uuid(),
  user_id uuid references auth.users(id) on delete set null,
  university_id text,
  question text not null,
  top_similarity float,
  answered boolean not null default false,
  created_at timestamptz not null default now()
);

-- ----------------------------------------------------------------------------
-- 7. Row Level Security & Column-Level Privilege Lockdown
-- ----------------------------------------------------------------------------
alter table public.universities enable row level security;
alter table public.security_settings enable row level security;
alter table public.admin_access_requests enable row level security;
alter table public.admin_provisioning_log enable row level security;
alter table public.profiles enable row level security;
alter table public.sections enable row level security;
alter table public.locations enable row level security;
alter table public.routes enable row level security;
alter table public.support_threads enable row level security;
alter table public.support_messages enable row level security;
alter table public.kb_chunks enable row level security;
alter table public.navigator_logs enable row level security;

-- Lock down service-only tables & RPCs
revoke all on public.security_settings from anon, authenticated, public;
revoke all on public.admin_access_requests from anon, authenticated, public;
revoke all on public.admin_provisioning_log from anon, authenticated, public;
revoke execute on function public.complete_password_change() from anon, public;
grant execute on function public.complete_password_change() to authenticated;
revoke execute on function public.mark_thread_read(uuid) from anon, public;
grant execute on function public.mark_thread_read(uuid) to authenticated;

-- Profiles column-level lockdown (no client INSERT; only full_name, avatar_url, university_id updatable)
drop policy if exists "profiles_insert_own" on public.profiles;
revoke insert, update, delete on public.profiles from anon, authenticated;
grant select on public.profiles to authenticated;
grant update (full_name, avatar_url, university_id) on public.profiles to authenticated;

-- Universities: anyone can view available universities; only university admin can update their own
drop policy if exists "universities_select_all" on public.universities;
create policy "universities_select_all"
  on public.universities for select
  using (true);

drop policy if exists "universities_update_own_admin" on public.universities;
create policy "universities_update_own_admin"
  on public.universities for update
  to authenticated
  using (public.is_university_admin(id))
  with check (public.is_university_admin(id));

-- Profiles: select own or admin of same university; update own (column grants + trigger enforce immutability)
drop policy if exists "profiles_select_own_or_uni_admin" on public.profiles;
create policy "profiles_select_own_or_uni_admin"
  on public.profiles for select
  to authenticated
  using (id = auth.uid() or public.is_university_admin(university_id));

drop policy if exists "profiles_update_own" on public.profiles;
create policy "profiles_update_own"
  on public.profiles for update
  to authenticated
  using (id = auth.uid())
  with check (id = auth.uid());

-- Sections: authenticated users can read sections for their selected university;
-- ONLY an active admin of that specific university can INSERT / UPDATE / DELETE!
drop policy if exists "sections_select_authenticated" on public.sections;
create policy "sections_select_authenticated"
  on public.sections for select
  to authenticated
  using (university_id = public.current_user_university_id());

drop policy if exists "sections_insert_uni_admin" on public.sections;
create policy "sections_insert_uni_admin"
  on public.sections for insert
  to authenticated
  with check (public.is_university_admin(university_id));

drop policy if exists "sections_update_uni_admin" on public.sections;
create policy "sections_update_uni_admin"
  on public.sections for update
  to authenticated
  using (public.is_university_admin(university_id))
  with check (public.is_university_admin(university_id));

drop policy if exists "sections_delete_uni_admin" on public.sections;
create policy "sections_delete_uni_admin"
  on public.sections for delete
  to authenticated
  using (public.is_university_admin(university_id));

drop policy if exists "sections_admin_mfa_restrictive" on public.sections;
create policy "sections_admin_mfa_restrictive"
  on public.sections
  as restrictive
  for all
  to authenticated
  using (true)
  with check (public.passes_admin_mfa());

-- Locations: authenticated users can read locations for their university;
-- ONLY an active admin of that specific university can INSERT / UPDATE / DELETE!
drop policy if exists "locations_select_authenticated" on public.locations;
create policy "locations_select_authenticated"
  on public.locations for select
  to authenticated
  using (university_id = public.current_user_university_id());

drop policy if exists "locations_insert_uni_admin" on public.locations;
create policy "locations_insert_uni_admin"
  on public.locations for insert
  to authenticated
  with check (public.is_university_admin(university_id));

drop policy if exists "locations_update_uni_admin" on public.locations;
create policy "locations_update_uni_admin"
  on public.locations for update
  to authenticated
  using (public.is_university_admin(university_id))
  with check (public.is_university_admin(university_id));

drop policy if exists "locations_delete_uni_admin" on public.locations;
create policy "locations_delete_uni_admin"
  on public.locations for delete
  to authenticated
  using (public.is_university_admin(university_id));

drop policy if exists "locations_admin_mfa_restrictive" on public.locations;
create policy "locations_admin_mfa_restrictive"
  on public.locations
  as restrictive
  for all
  to authenticated
  using (true)
  with check (public.passes_admin_mfa());

-- Routes: authenticated users can read routes for their university;
-- ONLY an active admin of that specific university can INSERT / UPDATE / DELETE!
drop policy if exists "routes_select_authenticated" on public.routes;
create policy "routes_select_authenticated"
  on public.routes for select
  to authenticated
  using (university_id = public.current_user_university_id());

drop policy if exists "routes_insert_uni_admin" on public.routes;
create policy "routes_insert_uni_admin"
  on public.routes for insert
  to authenticated
  with check (public.is_university_admin(university_id));

drop policy if exists "routes_update_uni_admin" on public.routes;
create policy "routes_update_uni_admin"
  on public.routes for update
  to authenticated
  using (public.is_university_admin(university_id))
  with check (public.is_university_admin(university_id));

drop policy if exists "routes_delete_uni_admin" on public.routes;
create policy "routes_delete_uni_admin"
  on public.routes for delete
  to authenticated
  using (public.is_university_admin(university_id));

drop policy if exists "routes_admin_mfa_restrictive" on public.routes;
create policy "routes_admin_mfa_restrictive"
  on public.routes
  as restrictive
  for all
  to authenticated
  using (true)
  with check (public.passes_admin_mfa());

-- Support Threads: user sees/creates own within their university;
-- admin sees/updates ONLY threads belonging to their own university!
drop policy if exists "support_threads_select" on public.support_threads;
create policy "support_threads_select"
  on public.support_threads for select
  to authenticated
  using (
    user_id = auth.uid()
    or public.is_university_admin(university_id)
  );

drop policy if exists "support_threads_insert_own" on public.support_threads;
create policy "support_threads_insert_own"
  on public.support_threads for insert
  to authenticated
  with check (
    user_id = auth.uid()
    and university_id = public.current_user_university_id()
  );

drop policy if exists "support_threads_update" on public.support_threads;
create policy "support_threads_update"
  on public.support_threads for update
  to authenticated
  using (
    user_id = auth.uid()
    or public.is_university_admin(university_id)
  )
  with check (
    user_id = auth.uid()
    or public.is_university_admin(university_id)
  );

-- Support Messages: visible to thread owner or admin of that thread's university;
-- insert only if sender_id = auth.uid(), sender_role matches real role, and user belongs to thread (or is that university's admin)
drop policy if exists "support_messages_select" on public.support_messages;
create policy "support_messages_select"
  on public.support_messages for select
  to authenticated
  using (
    exists (
      select 1
      from public.support_threads t
      where t.id = support_messages.thread_id
        and (t.user_id = auth.uid() or public.is_university_admin(t.university_id))
    )
  );

drop policy if exists "support_messages_insert" on public.support_messages;
create policy "support_messages_insert"
  on public.support_messages for insert
  to authenticated
  with check (
    sender_id = auth.uid()
    and sender_role = (case when public.is_admin() then 'admin' else 'user' end)
    and exists (
      select 1
      from public.support_threads t
      where t.id = support_messages.thread_id
        and (t.user_id = auth.uid() or public.is_university_admin(t.university_id))
    )
  );

-- kb_chunks, admin_access_requests, admin_provisioning_log, security_settings:
-- RLS ON with NO client policies (service_role only)

-- ----------------------------------------------------------------------------
-- 8. Realtime Publication
-- ----------------------------------------------------------------------------
do $$
begin
  if not exists (
    select 1 from pg_publication_tables
    where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = 'sections'
  ) then
    alter publication supabase_realtime add table public.sections;
  end if;

  if not exists (
    select 1 from pg_publication_tables
    where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = 'locations'
  ) then
    alter publication supabase_realtime add table public.locations;
  end if;

  if not exists (
    select 1 from pg_publication_tables
    where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = 'routes'
  ) then
    alter publication supabase_realtime add table public.routes;
  end if;

  if not exists (
    select 1 from pg_publication_tables
    where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = 'support_threads'
  ) then
    alter publication supabase_realtime add table public.support_threads;
  end if;

  if not exists (
    select 1 from pg_publication_tables
    where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = 'support_messages'
  ) then
    alter publication supabase_realtime add table public.support_messages;
  end if;
end $$;
