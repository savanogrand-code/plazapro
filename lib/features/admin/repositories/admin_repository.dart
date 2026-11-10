import 'package:supabase_flutter/supabase_flutter.dart';
import '../../auth/models/user_profile.dart';

class AdminRepository {
  final SupabaseClient _supabase;

  AdminRepository(this._supabase);

  // Stats — Optimized using Postgres COUNT aggregations
  Future<Map<String, int>> getDashboardStats() async {
    try {
      final results = await Future.wait([
        _supabase
            .from('profiles')
            .count(CountOption.exact)
            .eq('verification_status', 'pending'),
        _supabase
            .from('reports')
            .count(CountOption.exact)
            .eq('status', 'pending'),
        _supabase
            .from('profiles')
            .count(CountOption.exact),
        _supabase
            .from('listings')
            .count(CountOption.exact),
        _supabase
            .from('marketplace_listings')
            .count(CountOption.exact),
      ]);

      return {
        'pending_verifications': results[0],
        'open_reports': results[1],
        'total_users': results[2],
        'total_listings': results[3] + results[4],
      };
    } catch (_) {
      // Fallback
      return {
        'pending_verifications': 0,
        'open_reports': 0,
        'total_users': 0,
        'total_listings': 0,
      };
    }
  }

  // Verifications — Joins user_kyc isolated table for staff review
  Future<List<UserProfile>> getPendingVerifications() async {
    final response = await _supabase
        .from('profiles')
        .select('*, user_kyc(*)')
        .eq('verification_status', 'pending')
        .order('created_at', ascending: false);

    return (response as List).map((raw) {
      final json = Map<String, dynamic>.from(raw as Map);
      final kyc = json['user_kyc'] is Map ? (json['user_kyc'] as Map<String, dynamic>) : null;
      if (kyc != null) {
        json['student_id_url'] = kyc['student_id_url'];
        json['selfie_with_id_url'] = kyc['selfie_with_id_url'];
        json['matric_number'] = kyc['matric_number'];
        json['nin_url'] = kyc['nin_url'];
        json['property_doc_url'] = kyc['property_doc_url'];
      }
      return UserProfile.fromJson(json);
    }).toList();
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
