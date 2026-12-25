import 'package:flutter_test/flutter_test.dart';
import 'package:plaza/core/data/models/models.dart';
import 'package:plaza/features/shop/my_shop_screen.dart';
import 'package:plaza/features/shop/whatsapp.dart';

void main() {
  test('a shop name from what people type', () {
    expect(linkFrom("Jef's Gadgets & More"), 'jefs-gadgets-more');
    expect(linkFrom('  --Ada  '), 'ada');
    expect(linkFrom('Ọlá Fashion'), 'ola-fashion');
    expect(linkFrom('E\u0323\u0301niolá'), 'eniola'); // the marks typed on their own
    expect(linkFrom('a very long shop name that goes on'), 'a-very-long-shop-name-that-goe');
    expect(linkFrom('!!!'), '');
  });

  test('the message says where they saw it', () {
    final fan = MarketItem.fromJson({'id': 'x1', 'seller_id': 's', 'title': ' Fan ', 'price': 18000, 'created_at': '2026-12-25T10:00:00Z'});
    expect(whatsAppHello('Ada Obi', fan), 'Hi Ada, I saw "Fan" for ₦18,000 on Plaza. Is it still available?\nhttps://go.plazapro.shop/market/x1');
    expect(whatsAppHello(null, null), startsWith('Hi, I found you on Plaza.'));
  });
}
