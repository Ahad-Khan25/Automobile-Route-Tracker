-- ============================================================================
-- Migration 002: "Capture Location" (On-site GPS Capture + Multi-Format Import)
-- Additive migration on top of supabase/schema.sql
-- ============================================================================

alter table public.locations
  add column if not exists accuracy_m real
    check (accuracy_m is null or (accuracy_m >= 0 and accuracy_m <= 10000)),
  add column if not exists capture_source text
    check (capture_source is null or capture_source in ('gps', 'maps_link', 'coordinates', 'map_pin', 'plus_code', 'import')),
  add column if not exists captured_by uuid
    references public.profiles(id) on delete set null,
  add column if not exists captured_at timestamptz;

-- Enforce valid coordinate ranges and sane field lengths at DB level
do $$
begin
  if not exists (
    select 1 from pg_constraint where conname = 'locations_lat_range_chk'
  ) then
    alter table public.locations
      add constraint locations_lat_range_chk check (lat >= -90 and lat <= 90);
  end if;

  if not exists (
    select 1 from pg_constraint where conname = 'locations_lng_range_chk'
  ) then
    alter table public.locations
      add constraint locations_lng_range_chk check (lng >= -180 and lng <= 180);
  end if;

  if not exists (
    select 1 from pg_constraint where conname = 'locations_name_len_chk'
  ) then
    alter table public.locations
      add constraint locations_name_len_chk check (char_length(trim(name)) between 1 and 100);
  end if;

  if not exists (
    select 1 from pg_constraint where conname = 'locations_desc_len_chk'
  ) then
    alter table public.locations
      add constraint locations_desc_len_chk check (description is null or char_length(description) <= 1000);
  end if;
end $$;

-- Update trigger so captured_by is ALWAYS set from auth.uid() (never trusting client)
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

  -- Always stamp captured_by from authenticated session user
  if auth.uid() is not null then
    new.captured_by := auth.uid();
  end if;

  if new.capture_source is not null and new.captured_at is null then
    new.captured_at := now();
  end if;

  return new;
end;
$$;

-- Backfill existing seeded rows with capture_source = 'import'
update public.locations
set capture_source = 'import',
    captured_at = coalesce(captured_at, created_at)
where capture_source is null;
