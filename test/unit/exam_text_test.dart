import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plaza/features/academics/screens/check_paper_screen.dart';
import 'package:image/image.dart' as img;
import 'package:plaza/features/academics/utils/clean_photo.dart';
import 'package:plaza/features/academics/utils/exam_text.dart';

final _photo = base64Decode('iVBORw0KGgoAAAANSUhEUgAAAAgAAAAICAIAAABLbSncAAAAE0lEQVR4nGNkaGDACpiwCw9WCQBqCACQJ5at+QAAAABJRU5ErkJggg==');

void main() {
  test('the number of a saved question', () {
    expect([for (final l in ['4. What?', '4(a) Define', '12) Why', '2.5 naira', 'Topic', '3 (ii) Give']) questionNumber(l)], ['4', '4(a)', '12', '', '', '3(ii)']);
  });
  test('drawings without a picture are counted', () {
    final d = PaperDrawing.list([{'n': 1, 'photo': 1, 'box': [0, 0, 500, 500]}, {'n': 2}, 'x']);
    expect(d.length, 1);
    expect(drawingsWithoutPicture('[Drawing 1: a]\n[Drawing 2: b]\n[unclear]', d), 1);
  });
  test('two readings', () {
    expect(checkCount('a [check: 1 ¦ 2] b [check: x'), 2);
    expect(checkCount('a clean line [6 marks]'), 0);
    expect([for (final x in ['nothing', '↵ (b) Why?', '⟦6 marks⟧', 'is ?']) checkChoice(x)], ['', '\n(b) Why?', '[6 marks]', 'is [unclear]']);
  });
  testWidgets('a phone photo becomes an upright JPEG', (t) async {
    final sideways = await t.runAsync(() => cleanPhoto((img.JpegEncoder()..setQuality(90)).encode(img.Image(width: 60, height: 30)..exif.imageIfd.orientation = 6)));
    final out = img.decodeJpg(sideways!)!;
    expect([out.width, out.height, out.exif.imageIfd.hasOrientation], [30, 60, false]);
    expect(await t.runAsync(() => cleanPhoto(Uint8List.fromList([1, 2, 3]))), [1, 2, 3]);
  });

  for (final size in const [Size(320, 568), Size(390, 844), Size(1280, 800)]) {
    testWidgets('checking a paper on $size', (t) async {
      t.view.physicalSize = size;
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      CheckedPaper? got;
      await t.pumpWidget(MaterialApp(
        home: Builder(
          builder: (c) => TextButton(onPressed: () async => got = await CheckPaperScreen.open(c, photos: [_photo, _photo], text: '1. The [unclear] of a cell has [check: 10⁻³ ¦ 10⁻¹] mol [check: nothing ¦ of H₂O]', drawings: const [PaperDrawing(n: 1, photo: 1, box: [100, 100, 400, 400])]), child: const Text('go')),
        ),
      ));
      await t.tap(find.text('go'));
      await t.pumpAndSettle();
      // Differences first: the button won't finish while one is open
      expect(find.textContaining('2 places are not certain'), findsOneWidget);
      await t.tap(find.text("It's correct"));
      await t.pumpAndSettle();
      expect(got, isNull);
      expect(find.text('What does the photo say?'), findsOneWidget);
      // Both can be wrong
      await t.tap(find.text('Type my own'));
      await t.pumpAndSettle();
      await t.enterText(find.byType(TextField).last, '10');
      await t.ensureVisible(find.text('x⁺'));
      await t.tap(find.text('x⁺'));
      await t.ensureVisible(find.text('x⁷'));
      await t.tap(find.text('x⁷'));
      await t.pump();
      await t.tap(find.text('Use this'));
      await t.pumpAndSettle();
      await t.tap(find.text('Nothing there'));
      await t.pumpAndSettle();
      expect(t.widget<TextField>(find.byType(TextField)).controller!.text, '1. The [unclear] of a cell has 10⁺⁷ mol');
      // Then the drawing has to be seen whole
      await t.tap(find.text("It's correct"));
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
      await t.pumpAndSettle();
      expect(got, isNull);
      expect(find.text('Drawing 1: is it whole?'), findsOneWidget);
      await t.tap(find.text("Yes, it's whole"));
      await t.pumpAndSettle();
      expect(find.textContaining("couldn't read 1 word"), findsOneWidget);
      expect(find.text('1 of 2'), findsOneWidget);
      await t.tap(find.text('Show next'));
      await t.pump();
      final field = t.widget<TextField>(find.byType(TextField)).controller!;
      expect(field.selection.textInside(field.text), '[unclear]');
      await t.enterText(find.byType(TextField), '1. The nucleus of a cell');
      await t.pump();
      expect(find.textContaining('Compare every highlighted'), findsOneWidget);
      await t.tap(find.text('Drawings (1)'));
      await t.pumpAndSettle();
      await t.drag(find.bySemanticsLabel('Drawing 1, bottom right corner'), const Offset(90, 70));
      await t.tap(find.text('Add'));
      await t.pumpAndSettle();
      expect(t.widget<TextField>(find.byType(TextField)).controller!.text, '1. The nucleus of a cell\n[Drawing 2]');
      await t.tap(find.byTooltip('Remove drawing 2'));
      await t.pumpAndSettle();
      await t.tap(find.text('Done')); // a moved box is asked about again
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
      await t.pumpAndSettle();
      await t.tap(find.text("Yes, it's whole"));
      await t.pumpAndSettle();
      await t.tap(find.byTooltip('Close'));
      await t.pumpAndSettle();
      await t.tap(find.text('Keep editing'));
      await t.pumpAndSettle();
      await t.tap(find.text("It's correct"));
      await t.pumpAndSettle();
      expect(got!.text, '1. The nucleus of a cell');
      expect(got!.drawings.single.box[3], greaterThan(400));
    });
  }
}
