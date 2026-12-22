import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../academics/models/academic_material.dart';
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
