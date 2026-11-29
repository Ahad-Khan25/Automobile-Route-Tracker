import 'dart:io';

import '_support_env.dart';

/// Out-of-band CLI for Support Team to immediately revoke an admin account.
/// Sets app_metadata.role -> 'user', profiles.is_active -> false, bans the
/// auth user, revokes sessions, and logs the action in admin_provisioning_log.
///
/// Because `public.is_admin()` performs a fresh lookup on `public.profiles`,
/// even an already-issued JWT loses all admin write privileges immediately.
///
/// Usage:
///   dart run tool/revoke_admin.dart --email focal.person@university.edu.pk
Future<void> main(List<String> args) async {
  final flags = parseCliFlags(args);
  final email = (flags['email'] ?? '').trim().toLowerCase();
  final userIdArg = (flags['user-id'] ?? '').trim();
  final nonInteractiveConfirm = flags['confirm'] == 'REVOKE';

  if (email.isEmpty && userIdArg.isEmpty) {
    stderr.writeln(
      'Usage: dart run tool/revoke_admin.dart --email <admin-email> [--user-id <uuid>]',
    );
    exit(1);
  }

  final env = SupportEnv.load(operatorOverride: flags['operator']);

  // Lookup target profile
  final query = userIdArg.isNotEmpty
      ? 'id=eq.${Uri.encodeQueryComponent(userIdArg)}'
      : 'email=ilike.${Uri.encodeQueryComponent(email)}';

  final profileRes = await supportHttpRequest(
    env,
    method: 'GET',
    path: '/rest/v1/profiles?select=id,email,full_name,role,is_active&$query',
  );

  if (profileRes.statusCode != 200 ||
      profileRes.body is! List ||
      (profileRes.body as List).isEmpty) {
    stderr.writeln('ERROR: No profile found matching that email/user-id.');
    exit(3);
  }

  final row = (profileRes.body as List).first as Map<String, dynamic>;
  final userId = (row['id'] ?? '').toString();
  final targetEmail = (row['email'] ?? email).toString();
  final fullName = (row['full_name'] ?? '').toString();

  stdout.writeln('===========================================================');
  stdout.writeln(' CAMPUS NAVIGATOR — REVOKE ADMIN ACCESS (SUPPORT ONLY)');
  stdout.writeln('===========================================================');
  stdout.writeln(' User ID      : $userId');
  stdout.writeln(' Target Email : $targetEmail');
  stdout.writeln(' Name         : $fullName');
  stdout.writeln(' Current Role : ${row['role']} (active: ${row['is_active']})');
  stdout.writeln(' Operator     : ${env.operatorName}');
  stdout.writeln('-----------------------------------------------------------');

  if (!nonInteractiveConfirm) {
    stdout.write('Type REVOKE to immediately revoke and deactivate this account: ');
    final confirmation = stdin.readLineSync()?.trim() ?? '';
    if (confirmation != 'REVOKE') {
      stderr.writeln('Aborted: confirmation did not match REVOKE.');
      exit(1);
    }
  }

  // 1. Demote in Auth Admin API + ban user so sessions cannot refresh
  final authUpdate = await supportHttpRequest(
    env,
    method: 'PUT',
    path: '/auth/v1/admin/users/$userId',
    jsonBody: <String, dynamic>{
      'app_metadata': <String, dynamic>{
        'role': 'user',
        'must_change_password': false,
        'temp_expires_at': null,
      },
      'ban_duration': '876000h',
    },
  );

  if (authUpdate.statusCode != 200) {
    stderr.writeln(
      'ERROR: Failed to update auth user (HTTP ${authUpdate.statusCode}): '
      '${authUpdate.body}',
    );
    exit(4);
  }

  // 2. Immediately set role = 'user' and is_active = false in public.profiles
  await supportHttpRequest(
    env,
    method: 'PATCH',
    path: '/rest/v1/profiles?id=eq.$userId',
    extraHeaders: const <String, String>{'Prefer': 'return=minimal'},
    jsonBody: <String, dynamic>{
      'role': 'user',
      'is_active': false,
      'must_change_password': false,
      'temp_expires_at': null,
    },
  );

  // 3. Audit log
  await supportHttpRequest(
    env,
    method: 'POST',
    path: '/rest/v1/admin_provisioning_log',
    extraHeaders: const <String, String>{'Prefer': 'return=minimal'},
    jsonBody: <String, dynamic>{
      'action': 'revoke',
      'target_email': targetEmail,
      'target_user_id': userId,
      'operator': env.operatorName,
    },
  );

  stdout.writeln('');
  stdout.writeln('[REVOKED] Admin privilege removed and account banned for $targetEmail ($userId).');
  stdout.writeln('All existing JWTs immediately fail public.is_admin() checks in RLS and RPCs.');
}
