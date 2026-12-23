import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:image_picker/image_picker.dart';
import 'package:plaza/core/data/models/models.dart';
import 'package:plaza/core/photos/photos.dart';
import 'package:plaza/features/create/post_form.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

XFile file(List<int> b) => XFile.fromData(Uint8List.fromList(b), name: 'x.jpg');

void main() {
  testWidgets('photos come out upright, smaller and without the place they were taken', (t) async {
    await t.runAsync(() async {
      // Sideways camera photo: stored 2400×1200 and marked "turn right", so people see 1200×2400
      final src = img.Image(width: 2400, height: 1200);
      img.fill(src, color: img.ColorRgb8(200, 30, 30));
      src.exif.imageIfd.orientation = 6;
      src.exif.gpsIfd.setGpsLocation(latitude: 8.5, longitude: 8.52);
      final raw = img.encodeJpg(src);
      expect(img.decodeJpgExif(raw)!.gpsIfd.isEmpty, isFalse);
      final out = await preparePhoto(file(raw));
      final back = img.decodeJpg(out)!;
      expect((back.width, back.height), (900, 1800));
      expect(back.exif.isEmpty, isTrue);
      expect(back.getPixel(450, 900).r, closeTo(200, 6));
    });
  });

  testWidgets('see-through pictures get a white background; other files are refused', (t) async {
    await t.runAsync(() async {
      final out = img.decodeJpg(await preparePhoto(file(img.encodePng(img.Image(width: 40, height: 20, numChannels: 4)))))!;
      expect((out.width, out.height, out.getPixel(5, 5).g > 250), (40, 20, true));
      await expectLater(preparePhoto(file([1, 2, 3])), throwsA(isA<PhotoProblem>()));
      await expectLater(preparePhoto(file([])), throwsA(isA<PhotoProblem>()));
    });
  });

  testWidgets('trying again only sends the photos that failed, and keeps the order', (t) async {
    await t.runAsync(() async {
      final p = PhotoSet(max: 3, saved: ['old']);
      final one = img.encodePng(img.Image(width: 10, height: 10));
      final note = await p.add([file(one), file(one), file(one)]);
      expect(note, contains('up to 3'));
      expect(p.items.length, 3);
      var n = 0;
      await expectLater(p.upload((_) async => ++n == 2 ? throw 'offline' : 'new$n'), throwsA(isA<PhotoProblem>()));
      expect(await p.upload((_) async => 'again'), ['old', 'new1', 'again']);
      p.makeCover(p.items.last);
      expect(p.urls, ['again', 'old', 'new1']);
    });
  });

  test('money', () {
    expect(nairaValue('₦150,000.00'), 150000);
    expect(nairaValue(''), 0);
    TextEditingValue type(String s) => NairaFormatter().formatEditUpdate(TextEditingValue.empty, TextEditingValue(text: s, selection: TextSelection.collapsed(offset: s.length)));
    expect(type('150000').text, '150,000');
    expect(type('₦1,500.50').text, '1,500');
    expect(type('007').text, '7');
    expect(type('150000').selection.end, 7);
    // Deleting in the middle keeps the cursor where it was
    final mid = NairaFormatter().formatEditUpdate(TextEditingValue.empty, const TextEditingValue(text: '1,0000', selection: TextSelection.collapsed(offset: 1)));
    expect((mid.text, mid.selection.end), ('10,000', 1));
  });

  test('people see the reason from the database, never technical text', () {
    expect(postProblem(const PostgrestException(message: 'Give it a clear title.', hint: 'post_title')), 'Give it a clear title.');
    expect(postProblem(const PostgrestException(message: 'column x does not exist')), isNot(contains('column')));
    expect(postProblem('SocketException'), contains('connection'));
  });

  test('post status in plain words', () {
    MarketItem item(String s) => MarketItem(id: '1', ownerId: '2', title: 't', price: 1, condition: 'new', category: 'other', status: s, createdAt: DateTime(2026));
    expect([for (final s in ['active', 'sold', 'archived', 'delisted']) statusLabel(item(s))], [null, 'Sold', 'Taken down', 'Removed by Plaza']);
  });
}
