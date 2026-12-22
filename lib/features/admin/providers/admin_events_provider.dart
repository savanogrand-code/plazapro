import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../events/models/event_model.dart';
import '../../events/repositories/event_repository.dart';
import 'admin_campus_provider.dart';

final adminEventsListProvider = FutureProvider.autoDispose<List<CampusEvent>>((ref) async {
  final repo = ref.watch(eventRepositoryProvider);
  return repo.getEvents(campusId: ref.watch(adminCampusProvider), limit: 200);
});

class AdminEventsController extends StateNotifier<AsyncValue<void>> {
  final Ref ref;
  AdminEventsController(this.ref) : super(const AsyncValue.data(null));

  Future<bool> deleteEvent(String id) async {
    try {
      await Supabase.instance.client.from('campus_events').delete().eq('id', id);
      ref.invalidate(adminEventsListProvider);
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<bool> toggleVerifyEvent(String id, bool isCurrentlyVerified) async {
    try {
      // In Supabase, if is_verified column exists
      await Supabase.instance.client.from('campus_events').update({
        'is_verified': !isCurrentlyVerified,
      }).eq('id', id);
      ref.invalidate(adminEventsListProvider);
      return true;
    } catch (_) {
      return false;
    }
  }
}

final adminEventsControllerProvider =
    StateNotifierProvider<AdminEventsController, AsyncValue<void>>((ref) {
  return AdminEventsController(ref);
});
