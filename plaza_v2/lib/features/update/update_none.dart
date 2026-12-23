import 'update.dart';

// The web app is always the newest one.
Future<AppUpdate?> check() async => null;
Future<String> download(AppUpdate u, void Function(double done) progress) => throw UnsupportedError('Android only');
Future<void> install(String path) => throw UnsupportedError('Android only');
