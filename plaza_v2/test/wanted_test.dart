import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';
import 'package:plaza/core/theme/fonts.dart';
import 'package:plaza/core/theme/theme.dart';
import 'package:plaza/core/widgets/post_filter.dart';
import 'package:plaza/core/widgets/report.dart';
import 'package:plaza/features/create/post_signs.dart';
import 'package:plaza/features/wanted/wanted_data.dart';
import 'package:plaza/features/wanted/wanted_widgets.dart';

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    PlazaTheme.light();
    rowdies;
    await Future.wait(loadingFonts.values);
    await GoogleFonts.pendingFonts();
  });

  test('a wanted post survives missing parts', () {
    final w = Wanted.fromJson(const {'id': 'a'});
    expect((w.price, w.name, w.live, w.answers), ('Any price', 'Plaza member', true, 0));
    expect(Wanted.fromJson(const {'id': 'a', 'max_price': 50000}).price, 'Up to ₦50,000');
  });

  test('asking again carries everything, odd letters too', () {
    final u = Uri.parse(Wanted.fromJson(const {'id': 'a', 'section': 'housing', 'what': 'Room & parlour?', 'area': 'Gandu', 'max_price': 90000, 'note': 'a=b'}).again);
    expect(u.path, '/wanted/new');
    expect(u.queryParameters, {'section': 'housing', 'what': 'Room & parlour?', 'area': 'Gandu', 'max': '90000', 'note': 'a=b'});
  });

  test('a saved search knows itself again', () {
    final s = SavedSearch.fromJson(const {'id': 'a', 'section': 'market', 'words': 'small fridge', 'area': 'Gandu', 'max_price': 50000});
    PostFilter f(int? max) => (min: null, max: max, area: ' gandu', condition: null);
    expect(s.same((section: 'market', words: ' Small  Fridge ', category: null, filter: f(50000))), true);
    expect(s.same((section: 'market', words: 'small fridge', category: null, filter: f(60000))), false);
    expect(s.same((section: 'housing', words: 'small fridge', category: null, filter: f(50000))), false);
    expect((s.title, s.about), ('small fridge', 'Market · Gandu · up to ₦50,000'));
    expect(SavedSearch.fromJson(const {'id': 'a', 'section': 'housing', 'min_price': 1000}).title, 'Any place');
  });

  test('when it was asked', () {
    final now = DateTime.now();
    expect(askedWhen(now), 'Asked just now');
    expect(askedWhen(now.subtract(const Duration(hours: 2, minutes: 1))), 'Asked 2h ago');
    expect(askedWhen(DateTime(2020, 12, 3)), 'Asked on 3 Dec');
  });

  test('my posts that fit come first, the rest keep their order', () {
    expect(nearestFirst(['Bed', 'Table fan', 'Haier FRIDGE', 'Shoes'], 'A small fridge', (s) => s), ['Haier FRIDGE', 'Bed', 'Table fan', 'Shoes']);
  });

  test('a request can’t be “no longer available”', () => expect(reportReasons('wanted').containsKey('gone'), false));

  for (final w in [320.0, 390.0]) {
    for (final big in [1.0, 1.6]) {
      testWidgets('poster and card fit at $w, letters x$big', (t) async {
        await t.binding.setSurfaceSize(Size(w, 800));
        addTearDown(() => t.binding.setSurfaceSize(null));
        final long = Wanted.fromJson({'id': 'a', 'what': 'Something with a very long name that goes on and on and on for eighty', 'max_price': 99999999, 'area': 'Behind the very long stadium road, Bukan Sidi', 'name': 'Oluwaseunfunmilayo Adebayo'});
        await t.pumpWidget(MaterialApp(
          theme: PlazaTheme.light(),
          home: MediaQuery(
            data: MediaQueryData(size: Size(w, 800), textScaler: TextScaler.linear(big)),
            child: Scaffold(
              body: Builder(
                builder: (c) => ListView(children: [
                  FittedBox(child: WantedPoster(what: long.what, price: '99,999,999', place: long.area)),
                  SizedBox(height: wantedCardHeight(c), child: Row(children: [WantedCard(long, width: 212)])),
                ]),
              ),
            ),
          ),
        ));
        await t.pump(const Duration(seconds: 1));
        expect(t.takeException(), null);
        await t.pumpWidget(const SizedBox());
      });
    }
  }
}
