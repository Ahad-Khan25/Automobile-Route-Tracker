import 'dart:io';

import '_support_env.dart';

/// Out-of-band CLI for Support Team to reset an existing admin's password
/// (and optionally clear TOTP MFA factors if the device was lost).
///
/// Generates a fresh 20-char CSPRNG temporary password, sets
/// `must_change_password = true`, sets a new 72-hour `temp_expires_at`,
/// snapshots the new password hash via trigger/update, and writes an audit log.
///
/// Usage:
///   dart run tool/reset_admin_password.dart --email focal.person@university.edu.pk [--reset-mfa]
Future<void> main(List<String> args) async {
  final flags = parseCliFlags(args);
  final email = (flags['email'] ?? '').trim().toLowerCase();
  final resetMfa = flags['reset-mfa'] == 'true';
  final nonInteractiveConfirm = flags['confirm'] == 'RESET';

  if (email.isEmpty || !email.contains('@')) {
    stderr.writeln(
      'Usage: dart run tool/reset_admin_password.dart --email <admin-email> [--reset-mfa]',
    );
    exit(1);
  }

  final env = SupportEnv.load(operatorOverride: flags['operator']);

  final profileRes = await supportHttpRequest(
    env,
    method: 'GET',
    path:
        '/rest/v1/profiles?select=id,email,full_name,role,is_active&email=ilike.${Uri.encodeQueryComponent(email)}',
  );

  if (profileRes.statusCode != 200 ||
      profileRes.body is! List ||
      (profileRes.body as List).isEmpty) {
    stderr.writeln('ERROR: No profile found for "$email".');
    exit(3);
  }

  final row = (profileRes.body as List).first as Map<String, dynamic>;
  final userId = (row['id'] ?? '').toString();
  final currentRole = (row['role'] ?? 'user').toString();

  if (currentRole != 'admin') {
    stderr.writeln(
      'REFUSED: Account "$email" has role="$currentRole" (not an admin).\n'
      'This tool only resets passwords for existing admin accounts.',
    );
    exit(3);
  }

  stdout.writeln('===========================================================');
  stdout.writeln(' CAMPUS NAVIGATOR — RESET ADMIN PASSWORD (SUPPORT ONLY)');
  stdout.writeln('===========================================================');
  stdout.writeln(' User ID      : $userId');
  stdout.writeln(' Target Email : $email');
  stdout.writeln(' Reset MFA    : $resetMfa');
  stdout.writeln(' Operator     : ${env.operatorName}');
  stdout.writeln('-----------------------------------------------------------');

  if (!nonInteractiveConfirm) {
    stdout.write('Type RESET to issue a new temporary password: ');
    final confirmation = stdin.readLineSync()?.trim() ?? '';
    if (confirmation != 'RESET') {
      stderr.writeln('Aborted: confirmation did not match RESET.');
      exit(1);
    }
  }

  final tempPassword = generateCsprngTempPassword(length: 20);
  final expiresAt = DateTime.now().toUtc().add(const Duration(hours: 72));
  final expiresIso = expiresAt.toIso8601String();

  final authUpdate = await supportHttpRequest(
    env,
    method: 'PUT',
    path: '/auth/v1/admin/users/$userId',
    jsonBody: <String, dynamic>{
      'password': tempPassword,
      'ban_duration': 'none',
      'app_metadata': <String, dynamic>{
        'role': 'admin',
        'must_change_password': true,
        'temp_expires_at': expiresIso,
      },
    },
  );

  if (authUpdate.statusCode != 200) {
    stderr.writeln(
      'ERROR: Failed to reset auth password (HTTP ${authUpdate.statusCode}): '
      '${authUpdate.body}',
    );
    exit(4);
  }

  if (resetMfa) {
    final factorsRes = await supportHttpRequest(
      env,
      method: 'GET',
      path: '/auth/v1/admin/users/$userId/factors',
    );
    if (factorsRes.statusCode == 200 && factorsRes.body is List) {
      for (final f in factorsRes.body as List) {
        if (f is Map && f['id'] != null) {
          await supportHttpRequest(
            env,
            method: 'DELETE',
            path: '/auth/v1/admin/users/$userId/factors/${f['id']}',
          );
        }
      }
    }
  }

  await supportHttpRequest(
    env,
    method: 'PATCH',
    path: '/rest/v1/profiles?id=eq.$userId',
    extraHeaders: const <String, String>{'Prefer': 'return=minimal'},
    jsonBody: <String, dynamic>{
      'is_active': true,
      'must_change_password': true,
      'temp_expires_at': expiresIso,
      'provisioned_by': env.operatorName,
      'provisioned_at': DateTime.now().toUtc().toIso8601String(),
    },
  );

  await supportHttpRequest(
    env,
    method: 'POST',
    path: '/rest/v1/admin_provisioning_log',
    extraHeaders: const <String, String>{'Prefer': 'return=minimal'},
    jsonBody: <String, dynamic>{
      'action': 'reset_password',
      'target_email': email,
      'target_user_id': userId,
      'operator': env.operatorName,
    },
  );

  stdout.writeln('');
  stdout.writeln('===========================================================');
  stdout.writeln(' ADMIN TEMPORARY PASSWORD RESET (SHOWN ONCE ONLY)');
  stdout.writeln('===========================================================');
  stdout.writeln(' Login Email        : $email');
  stdout.writeln(' Temporary Password : $tempPassword');
  stdout.writeln(' Expires At (UTC)   : $expiresIso (72 hours)');
  stdout.writeln('-----------------------------------------------------------');
  stdout.writeln(' Send the temporary password via a SEPARATE channel from email.');
  stdout.writeln('===========================================================');
}
