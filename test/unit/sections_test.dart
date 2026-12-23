import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plaza/features/admin/providers/admin_sections_provider.dart';
import 'package:plaza/features/food/models/food_model.dart';
import 'package:plaza/features/food/screens/my_kitchen_screen.dart';
import 'package:plaza/features/sections/sections.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  Future<void> show(WidgetTester t, Widget child, {Map<String, SectionInfo> sections = const {}, Map<String, dynamic>? kitchen, Size size = const Size(320, 640)}) async {
    t.view.physicalSize = size;
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(ProviderScope(
      key: UniqueKey(),
      overrides: [
        sectionsProvider.overrideWith((ref) async => sections),
        myKitchenProvider.overrideWith((ref) async => kitchen),
        myMenuProvider.overrideWith((ref, id) async => [
              for (final n in ['Jollof rice with grilled chicken, plantain and coleslaw', 'Egusi'])
                FoodItem(id: n, kitchenId: 'k', kitchenName: 'k', lodgeLocation: '', name: n, description: '', price: 2500, photoUrl: '', category: FoodCategory.rice),
            ]),
      ],
      child: MaterialApp(home: MediaQuery(data: MediaQueryData(size: size, textScaler: const TextScaler.linear(1.4)), child: child)),
    ));
    await t.pumpAndSettle();
  }

  const page = Text('the page');

  testWidgets('a server without sections changes nothing', (t) async {
    await show(t, const SectionGate('food', child: page));
    expect(find.text('the page'), findsOneWidget);
    await show(t, const SectionGate('housing', posting: true, child: page));
    expect(find.text('the page'), findsOneWidget);
  });

  testWidgets('says why a section is closed, and what to do', (t) async {
    await show(t, const SectionGate('food', child: page), sections: {'food': const SectionInfo(status: 'soon', canSee: false)});
    expect(find.text('Food is coming soon'), findsOneWidget);
    expect(find.text('Register your kitchen'), findsOneWidget);
    await show(t, const SectionGate('housing', posting: true, child: page), sections: {'housing': const SectionInfo(canPost: false, hint: 'need_hosts', message: 'Only verified hosts can list a place.')});
    expect(find.text('Only verified hosts can list a place.'), findsOneWidget);
    expect(find.text('Verify my account'), findsOneWidget);
    await show(t, const SectionGate('events', posting: true, child: page), sections: {'events': const SectionInfo(canPost: false, hint: 'fee_not_set', message: "Posting isn't open yet.")});
    expect(find.text("Posting isn't open yet."), findsOneWidget);
    expect(find.text('the page'), findsNothing);
  });

  testWidgets('no kitchen yet: the form asks for what is missing', (t) async {
    await show(t, const MyKitchenScreen(), size: const Size(320, 1400));
    await t.ensureVisible(find.text('Send for approval'));
    await t.tap(find.text('Send for approval'));
    await t.pumpAndSettle();
    expect(find.text('Give your kitchen a name'), findsOneWidget);
    expect(find.text('Enter the full number'), findsOneWidget);
  });

  testWidgets('a waiting kitchen can prepare its menu', (t) async {
    await show(t, const MyKitchenScreen(), kitchen: {'id': 'k', 'name': "Mama Ada's Kitchen", 'status': 'pending_approval'}, size: const Size(320, 1000));
    expect(find.text('Waiting for approval'), findsOneWidget);
    expect(find.text('Taking orders'), findsNothing);
    expect(find.text('Egusi'), findsOneWidget);
    await t.tap(find.text('Add a dish'));
    await t.pumpAndSettle();
    await t.ensureVisible(find.text('Save'));
    await t.tap(find.text('Save'));
    await t.pumpAndSettle();
    expect(find.text('Enter a price'), findsOneWidget);
  });

  testWidgets('an approved kitchen can close for the day', (t) async {
    await show(t, const MyKitchenScreen(), kitchen: {'id': 'k', 'name': 'Ada', 'status': 'active'});
    expect(find.text('Taking orders'), findsOneWidget);
  });

  test("our own refusals are shown, the database's own errors are not", () {
    expect(postProblem(const PostgrestException(message: 'Pay to post this.', code: 'P0001', hint: 'pay_to_post')), 'Pay to post this.');
    expect(postProblem(const PostgrestException(message: 'relation x', code: '42P01')), isNot(contains('relation')));
  });

  test('all campuses: one rule for each section, marked when campuses differ', () {
    Map<String, dynamic> row(String campus, String section, {int? fee}) =>
        {'campus_id': campus, 'section': section, 'status': 'on', 'who_see': 'everyone', 'who_post': 'everyone', 'approval': 'none', 'daily_limit': null, 'fee': fee};
    final r = rulesFrom([row('a', 'events', fee: 500), row('b', 'events'), row('a', 'market'), row('b', 'market')]);
    expect([for (final x in r) (x.section, x.mixed)], [('market', false), ('events', true)]);
    expect(r.last.needsFee, false);
    expect(rulesFrom([row('b', 'services')]).single.needsFee, true);
  });
}
