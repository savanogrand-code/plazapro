import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/campus_model.dart';

final campusRepositoryProvider = Provider<CampusRepository>((ref) {
  try {
    return CampusRepository(Supabase.instance.client);
  } catch (_) {
    return CampusRepository(null);
  }
});

class CampusRepository {
  final SupabaseClient? _client;

  CampusRepository([this._client]);

  /// Fetch all active campuses from Supabase, with automatic fallback
  Future<List<CampusModel>> getActiveCampuses() async {
    if (_client == null) {
      return CampusModel.defaultCampuses;
    }

    try {
      final res = await _client
          .from('campuses')
          .select()
          .eq('is_active', true)
          .order('name', ascending: true);

      final list = (res as List).map((json) => CampusModel.fromJson(json)).toList();
      if (list.isEmpty) {
        return CampusModel.defaultCampuses;
      }
      return list;
    } catch (e) {
      debugPrint('Error fetching campuses from Supabase, using defaults: $e');
      return CampusModel.defaultCampuses;
    }
  }

  /// Get specific campus by its slug ID
  Future<CampusModel> getCampusById(String id) async {
    if (_client == null) {
      return CampusModel.defaultCampuses.firstWhere(
        (c) => c.id == id,
        orElse: () => CampusModel.fulafia,
      );
    }

    try {
      final res = await _client
          .from('campuses')
          .select()
          .eq('id', id)
          .maybeSingle();

      if (res != null) {
        return CampusModel.fromJson(res);
      }
    } catch (e) {
      debugPrint('Error looking up campus $id: $e');
    }

    return CampusModel.defaultCampuses.firstWhere(
      (c) => c.id == id,
      orElse: () => CampusModel.fulafia,
    );
  }

  /// Submits a request for a new campus to be onboarded to Plaza
  Future<bool> submitCampusRequest({
    required String campusName,
    String? state,
    String? studentEmail,
    String? notes,
    String? userId,
  }) async {
    if (_client == null) {
      debugPrint('Mock campus request submitted for $campusName');
      return true;
    }

    try {
      await _client.from('campus_requests').insert({
        'campus_name': campusName,
        'state': state,
        'student_email': studentEmail,
        'notes': notes,
        'user_id': userId,
        'status': 'pending',
      });
      return true;
    } catch (e) {
      debugPrint('Error submitting campus request: $e');
      return false;
    }
  }
}
