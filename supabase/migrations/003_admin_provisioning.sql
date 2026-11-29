-- ============================================================================
-- Migration 003: Secure Admin Provisioning, Role Integrity & TOTP MFA Gate
-- Supersedes admin_allowlist. Admins can NEVER self-register; roles are written
-- ONLY by service_role into auth.users.raw_app_meta_data and mirrored to profiles.
-- ============================================================================

-- 1. Drop legacy admin_allowlist (D4: no email-based auto-promotion)
drop table if exists public.admin_allowlist cascade;

-- 2. Extend public.profiles with provisioning & lifecycle columns
alter table public.profiles
  add column if not exists is_active boolean not null default true,
  add column if not exists must_change_password boolean not null default false,
  add column if not exists temp_expires_at timestamptz,
  add column if not exists org_name text,
  add column if not exists provisioned_by text,
  add column if not exists provisioned_at timestamptz,
  add column if not exists provisioned_pwd_hash text;

-- Update role CHECK constraint to allow ('user', 'admin', 'platform_admin') per D1
do $$
declare
  v_con text;
begin
  for v_con in
    select conname
    from pg_constraint
    where conrelid = 'public.profiles'::regclass
      and contype = 'c'
      and pg_get_constraintdef(oid) ilike '%role%'
  loop
    execute format('alter table public.profiles drop constraint if exists %I', v_con);
  end loop;
end $$;

alter table public.profiles
  add constraint chk_profiles_role
  check (role in ('user', 'admin', 'platform_admin'));

-- 3. Security settings table for P1 Admin MFA gate (default ON in production, toggleable for demo)
create table if not exists public.security_settings (
  id int primary key default 1 check (id = 1),
  require_admin_mfa boolean not null default false,
  updated_at timestamptz not null default now()
);

insert into public.security_settings (id, require_admin_mfa)
values (1, false)
on conflict (id) do nothing;

alter table public.security_settings enable row level security;
revoke all on public.security_settings from anon, authenticated, public;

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

-- 4. Admin Access Requests & Provisioning Audit Log (service_role only, RLS ON, 0 client policies)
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

alter table public.admin_access_requests enable row level security;
alter table public.admin_provisioning_log enable row level security;

-- Strictly revoke all access from client roles (Threat 12)
revoke all on public.admin_access_requests from anon, authenticated, public;
revoke all on public.admin_provisioning_log from anon, authenticated, public;

-- 5. D3: Fresh Database Authorization Lookup (is_admin & is_university_admin)
-- Checks:
--   * profiles.id = auth.uid()
--   * role = 'admin'
--   * is_active = true
--   * must_change_password = false (blocked until initial password change completes)
--   * NOT (must_change_password AND temp_expires_at < now()) and (temp_expires_at is null or temp_expires_at > now())
--   * Session provider is not google (D6: admins use email+password only)
--   * Passes MFA check when admin_mfa_required() is enabled (P1)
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

-- 6. D2 & D4: New-User & App-Metadata Sync Trigger
-- Ignores raw_user_meta_data for roles completely.
-- Only assigns 'admin' when service_role sets raw_app_meta_data->>'role' = 'admin'
-- AND the auth provider is email (Google signups are ALWAYS 'user').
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
  -- Display-only fields from raw_user_meta_data
  v_full_name := coalesce(
    nullif(trim(new.raw_user_meta_data->>'full_name'), ''),
    nullif(trim(new.raw_user_meta_data->>'name'), ''),
    split_part(coalesce(new.email, 'Campus User'), '@', 1)
  );
  v_avatar := new.raw_user_meta_data->>'avatar_url';

  -- Server-only app_metadata inspection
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
    -- Public self-signup (email or Google) is ALWAYS role = 'user'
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

-- Mirror server-side raw_app_meta_data role/revocation updates to public.profiles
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

-- 7. Column-level privileges & BEFORE UPDATE protection trigger on public.profiles
drop policy if exists "profiles_insert_own" on public.profiles;
revoke insert, update, delete on public.profiles from anon, authenticated;
grant select on public.profiles to authenticated;
grant update (full_name, avatar_url, university_id) on public.profiles to authenticated;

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

-- 8. RPC: complete_password_change() (Threat 4 & Threat 8)
-- Takes ZERO arguments (no role or user_id accepted from client).
-- Verifies auth.users.encrypted_password <> profiles.provisioned_pwd_hash before clearing flag.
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

revoke execute on function public.complete_password_change() from anon, public;
grant execute on function public.complete_password_change() to authenticated;

-- Also lock down existing RPCs from anon/public where appropriate
revoke execute on function public.mark_thread_read(uuid) from anon, public;
grant execute on function public.mark_thread_read(uuid) to authenticated;

-- 9. P1: RESTRICTIVE RLS policies enforcing AAL2 when admin_mfa_required() is enabled
drop policy if exists "sections_admin_mfa_restrictive" on public.sections;
create policy "sections_admin_mfa_restrictive"
  on public.sections
  as restrictive
  for all
  to authenticated
  using (true)
  with check (public.passes_admin_mfa());

drop policy if exists "locations_admin_mfa_restrictive" on public.locations;
create policy "locations_admin_mfa_restrictive"
  on public.locations
  as restrictive
  for all
  to authenticated
  using (true)
  with check (public.passes_admin_mfa());

drop policy if exists "routes_admin_mfa_restrictive" on public.routes;
create policy "routes_admin_mfa_restrictive"
  on public.routes
  as restrictive
  for all
  to authenticated
  using (true)
  with check (public.passes_admin_mfa());
