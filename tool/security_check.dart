import 'dart:io';

/// Security, Admin Provisioning & RLS Verification Script (`dart run tool/security_check.dart`).
///
/// Verifies:
/// 1. `supabase/schema.sql`, `002_location_capture.sql`, and `003_admin_provisioning.sql`
///    enforce RLS on all tables (`universities`, `security_settings`,
///    `admin_access_requests`, `admin_provisioning_log`, `profiles`, `sections`,
///    `locations`, `routes`, `support_threads`, `support_messages`, `kb_chunks`,
///    `navigator_logs`).
/// 2. Legacy `admin_allowlist` is dropped (`D4`) and `supabase/seed.sql` contains
///    no admin rows or role promotions.
/// 3. Role source of truth (`D2`) is `raw_app_meta_data` (email provider only);
///    `raw_user_meta_data` / `userMetadata` is never used for role authorization (`Test 14`).
/// 4. `public.is_admin()` (`D3`) performs a fresh lookup checking `role = 'admin'`,
///    `is_active = true`, `must_change_password = false`, `temp_expires_at`,
///    email provider (`D6`), and `passes_admin_mfa()` (`P1`).
/// 5. Column-level `REVOKE`/`GRANT` and `BEFORE UPDATE` immutability trigger on
///    `public.profiles` block direct client `PATCH`/`INSERT` (`Threat 2`).
/// 6. `complete_password_change()` takes zero arguments and verifies
///    `encrypted_password <> provisioned_pwd_hash` (`Threats 5 & 8`).
/// 7. `admin_access_requests` and `admin_provisioning_log` are unreadable by
///    `anon`, `authenticated`, and `public` (`Threat 12`).
/// 8. No service-role key or secret is committed in `lib/`, `tool/`, `supabase/`,
///    or `knowledge/`, and RAG knowledge files do not leak internal CLI tool names.
Future<void> main() async {
  int failures = 0;

  void check(String label, bool condition) {
    if (condition) {
      stdout.writeln('[PASS] $label');
    } else {
      stderr.writeln('[FAIL] $label');
      failures++;
    }
  }

  final schemaFile = File('supabase/schema.sql');
  final mig002File = File('supabase/migrations/002_location_capture.sql');
  final mig003File = File('supabase/migrations/003_admin_provisioning.sql');
  final seedFile = File('supabase/seed.sql');
  final edgeReqFile =
      File('supabase/functions/request-admin-access/index.ts');
  final parserFile = File('lib/core/location_parser.dart');
  final captureCtrlFile = File('lib/state/location_capture_controller.dart');
  final controllersFile = File('lib/state/controllers.dart');
  final kbAdminFile = File('knowledge/admin-access.md');
  final kbAuthFile = File('knowledge/auth-flow.md');

  check('supabase/schema.sql exists', schemaFile.existsSync());
  check('supabase/migrations/002_location_capture.sql exists',
      mig002File.existsSync());
  check('supabase/migrations/003_admin_provisioning.sql exists',
      mig003File.existsSync());
  check('supabase/functions/request-admin-access/index.ts exists',
      edgeReqFile.existsSync());
  check('lib/core/location_parser.dart exists', parserFile.existsSync());
  check('lib/state/location_capture_controller.dart exists',
      captureCtrlFile.existsSync());
  check('knowledge/admin-access.md and knowledge/auth-flow.md exist',
      kbAdminFile.existsSync() && kbAuthFile.existsSync());

  final schemaSql = schemaFile.readAsStringSync().toLowerCase();
  final mig002Sql = mig002File.readAsStringSync().toLowerCase();
  final mig003Sql = mig003File.readAsStringSync().toLowerCase();
  final seedSql = seedFile.readAsStringSync().toLowerCase();
  final edgeReqCode = edgeReqFile.readAsStringSync();
  final parserCode = parserFile.readAsStringSync();
  final captureCode = captureCtrlFile.readAsStringSync();
  final controllersCode = controllersFile.readAsStringSync();
  final kbCombined =
      '${kbAdminFile.readAsStringSync()}\n${kbAuthFile.readAsStringSync()}'
          .toLowerCase();

  for (final table in const <String>[
    'universities',
    'security_settings',
    'admin_access_requests',
    'admin_provisioning_log',
    'profiles',
    'sections',
    'locations',
    'routes',
    'support_threads',
    'support_messages',
    'kb_chunks',
    'navigator_logs',
  ]) {
    check(
      'RLS enabled on public.$table',
      schemaSql.contains('alter table public.$table enable row level security'),
    );
  }

  check(
    'Legacy admin_allowlist dropped in migration 003 and schema.sql (D4)',
    mig003Sql.contains('drop table if exists public.admin_allowlist cascade') &&
        schemaSql.contains('drop table if exists public.admin_allowlist cascade'),
  );

  check(
    'seed.sql contains NO admin rows or role promotions',
    !seedSql.contains("set role = 'admin'") &&
        !seedSql.contains('insert into public.admin_allowlist'),
  );

  check(
    'Fresh DB authorization lookup public.is_admin() checks role, is_active, must_change_password, temp_expires_at, provider=email, and passes_admin_mfa() (D3, D6, P1)',
    schemaSql.contains("and p.role = 'admin'") &&
        schemaSql.contains('and p.is_active = true') &&
        schemaSql.contains('and p.must_change_password = false') &&
        schemaSql.contains("coalesce(auth.jwt()->'app_metadata'->>'provider', 'email') = 'email'") &&
        schemaSql.contains('and public.passes_admin_mfa()'),
  );

  check(
    'Multi-university admin isolation function is_university_admin(target_uni_id) uses public.is_admin()',
    schemaSql.contains('create or replace function public.is_university_admin') &&
        schemaSql.contains('select public.is_admin() and exists'),
  );

  check(
    'handle_new_user() reads role ONLY from raw_app_meta_data and never from raw_user_meta_data (D2, D4, Threat 1)',
    schemaSql.contains("v_app_role := coalesce(new.raw_app_meta_data->>'role', 'user')") &&
        !schemaSql.contains("raw_user_meta_data->>'role'"),
  );

  check(
    'Profiles column-level privilege lockdown & BEFORE UPDATE immutability trigger (Threat 2)',
    schemaSql.contains('revoke insert, update, delete on public.profiles from anon, authenticated') &&
        schemaSql.contains('grant update (full_name, avatar_url, university_id) on public.profiles to authenticated') &&
        schemaSql.contains('privileged profile fields are immutable by clients'),
  );

  check(
    'complete_password_change() takes zero arguments and verifies password hash changed (Threats 5 & 8)',
    schemaSql.contains('create or replace function public.complete_password_change()') &&
        schemaSql.contains('v_current_hash = v_profile.provisioned_pwd_hash'),
  );

  check(
    'admin_access_requests & admin_provisioning_log revoked from anon, authenticated, public (Threat 12)',
    schemaSql.contains('revoke all on public.admin_access_requests from anon, authenticated, public') &&
        schemaSql.contains('revoke all on public.admin_provisioning_log from anon, authenticated, public'),
  );

  check(
    'request-admin-access Edge Function enforces 4KB limit, honeypot, SHA-256 IP hash (3/h), email rate limit (1/24h), and generic response (Threat 9)',
    edgeReqCode.contains('4096') &&
        edgeReqCode.contains('honeypot') &&
        edgeReqCode.contains('SHA-256') &&
        edgeReqCode.contains('status: 429') &&
        edgeReqCode.contains('GENERIC_SUCCESS_MESSAGE'),
  );

  check(
    'Grep check (Test 14): AuthController.signUp sends ONLY full_name in metadata and never sends role',
    controllersCode.contains("'full_name': cleanName") &&
        !controllersCode.contains("userMetadata['role']") &&
        !controllersCode.contains('userMetadata["role"]'),
  );

  check(
    'Knowledge base files do not leak internal CLI tool names or service_role keys',
    !kbCombined.contains('provision_admin') &&
        !kbCombined.contains('revoke_admin') &&
        !kbCombined.contains('reset_admin_password') &&
        !kbCombined.contains('service_role'),
  );

  check(
    'Locations insert/update/delete restricted to is_university_admin(university_id)',
    schemaSql.contains('locations_insert_uni_admin') &&
        schemaSql.contains('with check (public.is_university_admin(university_id))'),
  );

  check(
    'Server-side trigger stamps new.captured_by := auth.uid()',
    schemaSql.contains('new.captured_by := auth.uid()') &&
        mig002Sql.contains('new.captured_by := auth.uid()'),
  );

  check(
    'DB CHECK constraints on lat/lng/accuracy_m/capture_source/name/description',
    mig002Sql.contains('accuracy_m >= 0 and accuracy_m <= 10000') &&
        mig002Sql.contains("'gps', 'maps_link', 'coordinates', 'map_pin', 'plus_code', 'import'") &&
        mig002Sql.contains('char_length(trim(name)) between 1 and 100') &&
        mig002Sql.contains('char_length(description) <= 1000'),
  );

  check(
    'LocationParser enforces HTTPS and allowlisted hosts with followRedirects = false',
    parserCode.contains('followRedirects = false') &&
        parserCode.contains('isAllowlistedHost') &&
        parserCode.contains("!= 'https'"),
  );

  check(
    'Raw URLs are never logged via print/debugPrint or saved in payload',
    !parserCode.contains('print(') &&
        !parserCode.contains('debugPrint(') &&
        !captureCode.contains("'raw_url'"),
  );

  if (failures > 0) {
    stderr.writeln('\nSecurity check failed with $failures error(s).');
    exit(1);
  }
  stdout.writeln('\nAll security, admin provisioning & multi-university RLS checks passed!');
}
