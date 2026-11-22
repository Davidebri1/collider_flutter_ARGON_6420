import 'dart:convert';

/// Web-safe local document processor that extracts structure, word counts, CSV
/// dimensions, and JSON keys when inspecting files in FilesScreen & Search.
class EmpiricalDocumentProcessor {
  static Map<String, dynamic> ingestContent({
    required String filename,
    required String rawContent,
  }) {
    final ext = filename.contains('.') ? filename.split('.').last.toLowerCase() : 'txt';
    switch (ext) {
      case 'json':
        try {
          final parsed = jsonDecode(rawContent);
          return {
            'format': 'JSON',
            'status': 'Verified',
            'summary': parsed is Map
                ? 'JSON object (${parsed.keys.length} keys): ${parsed.keys.take(6).join(", ")}'
                : 'JSON array (${parsed is List ? parsed.length : 1} entries)',
          };
        } catch (_) {
          return {
            'format': 'JSON',
            'status': 'Text',
            'summary': rawContent.substring(0, rawContent.length.clamp(0, 220)),
          };
        }
      case 'csv':
        final lines = const LineSplitter().convert(rawContent);
        final headers = lines.isNotEmpty ? lines.first.split(',') : <String>[];
        return {
          'format': 'CSV',
          'status': 'Verified',
          'summary': '${lines.length} rows × ${headers.length} columns (${headers.take(4).join(", ")})',
        };
      default:
        final words = rawContent.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).length;
        return {
          'format': ext.toUpperCase(),
          'status': 'Verified',
          'summary': '$words words — ${rawContent.replaceAll(RegExp(r'\s+'), ' ').trim().substring(0, rawContent.trim().length.clamp(0, 180))}',
        };
    }
  }
}
