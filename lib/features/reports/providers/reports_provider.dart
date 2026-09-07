import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../auth/providers/auth_provider.dart';

final reportsRepositoryProvider = Provider<ReportsRepository>((ref) {
  return ReportsRepository(Supabase.instance.client);
});

class ReportsRepository {
  final SupabaseClient _client;
  ReportsRepository(this._client);

  Future<void> submitReport({
    required String reporterId,
    required String listingId,
    required String listingType,
    required String reason,
    String? description,
  }) async {
    await _client.from('reports').insert({
      'reporter_id': reporterId,
      'target_id': listingId,
      'target_type': listingType,
      'listing_id': listingId,
      'listing_type': listingType,
      'reason': reason,
      if (description != null && description.isNotEmpty)
        'description': description,
    });
  }
}

class SubmitReportController extends StateNotifier<AsyncValue<void>> {
  final ReportsRepository _repo;
  final Ref _ref;

  SubmitReportController(this._repo, this._ref)
    : super(const AsyncValue.data(null));

  Future<bool> submit(
    String listingId,
    String listingType,
    String reason,
    String? description,
  ) async {
    state = const AsyncValue.loading();
    final user = _ref.read(authUserProvider).value;
    if (user == null) {
      state = AsyncValue.error('Not authenticated', StackTrace.current);
      return false;
    }

    try {
      await _repo.submitReport(
        reporterId: user.id,
        listingId: listingId,
        listingType: listingType,
        reason: reason,
        description: description,
      );
      state = const AsyncValue.data(null);
      return true;
    } catch (e, st) {
      state = AsyncValue.error(e, st);
      return false;
    }
  }
}

final submitReportControllerProvider =
    StateNotifierProvider<SubmitReportController, AsyncValue<void>>((ref) {
      return SubmitReportController(ref.watch(reportsRepositoryProvider), ref);
    });
