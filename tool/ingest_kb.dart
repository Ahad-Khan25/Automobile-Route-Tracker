import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;

/// Knowledge Base Ingestion Tool (`dart run tool/ingest_kb.dart`).
///
/// Chunks all Markdown files in `knowledge/*.md` by heading (with overlap and
/// doc-title prefix), embeds each chunk with the Gemini Embedding API
/// (`outputDimensionality: 768`, `taskType: RETRIEVAL_DOCUMENT`), clears old
/// `kb_chunks` rows, and inserts the fresh vectors into Supabase.
///
/// Environment variables (read from environment ONLY; never committed):
/// - `SUPABASE_URL`
/// - `SUPABASE_SERVICE_ROLE_KEY`
/// - `GEMINI_API_KEY`
/// - Optional: `GEMINI_EMBEDDING_MODEL` (defaults to `gemini-embedding-001`)
class KbChunk {
  final String docTitle;
  final String heading;
  final String content;

  const KbChunk({
    required this.docTitle,
    required this.heading,
    required this.content,
  });
}

Future<void> main(List<String> args) async {
  final dryRun = args.contains('--dry-run');
  final kbDir = Directory('knowledge');
  if (!kbDir.existsSync()) {
    stderr.writeln('Error: knowledge/ directory not found.');
    exit(1);
  }

  final files = kbDir
      .listSync()
      .whereType<File>()
      .where((f) => f.path.toLowerCase().endsWith('.md'))
      .toList()
    ..sort((a, b) => a.path.compareTo(b.path));

  if (files.isEmpty) {
    stderr.writeln('Error: No .md files found in knowledge/.');
    exit(1);
  }

  final chunks = <KbChunk>[];
  for (final file in files) {
    final text = await file.readAsString();
    chunks.addAll(chunkMarkdownDocument(text, fallbackTitle: file.uri.pathSegments.last));
  }

  stdout.writeln(
    'Chunked ${files.length} Markdown files into ${chunks.length} KB chunks:',
  );
  for (final c in chunks) {
    stdout.writeln('  - [${c.docTitle}] ${c.heading} (${c.content.length} chars)');
  }

  final supabaseUrl = Platform.environment['SUPABASE_URL'] ?? '';
  final serviceRoleKey =
      Platform.environment['SUPABASE_SERVICE_ROLE_KEY'] ?? '';
  final geminiApiKey = Platform.environment['GEMINI_API_KEY'] ?? '';
  final embeddingModel =
      Platform.environment['GEMINI_EMBEDDING_MODEL'] ?? 'gemini-embedding-001';

  if (dryRun ||
      supabaseUrl.isEmpty ||
      serviceRoleKey.isEmpty ||
      geminiApiKey.isEmpty) {
    stdout.writeln(
      '\n[Info] Environment variables (SUPABASE_URL, SUPABASE_SERVICE_ROLE_KEY, GEMINI_API_KEY) '
      'are not all set or --dry-run was passed. Chunking verified successfully (${chunks.length} chunks ready).',
    );
    return;
  }

  final client = http.Client();
  try {
    // 1. Clear old rows in kb_chunks
    final deleteUri = Uri.parse(
      '$supabaseUrl/rest/v1/kb_chunks?id=not.is.null',
    );
    final delRes = await client.delete(
      deleteUri,
      headers: <String, String>{
        'apikey': serviceRoleKey,
        'Authorization': 'Bearer $serviceRoleKey',
      },
    );
    if (delRes.statusCode >= 300) {
      stderr.writeln(
        'Warning clearing kb_chunks: HTTP ${delRes.statusCode} ${delRes.body}',
      );
    }

    // 2. Embed and insert each chunk
    final rowsToInsert = <Map<String, dynamic>>[];
    for (int i = 0; i < chunks.length; i++) {
      final chunk = chunks[i];
      stdout.writeln(
        'Embedding (${i + 1}/${chunks.length}): [${chunk.docTitle}] ${chunk.heading}...',
      );
      final vector = await _embedChunk(
        client: client,
        apiKey: geminiApiKey,
        model: embeddingModel,
        title: chunk.docTitle,
        text: chunk.content,
      );
      rowsToInsert.add(<String, dynamic>{
        'doc_title': chunk.docTitle,
        'heading': chunk.heading,
        'content': chunk.content,
        'embedding': vector,
      });
    }

    final insertUri = Uri.parse('$supabaseUrl/rest/v1/kb_chunks');
    final insRes = await client.post(
      insertUri,
      headers: <String, String>{
        'apikey': serviceRoleKey,
        'Authorization': 'Bearer $serviceRoleKey',
        'Content-Type': 'application/json',
        'Prefer': 'return=minimal',
      },
      body: jsonEncode(rowsToInsert),
    );

    if (insRes.statusCode >= 200 && insRes.statusCode < 300) {
      stdout.writeln(
        'Successfully ingested ${rowsToInsert.length} chunks into kb_chunks!',
      );
    } else {
      stderr.writeln(
        'Failed to insert kb_chunks: HTTP ${insRes.statusCode} ${insRes.body}',
      );
      exit(1);
    }
  } finally {
    client.close();
  }
}

List<KbChunk> chunkMarkdownDocument(
  String markdown, {
  required String fallbackTitle,
}) {
  final lines = markdown.split(RegExp(r'\r?\n'));
  String docTitle = fallbackTitle;
  String currentHeading = 'Overview';
  final buffer = StringBuffer();
  final rawSections = <({String heading, String body})>[];

  for (final line in lines) {
    if (line.startsWith('# ')) {
      docTitle = line.substring(2).trim();
    } else if (line.startsWith('## ')) {
      if (buffer.toString().trim().isNotEmpty) {
        rawSections.add((
          heading: currentHeading,
          body: buffer.toString().trim(),
        ));
        buffer.clear();
      }
      currentHeading = line.substring(3).trim();
    } else {
      buffer.writeln(line);
    }
  }

  if (buffer.toString().trim().isNotEmpty) {
    rawSections.add((
      heading: currentHeading,
      body: buffer.toString().trim(),
    ));
  }

  final chunks = <KbChunk>[];
  String prevTail = '';
  for (final sec in rawSections) {
    final overlapPrefix = prevTail.isNotEmpty ? 'Context: $prevTail\n\n' : '';
    final fullText =
        'Document: $docTitle\nSection: ${sec.heading}\n\n$overlapPrefix${sec.body}';
    chunks.add(
      KbChunk(
        docTitle: docTitle,
        heading: sec.heading,
        content: fullText,
      ),
    );
    // Keep a short 120-char overlap tail for the next section
    final cleanBody = sec.body.replaceAll(RegExp(r'\s+'), ' ').trim();
    prevTail = cleanBody.length > 120
        ? cleanBody.substring(cleanBody.length - 120)
        : cleanBody;
  }

  return chunks;
}

Future<List<double>> _embedChunk({
  required http.Client client,
  required String apiKey,
  required String model,
  required String title,
  required String text,
}) async {
  final cleanModel = model.startsWith('models/') ? model : 'models/$model';
  final uri = Uri.parse(
    'https://generativelanguage.googleapis.com/v1beta/$cleanModel:embedContent?key=$apiKey',
  );

  final res = await client.post(
    uri,
    headers: const <String, String>{'Content-Type': 'application/json'},
    body: jsonEncode(<String, dynamic>{
      'model': cleanModel,
      'taskType': 'RETRIEVAL_DOCUMENT',
      'title': title,
      'outputDimensionality': 768,
      'content': <String, dynamic>{
        'parts': <Map<String, dynamic>>[
          <String, dynamic>{'text': text},
        ],
      },
    }),
  );

  if (res.statusCode < 200 || res.statusCode >= 300) {
    throw Exception('Gemini embedContent failed (${res.statusCode}): ${res.body}');
  }

  final decoded = jsonDecode(res.body) as Map<String, dynamic>;
  final embedding = decoded['embedding'] as Map<String, dynamic>?;
  final values = embedding?['values'] as List?;
  if (values == null || values.length != 768) {
    throw Exception(
      'Expected 768-d embedding vector, got ${values?.length}',
    );
  }
  return values.map((v) => (v as num).toDouble()).toList();
}
