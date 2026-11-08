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

  /// Downloads and caches a document file locally for offline reading using chunked streaming
  static Future<String?> downloadAndCacheDocument(String materialId, String fileUrl) async {
    if (kIsWeb || fileUrl.isEmpty) return null;

    final client = http.Client();
    try {
      final uri = Uri.parse(fileUrl);
      final request = http.Request('GET', uri);
      final streamedResponse = await client.send(request).timeout(const Duration(seconds: 45));

      if (streamedResponse.statusCode == 200) {
        final dir = await _cacheDirectory;
        if (dir == null) return null;
        final file = File('${dir.path}/$materialId.pdf');
        final sink = file.openWrite();
        await streamedResponse.stream.pipe(sink);
        return file.path;
      }
    } catch (e) {
      debugPrint('Error downloading and caching document $materialId: $e');
    } finally {
      client.close();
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

  /// Calculates total size of cached offline documents in bytes
  static Future<int> getTotalDocumentCacheSizeBytes() async {
    if (kIsWeb) return 0;
    try {
      final dir = await _cacheDirectory;
      if (dir == null || !await dir.exists()) return 0;
      int total = 0;
      await for (final entity in dir.list(recursive: false)) {
        if (entity is File) {
          total += await entity.length();
        }
      }
      return total;
    } catch (e) {
      debugPrint('Error calculating document cache size: $e');
      return 0;
    }
  }

  /// Clears all cached study documents to free up device space
  static Future<int> clearAllCachedDocuments() async {
    if (kIsWeb) return 0;
    try {
      final dir = await _cacheDirectory;
      if (dir == null || !await dir.exists()) return 0;
      int count = 0;
      await for (final entity in dir.list(recursive: false)) {
        if (entity is File) {
          await entity.delete();
          count++;
        }
      }
      return count;
    } catch (e) {
      debugPrint('Error clearing all cached documents: $e');
      return 0;
    }
  }
}
