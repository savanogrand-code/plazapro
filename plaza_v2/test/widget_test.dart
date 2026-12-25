import 'package:flutter_test/flutter_test.dart';
import 'package:plaza/core/utils/format.dart';
import 'package:plaza/core/utils/image_url.dart';
import 'package:plaza/core/data/models/models.dart';
import 'package:plaza/core/data/models/social.dart';
import 'package:plaza/features/auth/welcome_showcase.dart';

MarketItem _item(String title, {String category = 'fashion', String status = 'active', List<String> photos = const ['https://x/y.jpg']}) =>
    MarketItem.fromJson({
      'id': title, 'seller_id': 's', 'title': title, 'price': 15000, 'category': category,
      'condition': 'new', 'status': status, 'photos': photos, 'created_at': '2026-11-20T00:00:00Z',
    });

void main() {
  test('welcome photos skip intimate wear, sold items and items without a photo', () {
    final tiles = buildShowcase([
      _item('Matching Undies'),
      _item('Hoodie'),
      _item('Old shoes', status: 'sold'),
      _item('No photo', photos: []),
      _item('Dead photo', photos: ['https://old.supabase.co/storage/x.jpg']),
    ]);
    expect(tiles.length, 4);
    expect(tiles[1].map((s) => s.label), ['Clothes and shoes', '₦15,000 · Hoodie']);
  });

  test('naira formatting', () {
    expect(naira(150000), '₦150,000');
  });
  test('rent period labels', () {
    expect(rentPeriodLabel('yearly'), '/ yr');
    expect(rentPeriodLabel('session'), '/ session');
  });
  test('titleCase', () => expect(titleCase('self_contained'), 'Self Contained'));

  group('optimizedImageUrl', () {
    const cdn = 'https://res.cloudinary.com/drjomxmbv/image/upload/v1797523295/plaza/marketplace/abc.jpg';
    test('adds auto format/quality and a stepped width', () {
      expect(optimizedImageUrl(cdn, width: 500),
          'https://res.cloudinary.com/drjomxmbv/image/upload/f_auto,q_auto:eco,c_limit,w_640/v1797523295/plaza/marketplace/abc.jpg');
      expect(optimizedImageUrl(cdn, width: 780), contains('/f_auto,q_auto,c_limit,w_800/'));
    });
    test('keeps existing transformations', () {
      const t = 'https://res.cloudinary.com/drjomxmbv/image/upload/c_fill,w_200/v1/x.jpg';
      expect(optimizedImageUrl(t, width: 500), t);
    });
    test('routes Supabase public images through imgproxy', () {
      expect(optimizedImageUrl('https://api.plazapro.shop/storage/v1/object/public/avatars/u.jpg', width: 100),
          'https://api.plazapro.shop/storage/v1/render/image/public/avatars/u.jpg?width=160&quality=70&resize=contain');
    });
    test('cuts Unsplash photos to size', () {
      expect(optimizedImageUrl('https://images.unsplash.com/photo-1?auto=format&fit=crop&w=800&q=80', width: 432),
          'https://images.unsplash.com/photo-1?auto=format&fit=crop&w=480&q=70');
    });
    test('leaves other hosts and videos alone', () {
      expect(optimizedImageUrl('https://example.com/a.jpg', width: 300), 'https://example.com/a.jpg');
      expect(optimizedImageUrl('https://api.plazapro.shop/storage/v1/object/public/v/a.mp4', width: 300),
          'https://api.plazapro.shop/storage/v1/object/public/v/a.mp4');
    });
  });

  group('Habits.compare', () {
    test('identical habits score 100', () {
      expect(const Habits().compare(const Habits()).score, 100);
    });
    test('clashes score lower than flexible differences', () {
      const a = Habits(sleep: 'early_bird', cleanliness: 'neat');
      const clash = Habits(sleep: 'night_owl', cleanliness: 'relaxed');
      const flex = Habits(sleep: 'flexible', cleanliness: 'moderate');
      expect(a.compare(clash).score, lessThan(a.compare(flex).score));
    });
    test('gender preference is not scored', () {
      expect(const Habits(genderPref: 'male_only').compare(const Habits(genderPref: 'female_only')).score, 100);
    });
  });
}
