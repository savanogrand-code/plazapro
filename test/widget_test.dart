import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:plaza/app.dart';

void main() {
  testWidgets('PlazaApp mounts and displays without crashing', (WidgetTester tester) async {
    await tester.pumpWidget(const ProviderScope(child: PlazaApp()));
    await tester.pump();

    expect(find.byType(PlazaApp), findsOneWidget);
  });
}
