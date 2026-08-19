import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:plaza/app.dart';

void main() {
  testWidgets('App builds successfully', (WidgetTester tester) async {
    // Build our app and trigger a frame.
    await tester.pumpWidget(const ProviderScope(child: PlazaApp()));

    // Verify that the home screen is displayed
    expect(find.text('Welcome to Plaza'), findsOneWidget);
  });
}
