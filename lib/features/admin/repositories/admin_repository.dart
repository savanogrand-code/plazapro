import 'package:supabase_flutter/supabase_flutter.dart';
import '../../auth/models/user_profile.dart';
import '../../verification/repositories/verification_repository.dart' show VerificationRepository;
import '../providers/admin_campus_provider.dart' show CampusScope;

/// KYC rows keyed by user id. user_kyc has no foreign key to profiles, so it
/// cannot be embedded in a profiles query.
Future<Map<String, Map<String, dynamic>>> fetchKycByUser(
  SupabaseClient client,
  List<Map<String, dynamic>> profiles, {
  String columns = '*',
}) async {
  if (profiles.isEmpty) return {};
  final rows = await client
      .from('user_kyc')
      .select(columns)
      .inFilter('user_id', [for (final p in profiles) p['id'] as String]);
  return {for (final r in rows) r['user_id'] as String: r};
}

class AdminRepository {
  final SupabaseClient _supabase;

  AdminRepository(this._supabase);

  // ── Stats — Optimized using Postgres COUNT aggregations ───────────────────────
  Future<Map<String, int>> getDashboardStats({String? campusId}) async {
    try {
      final results = await Future.wait([
        _supabase
            .from('profiles')
            .count(CountOption.exact)
            .inCampus(campusId)
            .eq('verification_status', 'pending'),
        getPendingReports(campusId: campusId).then((r) => r.length),
        _supabase
            .from('profiles')
            .count(CountOption.exact)
            .inCampus(campusId),
        _supabase
            .from('listings')
            .count(CountOption.exact)
            .inCampus(campusId),
        _supabase
            .from('marketplace_listings')
            .count(CountOption.exact)
            .inCampus(campusId),
        _supabase
            .from('profiles')
            .count(CountOption.exact)
            .inCampus(campusId)
            .eq('is_verified', true),
        _supabase
            .from('transactions')
            .count(CountOption.exact)
            .inCampus(campusId),
      ]);

      return {
        'pending_verifications': results[0],
        'open_reports': results[1],
        'total_users': results[2],
        'total_listings': results[3] + results[4],
        'verified_users': results[5],
        'total_transactions': results[6],
      };
    } catch (_) {
      return {
        'pending_verifications': 0,
        'open_reports': 0,
        'total_users': 0,
        'total_listings': 0,
        'verified_users': 0,
        'total_transactions': 0,
      };
    }
  }

  // ── Verification Counts for Tab Badges ─────────────────────────────────────────
  Future<Map<String, int>> getVerificationCounts({String? campusId}) async {
    try {
      var pendingQuery = _supabase.from('profiles').count(CountOption.exact).eq('verification_status', 'pending');
      var verifiedQuery = _supabase.from('profiles').count(CountOption.exact).or('verification_status.eq.verified,verification_status.eq.approved,is_verified.eq.true');
      var rejectedQuery = _supabase.from('profiles').count(CountOption.exact).eq('verification_status', 'rejected');
      var totalQuery = _supabase.from('profiles').count(CountOption.exact);

      if (campusId != null) {
        pendingQuery = pendingQuery.eq('campus_id', campusId);
        verifiedQuery = verifiedQuery.eq('campus_id', campusId);
        rejectedQuery = rejectedQuery.eq('campus_id', campusId);
        totalQuery = totalQuery.eq('campus_id', campusId);
      }

      final results = await Future.wait([
        pendingQuery,
        verifiedQuery,
        rejectedQuery,
        totalQuery,
      ]);

      return {
        'pending': results[0],
        'verified': results[1],
        'rejected': results[2],
        'total': results[3],
      };
    } catch (_) {
      return {
        'pending': 0,
        'verified': 0,
        'rejected': 0,
        'total': 0,
      };
    }
  }

  // ── Comprehensive Verification Directory Query ────────────────────────────────
  Future<List<UserProfile>> getVerifications({
    String status = 'pending', // 'pending', 'verified', 'rejected', 'all'
    String role = 'all',       // 'all', 'student', 'landlord', 'vendor', 'admin'
    String? campusId,
    String search = '',
    int limit = 50,
    int offset = 0,
  }) async {
    var query = _supabase
        .rpc<List<Map<String, dynamic>>>('admin_profiles');

    // Status filter
    if (status == 'pending') {
      query = query.eq('verification_status', 'pending');
    } else if (status == 'verified') {
      query = query.or('verification_status.eq.verified,verification_status.eq.approved,is_verified.eq.true');
    } else if (status == 'rejected') {
      query = query.eq('verification_status', 'rejected');
    }

    // Role filter
    if (role != 'all') {
      if (role == 'student') {
        query = query.eq('role', 'student');
      } else if (role == 'landlord' || role == 'vendor') {
        query = query.or('role.eq.landlord,role.eq.vendor');
      } else {
        query = query.eq('role', role);
      }
    }

    // Campus filter
    if (campusId != null) {
      query = query.eq('campus_id', campusId);
    }

    // Search query (name, email, matric number, department)
    if (search.trim().isNotEmpty) {
      final term = search.trim();
      query = query.or('full_name.ilike.%$term%,email.ilike.%$term%,matric_number.ilike.%$term%,department.ilike.%$term%');
    }

    final response = await query
        .order('created_at', ascending: false)
        .range(offset, offset + limit - 1);

    final rows = List<Map<String, dynamic>>.from(response);
    final kycByUser = await fetchKycByUser(_supabase, rows);
    return rows.map((raw) {
      final json = Map<String, dynamic>.from(raw)..['user_kyc'] = kycByUser[raw['id']];
      final dynamic rawKyc = json['user_kyc'];
      final Map<String, dynamic>? kyc = rawKyc is Map
          ? Map<String, dynamic>.from(rawKyc)
          : (rawKyc is List && rawKyc.isNotEmpty && rawKyc.first is Map
              ? Map<String, dynamic>.from(rawKyc.first as Map)
              : null);
      if (kyc != null) {
        json['student_id_url'] = kyc['student_id_url'] ?? json['student_id_url'];
        json['selfie_with_id_url'] = kyc['selfie_with_id_url'] ?? json['selfie_with_id_url'];
        json['matric_number'] = kyc['matric_number'] ?? json['matric_number'];
        json['nin_url'] = kyc['nin_url'] ?? json['nin_url'];
        json['property_doc_url'] = kyc['property_doc_url'] ?? json['property_doc_url'];
        json['rejection_reason'] = kyc['rejection_reason'] ?? json['rejection_reason'];
      }
      return UserProfile.fromJson(json);
    }).toList();
  }

  // ── Backward-compatible pending query ─────────────────────────────────────────
  Future<List<UserProfile>> getPendingVerifications() async {
    return getVerifications(status: 'pending');
  }

  // ── ID checks ─────────────────────────────────────────────────────────────────
  /// The documents as they are now, plus what the reviewer should know. `review` is null
  /// until plaza_v2/supabase/kyc_rules.sql is applied.
  Future<({Map<String, dynamic>? kyc, Map<String, dynamic>? review})> getKycForReview(String userId) async {
    final kyc = await _supabase.from('user_kyc').select().eq('user_id', userId).maybeSingle();
    Map<String, dynamic>? review;
    try {
      review = await _supabase.rpc('admin_kyc_review', params: {'target_user_id': userId}) as Map<String, dynamic>?;
    } on PostgrestException catch (e) {
      if (e.code != 'PGRST202') rethrow; // the function isn't there yet
    }
    return (kyc: kyc, review: review);
  }

  /// The database makes the whole decision or none of it. [seenSubmittedAt] stops an approval
  /// if the person sent new documents after they were opened.
  Future<void> updateVerificationStatus(
    String userId,
    String status, {
    String? reason,
    String? seenSubmittedAt,
  }) =>
      _supabase.rpc('admin_set_kyc_status', params: {
        'target_user_id': userId,
        'new_status': status,
        'reason': ?reason,
        'seen_submitted_at': ?seenSubmittedAt,
      });

  /// Deletes every ID photo a person uploaded. The decision stays, and so does any file a
  /// study paper uses (MCB 412's picture was uploaded to the ID folder).
  Future<void> deleteKycDocuments(String userId) async {
    final bucket = _supabase.storage.from('verification-docs');
    final files = await bucket.list(path: userId, searchOptions: const SearchOptions(limit: 1000));
    final papers = await _supabase.from('academic_materials').select('file_url').like('file_url', '%verification-docs/$userId/%');
    final used = {for (final p in papers) VerificationRepository.extractFilePath(p['file_url'] as String)};
    final photos = [for (final f in files) '$userId/${f.name}'].where((f) => !used.contains(f)).toList();
    if (photos.isNotEmpty) await bucket.remove(photos);
    await _supabase.rpc('admin_kyc_documents_deleted', params: {'target_user_id': userId});
  }

  // ── Revoke Verification ───────────────────────────────────────────────────────
  Future<void> revokeVerification(String userId, String reason) async {
    await updateVerificationStatus(userId, 'rejected', reason: reason);

    // Remove badge from user_achievements if present
    try {
      await _supabase
          .from('user_achievements')
          .delete()
          .eq('user_id', userId)
          .or('badge_id.eq.verified_student,badge_id.eq.verified_vendor');
    } catch (_) {}
  }

  // ── Reports ───────────────────────────────────────────────────────────────────
  /// A report belongs to the campus of the person who sent it. Reports have no
  /// foreign key to profiles, so the reporters are fetched separately.
  Future<List<Map<String, dynamic>>> getPendingReports({String? campusId}) async {
    final reports = await _supabase.from('reports').select().eq('status', 'pending').order('created_at', ascending: false);
    final ids = {for (final r in reports) ?(r['reporter_id'] as String?)};
    if (ids.isEmpty) return campusId == null ? reports : [];
    final people = await _supabase.from('profiles').select('id, full_name, role, campus_id').inFilter('id', ids.toList());
    final byId = {for (final p in people) p['id']: p};
    return [
      for (final r in reports)
        if (campusId == null || byId[r['reporter_id']]?['campus_id'] == campusId) {...r, 'profiles': byId[r['reporter_id']]},
    ];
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
