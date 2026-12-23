import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../academics/models/academic_material.dart';
import '../../academics/repositories/academic_repository.dart';
import '../../academics/utils/exam_text.dart';
import 'admin_campus_provider.dart';

final adminAcademicsListProvider = FutureProvider.autoDispose<List<AcademicMaterial>>((ref) async {
  final rows = await Supabase.instance.client
      .from('academic_materials')
      .select()
      .inCampus(ref.watch(adminCampusProvider))
      .order('created_at', ascending: false);
  return rows.map(AcademicMaterial.fromJson).toList();
});

class AdminAcademicsController extends StateNotifier<AsyncValue<void>> {
  final Ref ref;
  AdminAcademicsController(this.ref) : super(const AsyncValue.data(null));

  List<String> _photosOf(AcademicMaterial m) => [for (final p in m.paper?['photos'] as List? ?? const []) '$p'];

  /// The original photos, which only admins can open.
  Future<List<Uint8List>> originalPhotos(AcademicMaterial m) =>
      Future.wait([for (final p in _photosOf(m)) Supabase.instance.client.storage.from('paper-photos').download(p)]);

  /// Approved papers for the same course, session and type.
  Future<int> othersLike(AcademicMaterial m) async {
    final rows = await Supabase.instance.client
        .from('academic_materials')
        .select('id')
        .eq('campus_id', m.campusId)
        .eq('course_code', m.courseCode)
        .eq('session_year', m.sessionYear)
        .eq('material_type', m.materialType.name)
        .eq('is_verified', true)
        .neq('id', m.id);
    return rows.length;
  }

  /// Makes the clean paper from exactly what the admin checked, then shows it to students.
  Future<void> approveTyped(AcademicMaterial m, List<Uint8List> photos, String text, List<PaperDrawing> drawings) async {
    final made = await ref.read(academicRepositoryProvider).processAcademicMaterial(
          fileName: '${m.courseCode}.jpg',
          fileBytes: photos.first,
          fileType: 'image/jpeg',
          uploaderName: m.uploaderName,
          campusId: m.campusId,
          extraPages: photos.skip(1).toList(),
          allowDuplicate: true,
          paperText: text,
          drawings: drawings,
          details: {
            'courseCode': m.courseCode,
            'courseTitle': m.courseTitle,
            'faculty': m.faculty,
            'department': m.department,
            'level': m.level,
            'sessionYear': m.sessionYear,
            'semester': m.semester,
            'materialType': m.materialType.name,
          },
        );
    if (made['success'] != true) throw made['error'] as String? ?? "The clean paper couldn't be made.";
    await Supabase.instance.client.from('academic_materials').update({
      'file_url': made['processedFileUrl'],
      'file_format': 'PDF',
      'file_size': made['fileSize'],
      'file_hash': made['fileHash'],
      'content_text': (made['extractedMetadata'] as Map?)?['transcribedQuestions'] ?? made['paperText'],
      if (made['paper'] != null) 'paper': made['paper'],
      'has_watermark': true,
      'is_verified': true,
    }).eq('id', m.id);
    ref.invalidate(adminAcademicsListProvider);
  }

  /// The original photos go with the paper, unless another paper uses the same ones.
  Future<bool> deleteMaterial(AcademicMaterial m) async {
    try {
      final client = Supabase.instance.client;
      await client.from('academic_materials').delete().eq('id', m.id);
      try {
        final photos = _photosOf(m);
        if (photos.isNotEmpty && (await client.from('academic_materials').select('id').contains('paper', {'photos': photos})).isEmpty) {
          await client.storage.from('paper-photos').remove(photos);
        }
      } catch (_) {} // the paper is gone; a leftover private photo is harmless
      ref.invalidate(adminAcademicsListProvider);
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<bool> toggleVerifyMaterial(String id, bool currentStatus) async {
    try {
      await Supabase.instance.client.from('academic_materials').update({
        'is_verified': !currentStatus,
      }).eq('id', id);
      ref.invalidate(adminAcademicsListProvider);
      return true;
    } catch (_) {
      return false;
    }
  }
}

final adminAcademicsControllerProvider =
    StateNotifierProvider<AdminAcademicsController, AsyncValue<void>>((ref) {
  return AdminAcademicsController(ref);
});
