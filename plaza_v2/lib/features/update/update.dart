import 'update_none.dart' if (dart.library.io) 'update_android.dart' as phone;

/// The newest Android app, as written in landing/app-version.json.
class AppUpdate {
  const AppUpdate({required this.version, required this.build, required this.notes, required this.file, required this.size, required this.sha256});
  final String version, file, sha256;
  final int build, size;
  final List<String> notes;

  /// Only our own storage, whatever the file says.
  Uri get url => Uri.parse('$_files$file');
  static const _files = String.fromEnvironment('UPDATE_FILES', defaultValue: 'https://api.plazapro.shop/storage/v1/object/public/apps/');
}

/// What this phone needs, or null: up to date, another app (Plaza test), no build for this phone, or a file that makes no sense.
AppUpdate? updateFor(Object? json, {required String package, required int code, required List<String> abis}) {
  try {
    final j = json as Map;
    final build = j['build'] as int;
    // Flutter adds 1000, 2000 or 4000 to the number for each kind of phone.
    if (j['package'] != package || build <= code % 1000) return null;
    final files = j['files'] as Map;
    for (final abi in abis) {
      final f = files[abi];
      if (f is! Map) continue;
      final name = f['name'] as String, sha = (f['sha256'] as String).toLowerCase(), size = f['size'] as int;
      if (!RegExp(r'^[A-Za-z0-9][A-Za-z0-9._-]*\.apk$').hasMatch(name) || !RegExp(r'^[0-9a-f]{64}$').hasMatch(sha) || size <= 0) return null;
      return AppUpdate(version: '${j['version']}', build: build, notes: [for (final n in (j['notes'] as List? ?? const [])) '$n'], file: name, size: size, sha256: sha);
    }
  } catch (_) {}
  return null;
}

/// Talks to the phone. Tests replace it.
class Updater {
  const Updater();

  /// Null when there is nothing to do or no connection: the app then just opens.
  Future<AppUpdate?> check() => phone.check();

  /// Downloads and checks the file. Done at once if it is already here.
  Future<String> download(AppUpdate u, void Function(double done) progress) => phone.download(u, progress);

  /// Opens Android's "Update this app?".
  Future<void> install(String path) => phone.install(path);
}
