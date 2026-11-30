-- ============================================================================
-- UniBus â€” Multi-University Real-Time Bus Tracker Database Schema
-- Fresh Production Schema (Organizations, Profiles, Students, Drivers, Buses,
-- Routes, Route Stops, Schedules, Trips, Trip Events, Bus Positions,
-- Notifications, Support Chat, RAG Knowledge Base, Admin Provisioning &
-- Driver Credential Lock).
-- ============================================================================

create extension if not exists "pgcrypto";
create extension if not exists "vector";
create extension if not exists "pg_trgm";

-- ----------------------------------------------------------------------------
-- 1. Organizations & Security Settings
-- ----------------------------------------------------------------------------
create table if not exists public.organizations (
  id uuid primary key default gen_random_uuid(),
  name text unique not null check (char_length(trim(name)) between 2 and 120),
  slug text unique not null check (slug ~ '^[a-z0-9][a-z0-9-]{1,40}$'),
  city text not null check (char_length(trim(city)) between 2 and 80),
  join_code text unique not null check (join_code ~ '^[A-Z0-9]{6,16}$'),
  center_lat double precision not null default 33.7715 check (center_lat between -90 and 90),
  center_lng double precision not null default 72.7511 check (center_lng between -180 and 180),
  is_active boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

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
-- 2. Admin Access Requests, Provisioning Audit Log & Join-Code Brute-Force Guard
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
  org_id uuid references public.organizations(id) on delete set null,
  action text not null check (action in (
    'provision', 'revoke', 'reset_password', 'reactivate', 'role_change',
    'driver_create', 'driver_reset_password', 'driver_change_login_id',
    'driver_disable', 'driver_enable', 'driver_force_logout',
    'bus_assign_driver', 'join_code_rotate', 'student_remove'
  )),
  target_email text,
  target_user_id uuid,
  operator text not null default current_user,
  request_id uuid references public.admin_access_requests(id) on delete set null,
  details jsonb not null default '{}'::jsonb,
  at timestamptz not null default now()
);

create table if not exists public.join_code_attempts (
  user_id uuid primary key references auth.users(id) on delete cascade,
  failed_count int not null default 0,
  locked_until timestamptz,
  updated_at timestamptz not null default now()
);

-- ----------------------------------------------------------------------------
-- 3. Profiles, Students & Drivers
-- ----------------------------------------------------------------------------
create table if not exists public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  org_id uuid references public.organizations(id) on delete set null,
  email text,
  full_name text not null default 'UniBus User' check (char_length(trim(full_name)) between 1 and 100),
  phone text check (phone is null or phone ~ '^\+[1-9][0-9]{7,14}$'),
  avatar_url text,
  role text not null default 'student' check (role in ('student', 'driver', 'admin', 'platform_admin')),
  is_active boolean not null default true,
  must_change_password boolean not null default false,
  temp_expires_at timestamptz,
  org_name text,
  provisioned_by text,
  provisioned_at timestamptz,
  provisioned_pwd_hash text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create index if not exists idx_profiles_org_role on public.profiles(org_id, role);

create table if not exists public.drivers (
  profile_id uuid primary key references public.profiles(id) on delete cascade,
  org_id uuid not null references public.organizations(id) on delete cascade,
  login_id text unique not null check (login_id ~ '^[a-z0-9][a-z0-9._-]{3,29}$'),
  contact_phone text not null check (contact_phone ~ '^\+[1-9][0-9]{7,14}$'),
  license_no text check (license_no is null or char_length(trim(license_no)) <= 40),
  photo_url text,
  is_active boolean not null default true,
  credential_hash_snapshot text,
  last_login_at timestamptz,
  created_by uuid references public.profiles(id) on delete set null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create index if not exists idx_drivers_org on public.drivers(org_id);

-- ----------------------------------------------------------------------------
-- 4. Buses, Driver Assignment History, Routes, Route Stops & Schedules
-- ----------------------------------------------------------------------------
create table if not exists public.buses (
  id uuid primary key default gen_random_uuid(),
  org_id uuid not null references public.organizations(id) on delete cascade,
  bus_number text not null check (bus_number ~ '^[A-Z0-9]{1,10}$'),
  number_plate text not null check (number_plate ~ '^[A-Z0-9][A-Z0-9 -]{2,14}$'),
  capacity int not null default 50 check (capacity between 5 and 120),
  status text not null default 'active' check (status in ('active', 'inactive', 'maintenance')),
  assigned_driver_id uuid unique references public.drivers(profile_id) on delete set null,
  notes text check (notes is null or char_length(notes) <= 500),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (org_id, bus_number),
  unique (org_id, number_plate)
);

create index if not exists idx_buses_org_status on public.buses(org_id, status);

create table if not exists public.bus_driver_history (
  id uuid primary key default gen_random_uuid(),
  org_id uuid not null references public.organizations(id) on delete cascade,
  bus_id uuid not null references public.buses(id) on delete cascade,
  driver_id uuid references public.drivers(profile_id) on delete set null,
  assigned_by uuid references public.profiles(id) on delete set null,
  assigned_at timestamptz not null default now(),
  unassigned_at timestamptz
);

create table if not exists public.routes (
  id uuid primary key default gen_random_uuid(),
  org_id uuid not null references public.organizations(id) on delete cascade,
  bus_id uuid unique not null references public.buses(id) on delete cascade,
  name text not null check (char_length(trim(name)) between 2 and 120),
  geometry_outbound jsonb not null default '[]'::jsonb
    check (jsonb_typeof(geometry_outbound) = 'array' and jsonb_array_length(geometry_outbound) <= 2000),
  geometry_inbound jsonb not null default '[]'::jsonb
    check (jsonb_typeof(geometry_inbound) = 'array' and jsonb_array_length(geometry_inbound) <= 2000),
  geometry_source text not null default 'straight'
    check (geometry_source in ('recorded', 'routed', 'straight')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.route_stops (
  id uuid primary key default gen_random_uuid(),
  org_id uuid not null references public.organizations(id) on delete cascade,
  route_id uuid not null references public.routes(id) on delete cascade,
  name text not null check (char_length(trim(name)) between 1 and 100),
  lat double precision not null check (lat between -90 and 90),
  lng double precision not null check (lng between -180 and 180),
  seq int not null check (seq between 1 and 60),
  offset_min int not null default 0 check (offset_min between 0 and 600),
  inbound_offset_min int check (inbound_offset_min is null or inbound_offset_min between 0 and 600),
  dwell_sec int not null default 45 check (dwell_sec between 0 and 900),
  is_terminal boolean not null default false,
  accuracy_m real check (accuracy_m is null or (accuracy_m >= 0 and accuracy_m <= 10000)),
  capture_source text check (capture_source is null or capture_source in ('gps', 'maps_link', 'coordinates', 'map_pin', 'plus_code', 'import')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (route_id, seq)
);

create index if not exists idx_route_stops_route_seq on public.route_stops(route_id, seq);

create table if not exists public.students (
  profile_id uuid primary key references public.profiles(id) on delete cascade,
  org_id uuid not null references public.organizations(id) on delete cascade,
  bus_id uuid references public.buses(id) on delete set null,
  boarding_stop_id uuid references public.route_stops(id) on delete set null,
  status text not null default 'active' check (status in ('active', 'pending', 'removed')),
  bus_changed_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create index if not exists idx_students_org_bus on public.students(org_id, bus_id);

create table if not exists public.schedules (
  id uuid primary key default gen_random_uuid(),
  org_id uuid not null references public.organizations(id) on delete cascade,
  bus_id uuid not null references public.buses(id) on delete cascade,
  direction text not null check (direction in ('outbound', 'inbound')),
  label text not null default 'Morning Pick-up',
  start_time time not null default '07:15:00',
  depart_time time not null default '07:15:00',
  days_of_week int[] not null default '{1,2,3,4,5}',
  days int[] not null default '{1,2,3,4,5}',
  is_active boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

alter table public.schedules add column if not exists label text not null default 'Morning Pick-up';
alter table public.schedules add column if not exists start_time time not null default '07:15:00';
alter table public.schedules add column if not exists depart_time time not null default '07:15:00';
alter table public.schedules add column if not exists days_of_week int[] not null default '{1,2,3,4,5}';
alter table public.schedules add column if not exists days int[] not null default '{1,2,3,4,5}';

-- ----------------------------------------------------------------------------
-- 5. Trips, Trip Events, Bus Positions, Notifications & Device Tokens
-- ----------------------------------------------------------------------------
create table if not exists public.trips (
  id uuid primary key default gen_random_uuid(),
  org_id uuid not null references public.organizations(id) on delete cascade,
  bus_id uuid not null references public.buses(id) on delete cascade,
  driver_id uuid not null references public.drivers(profile_id) on delete restrict,
  route_id uuid not null references public.routes(id) on delete restrict,
  direction text not null check (direction in ('outbound', 'inbound')),
  status text not null default 'active' check (status in ('active', 'completed', 'cancelled')),
  delay_minutes int not null default 0 check (delay_minutes between 0 and 600),
  delay_reason text check (delay_reason is null or char_length(delay_reason) <= 120),
  started_at timestamptz not null default now(),
  ended_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

-- Hard requirement: at most ONE active trip per bus and ONE active trip per driver
create unique index if not exists idx_trips_one_active_per_bus
  on public.trips (bus_id) where (status = 'active');
create unique index if not exists idx_trips_one_active_per_driver
  on public.trips (driver_id) where (status = 'active');
create index if not exists idx_trips_org_status on public.trips(org_id, status);

create table if not exists public.trip_events (
  id uuid primary key default gen_random_uuid(),
  org_id uuid not null references public.organizations(id) on delete cascade,
  trip_id uuid not null references public.trips(id) on delete cascade,
  type text not null check (type in (
    'trip_started', 'stop_arrived', 'stop_departed', 'approaching',
    'delay_reported', 'signal_lost', 'signal_restored', 'trip_ended'
  )),
  stop_id uuid references public.route_stops(id) on delete set null,
  payload jsonb not null default '{}'::jsonb,
  at timestamptz not null default now()
);

create index if not exists idx_trip_events_trip_at on public.trip_events(trip_id, at asc);

create table if not exists public.bus_positions (
  bus_id uuid primary key references public.buses(id) on delete cascade,
  org_id uuid not null references public.organizations(id) on delete cascade,
  trip_id uuid not null references public.trips(id) on delete cascade,
  lat double precision not null check (lat between -90 and 90),
  lng double precision not null check (lng between -180 and 180),
  heading real not null default 0 check (heading between 0 and 360),
  speed_mps real not null default 0 check (speed_mps between 0 and 45),
  accuracy_m real check (accuracy_m is null or (accuracy_m >= 0 and accuracy_m <= 5000)),
  captured_at timestamptz not null,
  updated_at timestamptz not null default now()
);

create index if not exists idx_bus_positions_org on public.bus_positions(org_id);

create table if not exists public.notifications (
  id uuid primary key default gen_random_uuid(),
  org_id uuid not null references public.organizations(id) on delete cascade,
  user_id uuid references public.profiles(id) on delete cascade,
  bus_id uuid references public.buses(id) on delete cascade,
  kind text not null check (kind in (
    'trip_started', 'approaching', 'delay_reported',
    'signal_lost', 'signal_restored', 'trip_ended',
    'announcement', 'system'
  )),
  title text not null check (char_length(trim(title)) between 1 and 140),
  body text not null check (char_length(trim(body)) between 1 and 500),
  data jsonb not null default '{}'::jsonb,
  read_at timestamptz,
  created_at timestamptz not null default now()
);

create index if not exists idx_notifications_org_created
  on public.notifications(org_id, created_at desc);

create table if not exists public.device_tokens (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles(id) on delete cascade,
  org_id uuid references public.organizations(id) on delete cascade,
  platform text not null check (platform in ('android', 'ios', 'web')),
  token text not null check (char_length(trim(token)) between 10 and 512),
  updated_at timestamptz not null default now(),
  unique (user_id, token)
);

-- ----------------------------------------------------------------------------
-- 6. Support Chat & RAG Knowledge Base
-- ----------------------------------------------------------------------------
create table if not exists public.support_threads (
  id uuid primary key default gen_random_uuid(),
  org_id uuid not null references public.organizations(id) on delete cascade,
  user_id uuid not null references auth.users(id) on delete cascade,
  user_name text not null,
  subject text not null,
  status text not null default 'open' check (status in ('open', 'resolved')),
  last_message_at timestamptz not null default now(),
  created_at timestamptz not null default now()
);

create index if not exists idx_support_threads_org_last_msg
  on public.support_threads(org_id, last_message_at desc);

create table if not exists public.support_messages (
  id uuid primary key default gen_random_uuid(),
  thread_id uuid not null references public.support_threads(id) on delete cascade,
  sender_id uuid not null references auth.users(id) on delete cascade,
  sender_role text not null check (sender_role in ('student', 'driver', 'admin', 'user')),
  body text not null check (char_length(trim(body)) between 1 and 2000),
  read_at timestamptz,
  created_at timestamptz not null default now()
);

create index if not exists idx_support_messages_thread_created
  on public.support_messages(thread_id, created_at asc);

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
  org_id uuid references public.organizations(id) on delete set null,
  question text not null,
  top_similarity float,
  answered boolean not null default false,
  created_at timestamptz not null default now()
);

-- ----------------------------------------------------------------------------
-- 7. Authorization Helper Functions (SECURITY DEFINER, search_path = public)
-- ----------------------------------------------------------------------------

-- Returns current user's org_id from profiles
create or replace function public.current_org()
returns uuid
language sql
stable
security definer
set search_path = public
as $$
  select org_id from public.profiles where id = auth.uid();
$$;

-- Fresh DB lookup for Admin authorization (D3)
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
      and p.org_id is not null
      and p.must_change_password = false
      and (p.temp_expires_at is null or p.temp_expires_at > now())
      and coalesce(auth.jwt()->'app_metadata'->>'provider', 'email') = 'email'
      and public.passes_admin_mfa()
  );
$$;

create or replace function public.is_org_admin(target_org_id uuid)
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
      and p.org_id = target_org_id
  );
$$;

-- Hard requirement: Driver Credential Lock
-- Compares auth.users.encrypted_password against drivers.credential_hash_snapshot.
-- If a driver calls auth.updateUser() to change their password outside admin control,
-- driver_credentials_valid() immediately returns FALSE and locks them out of all driver actions!
create or replace function public.driver_credentials_valid()
returns boolean
language sql
stable
security definer
set search_path = public, auth
as $$
  select exists (
    select 1
    from public.drivers d
    join public.profiles p on p.id = d.profile_id
    join auth.users u on u.id = d.profile_id
    where d.profile_id = auth.uid()
      and p.role = 'driver'
      and p.is_active = true
      and d.is_active = true
      and d.credential_hash_snapshot is not null
      and u.encrypted_password = d.credential_hash_snapshot
  );
$$;

create or replace function public.is_driver()
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select public.driver_credentials_valid();
$$;

create or replace function public.is_student()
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
      and p.role = 'student'
      and p.is_active = true
  );
$$;

create or replace function public.current_student_bus_id()
returns uuid
language sql
stable
security definer
set search_path = public
as $$
  select s.bus_id
  from public.students s
  join public.profiles p on p.id = s.profile_id
  where s.profile_id = auth.uid()
    and p.role = 'student'
    and p.is_active = true
    and s.status = 'active';
$$;

create or replace function public.current_driver_bus_id()
returns uuid
language sql
stable
security definer
set search_path = public
as $$
  select b.id
  from public.buses b
  where b.assigned_driver_id = auth.uid()
    and public.is_driver();
$$;

-- ----------------------------------------------------------------------------
-- 8. Auth Triggers & Profile / Bus Integrity Triggers
-- ----------------------------------------------------------------------------
create or replace function public.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare
  v_full_name text;
  v_phone text;
  v_role text := 'student';
  v_org_id uuid := null;
  v_app_role text;
  v_must_change boolean := false;
  v_temp_expires timestamptz := null;
  v_org_name text := null;
begin
  v_full_name := coalesce(
    nullif(trim(new.raw_user_meta_data->>'full_name'), ''),
    nullif(trim(new.raw_user_meta_data->>'name'), ''),
    split_part(coalesce(new.email, coalesce(new.phone, 'UniBus Student')), '@', 1)
  );
  v_phone := nullif(trim(coalesce(new.phone, new.raw_user_meta_data->>'phone')), '');
  if v_phone is not null and v_phone !~ '^\+' then
    v_phone := '+' || v_phone;
  end if;

  -- Server-only raw_app_meta_data inspection (clients can never write raw_app_meta_data)
  v_app_role := coalesce(new.raw_app_meta_data->>'role', 'student');
  if v_app_role in ('admin', 'driver', 'platform_admin') then
    v_role := v_app_role;
  else
    v_role := 'student';
  end if;

  if new.raw_app_meta_data ? 'org_id' and (new.raw_app_meta_data->>'org_id') ~* '^[0-9a-f-]{36}$' then
    v_org_id := (new.raw_app_meta_data->>'org_id')::uuid;
  end if;

  if v_role = 'admin' then
    v_must_change := coalesce((new.raw_app_meta_data->>'must_change_password')::boolean, true);
    if new.raw_app_meta_data ? 'temp_expires_at' and new.raw_app_meta_data->>'temp_expires_at' is not null then
      v_temp_expires := (new.raw_app_meta_data->>'temp_expires_at')::timestamptz;
    end if;
    v_org_name := nullif(trim(new.raw_app_meta_data->>'org_name'), '');
  end if;

  insert into public.profiles (
    id, org_id, email, full_name, phone, role, is_active,
    must_change_password, temp_expires_at, org_name,
    provisioned_pwd_hash, provisioned_at
  )
  values (
    new.id, v_org_id, new.email, v_full_name, v_phone, v_role, true,
    v_must_change, v_temp_expires, v_org_name,
    case when v_role = 'admin' then new.encrypted_password else null end,
    case when v_role = 'admin' then now() else null end
  )
  on conflict (id) do update set
    email = coalesce(excluded.email, public.profiles.email),
    phone = coalesce(excluded.phone, public.profiles.phone),
    full_name = coalesce(public.profiles.full_name, excluded.full_name);

  return new;
end;
$$;

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function public.handle_new_user();

create or replace function public.protect_profile_privileged_columns()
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
  new.updated_at := now();
  if not v_is_service then
    if new.role is distinct from old.role
       or new.org_id is distinct from old.org_id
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
  end if;

  if new.role is distinct from old.role then
    insert into public.admin_provisioning_log (org_id, action, target_email, target_user_id, operator, at)
    values (new.org_id, 'role_change', new.email, new.id, coalesce(v_jwt_role, current_user), now());
  end if;

  return new;
end;
$$;

drop trigger if exists trg_protect_profile_role on public.profiles;
create trigger trg_protect_profile_role
  before update on public.profiles
  for each row execute function public.protect_profile_privileged_columns();

-- Normalize bus_number and number_plate to UPPERCASE, block deletion during active trip,
-- and record driver assignment changes in bus_driver_history.
create or replace function public.handle_bus_normalization_and_history()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  if tg_op = 'DELETE' then
    if exists (select 1 from public.trips where bus_id = old.id and status = 'active') then
      raise exception 'Cannot delete or archive bus % while a trip is active.', old.bus_number;
    end if;
    return old;
  end if;

  new.bus_number := upper(trim(new.bus_number));
  new.number_plate := upper(regexp_replace(trim(new.number_plate), '\s+', ' ', 'g'));
  new.updated_at := now();

  if tg_op = 'UPDATE' and new.status <> 'active' and old.status = 'active' then
    if exists (select 1 from public.trips where bus_id = new.id and status = 'active') then
      raise exception 'Cannot deactivate bus % while a trip is active.', new.bus_number;
    end if;
  end if;

  return new;
end;
$$;

drop trigger if exists trg_bus_normalize on public.buses;
create trigger trg_bus_normalize
  before insert or update or delete on public.buses
  for each row execute function public.handle_bus_normalization_and_history();

create or replace function public.log_bus_driver_assignment()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  if tg_op = 'INSERT' and new.assigned_driver_id is not null then
    insert into public.bus_driver_history (org_id, bus_id, driver_id, assigned_by)
    values (new.org_id, new.id, new.assigned_driver_id, auth.uid());
  elsif tg_op = 'UPDATE' and new.assigned_driver_id is distinct from old.assigned_driver_id then
    if old.assigned_driver_id is not null then
      update public.bus_driver_history
      set unassigned_at = now()
      where bus_id = new.id
        and driver_id = old.assigned_driver_id
        and unassigned_at is null;
    end if;
    if new.assigned_driver_id is not null then
      insert into public.bus_driver_history (org_id, bus_id, driver_id, assigned_by)
      values (new.org_id, new.id, new.assigned_driver_id, auth.uid());
    end if;
    insert into public.admin_provisioning_log (
      org_id, action, target_user_id, operator, details
    ) values (
      new.org_id, 'bus_assign_driver', new.assigned_driver_id, coalesce(auth.uid()::text, current_user),
      jsonb_build_object('bus_id', new.id, 'bus_number', new.bus_number, 'previous_driver_id', old.assigned_driver_id)
    );
  end if;
  return new;
end;
$$;

drop trigger if exists trg_bus_driver_history on public.buses;
create trigger trg_bus_driver_history
  after insert or update of assigned_driver_id on public.buses
  for each row execute function public.log_bus_driver_assignment();

-- Enforce max 60 stops per route
create or replace function public.enforce_route_stops_limit()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare
  v_count int;
  v_route_org uuid;
begin
  select org_id into v_route_org from public.routes where id = new.route_id;
  if v_route_org is null then
    raise exception 'Route not found';
  end if;
  new.org_id := v_route_org;
  new.updated_at := now();

  if tg_op = 'INSERT' then
    select count(*) into v_count from public.route_stops where route_id = new.route_id;
    if v_count >= 60 then
      raise exception 'A route cannot have more than 60 stops.';
    end if;
  end if;
  return new;
end;
$$;

drop trigger if exists trg_route_stops_limit on public.route_stops;
create trigger trg_route_stops_limit
  before insert or update on public.route_stops
  for each row execute function public.enforce_route_stops_limit();

-- ----------------------------------------------------------------------------
-- 9. Bus Position Validation & Realtime Broadcast Trigger
-- ----------------------------------------------------------------------------
-- Validates:
--  1. lat/lng range, speed <= 45 m/s
--  2. captured_at not > 2 min in the future
--  3. captured_at not older than stored row (rejects out-of-order pings)
--  4. min 1 s between updates
--  5. rejects teleports (implied haversine speed > 150 m/s)
--  6. only while an active trip exists on that bus
create or replace function public.validate_and_broadcast_bus_position()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare
  v_trip public.trips%rowtype;
  v_dt_sec double precision;
  v_dist_m double precision;
  v_implied_speed double precision;
  v_payload jsonb;
begin
  if new.lat < -90 or new.lat > 90 or new.lng < -180 or new.lng > 180 then
    raise exception 'Invalid GPS coordinates: out of range.';
  end if;

  if new.speed_mps < 0 or new.speed_mps > 45 then
    raise exception 'Invalid speed_mps: must be between 0 and 45 m/s.';
  end if;

  if new.captured_at > (now() + interval '2 minutes') then
    raise exception 'Invalid captured_at: timestamp is more than 2 minutes in the future.';
  end if;

  select * into v_trip
  from public.trips
  where id = new.trip_id
    and bus_id = new.bus_id
    and status = 'active';

  if not found then
    raise exception 'Position rejected: no active trip found for this bus.';
  end if;

  new.org_id := v_trip.org_id;
  new.updated_at := now();

  if tg_op = 'UPDATE' and old.captured_at is not null and old.trip_id = new.trip_id then
    v_dt_sec := extract(epoch from (new.captured_at - old.captured_at));
    if v_dt_sec <= 0 then
      raise exception 'Stale or out-of-order position ping ignored.';
    end if;
    if v_dt_sec < 1.0 then
      raise exception 'Rate limit: minimum 1 second required between position updates.';
    end if;

    -- Haversine distance in meters between old and new position
    v_dist_m := 2 * 6371000 * asin(sqrt(
      power(sin(radians(new.lat - old.lat) / 2), 2) +
      cos(radians(old.lat)) * cos(radians(new.lat)) *
      power(sin(radians(new.lng - old.lng) / 2), 2)
    ));
    v_implied_speed := v_dist_m / v_dt_sec;
    if v_implied_speed > 150.0 and v_dist_m > 300.0 then
      raise exception 'Teleport rejected: implied speed (% m/s) exceeds 150 m/s.', round(v_implied_speed::numeric, 1);
    end if;
  end if;

  -- Broadcast minimal payload to private Realtime topics:
  --   bus:<bus_id> and org:<org_id>:fleet
  v_payload := jsonb_build_object(
    'bus_id', new.bus_id,
    'trip_id', new.trip_id,
    'lat', new.lat,
    'lng', new.lng,
    'heading', new.heading,
    'speed', new.speed_mps,
    'captured_at', new.captured_at
  );

  begin
    perform realtime.send(v_payload, 'position', 'bus:' || new.bus_id::text, true);
    perform realtime.send(v_payload, 'position', 'org:' || new.org_id::text || ':fleet', true);
  exception when others then
    -- Safe fallback if realtime.send signature differs on local Postgres test container
    null;
  end;

  return new;
end;
$$;

drop trigger if exists trg_validate_bus_position on public.bus_positions;
create trigger trg_validate_bus_position
  before insert or update on public.bus_positions
  for each row execute function public.validate_and_broadcast_bus_position();

-- ----------------------------------------------------------------------------
-- 10. Core RPCs (SECURITY DEFINER, validate auth.uid(), zero role/org/user args)
-- ----------------------------------------------------------------------------

-- RPC 1: complete_password_change() for newly provisioned admins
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

  select * into v_profile from public.profiles where id = v_uid for update;
  if not found or v_profile.role <> 'admin' or not v_profile.is_active then
    raise exception 'Permission denied';
  end if;

  if v_profile.temp_expires_at is not null and v_profile.temp_expires_at < now() then
    raise exception 'Temporary credentials have expired. Please contact support.';
  end if;

  select u.encrypted_password into v_current_hash from auth.users u where u.id = v_uid;
  if v_profile.provisioned_pwd_hash is not null and v_current_hash = v_profile.provisioned_pwd_hash then
    raise exception 'Password has not been changed from the temporary password.';
  end if;

  update public.profiles
  set must_change_password = false, temp_expires_at = null, provisioned_pwd_hash = v_current_hash
  where id = v_uid;

  update auth.users
  set raw_app_meta_data = coalesce(raw_app_meta_data, '{}'::jsonb)
    || jsonb_build_object('must_change_password', false, 'temp_expires_at', null)
  where id = v_uid;
end;
$$;

-- RPC 2: join_org(p_join_code text, p_full_name text default null)
-- Student onboarding: validates join code with 5-attempt lockout, sets profiles.org_id
-- and creates the initial students row.
create or replace function public.join_org(
  p_join_code text,
  p_full_name text default null
)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid uuid := auth.uid();
  v_profile public.profiles%rowtype;
  v_attempt public.join_code_attempts%rowtype;
  v_org public.organizations%rowtype;
  v_clean_code text := upper(trim(coalesce(p_join_code, '')));
begin
  if v_uid is null then
    raise exception 'Not authenticated';
  end if;

  select * into v_profile from public.profiles where id = v_uid for update;
  if not found or v_profile.role <> 'student' or not v_profile.is_active then
    raise exception 'Only active student accounts can join a university via join code.';
  end if;

  -- Check brute-force lockout (5 failures -> 15 min lockout)
  select * into v_attempt from public.join_code_attempts where user_id = v_uid;
  if found and v_attempt.locked_until is not null and v_attempt.locked_until > now() then
    raise exception 'Too many invalid join code attempts. Please try again in 15 minutes.';
  end if;

  select * into v_org
  from public.organizations
  where upper(join_code) = v_clean_code
    and is_active = true;

  if not found then
    insert into public.join_code_attempts (user_id, failed_count, locked_until, updated_at)
    values (v_uid, 1, null, now())
    on conflict (user_id) do update set
      failed_count = public.join_code_attempts.failed_count + 1,
      locked_until = case
        when public.join_code_attempts.failed_count + 1 >= 5 then now() + interval '15 minutes'
        else null
      end,
      updated_at = now();
    raise exception 'Invalid university join code. Please check with your transport office.';
  end if;

  -- Reset failed attempts
  delete from public.join_code_attempts where user_id = v_uid;

  update public.profiles
  set
    org_id = v_org.id,
    org_name = v_org.name,
    full_name = coalesce(nullif(trim(p_full_name), ''), full_name),
    updated_at = now()
  where id = v_uid;

  insert into public.students (profile_id, org_id, status)
  values (v_uid, v_org.id, 'active')
  on conflict (profile_id) do update set
    org_id = excluded.org_id,
    status = 'active',
    updated_at = now();

  return jsonb_build_object(
    'org_id', v_org.id,
    'name', v_org.name,
    'slug', v_org.slug,
    'city', v_org.city
  );
end;
$$;

-- RPC 3: set_student_bus(p_bus_id uuid, p_stop_id uuid default null)
-- Enforces the 7-day cooldown rule when a student changes from one assigned bus to another.
create or replace function public.set_student_bus(
  p_bus_id uuid,
  p_stop_id uuid default null
)
returns void
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid uuid := auth.uid();
  v_student public.students%rowtype;
  v_bus public.buses%rowtype;
begin
  if v_uid is null then
    raise exception 'Not authenticated';
  end if;

  select * into v_student from public.students where profile_id = v_uid for update;
  if not found or v_student.status <> 'active' then
    raise exception 'Student record not active. Please join your university first.';
  end if;

  select * into v_bus
  from public.buses
  where id = p_bus_id
    and org_id = v_student.org_id
    and status = 'active';

  if not found then
    raise exception 'Selected bus is not active in your university.';
  end if;

  -- Enforce 7-day cooldown if changing from an existing bus_id to a different bus_id
  if v_student.bus_id is not null
     and v_student.bus_id <> p_bus_id
     and v_student.bus_changed_at is not null
     and v_student.bus_changed_at > (now() - interval '7 days')
  then
    raise exception 'You can only change your assigned bus once every 7 days. Please contact your transport admin for an immediate change.';
  end if;

  if p_stop_id is not null then
    if not exists (
      select 1
      from public.route_stops rs
      join public.routes r on r.id = rs.route_id
      where rs.id = p_stop_id
        and r.bus_id = p_bus_id
    ) then
      raise exception 'Selected boarding stop does not belong to this bus route.';
    end if;
  end if;

  update public.students
  set
    bus_id = p_bus_id,
    boarding_stop_id = p_stop_id,
    bus_changed_at = case
      when v_student.bus_id is distinct from p_bus_id then now()
      else bus_changed_at
    end,
    updated_at = now()
  where profile_id = v_uid;
end;
$$;

-- RPC 4: rotate_org_join_code(p_new_code text default null) â€” Admin only
create or replace function public.rotate_org_join_code(p_new_code text default null)
returns text
language plpgsql
security definer
set search_path = public
as $$
declare
  v_org_id uuid := public.current_org();
  v_code text;
begin
  if not public.is_admin() or v_org_id is null then
    raise exception 'Permission denied: only university admins can rotate the join code.';
  end if;

  v_code := coalesce(
    nullif(upper(trim(p_new_code)), ''),
    upper(substr(encode(gen_random_bytes(5), 'hex'), 1, 8))
  );

  if v_code !~ '^[A-Z0-9]{6,16}$' then
    raise exception 'Join code must be 6-16 uppercase alphanumeric characters.';
  end if;

  update public.organizations
  set join_code = v_code, updated_at = now()
  where id = v_org_id;

  insert into public.admin_provisioning_log (org_id, action, operator, details)
  values (v_org_id, 'join_code_rotate', auth.uid()::text, jsonb_build_object('new_join_code', v_code));

  return v_code;
end;
$$;

-- RPC 5: get_bus_driver_contact(p_bus_id uuid)
-- Returns driver's name, photo, and contact_phone ONLY to an admin of that org
-- or an active student assigned to p_bus_id.
create or replace function public.get_bus_driver_contact(p_bus_id uuid)
returns jsonb
language plpgsql
stable
security definer
set search_path = public
as $$
declare
  v_bus public.buses%rowtype;
  v_driver public.drivers%rowtype;
  v_profile public.profiles%rowtype;
begin
  select * into v_bus from public.buses where id = p_bus_id;
  if not found then
    return null;
  end if;

  if not (
    public.is_org_admin(v_bus.org_id)
    or public.current_student_bus_id() = p_bus_id
    or public.current_driver_bus_id() = p_bus_id
  ) then
    raise exception 'Permission denied';
  end if;

  if v_bus.assigned_driver_id is null then
    return null;
  end if;

  select * into v_driver from public.drivers where profile_id = v_bus.assigned_driver_id;
  select * into v_profile from public.profiles where id = v_bus.assigned_driver_id;

  return jsonb_build_object(
    'driver_id', v_driver.profile_id,
    'full_name', coalesce(v_profile.full_name, 'Bus Driver'),
    'contact_phone', v_driver.contact_phone,
    'photo_url', coalesce(v_driver.photo_url, v_profile.avatar_url),
    'bus_number', v_bus.bus_number,
    'number_plate', v_bus.number_plate
  );
end;
$$;

-- RPC 6: start_trip(p_direction text)
-- Checks: caller is an active driver with valid credential snapshot, assigned to an
-- active bus whose route has >= 2 stops, and no active trip exists on that bus/driver.
-- Creates trip, inserts trip_started event, and creates Admin + Student notifications
-- "Bus <number> has left <terminal name>".
create or replace function public.start_trip(p_direction text)
returns uuid
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid uuid := auth.uid();
  v_dir text := lower(trim(coalesce(p_direction, 'outbound')));
  v_bus public.buses%rowtype;
  v_route public.routes%rowtype;
  v_stop_count int;
  v_terminal_name text;
  v_first_stop public.route_stops%rowtype;
  v_trip_id uuid;
begin
  if not public.is_driver() then
    raise exception 'Permission denied: invalid or locked driver credentials.';
  end if;

  if v_dir not in ('outbound', 'inbound') then
    raise exception 'Invalid trip direction: must be outbound or inbound.';
  end if;

  select * into v_bus
  from public.buses
  where assigned_driver_id = v_uid
  for update;

  if not found then
    raise exception 'No bus is assigned to your driver account.';
  end if;

  if v_bus.status <> 'active' then
    raise exception 'Bus % is currently marked % and cannot start a trip.', v_bus.bus_number, v_bus.status;
  end if;

  if exists (select 1 from public.trips where (bus_id = v_bus.id or driver_id = v_uid) and status = 'active') then
    raise exception 'An active trip is already in progress for this bus or driver.';
  end if;

  select * into v_route from public.routes where bus_id = v_bus.id;
  if not found then
    raise exception 'No route is configured for Bus %.', v_bus.bus_number;
  end if;

  select count(*) into v_stop_count from public.route_stops where route_id = v_route.id;
  if v_stop_count < 2 then
    raise exception 'Route for Bus % must have at least 2 stops before starting a trip.', v_bus.bus_number;
  end if;

  -- Terminal is the first stop of the trip's direction
  if v_dir = 'outbound' then
    select * into v_first_stop
    from public.route_stops
    where route_id = v_route.id
    order by seq asc
    limit 1;
  else
    select * into v_first_stop
    from public.route_stops
    where route_id = v_route.id
    order by seq desc
    limit 1;
  end if;

  v_terminal_name := coalesce(v_first_stop.name, 'Campus Terminal');

  insert into public.trips (org_id, bus_id, driver_id, route_id, direction, status, started_at)
  values (v_bus.org_id, v_bus.id, v_uid, v_route.id, v_dir, 'active', now())
  returning id into v_trip_id;

  insert into public.trip_events (org_id, trip_id, type, stop_id, payload)
  values (
    v_bus.org_id, v_trip_id, 'trip_started', v_first_stop.id,
    jsonb_build_object('bus_number', v_bus.bus_number, 'direction', v_dir, 'terminal', v_terminal_name)
  );

  -- Seed initial bus_positions at the terminal stop so maps immediately show the bus
  insert into public.bus_positions (
    bus_id, org_id, trip_id, lat, lng, heading, speed_mps, accuracy_m, captured_at, updated_at
  ) values (
    v_bus.id, v_bus.org_id, v_trip_id, v_first_stop.lat, v_first_stop.lng, 0, 0, 10, now(), now()
  )
  on conflict (bus_id) do update set
    trip_id = excluded.trip_id,
    lat = excluded.lat,
    lng = excluded.lng,
    heading = 0,
    speed_mps = 0,
    accuracy_m = 10,
    captured_at = now(),
    updated_at = now();

  -- Notify org admins + students assigned to this bus
  insert into public.notifications (org_id, user_id, bus_id, kind, title, body, data)
  values (
    v_bus.org_id,
    null,
    v_bus.id,
    'trip_started',
    format('Bus %s left %s', v_bus.bus_number, v_terminal_name),
    format('Bus %s (%s) has started its %s trip from %s.', v_bus.bus_number, v_bus.number_plate, v_dir, v_terminal_name),
    jsonb_build_object('trip_id', v_trip_id, 'bus_id', v_bus.id, 'bus_number', v_bus.bus_number, 'direction', v_dir)
  );

  update public.drivers set last_login_at = now() where profile_id = v_uid;

  return v_trip_id;
end;
$$;

-- RPC 7: end_trip()
create or replace function public.end_trip()
returns void
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid uuid := auth.uid();
  v_trip public.trips%rowtype;
  v_bus public.buses%rowtype;
begin
  if not public.is_driver() and not public.is_admin() then
    raise exception 'Permission denied';
  end if;

  if public.is_driver() then
    select * into v_trip
    from public.trips
    where driver_id = v_uid and status = 'active'
    for update;
  else
    select * into v_trip
    from public.trips
    where org_id = public.current_org() and status = 'active'
    order by started_at desc
    limit 1
    for update;
  end if;

  if not found then
    raise exception 'No active trip found to end.';
  end if;

  select * into v_bus from public.buses where id = v_trip.bus_id;

  update public.trips
  set status = 'completed', ended_at = now(), updated_at = now()
  where id = v_trip.id;

  insert into public.trip_events (org_id, trip_id, type, payload)
  values (v_trip.org_id, v_trip.id, 'trip_ended', jsonb_build_object('bus_number', v_bus.bus_number));

  insert into public.notifications (org_id, user_id, bus_id, kind, title, body, data)
  values (
    v_trip.org_id,
    null,
    v_trip.bus_id,
    'trip_ended',
    format('Bus %s completed its trip', v_bus.bus_number),
    format('Bus %s has finished its %s trip.', v_bus.bus_number, v_trip.direction),
    jsonb_build_object('trip_id', v_trip.id, 'bus_id', v_trip.bus_id, 'bus_number', v_bus.bus_number)
  );
end;
$$;

-- RPC 8: update_bus_position(...)
create or replace function public.update_bus_position(
  p_lat double precision,
  p_lng double precision,
  p_heading real default 0,
  p_speed real default 0,
  p_accuracy real default 10,
  p_captured_at timestamptz default now()
)
returns void
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid uuid := auth.uid();
  v_trip public.trips%rowtype;
begin
  if not public.is_driver() then
    raise exception 'Permission denied: invalid or locked driver credentials.';
  end if;

  select * into v_trip
  from public.trips
  where driver_id = v_uid
    and status = 'active'
  limit 1;

  if not found then
    raise exception 'No active trip in progress for this driver.';
  end if;

  insert into public.bus_positions (
    bus_id, org_id, trip_id, lat, lng, heading, speed_mps, accuracy_m, captured_at, updated_at
  ) values (
    v_trip.bus_id,
    v_trip.org_id,
    v_trip.id,
    p_lat,
    p_lng,
    coalesce(p_heading, 0),
    coalesce(p_speed, 0),
    p_accuracy,
    coalesce(p_captured_at, now()),
    now()
  )
  on conflict (bus_id) do update set
    trip_id = excluded.trip_id,
    lat = excluded.lat,
    lng = excluded.lng,
    heading = excluded.heading,
    speed_mps = excluded.speed_mps,
    accuracy_m = excluded.accuracy_m,
    captured_at = excluded.captured_at,
    updated_at = now();
end;
$$;

-- RPC 9: record_trip_event(p_type text, p_stop_id uuid default null, p_payload jsonb default '{}')
create or replace function public.record_trip_event(
  p_type text,
  p_stop_id uuid default null,
  p_payload jsonb default '{}'::jsonb
)
returns void
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid uuid := auth.uid();
  v_trip public.trips%rowtype;
  v_bus public.buses%rowtype;
  v_stop public.route_stops%rowtype;
begin
  if not public.is_driver() then
    raise exception 'Permission denied: invalid or locked driver credentials.';
  end if;

  select * into v_trip from public.trips where driver_id = v_uid and status = 'active' limit 1;
  if not found then
    raise exception 'No active trip found.';
  end if;

  select * into v_bus from public.buses where id = v_trip.bus_id;
  if p_stop_id is not null then
    select * into v_stop from public.route_stops where id = p_stop_id;
  end if;

  insert into public.trip_events (org_id, trip_id, type, stop_id, payload)
  values (v_trip.org_id, v_trip.id, p_type, p_stop_id, coalesce(p_payload, '{}'::jsonb));

  if p_type = 'approaching' and v_stop.id is not null then
    insert into public.notifications (org_id, user_id, bus_id, kind, title, body, data)
    values (
      v_trip.org_id,
      null,
      v_trip.bus_id,
      'approaching',
      format('Bus %s approaching %s', v_bus.bus_number, v_stop.name),
      format('Bus %s is ~5 minutes away from %s.', v_bus.bus_number, v_stop.name),
      jsonb_build_object('trip_id', v_trip.id, 'bus_id', v_trip.bus_id, 'stop_id', v_stop.id, 'stop_name', v_stop.name)
    );
  end if;
end;
$$;

-- RPC 10: report_delay(p_reason text, p_minutes int)
create or replace function public.report_delay(
  p_reason text,
  p_minutes int
)
returns void
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid uuid := auth.uid();
  v_trip public.trips%rowtype;
  v_bus public.buses%rowtype;
  v_clean_reason text := coalesce(nullif(trim(p_reason), ''), 'traffic');
begin
  if not public.is_driver() then
    raise exception 'Permission denied: invalid or locked driver credentials.';
  end if;

  if p_minutes < 1 or p_minutes > 360 then
    raise exception 'Delay minutes must be between 1 and 360.';
  end if;

  select * into v_trip from public.trips where driver_id = v_uid and status = 'active' for update;
  if not found then
    raise exception 'No active trip found.';
  end if;

  select * into v_bus from public.buses where id = v_trip.bus_id;

  update public.trips
  set delay_minutes = p_minutes, delay_reason = v_clean_reason, updated_at = now()
  where id = v_trip.id;

  insert into public.trip_events (org_id, trip_id, type, payload)
  values (
    v_trip.org_id,
    v_trip.id,
    'delay_reported',
    jsonb_build_object('reason', v_clean_reason, 'minutes', p_minutes, 'bus_number', v_bus.bus_number)
  );

  insert into public.notifications (org_id, user_id, bus_id, kind, title, body, data)
  values (
    v_trip.org_id,
    null,
    v_trip.bus_id,
    'delay_reported',
    format('Bus %s delayed (+%s min)', v_bus.bus_number, p_minutes),
    format('Driver reported a %s-minute delay due to %s.', p_minutes, v_clean_reason),
    jsonb_build_object('trip_id', v_trip.id, 'bus_id', v_trip.bus_id, 'minutes', p_minutes, 'reason', v_clean_reason)
  );
end;
$$;

-- RPC 11: mark_notification_read(p_notification_id uuid)
create or replace function public.mark_notification_read(p_notification_id uuid)
returns void
language plpgsql
security definer
set search_path = public
as $$
begin
  update public.notifications
  set read_at = now()
  where id = p_notification_id
    and org_id = public.current_org()
    and read_at is null;
end;
$$;

-- RPC 12: mark_thread_read(p_thread_id uuid)
create or replace function public.mark_thread_read(p_thread_id uuid)
returns void
language plpgsql
security definer
set search_path = public
as $$
declare
  v_is_admin boolean;
  v_thread_user uuid;
  v_thread_org uuid;
begin
  select user_id, org_id into v_thread_user, v_thread_org
  from public.support_threads
  where id = p_thread_id;

  if not found then
    return;
  end if;

  v_is_admin := public.is_org_admin(v_thread_org);
  if not v_is_admin and v_thread_user <> auth.uid() then
    raise exception 'Permission denied';
  end if;

  update public.support_messages
  set read_at = now()
  where thread_id = p_thread_id
    and read_at is null
    and sender_role = case when v_is_admin then 'student' else 'admin' end;
end;
$$;

-- ----------------------------------------------------------------------------
-- 11. Row-Level Security (RLS ON Everywhere + Strict Org & Role Scoping)
-- ----------------------------------------------------------------------------
alter table public.organizations enable row level security;
alter table public.security_settings enable row level security;
alter table public.admin_access_requests enable row level security;
alter table public.admin_provisioning_log enable row level security;
alter table public.join_code_attempts enable row level security;
alter table public.profiles enable row level security;
alter table public.students enable row level security;
alter table public.drivers enable row level security;
alter table public.buses enable row level security;
alter table public.bus_driver_history enable row level security;
alter table public.routes enable row level security;
alter table public.route_stops enable row level security;
alter table public.schedules enable row level security;
alter table public.trips enable row level security;
alter table public.trip_events enable row level security;
alter table public.bus_positions enable row level security;
alter table public.notifications enable row level security;
alter table public.device_tokens enable row level security;
alter table public.support_threads enable row level security;
alter table public.support_messages enable row level security;
alter table public.kb_chunks enable row level security;
alter table public.navigator_logs enable row level security;

-- Lock down service-only tables & RPC grants
revoke all on public.security_settings from anon, authenticated, public;
revoke all on public.admin_access_requests from anon, authenticated, public;
revoke all on public.admin_provisioning_log from anon, authenticated, public;
revoke all on public.join_code_attempts from anon, authenticated, public;

revoke insert, update, delete on public.profiles from anon, authenticated;
grant select on public.profiles to authenticated;
grant update (full_name, avatar_url) on public.profiles to authenticated;

-- Organizations: authenticated users can view active organizations (for onboarding search);
-- only org admin can update their own organization (e.g. join_code).
drop policy if exists "organizations_select_active" on public.organizations;
create policy "organizations_select_active"
  on public.organizations for select
  to authenticated
  using (is_active = true);

drop policy if exists "organizations_update_own_admin" on public.organizations;
create policy "organizations_update_own_admin"
  on public.organizations for update
  to authenticated
  using (public.is_org_admin(id))
  with check (public.is_org_admin(id));

-- Profiles: select own or admin of same org; update own display columns only
drop policy if exists "profiles_select_own_or_org_admin" on public.profiles;
create policy "profiles_select_own_or_org_admin"
  on public.profiles for select
  to authenticated
  using (id = auth.uid() or public.is_org_admin(org_id));

drop policy if exists "profiles_update_own" on public.profiles;
create policy "profiles_update_own"
  on public.profiles for update
  to authenticated
  using (id = auth.uid())
  with check (id = auth.uid());

-- Students: student sees own row; org admin has full CRUD on own org's students;
-- drivers CANNOT read student rows or student phone numbers!
drop policy if exists "students_select_own_or_admin" on public.students;
create policy "students_select_own_or_admin"
  on public.students for select
  to authenticated
  using (profile_id = auth.uid() or public.is_org_admin(org_id));

drop policy if exists "students_admin_write" on public.students;
create policy "students_admin_write"
  on public.students for all
  to authenticated
  using (public.is_org_admin(org_id))
  with check (public.is_org_admin(org_id));

-- Drivers: driver sees own row; org admin has full CRUD on own org's drivers
drop policy if exists "drivers_select_own_or_admin" on public.drivers;
create policy "drivers_select_own_or_admin"
  on public.drivers for select
  to authenticated
  using (
    (profile_id = auth.uid() and public.is_driver())
    or public.is_org_admin(org_id)
  );

drop policy if exists "drivers_admin_write" on public.drivers;
create policy "drivers_admin_write"
  on public.drivers for all
  to authenticated
  using (public.is_org_admin(org_id))
  with check (public.is_org_admin(org_id));

-- Buses:
--   * Org admin: full CRUD on own org's buses
--   * Driver: read own assigned bus
--   * Student: read active buses in own org during onboarding (when bus_id is null) OR read own assigned bus
drop policy if exists "buses_select_scoped" on public.buses;
create policy "buses_select_scoped"
  on public.buses for select
  to authenticated
  using (
    public.is_org_admin(org_id)
    or (public.is_driver() and assigned_driver_id = auth.uid())
    or (
      public.is_student()
      and org_id = public.current_org()
      and (
        id = public.current_student_bus_id()
        or public.current_student_bus_id() is null
      )
    )
  );

drop policy if exists "buses_admin_write" on public.buses;
create policy "buses_admin_write"
  on public.buses for all
  to authenticated
  using (public.is_org_admin(org_id))
  with check (public.is_org_admin(org_id));

-- Bus driver history: org admin only
drop policy if exists "bus_driver_history_admin" on public.bus_driver_history;
create policy "bus_driver_history_admin"
  on public.bus_driver_history for select
  to authenticated
  using (public.is_org_admin(org_id));

-- Routes: org admin full CRUD; driver reads assigned bus route; student reads own bus route (or org routes during onboarding)
drop policy if exists "routes_select_scoped" on public.routes;
create policy "routes_select_scoped"
  on public.routes for select
  to authenticated
  using (
    public.is_org_admin(org_id)
    or (public.is_driver() and bus_id = public.current_driver_bus_id())
    or (
      public.is_student()
      and org_id = public.current_org()
      and (
        bus_id = public.current_student_bus_id()
        or public.current_student_bus_id() is null
      )
    )
  );

drop policy if exists "routes_admin_write" on public.routes;
create policy "routes_admin_write"
  on public.routes for all
  to authenticated
  using (public.is_org_admin(org_id))
  with check (public.is_org_admin(org_id));

-- Route Stops: org admin full CRUD; driver reads assigned bus stops; student reads own bus stops
drop policy if exists "route_stops_select_scoped" on public.route_stops;
create policy "route_stops_select_scoped"
  on public.route_stops for select
  to authenticated
  using (
    public.is_org_admin(org_id)
    or exists (
      select 1 from public.routes r
      where r.id = route_stops.route_id
        and (
          (public.is_driver() and r.bus_id = public.current_driver_bus_id())
          or (
            public.is_student()
            and r.org_id = public.current_org()
            and (
              r.bus_id = public.current_student_bus_id()
              or public.current_student_bus_id() is null
            )
          )
        )
    )
  );

drop policy if exists "route_stops_admin_write" on public.route_stops;
create policy "route_stops_admin_write"
  on public.route_stops for all
  to authenticated
  using (public.is_org_admin(org_id))
  with check (public.is_org_admin(org_id));

-- Schedules: org admin full CRUD; driver reads assigned bus schedule; student reads own bus schedule
drop policy if exists "schedules_select_scoped" on public.schedules;
create policy "schedules_select_scoped"
  on public.schedules for select
  to authenticated
  using (
    public.is_org_admin(org_id)
    or (public.is_driver() and bus_id = public.current_driver_bus_id())
    or (public.is_student() and bus_id = public.current_student_bus_id())
  );

drop policy if exists "schedules_admin_write" on public.schedules;
create policy "schedules_admin_write"
  on public.schedules for all
  to authenticated
  using (public.is_org_admin(org_id))
  with check (public.is_org_admin(org_id));

-- Trips: org admin reads all org trips; driver reads own trips; student reads ONLY active trip on own bus
drop policy if exists "trips_select_scoped" on public.trips;
create policy "trips_select_scoped"
  on public.trips for select
  to authenticated
  using (
    public.is_org_admin(org_id)
    or (public.is_driver() and driver_id = auth.uid())
    or (
      public.is_student()
      and bus_id = public.current_student_bus_id()
      and status = 'active'
    )
  );

-- Trip Events: org admin reads all org events; driver reads own trip events; student reads events of active trip on own bus
drop policy if exists "trip_events_select_scoped" on public.trip_events;
create policy "trip_events_select_scoped"
  on public.trip_events for select
  to authenticated
  using (
    public.is_org_admin(org_id)
    or exists (
      select 1 from public.trips t
      where t.id = trip_events.trip_id
        and (
          (public.is_driver() and t.driver_id = auth.uid())
          or (
            public.is_student()
            and t.bus_id = public.current_student_bus_id()
            and t.status = 'active'
          )
        )
    )
  );

-- Bus Positions:
--   * Org admin: reads all positions in own org
--   * Driver: reads position of own assigned bus
--   * Student: reads ONLY own bus position AND ONLY while a trip is currently active!
drop policy if exists "bus_positions_select_scoped" on public.bus_positions;
create policy "bus_positions_select_scoped"
  on public.bus_positions for select
  to authenticated
  using (
    public.is_org_admin(org_id)
    or (public.is_driver() and bus_id = public.current_driver_bus_id())
    or (
      public.is_student()
      and bus_id = public.current_student_bus_id()
      and exists (
        select 1 from public.trips t
        where t.id = bus_positions.trip_id
          and t.bus_id = bus_positions.bus_id
          and t.status = 'active'
      )
    )
  );

-- Notifications:
--   * Org admin: sees org-wide notifications (user_id is null) or targeted to them
--   * Student: sees notifications for their assigned bus or targeted to them
drop policy if exists "notifications_select_scoped" on public.notifications;
create policy "notifications_select_scoped"
  on public.notifications for select
  to authenticated
  using (
    user_id = auth.uid()
    or (public.is_org_admin(org_id) and user_id is null)
    or (
      public.is_student()
      and org_id = public.current_org()
      and bus_id = public.current_student_bus_id()
    )
  );

drop policy if exists "notifications_admin_insert" on public.notifications;
create policy "notifications_admin_insert"
  on public.notifications for insert
  to authenticated
  with check (public.is_org_admin(org_id));

-- Device tokens: user manages own tokens
drop policy if exists "device_tokens_own" on public.device_tokens;
create policy "device_tokens_own"
  on public.device_tokens for all
  to authenticated
  using (user_id = auth.uid())
  with check (user_id = auth.uid());

-- Support Threads & Messages: scoped by org_id
drop policy if exists "support_threads_select" on public.support_threads;
create policy "support_threads_select"
  on public.support_threads for select
  to authenticated
  using (user_id = auth.uid() or public.is_org_admin(org_id));

drop policy if exists "support_threads_insert_own" on public.support_threads;
create policy "support_threads_insert_own"
  on public.support_threads for insert
  to authenticated
  with check (user_id = auth.uid() and org_id = public.current_org());

drop policy if exists "support_threads_update" on public.support_threads;
create policy "support_threads_update"
  on public.support_threads for update
  to authenticated
  using (user_id = auth.uid() or public.is_org_admin(org_id))
  with check (user_id = auth.uid() or public.is_org_admin(org_id));

drop policy if exists "support_messages_select" on public.support_messages;
create policy "support_messages_select"
  on public.support_messages for select
  to authenticated
  using (
    exists (
      select 1 from public.support_threads t
      where t.id = support_messages.thread_id
        and (t.user_id = auth.uid() or public.is_org_admin(t.org_id))
    )
  );

drop policy if exists "support_messages_insert" on public.support_messages;
create policy "support_messages_insert"
  on public.support_messages for insert
  to authenticated
  with check (
    sender_id = auth.uid()
    and sender_role = (
      case
        when public.is_admin() then 'admin'
        when public.is_driver() then 'driver'
        else 'student'
      end
    )
    and exists (
      select 1 from public.support_threads t
      where t.id = support_messages.thread_id
        and (t.user_id = auth.uid() or public.is_org_admin(t.org_id))
    )
  );

-- ----------------------------------------------------------------------------
-- 12. Realtime Private Channel Authorization (`realtime.messages`) & Publication
-- ----------------------------------------------------------------------------
do $$
begin
  if exists (
    select 1 from information_schema.tables
    where table_schema = 'realtime' and table_name = 'messages'
  ) then
    execute 'alter table realtime.messages enable row level security';
    execute 'drop policy if exists "unibus_private_broadcast_read" on realtime.messages';
    execute $pol$
      create policy "unibus_private_broadcast_read"
        on realtime.messages for select
        to authenticated
        using (
          realtime.messages.extension = 'broadcast'
          and (
            -- Topic bus:<bus_id> -> allowed for org admin, assigned driver, or assigned student
            (
              realtime.topic() like 'bus:%'
              and exists (
                select 1 from public.buses b
                where ('bus:' || b.id::text) = realtime.topic()
                  and (
                    public.is_org_admin(b.org_id)
                    or (public.is_driver() and b.assigned_driver_id = auth.uid())
                    or (public.is_student() and b.id = public.current_student_bus_id())
                  )
              )
            )
            -- Topic org:<org_id>:fleet -> allowed for org admin only
            or (
              realtime.topic() like 'org:%:fleet'
              and exists (
                select 1 from public.organizations o
                where ('org:' || o.id::text || ':fleet') = realtime.topic()
                  and public.is_org_admin(o.id)
              )
            )
          )
        )
    $pol$;
  end if;
exception when others then
  null;
end $$;

do $$
declare
  v_tbl text;
begin
  foreach v_tbl in array array['bus_positions', 'trips', 'trip_events', 'notifications', 'support_threads', 'support_messages']
  loop
    if not exists (
      select 1 from pg_publication_tables
      where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = v_tbl
    ) then
      execute format('alter publication supabase_realtime add table public.%I', v_tbl);
    end if;
  end loop;
exception when others then
  null;
end $$;


-- =============================================================================
-- UniBus Seed Data (supabase/seed.sql)
-- 2 isolated universities, 4 buses, realistic corridors, stops, polylines,
-- and schedules. No real admin or driver credentials in seed.
-- =============================================================================

begin;

-- ---------------------------------------------------------------------------
-- 1. ORGANIZATIONS (2 isolated universities)
-- ---------------------------------------------------------------------------
insert into public.organizations (id, name, slug, city, join_code, is_active)
values
  (
    '11111111-1111-4111-8111-111111111111',
    'COMSATS University Islamabad, Wah Campus',
    'comsats-wah',
    'Wah Cantt',
    'CUIWAH2026',
    true
  ),
  (
    '22222222-2222-4222-8222-222222222222',
    'FAST-NUCES Islamabad Campus',
    'fast-isb',
    'Islamabad',
    'FASTISB2026',
    true
  )
on conflict (id) do update
set
  name = excluded.name,
  slug = excluded.slug,
  city = excluded.city,
  join_code = excluded.join_code,
  is_active = excluded.is_active;

-- ---------------------------------------------------------------------------
-- 2. BUSES (3 for COMSATS Wah, 1 for FAST Islamabad)
-- ---------------------------------------------------------------------------
insert into public.buses (
  id, org_id, bus_number, number_plate, capacity, status, notes
)
values
  (
    'b0000001-1111-4111-8111-111111111111',
    '11111111-1111-4111-8111-111111111111',
    '12',
    'ICT-4821',
    52,
    'active',
    'Rawalpindi Saddar -> Tarnol -> Taxila -> COMSATS Wah Campus Express'
  ),
  (
    'b0000002-1111-4111-8111-111111111111',
    '11111111-1111-4111-8111-111111111111',
    '7B',
    'RIK-9034',
    48,
    'active',
    'Islamabad G-11 / Golra Morr -> Nicholson Monument -> Wah Cantt Barrier 2 -> Campus'
  ),
  (
    'b0000003-1111-4111-8111-111111111111',
    '11111111-1111-4111-8111-111111111111',
    '3A',
    'ATK-2210',
    45,
    'active',
    'Attock / Kamra Morr -> Lawrencepur -> Hasan Abdal -> COMSATS Wah Campus'
  ),
  (
    'b0000004-2222-4222-8222-222222222222',
    '22222222-2222-4222-8222-222222222222',
    'F1',
    'ISB-7701',
    50,
    'active',
    'Bahria Town / Saddar -> Faizabad -> I-8 -> FAST-NUCES H-11/4 Campus'
  )
on conflict (id) do update
set
  bus_number = excluded.bus_number,
  number_plate = excluded.number_plate,
  capacity = excluded.capacity,
  status = excluded.status,
  notes = excluded.notes;

-- ---------------------------------------------------------------------------
-- 3. ROUTES (1 route per bus with realistic N-5 GT Road geometry)
-- ---------------------------------------------------------------------------
insert into public.routes (
  id, org_id, bus_id, name, geometry_outbound, geometry_inbound, geometry_source
)
values
  (
    'c0000001-1111-4111-8111-111111111111',
    '11111111-1111-4111-8111-111111111111',
    'b0000001-1111-4111-8111-111111111111',
    'Route 12: Rawalpindi Saddar - Taxila - COMSATS Wah',
    '[
      [33.5973, 73.0479],
      [33.6167, 72.9994],
      [33.6355, 72.9560],
      [33.6520, 72.9106],
      [33.6948, 72.8451],
      [33.7294, 72.8130],
      [33.7463, 72.7859],
      [33.7660, 72.7580],
      [33.7735, 72.7340],
      [33.7836, 72.7231]
    ]'::jsonb,
    '[
      [33.7836, 72.7231],
      [33.7735, 72.7340],
      [33.7660, 72.7580],
      [33.7463, 72.7859],
      [33.7294, 72.8130],
      [33.6948, 72.8451],
      [33.6520, 72.9106],
      [33.6355, 72.9560],
      [33.6167, 72.9994],
      [33.5973, 73.0479]
    ]'::jsonb,
    'routed'
  ),
  (
    'c0000002-1111-4111-8111-111111111111',
    '11111111-1111-4111-8111-111111111111',
    'b0000002-1111-4111-8111-111111111111',
    'Route 7B: Islamabad G-11 - Margalla - COMSATS Wah',
    '[
      [33.6685, 72.9980],
      [33.6610, 72.9610],
      [33.6790, 72.8850],
      [33.7115, 72.8280],
      [33.7463, 72.7859],
      [33.7685, 72.7511],
      [33.7836, 72.7231]
    ]'::jsonb,
    '[
      [33.7836, 72.7231],
      [33.7685, 72.7511],
      [33.7463, 72.7859],
      [33.7115, 72.8280],
      [33.6790, 72.8850],
      [33.6610, 72.9610],
      [33.6685, 72.9980]
    ]'::jsonb,
    'routed'
  ),
  (
    'c0000003-1111-4111-8111-111111111111',
    '11111111-1111-4111-8111-111111111111',
    'b0000003-1111-4111-8111-111111111111',
    'Route 3A: Attock - Hasan Abdal - COMSATS Wah',
    '[
      [33.8333, 72.4350],
      [33.8290, 72.5150],
      [33.8195, 72.6890],
      [33.7995, 72.7080],
      [33.7836, 72.7231]
    ]'::jsonb,
    '[
      [33.7836, 72.7231],
      [33.7995, 72.7080],
      [33.8195, 72.6890],
      [33.8290, 72.5150],
      [33.8333, 72.4350]
    ]'::jsonb,
    'routed'
  ),
  (
    'c0000004-2222-4222-8222-222222222222',
    '22222222-2222-4222-8222-222222222222',
    'b0000004-2222-4222-8222-222222222222',
    'Route F1: Saddar - Faizabad - FAST H-11/4',
    '[
      [33.5973, 73.0479],
      [33.6361, 73.0750],
      [33.6642, 73.0815],
      [33.6695, 73.0410],
      [33.6565, 73.0155]
    ]'::jsonb,
    '[
      [33.6565, 73.0155],
      [33.6695, 73.0410],
      [33.6642, 73.0815],
      [33.6361, 73.0750],
      [33.5973, 73.0479]
    ]'::jsonb,
    'routed'
  )
on conflict (id) do update
set
  name = excluded.name,
  geometry_outbound = excluded.geometry_outbound,
  geometry_inbound = excluded.geometry_inbound,
  geometry_source = excluded.geometry_source;

-- ---------------------------------------------------------------------------
-- 4. ROUTE STOPS (Ordered seq with scheduled offset_min and dwell_sec)
-- ---------------------------------------------------------------------------
delete from public.route_stops
where route_id in (
  'c0000001-1111-4111-8111-111111111111',
  'c0000002-1111-4111-8111-111111111111',
  'c0000003-1111-4111-8111-111111111111',
  'c0000004-2222-4222-8222-222222222222'
);

insert into public.route_stops (
  id, org_id, route_id, name, lat, lng, seq, offset_min, inbound_offset_min, dwell_sec, is_terminal
)
values
  -- Bus 12 Stops (7 stops)
  ('d0000001-1111-4111-8111-000000000001', '11111111-1111-4111-8111-111111111111', 'c0000001-1111-4111-8111-111111111111', 'Saddar GPO Stop', 33.5973, 73.0479, 1, 0, 50, 60, true),
  ('d0000001-1111-4111-8111-000000000002', '11111111-1111-4111-8111-111111111111', 'c0000001-1111-4111-8111-111111111111', 'Chour Chowk GT Road', 33.6167, 72.9994, 2, 8, 42, 45, false),
  ('d0000001-1111-4111-8111-000000000003', '11111111-1111-4111-8111-111111111111', 'c0000001-1111-4111-8111-111111111111', 'Tarnol Phatak Stop', 33.6520, 72.9106, 3, 18, 32, 60, false),
  ('d0000001-1111-4111-8111-000000000004', '11111111-1111-4111-8111-111111111111', 'c0000001-1111-4111-8111-111111111111', 'Margalla / Sangjani Toll Stop', 33.6948, 72.8451, 4, 27, 23, 45, false),
  ('d0000001-1111-4111-8111-000000000005', '11111111-1111-4111-8111-111111111111', 'c0000001-1111-4111-8111-111111111111', 'Taxila Underpass Chowk', 33.7463, 72.7859, 5, 36, 14, 60, false),
  ('d0000001-1111-4111-8111-000000000006', '11111111-1111-4111-8111-111111111111', 'c0000001-1111-4111-8111-111111111111', 'Wah Cantt Barrier 2 / Anwar Chowk', 33.7660, 72.7580, 6, 43, 7, 45, false),
  ('d0000001-1111-4111-8111-000000000007', '11111111-1111-4111-8111-111111111111', 'c0000001-1111-4111-8111-111111111111', 'COMSATS Wah Campus Main Gate', 33.7836, 72.7231, 7, 50, 0, 60, true),

  -- Bus 7B Stops (5 stops)
  ('d0000002-1111-4111-8111-000000000001', '11111111-1111-4111-8111-111111111111', 'c0000002-1111-4111-8111-111111111111', 'G-11 Markaz Stop', 33.6685, 72.9980, 1, 0, 42, 60, true),
  ('d0000002-1111-4111-8111-000000000002', '11111111-1111-4111-8111-111111111111', 'c0000002-1111-4111-8111-111111111111', 'Golra Morr Chowk', 33.6610, 72.9610, 2, 9, 33, 45, false),
  ('d0000002-1111-4111-8111-000000000003', '11111111-1111-4111-8111-111111111111', 'c0000002-1111-4111-8111-111111111111', 'Taxila Museum Turn', 33.7463, 72.7859, 3, 25, 17, 45, false),
  ('d0000002-1111-4111-8111-000000000004', '11111111-1111-4111-8111-111111111111', 'c0000002-1111-4111-8111-111111111111', 'POF Hotel / Aslam Market', 33.7685, 72.7511, 4, 34, 8, 45, false),
  ('d0000002-1111-4111-8111-000000000005', '11111111-1111-4111-8111-111111111111', 'c0000002-1111-4111-8111-111111111111', 'COMSATS Wah Campus Main Gate', 33.7836, 72.7231, 5, 42, 0, 60, true),

  -- Bus 3A Stops (5 stops)
  ('d0000003-1111-4111-8111-000000000001', '11111111-1111-4111-8111-111111111111', 'c0000003-1111-4111-8111-111111111111', 'Kamra Morr Terminal', 33.8333, 72.4350, 1, 0, 38, 60, true),
  ('d0000003-1111-4111-8111-000000000002', '11111111-1111-4111-8111-111111111111', 'c0000003-1111-4111-8111-111111111111', 'Lawrencepur GT Road', 33.8290, 72.5150, 2, 12, 26, 45, false),
  ('d0000003-1111-4111-8111-000000000003', '11111111-1111-4111-8111-111111111111', 'c0000003-1111-4111-8111-111111111111', 'Hasan Abdal Cadet College Chowk', 33.8195, 72.6890, 3, 25, 13, 45, false),
  ('d0000003-1111-4111-8111-000000000004', '11111111-1111-4111-8111-111111111111', 'c0000003-1111-4111-8111-111111111111', 'Wah Barrier 1 Stop', 33.7995, 72.7080, 4, 32, 6, 45, false),
  ('d0000003-1111-4111-8111-000000000005', '11111111-1111-4111-8111-111111111111', 'c0000003-1111-4111-8111-111111111111', 'COMSATS Wah Campus Main Gate', 33.7836, 72.7231, 5, 38, 0, 60, true),

  -- FAST Bus F1 Stops (4 stops)
  ('d0000004-2222-4222-8222-000000000001', '22222222-2222-4222-8222-222222222222', 'c0000004-2222-4222-8222-222222222222', 'Rawalpindi Saddar Stop', 33.5973, 73.0479, 1, 0, 35, 60, true),
  ('d0000004-2222-4222-8222-000000000002', '22222222-2222-4222-8222-222222222222', 'c0000004-2222-4222-8222-222222222222', 'Faizabad Interchange Stop', 33.6642, 73.0815, 2, 15, 20, 45, false),
  ('d0000004-2222-4222-8222-000000000003', '22222222-2222-4222-8222-222222222222', 'c0000004-2222-4222-8222-222222222222', 'Kashmir Highway I-9 / I-10 Stop', 33.6695, 73.0410, 3, 25, 10, 45, false),
  ('d0000004-2222-4222-8222-000000000004', '22222222-2222-4222-8222-222222222222', 'c0000004-2222-4222-8222-222222222222', 'FAST-NUCES H-11/4 Main Gate', 33.6565, 73.0155, 4, 35, 0, 60, true);

-- ---------------------------------------------------------------------------
-- 5. SCHEDULES (Morning outbound pickup + Afternoon inbound drop)
-- ---------------------------------------------------------------------------
delete from public.schedules
where bus_id in (
  'b0000001-1111-4111-8111-111111111111',
  'b0000002-1111-4111-8111-111111111111',
  'b0000003-1111-4111-8111-111111111111',
  'b0000004-2222-4222-8222-222222222222'
);

insert into public.schedules (
  id, org_id, bus_id, direction, label, start_time, days_of_week, is_active
)
values
  ('e0000001-1111-4111-8111-000000000001', '11111111-1111-4111-8111-111111111111', 'b0000001-1111-4111-8111-111111111111', 'outbound', 'Morning Pick-up (Saddar -> Campus)', '07:15:00', '{1,2,3,4,5}', true),
  ('e0000001-1111-4111-8111-000000000002', '11111111-1111-4111-8111-111111111111', 'b0000001-1111-4111-8111-111111111111', 'inbound',  'Afternoon Drop (Campus -> Saddar)', '16:15:00', '{1,2,3,4,5}', true),
  ('e0000002-1111-4111-8111-000000000001', '11111111-1111-4111-8111-111111111111', 'b0000002-1111-4111-8111-111111111111', 'outbound', 'Morning Pick-up (G-11 -> Campus)', '07:25:00', '{1,2,3,4,5}', true),
  ('e0000002-1111-4111-8111-000000000002', '11111111-1111-4111-8111-111111111111', 'b0000002-1111-4111-8111-111111111111', 'inbound',  'Afternoon Drop (Campus -> G-11)', '16:15:00', '{1,2,3,4,5}', true),
  ('e0000003-1111-4111-8111-000000000001', '11111111-1111-4111-8111-111111111111', 'b0000003-1111-4111-8111-111111111111', 'outbound', 'Morning Pick-up (Kamra -> Campus)', '07:30:00', '{1,2,3,4,5}', true),
  ('e0000003-1111-4111-8111-000000000002', '11111111-1111-4111-8111-111111111111', 'b0000003-1111-4111-8111-111111111111', 'inbound',  'Afternoon Drop (Campus -> Kamra)', '16:15:00', '{1,2,3,4,5}', true),
  ('e0000004-2222-4222-8222-000000000001', '22222222-2222-4222-8222-222222222222', 'b0000004-2222-4222-8222-222222222222', 'outbound', 'Morning Pick-up (Saddar -> FAST)', '07:20:00', '{1,2,3,4,5}', true),
  ('e0000004-2222-4222-8222-000000000002', '22222222-2222-4222-8222-222222222222', 'b0000004-2222-4222-8222-222222222222', 'inbound',  'Afternoon Drop (FAST -> Saddar)', '16:30:00', '{1,2,3,4,5}', true);

commit;


-- =============================================================================
-- 3. DEMO ADMIN & DRIVER AUTH ACCOUNTS (For Immediate APK Demo Login)
-- =============================================================================
do $$
declare
  v_wah_org uuid := '11111111-1111-4111-8111-111111111111';
  v_fast_org uuid := '22222222-2222-4222-8222-222222222222';
  v_wah_admin_id uuid := 'a0000001-1111-4111-8111-111111111111';
  v_fast_admin_id uuid := 'a0000002-2222-4222-8222-222222222222';
  v_eval_admin_id uuid := 'a0000003-1111-4111-8111-111111111111';
begin
  -- 1. COMSATS Wah Admin: admin.wah@comsats.edu.pk / ComsatsWah#2026
  if not exists (select 1 from auth.users where email = 'admin.wah@comsats.edu.pk') then
    insert into auth.users (
      instance_id, id, aud, role, email, encrypted_password,
      email_confirmed_at, raw_app_meta_data, raw_user_meta_data, created_at, updated_at,
      confirmation_token, email_change, email_change_token_new, recovery_token
    ) values (
      '00000000-0000-0000-0000-000000000000',
      v_wah_admin_id,
      'authenticated',
      'authenticated',
      'admin.wah@comsats.edu.pk',
      crypt('ComsatsWah#2026', gen_salt('bf')),
      now(),
      jsonb_build_object(
        'provider', 'email',
        'providers', jsonb_build_array('email'),
        'role', 'admin',
        'org_id', v_wah_org::text,
        'must_change_password', false
      ),
      jsonb_build_object('full_name', 'Dr. Tariq Mahmood (COMSATS Wah Admin)'),
      now(),
      now(),
      '', '', '', ''
    );
  end if;

  update public.profiles
  set role = 'admin',
      org_id = v_wah_org,
      org_name = 'COMSATS University Islamabad, Wah Campus',
      is_active = true,
      must_change_password = false
  where email = 'admin.wah@comsats.edu.pk';

  -- 2. FAST Islamabad Admin: admin.isb@nu.edu.pk / FastIsb#2026!
  if not exists (select 1 from auth.users where email = 'admin.isb@nu.edu.pk') then
    insert into auth.users (
      instance_id, id, aud, role, email, encrypted_password,
      email_confirmed_at, raw_app_meta_data, raw_user_meta_data, created_at, updated_at,
      confirmation_token, email_change, email_change_token_new, recovery_token
    ) values (
      '00000000-0000-0000-0000-000000000000',
      v_fast_admin_id,
      'authenticated',
      'authenticated',
      'admin.isb@nu.edu.pk',
      crypt('FastIsb#2026!', gen_salt('bf')),
      now(),
      jsonb_build_object(
        'provider', 'email',
        'providers', jsonb_build_array('email'),
        'role', 'admin',
        'org_id', v_fast_org::text,
        'must_change_password', false
      ),
      jsonb_build_object('full_name', 'Dr. Kamran Siddiqui (FAST Islamabad Admin)'),
      now(),
      now(),
      '', '', '', ''
    );
  end if;

  update public.profiles
  set role = 'admin',
      org_id = v_fast_org,
      org_name = 'FAST-NUCES Islamabad Campus',
      is_active = true,
      must_change_password = false
  where email = 'admin.isb@nu.edu.pk';

  -- 3. Evaluation Admin: active.admin@campus.edu / StrongAdminPassword#2026
  if not exists (select 1 from auth.users where email = 'active.admin@campus.edu') then
    insert into auth.users (
      instance_id, id, aud, role, email, encrypted_password,
      email_confirmed_at, raw_app_meta_data, raw_user_meta_data, created_at, updated_at,
      confirmation_token, email_change, email_change_token_new, recovery_token
    ) values (
      '00000000-0000-0000-0000-000000000000',
      v_eval_admin_id,
      'authenticated',
      'authenticated',
      'active.admin@campus.edu',
      crypt('StrongAdminPassword#2026', gen_salt('bf')),
      now(),
      jsonb_build_object(
        'provider', 'email',
        'providers', jsonb_build_array('email'),
        'role', 'admin',
        'org_id', v_wah_org::text,
        'must_change_password', false
      ),
      jsonb_build_object('full_name', 'Dr. Tariq Mahmood (UniBus Admin)'),
      now(),
      now(),
      '', '', '', ''
    );
  end if;

  update public.profiles
  set role = 'admin',
      org_id = v_wah_org,
      org_name = 'COMSATS University Islamabad, Wah Campus',
      is_active = true,
      must_change_password = false
  where email = 'active.admin@campus.edu';
end $$;
