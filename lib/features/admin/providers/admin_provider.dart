import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../repositories/admin_repository.dart';
import 'admin_campus_provider.dart';
import '../../auth/models/user_profile.dart';

final adminRepositoryProvider = Provider<AdminRepository>((ref) {
  return AdminRepository(Supabase.instance.client);
});

final adminStatsProvider = FutureProvider.autoDispose<Map<String, int>>((
  ref,
) async {
  final repository = ref.watch(adminRepositoryProvider);
  return await repository.getDashboardStats(campusId: ref.watch(adminCampusProvider));
});

/// Filter parameters for Admin KYC Verifications Queue & History
class AdminVerificationsFilter {
  final String status;   // 'pending', 'verified', 'rejected', 'all'
  final String role;     // 'all', 'student', 'landlord', 'vendor', 'admin'
  final String search;
  final int page;
  final int pageSize;

  const AdminVerificationsFilter({
    this.status = 'pending',
    this.role = 'all',
    this.search = '',
    this.page = 0,
    this.pageSize = 50,
  });

  AdminVerificationsFilter copyWith({
    String? status,
    String? role,
    String? search,
    int? page,
    int? pageSize,
  }) {
    return AdminVerificationsFilter(
      status: status ?? this.status,
      role: role ?? this.role,
      search: search ?? this.search,
      page: page ?? this.page,
      pageSize: pageSize ?? this.pageSize,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AdminVerificationsFilter &&
          runtimeType == other.runtimeType &&
          status == other.status &&
          role == other.role &&
          search == other.search &&
          page == other.page &&
          pageSize == other.pageSize;

  @override
  int get hashCode =>
      status.hashCode ^
      role.hashCode ^
      search.hashCode ^
      page.hashCode ^
      pageSize.hashCode;
}

final adminVerificationsFilterProvider =
    StateProvider.autoDispose<AdminVerificationsFilter>((ref) {
  return const AdminVerificationsFilter();
});

final adminVerificationsCountsProvider =
    FutureProvider.autoDispose<Map<String, int>>((ref) async {
  final repository = ref.watch(adminRepositoryProvider);
  return await repository.getVerificationCounts(campusId: ref.watch(adminCampusProvider));
});

final adminVerificationsListProvider =
    FutureProvider.autoDispose<List<UserProfile>>((ref) async {
  final repository = ref.watch(adminRepositoryProvider);
  final filter = ref.watch(adminVerificationsFilterProvider);

  return await repository.getVerifications(
    status: filter.status,
    role: filter.role,
    campusId: ref.watch(adminCampusProvider),
    search: filter.search,
    limit: filter.pageSize,
    offset: filter.page * filter.pageSize,
  );
});

// Backward-compatible pending queue provider
final pendingVerificationsProvider =
    FutureProvider.autoDispose<List<UserProfile>>((ref) async {
  final repository = ref.watch(adminRepositoryProvider);
  return await repository.getPendingVerifications();
});

final pendingReportsProvider =
    FutureProvider.autoDispose<List<Map<String, dynamic>>>((ref) async {
  final repository = ref.watch(adminRepositoryProvider);
  return await repository.getPendingReports(campusId: ref.watch(adminCampusProvider));
});
