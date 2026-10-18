class PaystackInitializeResult {
  final bool isSuccess;
  final String? authorizationUrl;
  final String? accessCode;
  final String? reference;
  final String? message;

  PaystackInitializeResult({
    required this.isSuccess,
    this.authorizationUrl,
    this.accessCode,
    this.reference,
    this.message,
  });
}

class PaystackVerifyResult {
  final bool isSuccess;
  final String status;
  final String reference;
  final String? channel;
  final int? amount;
  final Map<String, dynamic>? ticket;
  final Map<String, dynamic>? listing;
  final String? message;

  PaystackVerifyResult({
    required this.isSuccess,
    required this.status,
    required this.reference,
    this.channel,
    this.amount,
    this.ticket,
    this.listing,
    this.message,
  });
}

class PaymentRecord {
  final String id;
  final String userId;
  final String reference;
  final int amount;
  final String purpose;
  final Map<String, dynamic> metadata;
  final String status;
  final String? channel;
  final DateTime? paidAt;
  final DateTime createdAt;

  PaymentRecord({
    required this.id,
    required this.userId,
    required this.reference,
    required this.amount,
    required this.purpose,
    required this.metadata,
    required this.status,
    this.channel,
    this.paidAt,
    required this.createdAt,
  });

  factory PaymentRecord.fromJson(Map<String, dynamic> json) {
    return PaymentRecord(
      id: json['id'] as String? ?? '',
      userId: json['user_id'] as String? ?? '',
      reference: json['reference'] as String? ?? '',
      amount: (json['amount'] as num?)?.toInt() ?? 0,
      purpose: json['purpose'] as String? ?? 'general',
      metadata: (json['metadata'] as Map<String, dynamic>?) ?? {},
      status: json['status'] as String? ?? 'pending',
      channel: json['channel'] as String?,
      paidAt: json['paid_at'] != null ? DateTime.tryParse(json['paid_at'].toString()) : null,
      createdAt: json['created_at'] != null
          ? DateTime.tryParse(json['created_at'].toString()) ?? DateTime.now()
          : DateTime.now(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'user_id': userId,
      'reference': reference,
      'amount': amount,
      'purpose': purpose,
      'metadata': metadata,
      'status': status,
      if (channel != null) 'channel': channel,
      if (paidAt != null) 'paid_at': paidAt?.toIso8601String(),
      'created_at': createdAt.toIso8601String(),
    };
  }
}
