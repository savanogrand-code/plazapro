/// Someone's price for what a chat is about. The amount and state come from the server, never from the message.
class Offer {
  Offer.fromJson(Map<String, dynamic> j)
      : id = j['id'] as String,
        buyerId = j['buyer_id'] as String,
        sellerId = j['seller_id'] as String,
        listingId = j['listing_id'] as String,
        messageId = j['message_id'] as String?,
        amount = (num.tryParse('${j['amount']}') ?? 0).toInt(),
        status = j['status'] as String? ?? 'pending';

  final String id, buyerId, sellerId, listingId, status;
  final String? messageId;
  final int amount;

  bool get waiting => status == 'pending';
  bool get agreed => const {'accepted', 'seller_confirmed', 'buyer_confirmed', 'completed'}.contains(status);
}

/// Whether I shared my number in this chat, and theirs if they shared it.
typedef ChatNumbers = ({bool mine, String? theirs});
