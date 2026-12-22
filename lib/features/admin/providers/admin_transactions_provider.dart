import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'admin_campus_provider.dart';

class AdminTransactionItem {
  final String id;
  final String reference;
  final String userName;
  final String userEmail;
  final double amount;
  final String status; // 'success', 'pending', 'failed'
  final String channel; // 'card', 'bank_transfer', 'ussd'
  final String purpose;
  final String campus;
  final DateTime createdAt;

  const AdminTransactionItem({
    required this.id,
    required this.reference,
    required this.userName,
    required this.userEmail,
    required this.amount,
    required this.status,
    required this.channel,
    required this.purpose,
    required this.campus,
    required this.createdAt,
  });

  factory AdminTransactionItem.fromJson(Map<String, dynamic> json) {
    final meta = json['metadata'] is Map<String, dynamic> ? json['metadata'] as Map<String, dynamic> : <String, dynamic>{};
    return AdminTransactionItem(
      id: json['id']?.toString() ?? '',
      reference: json['reference']?.toString() ?? json['paystack_ref']?.toString() ?? 'REF-${DateTime.now().millisecondsSinceEpoch}',
      userName: json['buyer_name']?.toString() ?? json['user_name']?.toString() ?? json['customer_name']?.toString() ?? 'Campus Student',
      userEmail: meta['user_email']?.toString() ?? json['user_email']?.toString() ?? json['customer_email']?.toString() ?? 'student@fulafia.edu.ng',
      amount: (json['amount'] as num?)?.toDouble() ?? 0.0,
      status: json['status']?.toString().toLowerCase() ?? 'success',
      channel: json['channel']?.toString() ?? 'card',
      purpose: meta['purpose']?.toString() ?? json['type']?.toString() ?? json['purpose']?.toString() ?? 'Marketplace Listing Boost',
      campus: json['campus_id']?.toString().toUpperCase() ?? json['campus']?.toString() ?? 'FULAFIA',
      createdAt: json['created_at'] != null
          ? DateTime.tryParse(json['created_at'].toString()) ?? DateTime.now()
          : DateTime.now(),
    );
  }
}

final adminTransactionsProvider = FutureProvider.autoDispose<List<AdminTransactionItem>>((ref) async {
  final supabase = Supabase.instance.client;
  final campus = ref.watch(adminCampusProvider);

  try {
    final res = await supabase
        .from('transactions')
        .select()
        .inCampus(campus)
        .order('created_at', ascending: false)
        .limit(200);

    return (res as List).map((e) => AdminTransactionItem.fromJson(e)).toList();
  } catch (e) {
    debugPrint('Admin transactions fetch error: $e');
    return [];
  }
});
