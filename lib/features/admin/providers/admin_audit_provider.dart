import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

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

final _demoAuditLogs = <AdminAuditLogItem>[
  AdminAuditLogItem(
    id: 'log-1',
    adminName: 'Chief Admin',
    action: 'Approved Student Verification',
    target: 'Emeka Okafor (Matric: 210103001)',
    category: 'Verification',
    timestamp: DateTime.now().subtract(const Duration(minutes: 24)),
  ),
  AdminAuditLogItem(
    id: 'log-2',
    adminName: 'Chief Admin',
    action: 'Published Campus Broadcast',
    target: '"Semester Revision Handouts Live"',
    category: 'Broadcast',
    timestamp: DateTime.now().subtract(const Duration(hours: 3)),
  ),
  AdminAuditLogItem(
    id: 'log-3',
    adminName: 'Moderator Alpha',
    action: 'Deactivated Spam Listing',
    target: 'Marketplace #8491 (Fake iPhone 15)',
    category: 'Content',
    timestamp: DateTime.now().subtract(const Duration(hours: 6)),
  ),
  AdminAuditLogItem(
    id: 'log-4',
    adminName: 'Chief Admin',
    action: 'Suspended User Account',
    target: 'User #4902 (Multiple fraud reports)',
    category: 'User',
    timestamp: DateTime.now().subtract(const Duration(days: 1)),
  ),
  AdminAuditLogItem(
    id: 'log-5',
    adminName: 'Chief Admin',
    action: 'Verified Past Question Material',
    target: 'MTH 101 Past Questions (2018-2023)',
    category: 'Verification',
    timestamp: DateTime.now().subtract(const Duration(days: 2)),
  ),
];

class AdminAuditNotifier extends StateNotifier<List<AdminAuditLogItem>> {
  AdminAuditNotifier() : super(_demoAuditLogs);

  void recordAction({
    required String adminName,
    required String action,
    required String target,
    required String category,
  }) {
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

final adminAuditLogProvider =
    StateNotifierProvider<AdminAuditNotifier, List<AdminAuditLogItem>>((ref) {
  return AdminAuditNotifier();
});
