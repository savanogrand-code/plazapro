import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../academics/models/academic_material.dart';
import '../../academics/repositories/academic_repository.dart';

final adminAcademicsListProvider = FutureProvider.autoDispose<List<AcademicMaterial>>((ref) async {
  try {
    final res = await Supabase.instance.client
        .from('academic_materials')
        .select()
        .order('created_at', ascending: false);
    return (res as List<dynamic>)
        .map((j) => AcademicMaterial.fromJson(j as Map<String, dynamic>))
        .toList();
  } catch (_) {
    final repo = ref.watch(academicRepositoryProvider);
    return repo.getMaterials();
  }
});

class AdminAcademicsController extends StateNotifier<AsyncValue<void>> {
  final Ref ref;
  AdminAcademicsController(this.ref) : super(const AsyncValue.data(null));

  Future<bool> deleteMaterial(String id) async {
    try {
      await Supabase.instance.client.from('academic_materials').delete().eq('id', id);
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
