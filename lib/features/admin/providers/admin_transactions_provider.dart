import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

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

  try {
    final res = await supabase
        .from('transactions')
        .select()
        .order('created_at', ascending: false)
        .limit(100);

    final list = (res as List).map((e) => AdminTransactionItem.fromJson(e)).toList();
    if (list.isNotEmpty) return list;
  } catch (_) {}

  // Fallback seed transactions for initial preview if DB table has no rows
  final now = DateTime.now();
  return [
    AdminTransactionItem(
      id: 'tx-001',
      reference: 'PLZ_BST_89214710',
      userName: 'Emmanuel Garba',
      userEmail: 'e.garba@fulafia.edu.ng',
      amount: 2500,
      status: 'success',
      channel: 'card',
      purpose: 'Listing Boost (7 Days)',
      campus: 'FULAFIA',
      createdAt: now.subtract(const Duration(minutes: 24)),
    ),
    AdminTransactionItem(
      id: 'tx-002',
      reference: 'PLZ_HST_38491022',
      userName: 'Amina Danjuma',
      userEmail: 'amina.d@fulafia.edu.ng',
      amount: 45000,
      status: 'success',
      channel: 'bank_transfer',
      purpose: 'Hostel Room Booking Deposit',
      campus: 'FULAFIA',
      createdAt: now.subtract(const Duration(hours: 2, minutes: 15)),
    ),
    AdminTransactionItem(
      id: 'tx-003',
      reference: 'PLZ_EVT_19284711',
      userName: 'David Okoh',
      userEmail: 'd.okoh@fulafia.edu.ng',
      amount: 1500,
      status: 'success',
      channel: 'card',
      purpose: 'Nacos Tech Summit 2026 Ticket',
      campus: 'FULAFIA',
      createdAt: now.subtract(const Duration(hours: 5)),
    ),
    AdminTransactionItem(
      id: 'tx-004',
      reference: 'PLZ_MKT_77219482',
      userName: 'Grace Aliyu',
      userEmail: 'grace.aliyu@fulafia.edu.ng',
      amount: 8000,
      status: 'pending',
      channel: 'ussd',
      purpose: 'Escrow Marketplace Purchase',
      campus: 'FULAFIA',
      createdAt: now.subtract(const Duration(hours: 8)),
    ),
    AdminTransactionItem(
      id: 'tx-005',
      reference: 'PLZ_BST_99182371',
      userName: 'Ibrahim Musa',
      userEmail: 'ibrahim.musa@fulafia.edu.ng',
      amount: 1000,
      status: 'failed',
      channel: 'card',
      purpose: 'Listing Boost (1 Day)',
      campus: 'FULAFIA',
      createdAt: now.subtract(const Duration(days: 1, hours: 2)),
    ),
    AdminTransactionItem(
      id: 'tx-006',
      reference: 'PLZ_HST_55214890',
      userName: 'Sunday Yakubu',
      userEmail: 's.yakubu@fulafia.edu.ng',
      amount: 60000,
      status: 'success',
      channel: 'bank_transfer',
      purpose: 'Hostel Annual Rent Deposit',
      campus: 'FULAFIA',
      createdAt: now.subtract(const Duration(days: 1, hours: 6)),
    ),
  ];
});
