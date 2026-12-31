import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:plaza/core/motion/celebrate.dart';
import 'package:plaza/core/motion/kind_art.dart';
import 'package:plaza/core/motion/motion.dart';
import 'package:plaza/core/motion/moves.dart';
import 'package:plaza/core/motion/plaza_line.dart';
import 'package:plaza/core/theme/theme.dart';
import 'package:plaza/core/theme/fonts.dart';

Widget _app(Widget child, {bool quiet = false}) => MaterialApp(
      home: Builder(builder: (c) => MediaQuery(data: MediaQuery.of(c).copyWith(disableAnimations: quiet), child: Scaffold(body: Center(child: child)))),
    );

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    PlazaTheme.light(); // its fonts arrive before the tests, not in the middle
    await Future<void>.delayed(const Duration(milliseconds: 300));
  });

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

  Widget themed(Widget child, {bool quiet = false}) => MaterialApp(
        theme: PlazaTheme.light(),
        home: Builder(builder: (c) => MediaQuery(data: MediaQuery.of(c).copyWith(disableAnimations: quiet), child: Scaffold(body: child))),
      );

  testWidgets('pulling down draws the logo, refreshes once, and puts it away', (t) async {
    var asked = 0;
    await t.pumpWidget(themed(PlazaRefresh(
      onRefresh: () async {
        asked++;
        await Future<void>.delayed(const Duration(milliseconds: 300));
      },
      child: ListView(physics: const AlwaysScrollableScrollPhysics(), children: const [SizedBox(height: 60, child: Text('row'))]),
    )));
    final hand = await t.startGesture(t.getCenter(find.text('row')));
    for (var i = 0; i < 4; i++) {
      await hand.moveBy(const Offset(0, 20));
      await t.pump();
    }
    final half = t.widget<PulledMark>(find.byType(PulledMark)).drawn.value;
    expect(half, inExclusiveRange(0, 1));
    for (var i = 0; i < 10; i++) {
      await hand.moveBy(const Offset(0, 20));
      await t.pump();
    }
    expect(t.widget<PulledMark>(find.byType(PulledMark)).drawn.value, 1);
    await hand.up();
    await t.pump();
    await t.pump(const Duration(milliseconds: 250));
    expect(find.byType(PlazaLoader), findsOneWidget);
    await t.pumpAndSettle();
    expect(asked, 1);
    expect(find.byType(PlazaLoader), findsNothing);
    expect(find.byType(PulledMark), findsNothing);
  });

  testWidgets('a small pull changes nothing', (t) async {
    var asked = 0;
    await t.pumpWidget(themed(PlazaRefresh(
      onRefresh: () async => asked++,
      child: ListView(physics: const AlwaysScrollableScrollPhysics(), children: const [SizedBox(height: 60, child: Text('row'))]),
    )));
    await t.drag(find.text('row'), const Offset(0, 50));
    await t.pumpAndSettle();
    expect(asked, 0);
    expect(find.byType(PulledMark), findsNothing);
  });

  testWidgets('numbers count up and end exactly where they should', (t) async {
    await t.pumpWidget(themed(const CountUp(37)));
    expect(find.text('0'), findsOneWidget);
    expect(find.bySemanticsLabel('37'), findsOneWidget);
    await t.pumpAndSettle();
    expect(find.text('37'), findsOneWidget);
  });

  testWidgets('a ticket lies flat again when it is let go', (t) async {
    await t.pumpWidget(themed(const Center(child: HandCard(child: SizedBox(width: 200, height: 300, child: ColoredBox(color: Colors.green))))));
    Finder leaning() => find.descendant(of: find.byType(HandCard), matching: find.byType(Transform));
    expect(leaning(), findsOneWidget);
    await t.pumpAndSettle();
    expect(leaning(), findsNothing);
    final hand = await t.startGesture(t.getTopLeft(find.byType(HandCard)) + const Offset(20, 20));
    await t.pump();
    expect(leaning(), findsOneWidget);
    await hand.up();
    await t.pumpAndSettle();
    expect(leaning(), findsNothing);
  });

  testWidgets('the new moves rest too when someone asks for less motion', (t) async {
    await t.pumpWidget(themed(
      const Column(children: [
        SizedBox(height: 20, child: Shimmer(radius: 4)),
        CountUp(5),
        Gleam(radius: 4, child: Text('Featured')),
        TabMark(index: 1, count: 5),
        HandCard(child: Text('ticket')),
      ]),
      quiet: true,
    ));
    expect(find.text('5'), findsOneWidget);
    await t.pump(const Duration(seconds: 1));
    expect(t.hasRunningAnimations, isFalse);
  });
}
