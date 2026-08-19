import 'package:supabase_flutter/supabase_flutter.dart';
import '../../auth/models/user_profile.dart';

class AdminRepository {
  final SupabaseClient _supabase;

  AdminRepository(this._supabase);

  // Stats
  Future<Map<String, int>> getDashboardStats() async {
    final pendingVerifications = await _supabase
        .from('profiles')
        .select('id')
        .eq('verification_status', 'pending');

    final openReports = await _supabase
        .from('reports')
        .select('id')
        .eq('status', 'pending');

    final totalUsers = await _supabase.from('profiles').select('id');

    final housingListings = await _supabase.from('listings').select('id');
    
    int marketListingsCount = 0;
    try {
      final marketListings = await _supabase.from('marketplace_listings').select('id');
      marketListingsCount = marketListings.length;
    } catch (_) {}

    return {
      'pending_verifications': pendingVerifications.length,
      'open_reports': openReports.length,
      'total_users': totalUsers.length,
      'total_listings': housingListings.length + marketListingsCount,
    };
  }

  // Verifications
  Future<List<UserProfile>> getPendingVerifications() async {
    final response = await _supabase
        .from('profiles')
        .select()
        .eq('verification_status', 'pending')
        .order('created_at', ascending: false);

    return response.map((json) => UserProfile.fromJson(json)).toList();
  }

  Future<void> updateVerificationStatus(
    String userId,
    String status, {
    String? reason,
  }) async {
    final updates = {
      'verification_status': status,
      if (status == 'verified') 'is_verified': true,
      if (status == 'verified') 'verified_at': DateTime.now().toIso8601String(),
      if (status == 'rejected') 'rejection_reason': reason,
      if (status == 'rejected') 'is_verified': false,
    };

    await _supabase.from('profiles').update(updates).eq('id', userId);
  }

  // Reports
  Future<List<Map<String, dynamic>>> getPendingReports() async {
    final response = await _supabase
        .from('reports')
        .select('*, profiles:reporter_id (full_name, role)')
        .eq('status', 'pending')
        .order('created_at', ascending: false);

    return response;
  }

  Future<void> updateReportStatus(String reportId, String status) async {
    await _supabase
        .from('reports')
        .update({'status': status})
        .eq('id', reportId);
  }

  Future<void> deactivateReportedTarget(String targetId, String targetType) async {
    try {
      if (targetType == 'housing') {
        await _supabase.from('listings').update({'status': 'rejected'}).eq('id', targetId);
      } else if (targetType == 'marketplace') {
        await _supabase.from('marketplace_listings').update({'status': 'rejected'}).eq('id', targetId);
      } else if (targetType == 'user') {
        await _supabase.from('profiles').update({'is_suspended': true}).eq('id', targetId);
      }
    } catch (_) {}
  }
}
