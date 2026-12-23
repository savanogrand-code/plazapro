import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:path_provider/path_provider.dart';

const canSaveOffline = true;

Future<Directory> _folder() async => Directory('${(await getApplicationSupportDirectory()).path}/papers').create(recursive: true);
String _safe(String id) => id.replaceAll(RegExp(r'[^A-Za-z0-9-]'), '');

/// Written under another name first, so a half-saved paper never looks complete.
Future<void> _write(String path, List<int> bytes) async => (await File('$path.part').writeAsBytes(bytes, flush: true)).rename(path);

/// Keeps a paper on this phone. The details go last: without them the paper doesn't count as saved.
Future<void> savePaper(Map<String, dynamic> row, Uint8List? pdf) async {
  final base = '${(await _folder()).path}/${_safe('${row['id']}')}';
  if (pdf != null) await _write('$base.pdf', pdf);
  await _write('$base.json', utf8.encode(jsonEncode(row)));
}

Future<void> removePaper(String id) async {
  final base = '${(await _folder()).path}/${_safe(id)}';
  for (final f in [File('$base.json'), File('$base.pdf')]) {
    if (await f.exists()) await f.delete();
  }
}

Future<List<Map<String, dynamic>>> savedPapers() async {
  final out = <Map<String, dynamic>>[];
  await for (final f in (await _folder()).list()) {
    if (f is! File || !f.path.endsWith('.json')) continue;
    try {
      out.add(jsonDecode(await f.readAsString()) as Map<String, dynamic>);
    } catch (_) {} // unreadable: leave it out
  }
  return out..sort((a, b) => '${a['course_code']}'.compareTo('${b['course_code']}'));
}

Future<Uint8List?> savedPdf(String id) async {
  final f = File('${(await _folder()).path}/${_safe(id)}.pdf');
  return await f.exists() ? f.readAsBytes() : null;
}
