import 'package:flutter_test/flutter_test.dart';
import 'package:plaza/core/utils/format.dart';
import 'package:plaza/core/utils/image_url.dart';

void main() {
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
          'https://res.cloudinary.com/drjomxmbv/image/upload/f_auto,q_auto,c_limit,w_640/v1797523295/plaza/marketplace/abc.jpg');
    });
    test('keeps existing transformations', () {
      const t = 'https://res.cloudinary.com/drjomxmbv/image/upload/c_fill,w_200/v1/x.jpg';
      expect(optimizedImageUrl(t, width: 500), t);
    });
    test('routes Supabase public images through imgproxy', () {
      expect(optimizedImageUrl('https://api.plazapro.shop/storage/v1/object/public/avatars/u.jpg', width: 100),
          'https://api.plazapro.shop/storage/v1/render/image/public/avatars/u.jpg?width=160&quality=75&resize=contain');
    });
    test('leaves other hosts and videos alone', () {
      expect(optimizedImageUrl('https://example.com/a.jpg', width: 300), 'https://example.com/a.jpg');
      expect(optimizedImageUrl('https://api.plazapro.shop/storage/v1/object/public/v/a.mp4', width: 300),
          'https://api.plazapro.shop/storage/v1/object/public/v/a.mp4');
    });
  });
}
