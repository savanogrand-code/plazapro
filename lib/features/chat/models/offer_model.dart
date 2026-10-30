class DealOffer {
  final String id;
  final String conversationId;
  final String listingId;
  final String listingType;
  final String buyerId;
  final String sellerId;
  final double amount;
  final double? counterAmount;
  final String status; // pending, accepted, declined, countered, seller_confirmed, buyer_confirmed, completed, cancelled
  final String? handoverCode;
  final DateTime? sellerConfirmedAt;
  final DateTime? buyerConfirmedAt;
  final DateTime createdAt;
  final DateTime updatedAt;

  DealOffer({
    required this.id,
    required this.conversationId,
    required this.listingId,
    this.listingType = 'marketplace',
    required this.buyerId,
    required this.sellerId,
    required this.amount,
    this.counterAmount,
    this.status = 'pending',
    this.handoverCode,
    this.sellerConfirmedAt,
    this.buyerConfirmedAt,
    required this.createdAt,
    required this.updatedAt,
  });

  bool get isPending => status == 'pending';
  bool get isAccepted => status == 'accepted';
  bool get isDeclined => status == 'declined';
  bool get isCountered => status == 'countered';
  bool get isSellerConfirmed => status == 'seller_confirmed';
  bool get isBuyerConfirmed => status == 'buyer_confirmed';
  bool get isCompleted => status == 'completed';
  bool get isCancelled => status == 'cancelled';

  double get effectiveAmount => counterAmount ?? amount;

  String get verifiedHandoverCode {
    if (handoverCode != null && handoverCode!.trim().isNotEmpty) {
      return handoverCode!.trim();
    }
    // Cross-platform deterministic 4-digit code (consistent across Dart VM & Web JS)
    int hash = 0;
    for (int i = 0; i < id.length; i++) {
      hash = (hash * 31 + id.codeUnitAt(i)) & 0x7FFFFFFF;
    }
    return (hash % 9000 + 1000).toString();
  }

  factory DealOffer.fromJson(Map<String, dynamic> json) {
    return DealOffer(
      id: json['id'] as String,
      conversationId: json['conversation_id'] as String,
      listingId: json['listing_id'] as String,
      listingType: json['listing_type'] as String? ?? 'marketplace',
      buyerId: json['buyer_id'] as String,
      sellerId: json['seller_id'] as String,
      amount: (json['amount'] as num).toDouble(),
      counterAmount: json['counter_amount'] != null ? (json['counter_amount'] as num).toDouble() : null,
      status: json['status'] as String? ?? 'pending',
      handoverCode: json['handover_code'] as String?,
      sellerConfirmedAt: json['seller_confirmed_at'] != null ? DateTime.parse(json['seller_confirmed_at'] as String) : null,
      buyerConfirmedAt: json['buyer_confirmed_at'] != null ? DateTime.parse(json['buyer_confirmed_at'] as String) : null,
      createdAt: DateTime.parse(json['created_at'] as String),
      updatedAt: DateTime.parse(json['updated_at'] as String),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'conversation_id': conversationId,
      'listing_id': listingId,
      'listing_type': listingType,
      'buyer_id': buyerId,
      'seller_id': sellerId,
      'amount': amount,
      'counter_amount': counterAmount,
      'status': status,
      if (handoverCode != null) 'handover_code': handoverCode,
      if (sellerConfirmedAt != null) 'seller_confirmed_at': sellerConfirmedAt!.toIso8601String(),
      if (buyerConfirmedAt != null) 'buyer_confirmed_at': buyerConfirmedAt!.toIso8601String(),
    };
  }
}
