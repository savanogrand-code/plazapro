import 'dart:typed_data';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/academic_material.dart';

final academicRepositoryProvider = Provider<AcademicRepository>((ref) {
  return AcademicRepository(Supabase.instance.client);
});

class AcademicRepository {
  final SupabaseClient _client;

  AcademicRepository(this._client);

  Future<AcademicMaterial?> getMaterialById(String id) async {
    try {
      final res = await _client.from('academic_materials').select().eq('id', id).maybeSingle();
      if (res != null) return AcademicMaterial.fromJson(res);
      return null;
    } catch (_) {
      return null;
    }
  }

  Future<List<AcademicMaterial>> getMaterials({
    String? faculty,
    String? department,
    String? level,
    StudyMaterialType? materialType,
    String? searchQuery,
    int limit = 30,
  }) async {
    try {
      var query = _client.from('academic_materials').select();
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
      final list = (response as List<dynamic>)
          .map((json) => AcademicMaterial.fromJson(json as Map<String, dynamic>))
          .toList();

      return list;
    } catch (_) {
      return [];
    }
  }

  Future<void> upvoteMaterial(String id) async {
    try {
      await _client.rpc('increment_material_upvotes', params: {'material_id': id});
    } catch (_) {}
  }

  Future<void> incrementDownload(String id) async {
    try {
      await _client.rpc('increment_material_downloads', params: {'material_id': id});
    } catch (_) {}
  }

  Future<String> uploadDocumentFile(String userId, String fileName, Uint8List bytes) async {
    final cleanFileName = fileName.replaceAll(RegExp(r'[^a-zA-Z0-9._-]'), '_');
    final storagePath = '$userId/${DateTime.now().millisecondsSinceEpoch}_$cleanFileName';

    try {
      await _client.storage
          .from('marketplace-photos')
          .uploadBinary(
            storagePath,
            bytes,
            fileOptions: const FileOptions(cacheControl: '3600', upsert: true),
          );

      return _client.storage.from('marketplace-photos').getPublicUrl(storagePath);
    } catch (_) {
      await _client.storage
          .from('verification-docs')
          .uploadBinary(
            storagePath,
            bytes,
            fileOptions: const FileOptions(cacheControl: '3600', upsert: true),
          );

      return _client.storage.from('verification-docs').getPublicUrl(storagePath);
    }
  }

  Future<AcademicMaterial?> uploadMaterial(Map<String, dynamic> data) async {
    try {
      final res = await _client.from('academic_materials').insert(data).select().single();
      final uploaderId = _client.auth.currentUser?.id;
      if (uploaderId != null) {
        try {
          await _client.from('user_achievements').upsert({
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
}
