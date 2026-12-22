import 'package:flutter_test/flutter_test.dart';
import 'package:plaza/core/config/env.dart';
import 'package:plaza/core/data/models/models.dart';
import 'package:plaza/core/utils/chat_content.dart';

ChatContent read(String text, {String? media}) =>
    ChatContent.of(Message(id: 'm', conversationId: 'c', senderId: 's', content: text, mediaUrl: media, createdAt: DateTime(2026)));

void main() {
  const id = '11111111-2222-4333-8444-555555555555';
  test('offers and meet-ups', () {
    expect((read('[OFFER:15000]') as ChatOffer).amount, '₦15,000');
    expect((read('[OFFER:₦15,000]') as ChatOffer).amount, '₦15,000');
    expect((read('[OFFER:15k last]') as ChatOffer).amount, '15k last');
    expect((read('[MEETUP:Main Library Gate]') as ChatMeetUp).place, 'Main Library Gate');
  });
  test('enquiries, with photos moved from the old server', () {
    final h = read('[INQUIRY:housing|$id|Self con|₦220000/yearly|https://old.supabase.co/storage/v1/object/public/listing-photos/a.jpg]') as ChatEnquiry;
    expect([h.route, h.title, h.price, h.photo], ['/housing/$id', 'Self con', '₦220,000 / yr', '${Env.supabaseUrl}/storage/v1/object/public/listing-photos/a.jpg']);
    final m = read('[INQUIRY:marketplace|$id|Fan | standing|₦9000|]') as ChatEnquiry;
    expect([m.route, m.title, m.price, m.photo], ['/market/$id', 'Fan | standing', '₦9,000', null]);
    expect(read('[INQUIRY:housing|../settings|x|₦1|y]'), isA<ChatText>());
  });
  test('pictures open only from places Plaza uses', () {
    expect((read('[MEDIA:https://res.cloudinary.com/a/image/upload/b.jpg]') as ChatPicture).url, isNotNull);
    expect((read('x', media: 'https://api.plazapro.shop/storage/v1/object/public/chat-media/$id/1.jpg') as ChatPicture).path, '$id/1.jpg');
    for (final bad in ['https://evil.example/a.jpg', 'http://res.cloudinary.com/a.jpg', 'https://evil.supabase.co/functions/v1/track', 'javascript:x']) {
      final p = read('[MEDIA:$bad]') as ChatPicture;
      expect([p.path, p.url], [null, null], reason: bad);
    }
  });
  test('ordinary text stays as it is, without the safety code', () {
    expect((read('See [OFFER:5] here') as ChatText).text, 'See [OFFER:5] here');
    final t = read('[SAFETY_FLAG] Send to my bank') as ChatText;
    expect([t.text, t.careful], ['Send to my bank', true]);
  });
  test('chat list wording, even when cut short', () {
    expect(messagePreview('[INQUIRY:housing|1111'), 'Asked about a listing');
    expect(messagePreview('[OFFER:15000]'), 'Offer');
    expect(messagePreview('[SAFETY_FLAG] Send to my bank'), 'Send to my bank');
  });
}
