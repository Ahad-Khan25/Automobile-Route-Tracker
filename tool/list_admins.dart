import 'dart:io';

import '_support_env.dart';

/// Out-of-band CLI for Support Team to list all provisioned admins and pending
/// university access requests.
///
/// Usage:
///   dart run tool/list_admins.dart
Future<void> main(List<String> args) async {
  final env = SupportEnv.load();

  stdout.writeln('===========================================================');
  stdout.writeln(' CAMPUS NAVIGATOR — PROVISIONED ADMINS & ACCESS REQUESTS');
  stdout.writeln('===========================================================');

  final adminsRes = await supportHttpRequest(
    env,
    method: 'GET',
    path:
        '/rest/v1/profiles?select=id,email,full_name,role,university_id,org_name,is_active,must_change_password,temp_expires_at,provisioned_by,provisioned_at&role=in.(admin,platform_admin)&order=created_at.desc',
  );

  if (adminsRes.statusCode == 200 && adminsRes.body is List) {
    final list = adminsRes.body as List;
    stdout.writeln('\nProvisioned Admins (${list.length}):');
    if (list.isEmpty) {
      stdout.writeln('  (none)');
    } else {
      for (final item in list) {
        if (item is Map) {
          stdout.writeln(
            '  - ${item['email']} | role=${item['role']} | active=${item['is_active']} '
            '| must_change_pwd=${item['must_change_password']} '
            '| uni=${item['org_name'] ?? item['university_id']} '
            '| by=${item['provisioned_by'] ?? 'n/a'}',
          );
        }
      }
    }
  } else {
    stderr.writeln(
      'WARN: Could not query admins (HTTP ${adminsRes.statusCode}): ${adminsRes.body}',
    );
  }

  final reqsRes = await supportHttpRequest(
    env,
    method: 'GET',
    path:
        '/rest/v1/admin_access_requests?select=id,university_name,focal_person_name,designation,official_email,phone,status,created_at&order=created_at.desc&limit=25',
  );

  if (reqsRes.statusCode == 200 && reqsRes.body is List) {
    final reqs = reqsRes.body as List;
    stdout.writeln('\nRecent Admin Access Requests (${reqs.length}):');
    if (reqs.isEmpty) {
      stdout.writeln('  (none)');
    } else {
      for (final r in reqs) {
        if (r is Map) {
          stdout.writeln(
            '  - [${r['status']}] ${r['university_name']} | ${r['focal_person_name']} '
            '(${r['designation']}) | ${r['official_email']} | ${r['phone']} '
            '| id=${r['id']}',
          );
        }
      }
    }
  }
}
