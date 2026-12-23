import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plaza/features/admin/providers/admin_prices_provider.dart';
import 'package:plaza/features/admin/widgets/prices_card.dart';

void main() {
  const prices = (boosts: [(days: 3, price: 500), (days: 7, price: 1000)], ticketPercent: 5.0, mixed: false);
  Future<List<Object>> open(WidgetTester t) async {
    final saved = <Object>[];
    t.view.physicalSize = const Size(320, 700);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(MaterialApp(home: Scaffold(body: PricesCard(prices, where: 'FULafia', onSave: (b, p) async => saved.addAll([b, p])))));
    await t.tap(find.text('Change'));
    await t.pumpAndSettle();
    return saved;
  }

  testWidgets('an admin changes, removes and adds boosts', (t) async {
    final saved = await open(t);
    await t.enterText(find.byType(TextFormField).at(1), '700');
    await t.tap(find.byTooltip('Remove this boost').last);
    await t.pumpAndSettle();
    await t.tap(find.text('Add a boost'));
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextFormField).at(2), '14');
    await t.enterText(find.byType(TextFormField).at(3), '2000');
    await t.enterText(find.byType(TextFormField).last, '7.5');
    await t.tap(find.text('Save'));
    await t.pumpAndSettle();
    expect(saved[0], [(days: 3, price: 700), (days: 14, price: 2000)]);
    expect(saved[1], 7.5);
    expect(t.takeException(), null);
  });

  testWidgets('wrong numbers are not saved', (t) async {
    final saved = await open(t);
    for (final (field, bad) in [(0, '7'), (1, '50'), (4, '51'), (4, '5.25'), (4, '')]) {
      final old = (t.widget(find.byType(TextFormField).at(field)) as TextFormField).controller!.text;
      await t.enterText(find.byType(TextFormField).at(field), bad);
      await t.tap(find.text('Save'));
      await t.pumpAndSettle();
      expect(saved, isEmpty, reason: '$field $bad');
      await t.enterText(find.byType(TextFormField).at(field), old);
    }
  });

  test('payouts wait a day, and new bank details are flagged', () {
    PayoutDue due(String state, Duration ago, {Duration bank = const Duration(days: 9)}) => PayoutDue.fromJson({
          'event_id': 'e', 'title': 'Night', 'owed': 900, 'state': state, 'bank': 'GTBank', 'account_number': '0123456789', //
          'event_date': DateTime.now().subtract(ago).toIso8601String(), 'bank_changed': DateTime.now().subtract(bank).toIso8601String(),
        });
    final now = DateTime.now();
    expect(due('ready', const Duration(days: 2)).canPay(now), true);
    expect(due('check', const Duration(hours: 3)).canPay(now), false);
    expect(due('waiting', const Duration(days: 2)).canPay(now), false);
    expect(due('ready', const Duration(days: 2), bank: const Duration(days: 1)).newBank(now), true);
    expect(due('ready', const Duration(days: 2)).newBank(now), false);
  });
}
