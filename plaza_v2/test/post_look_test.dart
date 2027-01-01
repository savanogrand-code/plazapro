import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';
import 'package:plaza/core/theme/fonts.dart';
import 'package:plaza/core/photos/photo_field.dart';
import 'package:plaza/core/photos/photos.dart';
import 'package:plaza/core/theme/theme.dart';
import 'package:plaza/features/create/create_sheet.dart';
import 'package:plaza/features/create/post_form.dart';
import 'package:plaza/features/create/post_signs.dart';
import 'package:plaza/features/create/post_style.dart';
import 'package:plaza/features/moving/moving_data.dart' show movingReadyProvider;
import 'package:plaza/features/wanted/wanted_data.dart' show wantedReadyProvider;

double _lum(Color c) => c.computeLuminance() + .05;

void main() {
  // The real fonts, ready before measuring anything.
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    PlazaTheme.light();
    rowdies;
    await Future.wait(loadingFonts.values);
    await GoogleFonts.pendingFonts();
  });

  final long = 'Very long words that keep going ' * 6;
  final signs = {
    PostKind.item: PriceTag(title: long, price: '999,999,999', note: 'Like new'),
    PostKind.place: ToLetBoard(title: long, price: '999,999,999', period: 'semester', place: long),
    PostKind.roommate: RoomNote(hasRoom: true, price: '999,999,999', place: long, about: long),
    PostKind.service: ServiceCard(title: long, price: '999,999,999', where: long),
    PostKind.food: MenuBoard(name: long, food: long, place: long),
    PostKind.paper: PaperSheet(code: 'ABCD 201', title: long, year: '2024/2025'),
    PostKind.wanted: WantedPoster(what: long, price: '999,999,999', place: long),
    PostKind.event: TicketSign(title: long, when: 'Wed 30 Sep, 12:00 PM', venue: long, price: '₦999,999,999'),
  };

  // Any overflow fails these tests by itself.
  for (final size in const [Size(320, 568), Size(390, 844), Size(740, 360), Size(768, 1024), Size(900, 500), Size(1440, 900)]) {
    testWidgets('forms and the Create menu fit ${size.width.toInt()}×${size.height.toInt()}, also with big text', (t) async {
      t.view.physicalSize = size;
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      for (final scale in [1.0, 1.6]) {
        for (final e in signs.entries) {
          final photos = PhotoSet(max: 8, saved: [for (var i = 0; i < 7; i++) 'x$i']);
          await t.pumpWidget(MaterialApp(
            theme: PlazaTheme.light(),
            home: MediaQuery(
              data: MediaQueryData(size: size, textScaler: TextScaler.linear(scale)),
              child: PostScaffold(
                kind: e.key,
                title: 'Find a roommate',
                onClose: () {},
                sign: e.value,
                bar: PublishBar(label: 'Put it up for sale', photos: photos, busy: false, onPressed: () {}),
                form: Column(children: [
                  PhotoField(photos: PhotoSet()),
                  PhotoField(photos: photos),
                  Choices(options: const {'a': 'Self-contain', 'b': 'Electronics', 'c': 'Prepaid Meter', 'd': 'Other'}, icons: const {}, isOn: (k) => k == 'a', onPick: (_) {}),
                  const TwoUp(TextField(), TextField()),
                ]),
              ),
            ),
          ));
          await t.pump(const Duration(milliseconds: 400));
        }
      }
      await t.pumpWidget(ProviderScope(
        overrides: [wantedReadyProvider.overrideWithValue(true), movingReadyProvider.overrideWithValue(true)],
        child: MaterialApp(theme: PlazaTheme.dark(), home: Builder(builder: (c) => TextButton(onPressed: () => showCreateSheet(c), child: const Text('open')))),
      ));
      await t.tap(find.text('open'));
      await t.pumpAndSettle();
      expect(find.text('Sell an item'), findsOneWidget);
      // Only the main posts: the special features have their own places
      for (final special in ['Ask for something', 'Moving out sale', 'Pass on my room']) {
        expect(find.text(special), findsNothing);
      }
      await t.pumpWidget(const SizedBox());
    });
  }

  test('words stay readable on every post colour', () {
    for (final k in PostKind.values) {
      expect(_lum(k.pop) / _lum(const Color(0xFF1C1917)), greaterThan(4.5));
      expect(_lum(Colors.white) / _lum(k.deep), greaterThan(4.5));
    }
  });
}
