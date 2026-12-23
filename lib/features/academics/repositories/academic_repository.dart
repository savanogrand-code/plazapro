import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/academic_material.dart';
import '../utils/exam_text.dart';
import '../../../core/services/plaza_cache_service.dart';

final academicRepositoryProvider = Provider<AcademicRepository>((ref) {
  try {
    return AcademicRepository(Supabase.instance.client);
  } catch (_) {
    return AcademicRepository();
  }
});

class AcademicRepository {
  final SupabaseClient? _client;
  static const String bucketName = 'academic-docs';

  AcademicRepository([this._client]);

  SupabaseClient get _safeClient {
    if (_client == null) {
      throw StateError('Supabase is not initialized');
    }
    return _client;
  }

  Future<AcademicMaterial?> getMaterialById(String id) async {
    if (_client == null) {
      return await PlazaCacheService.get(
        'academic_material_$id',
        parser: (json) => AcademicMaterial.fromJson(json as Map<String, dynamic>),
      );
    }
    try {
      final res = await _client.from('academic_materials').select().eq('id', id).maybeSingle();
      if (res != null) {
        unawaited(PlazaCacheService.set('academic_material_$id', res, ttl: const Duration(hours: 2)));
        return AcademicMaterial.fromJson(res);
      }
      return null;
    } catch (_) {
      final cached = await PlazaCacheService.get(
        'academic_material_$id',
        parser: (json) => AcademicMaterial.fromJson(json as Map<String, dynamic>),
      );
      if (cached != null) return cached;
      return null;
    }
  }

  Future<List<AcademicMaterial>> getMaterials({
    String? campusId,
    String? faculty,
    String? department,
    String? level,
    StudyMaterialType? materialType,
    String? searchQuery,
    bool includeCrossCampusGeneralCourses = true,
    int limit = 30,
  }) async {
    final cacheKey = 'academic_materials_${campusId ?? "fulafia"}';
    if (_client == null) {
      final cached = await PlazaCacheService.getList(
        cacheKey,
        itemParser: (json) => AcademicMaterial.fromJson(json),
      );
      return cached ?? [];
    }
    try {
      var query = _client.from('academic_materials').select();
      if (campusId != null && campusId.isNotEmpty && campusId != 'all') {
        if (includeCrossCampusGeneralCourses) {
          query = query.or('campus_id.eq.$campusId,course_code.ilike.GST%,faculty.ilike.General%');
        } else {
          query = query.eq('campus_id', campusId);
        }
      }
      if (level != null && level != 'All') {
        query = query.eq('level', level);
      }
      if (faculty != null && faculty != 'All') {
        query = query.eq('faculty', faculty);
      }
      if (materialType != null) {
        query = query.eq('material_type', materialType.name);
      }

      final response = await query.order('download_count', ascending: false).limit(limit);
      if ((faculty == null || faculty == 'All') && (searchQuery == null || searchQuery.isEmpty)) {
        unawaited(PlazaCacheService.set(cacheKey, response, ttl: const Duration(hours: 2)));
      }
      final list = (response as List<dynamic>)
          .map((json) => AcademicMaterial.fromJson(json as Map<String, dynamic>))
          .toList();

      return list;
    } catch (_) {
      final cached = await PlazaCacheService.getList(
        cacheKey,
        itemParser: (json) => AcademicMaterial.fromJson(json),
      );
      if (cached != null && cached.isNotEmpty) return cached;
      return [];
    }
  }

  Future<void> upvoteMaterial(String id) async {
    try {
      if (_client != null) {
        await _client.rpc('increment_material_upvotes', params: {'material_id': id});
      }
    } catch (_) {}
  }

  Future<void> incrementDownload(String id) async {
    try {
      if (_client != null) {
        await _client.rpc('increment_material_downloads', params: {'material_id': id});
      }
    } catch (_) {}
  }

  static const _bucketName = bucketName;

  Future<String> uploadDocumentFile(String userId, String fileName, Uint8List bytes) async {
    if (_client == null) throw StateError('Supabase is not initialized');
    final client = _client;
    final cleanFileName = fileName.replaceAll(RegExp(r'[^a-zA-Z0-9._-]'), '_');
    final storagePath = '$userId/${DateTime.now().millisecondsSinceEpoch}_$cleanFileName';

    try {
      await client.storage
          .from(_bucketName)
          .uploadBinary(
            storagePath,
            bytes,
            fileOptions: const FileOptions(
              cacheControl: '3600',
              upsert: true,
              contentType: 'application/pdf',
            ),
          );

      return client.storage.from(_bucketName).getPublicUrl(storagePath);
    } catch (_) {
      // Fallback to public marketplace-photos if academic-docs bucket is not yet initialized
      await client.storage
          .from('marketplace-photos')
          .uploadBinary(
            storagePath,
            bytes,
            fileOptions: const FileOptions(cacheControl: '3600', upsert: true),
          );

      return client.storage.from('marketplace-photos').getPublicUrl(storagePath);
    }
  }

  Future<Map<String, dynamic>> processAcademicMaterial({
    required String fileName,
    required Uint8List fileBytes,
    required String fileType,
    required String uploaderName,
    String? uploaderId,
    String campusId = 'fulafia',
    List<Uint8List> extraPages = const [],
    bool allowDuplicate = false,

    /// Read the photos even though they are blurry.
    bool useBlurry = false,

    /// Stamp the photos without typing them out, when the AI doesn't answer.
    bool photoOnly = false,

    /// The questions as a person corrected them. The paper is then made from these, without the AI.
    String? paperText,
    Map<String, String>? details,
    List<PaperDrawing> drawings = const [],
  }) async {
    const maxPdfBytes = 25 * 1024 * 1024; // 25 MB limit to protect memory on mobile
    if (extraPages.fold(fileBytes.length, (n, p) => n + p.length) > maxPdfBytes) {
      throw Exception('Academic document exceeds the 25MB limit. Please compress or optimize the PDF.');
    }

    final client = _safeClient;
    final base64String = base64Encode(fileBytes);

    try {
      final res = await client.functions.invoke(
        'process-academic-material',
        body: {
          'fileName': fileName,
          'fileBase64': base64String,
          'fileType': fileType,
          'uploaderName': uploaderName,
          'uploaderId': uploaderId,
          'campusId': campusId,
          if (extraPages.isNotEmpty) 'extraPages': [for (final p in extraPages) base64Encode(p)],
          if (allowDuplicate) 'allowDuplicate': true,
          if (useBlurry) 'useBlurry': true,
          if (photoOnly) 'photoOnly': true,
          'typeOut': true, // this app lets people check the typed questions before publishing
          if (paperText != null) ...{'paperText': paperText, 'details': details ?? const {}, 'drawings': [for (final d in drawings) d.toJson()]},
        },
      );

      final data = res.data is Map ? (res.data as Map<String, dynamic>) : <String, dynamic>{};
      return data;
    } catch (e) {
      rethrow;
    }
  }

  Future<AcademicMaterial?> uploadMaterial(Map<String, dynamic> data) async {
    final client = _safeClient;
    try {
      final res = await client.from('academic_materials').insert(data).select().single();
      final uploaderId = client.auth.currentUser?.id;
      if (uploaderId != null) {
        try {
          await client.from('user_achievements').upsert({
            'user_id': uploaderId,
            'badge_id': 'study_rep',
          }, onConflict: 'user_id, badge_id');
        } catch (_) {}
      }
      return AcademicMaterial.fromJson(res);
    } catch (e) {
      rethrow;
    }
  }

  Future<String> solveQuestion({
    required String courseCode,
    required String courseTitle,
    required String question,
    String mode = 'step-by-step',
    String campusId = 'fulafia',
  }) async {
    try {
      final client = _safeClient;
      final res = await client.functions.invoke(
        'process-academic-material',
        body: {
          'action': 'solve-question',
          'courseCode': courseCode,
          'courseTitle': courseTitle,
          'question': question,
          'mode': mode,
          'campusId': campusId,
        },
      );

      final data = res.data is Map ? (res.data as Map<String, dynamic>) : <String, dynamic>{};
      return data['explanation'] as String? ?? 'No explanation generated. Please try again.';
    } catch (e) {
      return 'Could not retrieve AI solution at this time: $e';
    }
  }
}
