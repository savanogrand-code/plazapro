import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;

import 'update.dart';

const _phone = MethodChannel('plaza/update');
const _newest = String.fromEnvironment('UPDATE_INFO', defaultValue: 'https://plazapro.shop/landing/app-version.json');

late String _folder;

Future<AppUpdate?> check() async {
  if (!Platform.isAndroid) return null;
  try {
    final me = (await _phone.invokeMapMethod<String, dynamic>('info'))!;
    _folder = me['folder'] as String;
    final r = await http.get(Uri.parse('$_newest?t=${DateTime.now().millisecondsSinceEpoch}')).timeout(const Duration(seconds: 12));
    if (r.statusCode != 200) return null;
    final update = updateFor(jsonDecode(utf8.decode(r.bodyBytes)), package: me['package'] as String, code: me['code'] as int, abis: (me['abis'] as List).cast<String>());
    if (update == null) await _clear();
    return update;
  } catch (_) {
    return null;
  }
}

Future<void> _clear() async {
  final d = Directory(_folder);
  if (await d.exists()) await d.delete(recursive: true);
}

Future<bool> _right(File f, AppUpdate u) async => await f.exists() && await f.length() == u.size && (await sha256.bind(f.openRead()).first).toString() == u.sha256;

Future<String> download(AppUpdate u, void Function(double done) progress) async {
  final file = File('$_folder/${u.file}');
  if (await _right(file, u)) return file.path;
  await _clear();
  await file.parent.create(recursive: true);
  final client = http.Client();
  final out = file.openWrite();
  try {
    final r = await client.send(http.Request('GET', u.url)).timeout(const Duration(seconds: 20));
    if (r.statusCode != 200) throw HttpException('${r.statusCode}');
    var got = 0;
    await for (final part in r.stream.timeout(const Duration(seconds: 30))) {
      got += part.length;
      if (got > u.size) throw const FormatException('too big');
      out.add(part);
      progress(got / u.size);
    }
  } finally {
    await out.close();
    client.close();
  }
  if (!await _right(file, u)) {
    await _clear();
    throw const FormatException('not our file');
  }
  return file.path;
}

Future<void> install(String path) => _phone.invokeMethod('install', path);
