import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../roommates/models/roommate_model.dart';
import '../../roommates/repositories/roommate_repository.dart';
import 'admin_campus_provider.dart';

final adminRoommatesListProvider = FutureProvider.autoDispose<List<RoommateRequest>>((ref) async {
  final repo = ref.watch(roommateRepositoryProvider);
  return repo.getRoommateRequests(campusId: ref.watch(adminCampusProvider), limit: 200);
});

class AdminRoommatesController extends StateNotifier<AsyncValue<void>> {
  final Ref ref;
  AdminRoommatesController(this.ref) : super(const AsyncValue.data(null));

  Future<bool> deleteRequest(String id) async {
    try {
      await Supabase.instance.client.from('roommate_requests').delete().eq('id', id);
      ref.invalidate(adminRoommatesListProvider);
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<bool> toggleRequestStatus(String id, String currentStatus) async {
    try {
      final newStatus = currentStatus == 'open' ? 'closed' : 'open';
      await Supabase.instance.client.from('roommate_requests').update({
        'status': newStatus,
      }).eq('id', id);
      ref.invalidate(adminRoommatesListProvider);
      return true;
    } catch (_) {
      return false;
    }
  }
}

final adminRoommatesControllerProvider =
    StateNotifierProvider<AdminRoommatesController, AsyncValue<void>>((ref) {
  return AdminRoommatesController(ref);
});
