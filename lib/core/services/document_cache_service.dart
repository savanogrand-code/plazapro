import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

class DocumentCacheService {
  static const String _subDirectory = 'plaza_academic_cache';

  /// Gets the directory where study materials are cached offline
  static Future<Directory?> get _cacheDirectory async {
    if (kIsWeb) return null;
    final docsDir = await getApplicationDocumentsDirectory();
    final cacheDir = Directory('${docsDir.path}/$_subDirectory');
    if (!await cacheDir.exists()) {
      await cacheDir.create(recursive: true);
    }
    return cacheDir;
  }

  /// Returns the cached file path if it exists locally, or null
  static Future<String?> getCachedFilePath(String materialId) async {
    if (kIsWeb) return null;
    try {
      final dir = await _cacheDirectory;
      if (dir == null) return null;
      final file = File('${dir.path}/$materialId.pdf');
      if (await file.exists() && (await file.length()) > 0) {
        return file.path;
      }
    } catch (e) {
      debugPrint('Error checking document cache: $e');
    }
    return null;
  }

  /// Checks whether a study material is cached offline
  static Future<bool> isDocumentCached(String materialId) async {
    if (kIsWeb) return false;
    final path = await getCachedFilePath(materialId);
    return path != null;
  }

  /// Downloads and caches a document file locally for offline reading
  static Future<String?> downloadAndCacheDocument(String materialId, String fileUrl) async {
    if (kIsWeb || fileUrl.isEmpty) return null;

    try {
      final uri = Uri.parse(fileUrl);
      final response = await http.get(uri).timeout(const Duration(seconds: 25));

      if (response.statusCode == 200 && response.bodyBytes.isNotEmpty) {
        final dir = await _cacheDirectory;
        if (dir == null) return null;
        final file = File('${dir.path}/$materialId.pdf');
        await file.writeAsBytes(response.bodyBytes);
        return file.path;
      }
    } catch (e) {
      debugPrint('Error downloading and caching document $materialId: $e');
    }
    return null;
  }

  /// Deletes a cached document to free storage
  static Future<bool> removeCachedDocument(String materialId) async {
    if (kIsWeb) return false;
    try {
      final dir = await _cacheDirectory;
      if (dir == null) return false;
      final file = File('${dir.path}/$materialId.pdf');
      if (await file.exists()) {
        await file.delete();
        return true;
      }
    } catch (e) {
      debugPrint('Error removing cached document $materialId: $e');
    }
    return false;
  }
}
