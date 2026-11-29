import 'dart:convert';
import 'dart:io';
import 'dart:math';

/// Shared support CLI utilities for out-of-band admin provisioning.
/// Reads SUPABASE_URL and SUPABASE_SERVICE_ROLE_KEY from environment or
/// gitignored `.env.support` ONLY. Never logs or prints the service-role key.
class SupportEnv {
  final String supabaseUrl;
  final String serviceRoleKey;
  final String operatorName;

  const SupportEnv({
    required this.supabaseUrl,
    required this.serviceRoleKey,
    required this.operatorName,
  });

  static SupportEnv load({String? operatorOverride}) {
    final fileVars = <String, String>{};
    final envFile = File('.env.support');
    if (envFile.existsSync()) {
      for (final rawLine in envFile.readAsLinesSync()) {
        final line = rawLine.trim();
        if (line.isEmpty || line.startsWith('#')) continue;
        final idx = line.indexOf('=');
        if (idx <= 0) continue;
        final k = line.substring(0, idx).trim();
        var v = line.substring(idx + 1).trim();
        if ((v.startsWith('"') && v.endsWith('"')) ||
            (v.startsWith("'") && v.endsWith("'"))) {
          v = v.substring(1, v.length - 1);
        }
        fileVars[k] = v;
      }
    }

    final url = (Platform.environment['SUPABASE_URL'] ??
            fileVars['SUPABASE_URL'] ??
            '')
        .trim()
        .replaceAll(RegExp(r'/$'), '');
    final key = (Platform.environment['SUPABASE_SERVICE_ROLE_KEY'] ??
            fileVars['SUPABASE_SERVICE_ROLE_KEY'] ??
            '')
        .trim();
    final op = (operatorOverride ??
            Platform.environment['SUPPORT_OPERATOR'] ??
            fileVars['SUPPORT_OPERATOR'] ??
            Platform.environment['USERNAME'] ??
            Platform.environment['USER'] ??
            'support-cli')
        .trim();

    if (url.isEmpty || key.isEmpty) {
      stderr.writeln(
        'ERROR: Missing SUPABASE_URL or SUPABASE_SERVICE_ROLE_KEY.\n'
        'Set them in your environment or in a gitignored .env.support file.',
      );
      exit(2);
    }

    if (!url.startsWith('https://')) {
      stderr.writeln('ERROR: SUPABASE_URL must use HTTPS.');
      exit(2);
    }

    return SupportEnv(
      supabaseUrl: url,
      serviceRoleKey: key,
      operatorName: op.isEmpty ? 'support-cli' : op,
    );
  }

  Map<String, String> get headers => <String, String>{
        'apikey': serviceRoleKey,
        'Authorization': 'Bearer $serviceRoleKey',
        'Content-Type': 'application/json',
      };
}

/// Generates a 20-character CSPRNG temporary password with guaranteed
/// uppercase, lowercase, digit, and special character classes, excluding
/// ambiguous characters (0, O, I, l, 1, |).
String generateCsprngTempPassword({int length = 20}) {
  if (length < 16) {
    throw ArgumentError('Temporary password length must be at least 16');
  }
  const upper = 'ABCDEFGHJKLMNPQRSTUVWXYZ';
  const lower = 'abcdefghijkmnopqrstuvwxyz';
  const digits = '23456789';
  const symbols = '!@#%^&*-_=+?';
  const all = '$upper$lower$digits$symbols';

  final rng = Random.secure();
  final chars = <String>[
    upper[rng.nextInt(upper.length)],
    upper[rng.nextInt(upper.length)],
    lower[rng.nextInt(lower.length)],
    lower[rng.nextInt(lower.length)],
    digits[rng.nextInt(digits.length)],
    digits[rng.nextInt(digits.length)],
    symbols[rng.nextInt(symbols.length)],
    symbols[rng.nextInt(symbols.length)],
  ];

  while (chars.length < length) {
    chars.add(all[rng.nextInt(all.length)]);
  }

  // Fisher-Yates shuffle with CSPRNG
  for (int i = chars.length - 1; i > 0; i--) {
    final j = rng.nextInt(i + 1);
    final tmp = chars[i];
    chars[i] = chars[j];
    chars[j] = tmp;
  }

  return chars.join();
}

Map<String, String> parseCliFlags(List<String> args) {
  final out = <String, String>{};
  for (int i = 0; i < args.length; i++) {
    final arg = args[i];
    if (arg.startsWith('--')) {
      final eq = arg.indexOf('=');
      if (eq > 2) {
        out[arg.substring(2, eq)] = arg.substring(eq + 1);
      } else if (i + 1 < args.length && !args[i + 1].startsWith('--')) {
        out[arg.substring(2)] = args[i + 1];
        i++;
      } else {
        out[arg.substring(2)] = 'true';
      }
    }
  }
  return out;
}

Future<({int statusCode, dynamic body})> supportHttpRequest(
  SupportEnv env, {
  required String method,
  required String path,
  Map<String, dynamic>? jsonBody,
  Map<String, String>? extraHeaders,
}) async {
  final client = HttpClient();
  try {
    final uri = Uri.parse('${env.supabaseUrl}$path');
    final req = await client.openUrl(method, uri);
    env.headers.forEach(req.headers.set);
    extraHeaders?.forEach(req.headers.set);
    if (jsonBody != null) {
      final bytes = utf8.encode(jsonEncode(jsonBody));
      req.contentLength = bytes.length;
      req.add(bytes);
    }
    final res = await req.close();
    final raw = await res.transform(utf8.decoder).join();
    dynamic decoded;
    if (raw.isNotEmpty) {
      try {
        decoded = jsonDecode(raw);
      } catch (_) {
        decoded = raw;
      }
    }
    return (statusCode: res.statusCode, body: decoded);
  } finally {
    client.close(force: true);
  }
}
