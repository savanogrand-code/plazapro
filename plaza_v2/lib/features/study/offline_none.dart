import 'dart:typed_data';

/// Browsers have no place to keep papers.
const canSaveOffline = false;
Future<void> savePaper(Map<String, dynamic> row, Uint8List? pdf) async {}
Future<void> removePaper(String id) async {}
Future<List<Map<String, dynamic>>> savedPapers() async => const [];
Future<Uint8List?> savedPdf(String id) async => null;
