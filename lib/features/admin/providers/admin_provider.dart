import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../repositories/admin_repository.dart';
import '../../auth/models/user_profile.dart';

final adminRepositoryProvider = Provider<AdminRepository>((ref) {
  return AdminRepository(Supabase.instance.client);
});

final adminStatsProvider = FutureProvider.autoDispose<Map<String, int>>((
  ref,
) async {
  final repository = ref.watch(adminRepositoryProvider);
  return await repository.getDashboardStats();
});

final pendingVerificationsProvider =
    FutureProvider.autoDispose<List<UserProfile>>((ref) async {
      final repository = ref.watch(adminRepositoryProvider);
      return await repository.getPendingVerifications();
    });

final pendingReportsProvider =
    FutureProvider.autoDispose<List<Map<String, dynamic>>>((ref) async {
      final repository = ref.watch(adminRepositoryProvider);
      return await repository.getPendingReports();
    });
