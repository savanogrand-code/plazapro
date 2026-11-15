import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class DocumentCacheService {
  static const String _subDirectory = 'plaza_academic_cache';
  static const String _indexPrefsKey = 'plaza_offline_documents_index_v1';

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
  static Future<String?> downloadAndCacheDocument(
    String materialId,
    String fileUrl, {
    Map<String, dynamic>? metadata,
  }) async {
    if (kIsWeb || fileUrl.isEmpty) return null;

    final client = http.Client();
    try {
      final uri = Uri.parse(fileUrl);
      final request = http.Request('GET', uri);
      final streamedResponse = await client.send(request).timeout(const Duration(seconds: 45));

      if (streamedResponse.statusCode == 200) {
        final dir = await _cacheDirectory;
        if (dir == null) return null;
        final tempFile = File('${dir.path}/$materialId.pdf.tmp');
        final targetFile = File('${dir.path}/$materialId.pdf');
        final sink = tempFile.openWrite();
        await streamedResponse.stream.pipe(sink);

        if (await tempFile.exists() && (await tempFile.length()) > 0) {
          if (await targetFile.exists()) {
            await targetFile.delete();
          }
          await tempFile.rename(targetFile.path);
          if (metadata != null) {
            await _saveMetadataToIndex(materialId, metadata);
          }
          return targetFile.path;
        }
        return null;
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
      }
      await _removeFromIndex(materialId);
      return true;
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
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_indexPrefsKey);
      return count;
    } catch (e) {
      debugPrint('Error clearing all cached documents: $e');
      return 0;
    }
  }

  /// Returns list of all cached study materials with verified local file paths
  static Future<List<Map<String, dynamic>>> getCachedMaterialsIndex() async {
    if (kIsWeb) return [];
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_indexPrefsKey);
      if (raw == null || raw.isEmpty) return [];

      final list = (jsonDecode(raw) as List<dynamic>).cast<Map<String, dynamic>>();
      final validList = <Map<String, dynamic>>[];

      for (final item in list) {
        final id = item['id']?.toString() ?? '';
        if (id.isNotEmpty && await isDocumentCached(id)) {
          validList.add(item);
        }
      }

      // If any orphaned entries were pruned, persist clean index
      if (validList.length != list.length) {
        await prefs.setString(_indexPrefsKey, jsonEncode(validList));
      }

      return validList;
    } catch (e) {
      debugPrint('Error reading offline document index: $e');
      return [];
    }
  }

  static Future<void> _saveMetadataToIndex(String materialId, Map<String, dynamic> metadata) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_indexPrefsKey);
      final list = raw != null && raw.isNotEmpty
          ? (jsonDecode(raw) as List<dynamic>).cast<Map<String, dynamic>>()
          : <Map<String, dynamic>>[];

      list.removeWhere((item) => item['id']?.toString() == materialId);
      list.insert(0, metadata);
      await prefs.setString(_indexPrefsKey, jsonEncode(list));
    } catch (e) {
      debugPrint('Error saving offline document metadata: $e');
    }
  }

  static Future<void> _removeFromIndex(String materialId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_indexPrefsKey);
      if (raw == null || raw.isEmpty) return;

      final list = (jsonDecode(raw) as List<dynamic>).cast<Map<String, dynamic>>();
      list.removeWhere((item) => item['id']?.toString() == materialId);
      await prefs.setString(_indexPrefsKey, jsonEncode(list));
    } catch (e) {
      debugPrint('Error removing from offline index: $e');
    }
  }

  static String formatBytes(int bytes) {
    if (bytes <= 0) return '0 B';
    const suffixes = ['B', 'KB', 'MB', 'GB'];
    var i = 0;
    double size = bytes.toDouble();
    while (size >= 1024 && i < suffixes.length - 1) {
      size /= 1024;
      i++;
    }
    return '${size.toStringAsFixed(1)} ${suffixes[i]}';
  }
}
