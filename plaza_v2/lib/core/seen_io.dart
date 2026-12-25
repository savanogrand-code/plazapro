import 'dart:io';
import 'package:path_provider/path_provider.dart';

Directory? _folder;

/// In the phone's cache: only this app can read it, it is never backed up, and Android may empty it.
Future<void> open() async {
  try {
    final d = await Directory('${(await getApplicationCacheDirectory()).path}/seen').create(recursive: true);
    final old = DateTime.now().subtract(const Duration(days: 30));
    await for (final f in d.list()) {
      if (f is File && (await f.lastModified()).isBefore(old)) await f.delete();
    }
    _folder = d;
  } catch (_) {} // without it, pages wait for the server as before
}

/// For tests.
void useFolder(Directory? d) => _folder = d;

File _file(Directory d, String name) => File('${d.path}/${name.replaceAll(RegExp(r'[^A-Za-z0-9._-]'), '_')}');

String? read(String name) {
  final d = _folder;
  if (d == null) return null;
  try {
    final f = _file(d, name);
    return f.existsSync() ? f.readAsStringSync() : null;
  } catch (_) {
    return null;
  }
}

/// Under another name first, so a half-written file is never read.
void write(String name, String text) {
  final d = _folder;
  if (d == null) return;
  try {
    final f = _file(d, name);
    (File('${f.path}~')..writeAsStringSync(text)).renameSync(f.path);
  } catch (_) {} // phone full
}

void forget(String start) {
  final d = _folder;
  if (d == null) return;
  try {
    for (final f in d.listSync()) {
      if (f.path.substring(d.path.length + 1).startsWith(start)) f.deleteSync();
    }
  } catch (_) {}
}
