import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:plaza/core/motion/celebrate.dart';
import 'package:plaza/core/motion/kind_art.dart';
import 'package:plaza/core/motion/motion.dart';
import 'package:plaza/core/theme/fonts.dart';

Widget _app(Widget child, {bool quiet = false}) => MaterialApp(
      home: Builder(builder: (c) => MediaQuery(data: MediaQuery.of(c).copyWith(disableAnimations: quiet), child: Scaffold(body: Center(child: child)))),
    );

void main() {
  testWidgets('things that enter arrive soon, and leave no layer behind', (t) async {
    await t.pumpWidget(_app(const Enter(index: 40, child: Text('card'))));
    expect(find.descendant(of: find.byType(Enter), matching: find.byType(FadeTransition)), findsOneWidget);
    await t.pump();
    await t.pump(const Duration(milliseconds: 600)); // however far down the list
    await t.pump();
    expect(find.descendant(of: find.byType(Enter), matching: find.byType(FadeTransition)), findsNothing);
    expect(t.hasRunningAnimations, isFalse);
  });

  testWidgets('a post makes its entrance once', (t) async {
    await t.pumpWidget(_app(const Enter(id: 'a', child: Text('one'))));
    await t.pumpAndSettle();
    await t.pumpWidget(_app(const SizedBox()));
    await t.pumpWidget(_app(const Enter(id: 'a', child: Text('one'))));
    expect(t.hasRunningAnimations, isFalse);
  });

  testWidgets('people who ask for less motion get none', (t) async {
    final art = GlobalKey<KindArtState>();
    late BuildContext at;
    await t.pumpWidget(_app(
      Builder(builder: (c) {
        at = c;
        return Column(children: [const Enter(child: Text('card')), Swing(child: KindArt(Art.lodge, key: art, deep: Colors.green)), const Pop(first: true, child: Text('pop'))]);
      }),
      quiet: true,
    ));
    art.currentState!.play();
    celebrate(at, "It's up!");
    await t.pump();
    expect(t.hasRunningAnimations, isFalse);
    expect(find.text("It's up!"), findsNothing);
  });

  testWidgets('a celebration never stands in the way, and goes by itself', (t) async {
    expect(rowdies, isNotEmpty); // its font arrives before the test, not in the middle
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 200)));
    var taps = 0;
    late BuildContext at;
    await t.pumpWidget(_app(Builder(builder: (c) {
      at = c;
      return TextButton(onPressed: () => taps++, child: const Text('under it'));
    })));
    celebrate(at, "It's up!");
    await t.pump();
    await t.pump(const Duration(milliseconds: 500));
    expect(find.text("It's up!"), findsOneWidget);
    await t.tap(find.text('under it'));
    expect(taps, 1);
    await t.pump(const Duration(seconds: 2));
    await t.pump();
    expect(find.text("It's up!"), findsNothing);
  });

  testWidgets('every scene ends as the picture it started as', (t) async {
    for (final a in Art.values) {
      final k = GlobalKey<KindArtState>();
      await t.pumpWidget(_app(KindArt(a, key: k, deep: Colors.brown)));
      k.currentState!.play();
      await t.pumpAndSettle();
      expect(k.currentState!.reel.value, 0);
    }
  });
}
