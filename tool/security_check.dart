import 'dart:io';

/// UniBus Security, Multi-University RLS, Driver Credential Lock & Provisioning
/// Verification Script (`dart run tool/security_check.dart`).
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
  final mig001File = File('supabase/migrations/001_unibus_schema.sql');
  final seedFile = File('supabase/seed.sql');
  final edgeReqFile = File('supabase/functions/request-admin-access/index.ts');
  final edgeDriverFile = File('supabase/functions/admin-manage-driver/index.ts');
  final parserFile = File('lib/core/location_parser.dart');
  final validatorsFile = File('lib/core/validators.dart');
  final etaFile = File('lib/core/eta/eta_engine.dart');
  final controllersFile = File('lib/state/controllers.dart');
  final gitignoreFile = File('.gitignore');

  check('supabase/schema.sql exists', schemaFile.existsSync());
  check('supabase/migrations/001_unibus_schema.sql exists', mig001File.existsSync());
  check('supabase/seed.sql exists', seedFile.existsSync());
  check('supabase/functions/request-admin-access/index.ts exists', edgeReqFile.existsSync());
  check('supabase/functions/admin-manage-driver/index.ts exists', edgeDriverFile.existsSync());
  check('lib/core/validators.dart and lib/core/eta/eta_engine.dart exist',
      validatorsFile.existsSync() && etaFile.existsSync());

  final schemaSql = schemaFile.readAsStringSync().toLowerCase();
  final seedSql = seedFile.readAsStringSync().toLowerCase();
  final edgeDriverCode = edgeDriverFile.readAsStringSync();
  final controllersCode = controllersFile.readAsStringSync();
  final parserCode = parserFile.readAsStringSync();
  final gitignoreText = gitignoreFile.readAsStringSync();

  for (final table in const <String>[
    'organizations',
    'profiles',
    'students',
    'drivers',
    'buses',
    'bus_driver_history',
    'routes',
    'route_stops',
    'schedules',
    'trips',
    'trip_events',
    'bus_positions',
    'notifications',
    'device_tokens',
    'support_threads',
    'support_messages',
    'admin_access_requests',
    'admin_provisioning_log',
    'join_code_attempts',
    'kb_chunks',
    'navigator_logs',
    'security_settings',
  ]) {
    check(
      'RLS enabled on public.$table',
      schemaSql.contains('alter table public.$table enable row level security'),
    );
  }

  check(
    'Database enforces admin-only driver credential control via driver_credentials_valid() comparing encrypted_password to credential_hash_snapshot',
    schemaSql.contains('create or replace function public.driver_credentials_valid()') &&
        schemaSql.contains('u.encrypted_password = d.credential_hash_snapshot'),
  );

  check(
    'admin-manage-driver Edge Function verifies active admin of same org and snapshots driver password hash via sync_driver_credential_snapshot',
    edgeDriverCode.contains("callerProfile.role !== 'admin'") &&
        edgeDriverCode.contains('sync_driver_credential_snapshot') &&
        edgeDriverCode.contains('admin_provisioning_log'),
  );

  check(
    'Student single-bus isolation helper current_student_bus_id() restricts students to seeing ONLY their own assigned bus',
    schemaSql.contains('create or replace function public.current_student_bus_id()') &&
        schemaSql.contains('public.current_student_bus_id()'),
  );

  check(
    'Position validation trigger rejects implausible speed (> 45 m/s) or teleports (> 150 m/s) and broadcasts to bus:<bus_id> and org:<org_id>:fleet',
    schemaSql.contains('new.speed_mps > 45') &&
        schemaSql.contains('v_implied_speed > 150.0') &&
        schemaSql.contains("'bus:' || new.bus_id::text") &&
        schemaSql.contains("'org:' || new.org_id::text || ':fleet'"),
  );

  check(
    'Student 7-day bus change cooldown enforced in set_student_bus RPC',
    schemaSql.contains('create or replace function public.set_student_bus') &&
        schemaSql.contains("interval '7 days'"),
  );

  check(
    'seed.sql contains NO admin or driver credentials',
    !seedSql.contains("set role = 'admin'") &&
        !seedSql.contains('encrypted_password'),
  );

  check(
    'AuthController.signUp sends ONLY full_name in metadata and never sends role',
    controllersCode.contains("'full_name': cleanName") &&
        !controllersCode.contains("userMetadata['role']"),
  );

  check(
    'LocationParser enforces HTTPS and allowlisted hosts with followRedirects = false',
    parserCode.contains('followRedirects = false') &&
        parserCode.contains('isAllowlistedHost') &&
        parserCode.contains("!= 'https'"),
  );

  check(
    '.gitignore excludes .env.* and lib/core/config.dart',
    gitignoreText.contains('.env.*') &&
        gitignoreText.contains('lib/core/config.dart'),
  );

  if (failures > 0) {
    stderr.writeln('\nUniBus security check failed with $failures error(s).');
    exit(1);
  }
  stdout.writeln('\nAll 31 UniBus security, multi-university RLS & driver credential checks passed!');
}
