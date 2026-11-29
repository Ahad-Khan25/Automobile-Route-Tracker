import 'dart:io';

import '_support_env.dart';

/// Out-of-band CLI for Support Team to provision a verified university admin.
///
/// Usage:
///   dart run tool/provision_admin.dart \
///     --email focal.person@university.edu.pk \
///     --name "Dr. Focal Person" \
///     --university "FAST-NUCES Islamabad Campus" \
///     [--uni-id uni-fast-isb] \
///     [--request-id <uuid>]
Future<void> main(List<String> args) async {
  final flags = parseCliFlags(args);
  final email = (flags['email'] ?? '').trim().toLowerCase();
  final name = (flags['name'] ?? '').trim();
  final university = (flags['university'] ?? '').trim();
  final orgSlug = (flags['org'] ?? _inferOrgSlug(university)).trim().toLowerCase();
  final city = (flags['city'] ?? 'Wah Cantt').trim();
  final joinCode = (flags['join-code'] ?? _inferJoinCode(orgSlug)).trim().toUpperCase();
  final uniId = (flags['uni-id'] ?? _inferUniversityId(university)).trim();
  final requestId = flags['request-id']?.trim();
  final nonInteractiveConfirm = flags['confirm'] == 'PROVISION';

  if (email.isEmpty ||
      !email.contains('@') ||
      name.length < 2 ||
      university.length < 2) {
    stderr.writeln(
      'Usage: dart run tool/provision_admin.dart '
      '--email <official-email> --name "<Full Name>" '
      '--university "<University Name>" [--org <org-slug>] [--city "<City>"] '
      '[--join-code <CODE>] [--uni-id <org-uuid>] [--request-id <uuid>]',
    );
    exit(1);
  }

  final env = SupportEnv.load(operatorOverride: flags['operator']);

  stdout.writeln('===========================================================');
  stdout.writeln(' UNIBUS — ADMIN PROVISIONING (SUPPORT ONLY)');
  stdout.writeln('===========================================================');
  stdout.writeln(' Target Email : $email');
  stdout.writeln(' Focal Person : $name');
  stdout.writeln(' Organization : $university (--org $orgSlug, id: $uniId)');
  stdout.writeln(' Join Code    : $joinCode ($city)');
  if (requestId != null && requestId.isNotEmpty) {
    stdout.writeln(' Request ID   : $requestId');
  }
  stdout.writeln(' Operator     : ${env.operatorName}');
  stdout.writeln('-----------------------------------------------------------');
  stdout.writeln(' Verification Checklist:');
  stdout.writeln('  [1] Verified university number independently & called back');
  stdout.writeln('  [2] Verified official domain email & written authorization');
  stdout.writeln('  [3] Second support team member approved request');
  stdout.writeln('-----------------------------------------------------------');

  if (!nonInteractiveConfirm) {
    stdout.write('Type PROVISION to confirm and create this admin account: ');
    final confirmation = stdin.readLineSync()?.trim() ?? '';
    if (confirmation != 'PROVISION') {
      stderr.writeln('Aborted: confirmation did not match PROVISION.');
      exit(1);
    }
  }

  // 1. Refuse if the email already exists in profiles or auth (prevents pre-hijack takeover)
  final existingProfile = await supportHttpRequest(
    env,
    method: 'GET',
    path:
        '/rest/v1/profiles?select=id,email,role&email=ilike.${Uri.encodeQueryComponent(email)}',
  );
  if (existingProfile.statusCode == 200 &&
      existingProfile.body is List &&
      (existingProfile.body as List).isNotEmpty) {
    stderr.writeln(
      'REFUSED: An account with email "$email" already exists.\n'
      'Do NOT promote a self-registered account without investigating pre-hijack.\n'
      'If this is an existing verified admin, use: dart run tool/reset_admin_password.dart --email $email',
    );
    exit(3);
  }

  // 2. Ensure the organization row exists in public.organizations
  await supportHttpRequest(
    env,
    method: 'POST',
    path: '/rest/v1/organizations?on_conflict=id',
    extraHeaders: const <String, String>{
      'Prefer': 'resolution=merge-duplicates,return=minimal',
    },
    jsonBody: <String, dynamic>{
      'id': uniId,
      'name': university,
      'slug': orgSlug,
      'city': city,
      'join_code': joinCode,
      'is_active': true,
    },
  );

  // 3. Generate CSPRNG temporary password (>= 16 chars, mixed classes, no ambiguous chars)
  final tempPassword = generateCsprngTempPassword(length: 20);
  final expiresAt = DateTime.now().toUtc().add(const Duration(hours: 72));
  final expiresIso = expiresAt.toIso8601String();

  // 4. Create user via Supabase Auth Admin REST API (/auth/v1/admin/users)
  final createRes = await supportHttpRequest(
    env,
    method: 'POST',
    path: '/auth/v1/admin/users',
    jsonBody: <String, dynamic>{
      'email': email,
      'password': tempPassword,
      'email_confirm': true,
      'app_metadata': <String, dynamic>{
        'role': 'admin',
        'must_change_password': true,
        'temp_expires_at': expiresIso,
        'org_name': university,
        'org_id': uniId,
        'university_id': uniId,
      },
      'user_metadata': <String, dynamic>{
        'full_name': name,
      },
    },
  );

  if (createRes.statusCode != 200 && createRes.statusCode != 201) {
    stderr.writeln(
      'ERROR: Failed to create auth user (HTTP ${createRes.statusCode}): '
      '${createRes.body}',
    );
    exit(4);
  }

  final userMap = createRes.body as Map<String, dynamic>;
  final userId = (userMap['id'] ?? '').toString();
  if (userId.isEmpty) {
    stderr.writeln('ERROR: Auth Admin API did not return a user id.');
    exit(4);
  }

  // 5. Update public.profiles metadata (org_id, org_name, provisioned_by, provisioned_at, must_change_password, temp_expires_at)
  await supportHttpRequest(
    env,
    method: 'PATCH',
    path: '/rest/v1/profiles?id=eq.$userId',
    extraHeaders: const <String, String>{'Prefer': 'return=minimal'},
    jsonBody: <String, dynamic>{
      'role': 'admin',
      'full_name': name,
      'org_id': uniId,
      'org_name': university,
      'is_active': true,
      'must_change_password': true,
      'temp_expires_at': expiresIso,
      'provisioned_by': env.operatorName,
      'provisioned_at': DateTime.now().toUtc().toIso8601String(),
    },
  );

  // 5. Mark access request 'provisioned' if --request-id was supplied
  if (requestId != null && requestId.isNotEmpty) {
    await supportHttpRequest(
      env,
      method: 'PATCH',
      path: '/rest/v1/admin_access_requests?id=eq.$requestId',
      extraHeaders: const <String, String>{'Prefer': 'return=minimal'},
      jsonBody: <String, dynamic>{
        'status': 'provisioned',
        'reviewed_by': env.operatorName,
        'reviewed_at': DateTime.now().toUtc().toIso8601String(),
      },
    );
  }

  // 6. Write immutable audit record to admin_provisioning_log
  await supportHttpRequest(
    env,
    method: 'POST',
    path: '/rest/v1/admin_provisioning_log',
    extraHeaders: const <String, String>{'Prefer': 'return=minimal'},
    jsonBody: <String, dynamic>{
      'action': 'provision',
      'target_email': email,
      'target_user_id': userId,
      'operator': env.operatorName,
      if (requestId != null && requestId.isNotEmpty) 'request_id': requestId,
    },
  );

  // 7. Print credentials ONCE to terminal with split-channel instruction
  stdout.writeln('');
  stdout.writeln('===========================================================');
  stdout.writeln(' ADMIN ACCOUNT PROVISIONED SUCCESSFULLY (SHOWN ONCE ONLY)');
  stdout.writeln('===========================================================');
  stdout.writeln(' User ID            : $userId');
  stdout.writeln(' Login Email        : $email');
  stdout.writeln(' Temporary Password : $tempPassword');
  stdout.writeln(' Expires At (UTC)   : $expiresIso (72 hours)');
  stdout.writeln(' Must Change Pwd    : true (enforced on first sign-in)');
  stdout.writeln('-----------------------------------------------------------');
  stdout.writeln(' SECURITY INSTRUCTION:');
  stdout.writeln('  1. This temporary password is NEVER stored in plaintext.');
  stdout.writeln('  2. Send the login email and temporary password through');
  stdout.writeln('     DIFFERENT channels (e.g., email the instructions and');
  stdout.writeln('     send the password via verified phone/WhatsApp/SMS).');
  stdout.writeln('  3. Instruct the focal person to sign in via the "Admin"');
  stdout.writeln('     tab and immediately set a new password.');
  stdout.writeln('===========================================================');
}

String _inferUniversityId(String universityName) {
  final lower = universityName.toLowerCase();
  if (lower.contains('comsats') || lower.contains('cui') || lower.contains('wah')) {
    return '11111111-1111-4111-8111-111111111111';
  }
  return '22222222-2222-4222-8222-222222222222';
}

String _inferOrgSlug(String universityName) {
  final lower = universityName.toLowerCase();
  if (lower.contains('comsats') || lower.contains('wah')) return 'comsats-wah';
  if (lower.contains('fast')) return 'fast-isb';
  return lower
      .replaceAll(RegExp(r'[^a-z0-9]+'), '-')
      .replaceAll(RegExp(r'^-+|-+$'), '');
}

String _inferJoinCode(String slug) {
  if (slug.contains('wah')) return 'CUIWAH2026';
  if (slug.contains('fast')) return 'FASTISB2026';
  final clean = slug.replaceAll(RegExp(r'[^a-z0-9]'), '').toUpperCase();
  return '${clean.length > 6 ? clean.substring(0, 6) : clean}2026';
}
