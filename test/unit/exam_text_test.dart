import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plaza/features/academics/screens/check_paper_screen.dart';
import 'package:plaza/features/academics/utils/exam_text.dart';

final _photo = base64Decode('iVBORw0KGgoAAAANSUhEUgAAAAgAAAAICAIAAABLbSncAAAAE0lEQVR4nGNkaGDACpiwCw9WCQBqCACQJ5at+QAAAABJRU5ErkJggg==');

void main() {
  test('a paper is split into questions with their parts', () {
    final b = examBlocks('Time: 2 hours\nSECTION A\n1. What is osmosis?\nA. one\nB. two\n2(a) Define\n(b) Explain\nSECTION B\n3) Last. It cost 2.5 naira\n2.5 is the answer');
    expect([for (final x in b) x.isHeading ? '-' : x.number].join(' '), '- - 1 2 - 3');
    expect(b[2].text, '1. What is osmosis?\nA. one\nB. two');
    expect(b.last.text, contains('2.5 is the answer'));
  });
  test('an old outline keeps one card per line', () => expect(examBlocks('- Topic one\n- Topic two\nabc').map((b) => b.text), ['Topic one', 'Topic two']));

  for (final size in const [Size(320, 568), Size(390, 844), Size(1280, 800)]) {
    testWidgets('checking a paper on $size', (t) async {
      t.view.physicalSize = size;
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      String? got;
      await t.pumpWidget(MaterialApp(
        home: Builder(
          builder: (c) => TextButton(onPressed: () async => got = await CheckPaperScreen.open(c, photos: [_photo, _photo], text: '1. The [unclear] of a cell'), child: const Text('go')),
        ),
      ));
      await t.tap(find.text('go'));
      await t.pumpAndSettle();
      expect(find.textContaining("couldn't read 1 word"), findsOneWidget);
      expect(find.text('1 of 2'), findsOneWidget);
      await t.tap(find.text('Show next'));
      await t.pump();
      final field = t.widget<TextField>(find.byType(TextField)).controller!;
      expect(field.selection.textInside(field.text), '[unclear]');
      await t.enterText(find.byType(TextField), '1. The nucleus of a cell');
      await t.pump();
      expect(find.textContaining('Compare every question'), findsOneWidget);
      await t.tap(find.byTooltip('Close'));
      await t.pumpAndSettle();
      await t.tap(find.text('Keep editing'));
      await t.pumpAndSettle();
      await t.tap(find.text("It's correct"));
      await t.pumpAndSettle();
      expect(got, '1. The nucleus of a cell');
    });
  }
}
