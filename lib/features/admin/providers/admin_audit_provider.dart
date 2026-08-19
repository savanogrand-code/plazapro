import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class AdminAuditLogItem {
  final String id;
  final String adminName;
  final String action;
  final String target;
  final String category; // 'Verification', 'User', 'Content', 'Broadcast'
  final DateTime timestamp;

  const AdminAuditLogItem({
    required this.id,
    required this.adminName,
    required this.action,
    required this.target,
    required this.category,
    required this.timestamp,
  });

  factory AdminAuditLogItem.fromJson(Map<String, dynamic> json) {
    return AdminAuditLogItem(
      id: json['id'] as String? ?? '',
      adminName: json['admin_name'] as String? ?? 'Admin',
      action: json['action'] as String? ?? '',
      target: json['target'] as String? ?? '',
      category: json['category'] as String? ?? 'General',
      timestamp: json['created_at'] != null
          ? DateTime.tryParse(json['created_at'] as String) ?? DateTime.now()
          : DateTime.now(),
    );
  }

  IconData get icon {
    switch (category) {
      case 'Verification':
        return Icons.verified_user_rounded;
      case 'User':
        return Icons.manage_accounts_rounded;
      case 'Content':
        return Icons.delete_outline_rounded;
      case 'Broadcast':
        return Icons.campaign_rounded;
      default:
        return Icons.history_rounded;
    }
  }

  Color get color {
    switch (category) {
      case 'Verification':
        return Colors.green;
      case 'User':
        return Colors.purple;
      case 'Content':
        return Colors.redAccent;
      case 'Broadcast':
        return Colors.indigo;
      default:
        return Colors.blue;
    }
  }
}

class AdminAuditNotifier extends StateNotifier<List<AdminAuditLogItem>> {
  final SupabaseClient _supabase;
  AdminAuditNotifier(this._supabase) : super([]) {
    fetchLogs();
  }

  Future<void> fetchLogs() async {
    try {
      final res = await _supabase
          .from('admin_audit_logs')
          .select()
          .order('created_at', ascending: false)
          .limit(100);
      state = (res as List).map((json) => AdminAuditLogItem.fromJson(json)).toList();
    } catch (_) {}
  }

  Future<void> recordAction({
    required String adminName,
    required String action,
    required String target,
    required String category,
  }) async {
    try {
      final user = _supabase.auth.currentUser;
      final res = await _supabase.from('admin_audit_logs').insert({
        'admin_id': user?.id,
        'admin_name': adminName,
        'action': action,
        'target': target,
        'category': category,
      }).select().single();

      final log = AdminAuditLogItem.fromJson(res);
      state = [log, ...state];
    } catch (_) {
      final newLog = AdminAuditLogItem(
        id: 'log-${DateTime.now().millisecondsSinceEpoch}',
        adminName: adminName,
        action: action,
        target: target,
        category: category,
        timestamp: DateTime.now(),
      );
      state = [newLog, ...state];
    }
  }
}

final adminAuditLogProvider =
    StateNotifierProvider<AdminAuditNotifier, List<AdminAuditLogItem>>((ref) {
  return AdminAuditNotifier(Supabase.instance.client);
});
