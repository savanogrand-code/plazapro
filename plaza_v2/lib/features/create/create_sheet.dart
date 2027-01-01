import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import '../../core/config/env.dart';
import '../../core/providers.dart';
import '../../core/theme/theme.dart';
import '../../core/theme/tokens.dart';
import '../moving/moving_data.dart' show movingReadyProvider;
import '../wanted/wanted_data.dart' show wantedReadyProvider;
import 'post_signs.dart';
import 'post_style.dart';
import '../../core/motion/motion.dart';

Future<void> showCreateSheet(BuildContext context) {
  Widget pic(String name) => Image.asset('assets/welcome/$name.jpg', fit: BoxFit.cover, cacheWidth: 300);
  final read = ProviderScope.containerOf(context, listen: false).read;
  final sections = read(sectionsProvider).value ?? const <String, SectionInfo>{};
  bool later(String s) => const {'soon', 'testers', 'off'}.contains(sections[s]?.status) && !sections[s]!.canPost;
  final soon = [
    if (!Env.lite)
      for (final (s, name) in const [('events', 'events'), ('services', 'services'), ('food', 'food'), ('study', 'past questions')])
        if (sections[s]?.status == 'soon' && (later(s) || s == 'food')) name,
  ];
  final items = [
    (PostKind.item, 'Sell an item', 'Gadgets, books, furniture', PriceTag(photo: pic('laptop'), title: 'Still very clean', bigNote: 'FOR SALE'), '/create/item'),
    (PostKind.place, 'List a place', 'For verified hosts and landlords', ToLetBoard(photo: pic('room_furnished'), title: 'Self-contain', place: 'Near campus'), '/create/housing'),
    if (read(movingReadyProvider)) ...[
      (PostKind.moving, 'Moving out sale', 'Sell your whole room with one link', MovingBox(photos: [pic('laptop')], count: 6, price: '85,000', day: 'Saturday'), '/sale/new'),
      (PostKind.place, 'Pass on my room', 'Leaving early? Someone takes the months left', ToLetBoard(says: 'TAKE OVER', photo: pic('room_furnished'), title: 'Room for 5 months', place: 'Landlord agreed'), '/takeover/new'),
    ],
    (PostKind.roommate, 'Find roommates', 'Share the rent with a good match', const RoomNote(hasRoom: false, about: 'Neat, quiet, can cook'), '/roommates/new'),
    if (read(wantedReadyProvider)) (PostKind.wanted, 'Ask for something', 'Say what you need, sellers come to you', const WantedPoster(what: 'A small fridge', price: '50,000'), '/wanted/new'),
    if (!Env.lite && !later('events')) (PostKind.event, 'Post an event', 'Parties, talks, meet-ups', const TicketSign(title: 'Freshers night', when: 'Friday', venue: 'Main hall', price: 'FREE'), '/events/new'),
    if (!Env.lite && !later('services')) (PostKind.service, 'Offer a service', 'Hair, repairs, cakes, lessons', const ServiceCard(title: 'Clean cuts', price: '1,500', where: 'I come to you'), '/services/new'),
    if (!Env.lite && !soon.contains('food') && !later('food')) (PostKind.food, 'Sell food', 'Register your kitchen', const MenuBoard(name: "Mama's pot", food: 'Rice, soups, swallow', place: 'Near the gate'), '/food/mine'),
    if (!Env.lite && !later('study')) (PostKind.paper, 'Add a past question', 'Snap it and help others pass', const PaperSheet(code: 'GST 111', title: 'Use of English', year: '2024/2025'), '/study/new'),
  ];
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useRootNavigator: true, // over the tab bar, wherever it was opened from
    constraints: const BoxConstraints(maxWidth: 980),
    builder: (sheet) => SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 0, 4, 14),
            child: Text('What are you posting?', style: signFont(25, color: context.colors.onSurface)),
          ),
          LayoutBuilder(builder: (context, c) {
            final wide = c.maxWidth >= 620;
            final tiles = [
              for (final (i, (kind, title, sub, sign, route)) in items.indexed)
                Enter(
                  index: i,
                  rise: 34,
                  child: Press(
                    child: _Tile(kind: kind, title: title, sub: sub, sign: Swing(index: i, child: sign), tall: wide, onTap: () {
                      Navigator.pop(sheet);
                      context.push(route);
                    }),
                  ),
                ),
            ];
            return wide
                ? Wrap(spacing: 12, runSpacing: 12, children: [
                    // One row of up to four, or two rows
                    for (final t in tiles) SizedBox(width: ((c.maxWidth + 12) / (tiles.length > 4 ? 4 : tiles.length)).floorToDouble() - 12, child: t),
                  ])
                : Column(children: [for (final t in tiles) Padding(padding: const EdgeInsets.only(bottom: 10), child: t)]);
          }),
          if (soon.isNotEmpty) ...[
            const SizedBox(height: 6),
            Row(children: [
              const Icon(Icons.hourglass_top_rounded, size: 18),
              const SizedBox(width: 8),
              Expanded(child: Text('Coming soon: ${soon.length == 1 ? soon.first : '${soon.take(soon.length - 1).join(', ')} and ${soon.last}'}', style: context.text.titleSmall)),
            ]),
          ],
          const SizedBox(height: 10),
          Text('Only post what is real. Fake posts come down and can get your account suspended.', style: context.text.bodySmall),
        ]),
      ),
    ),
  );
}

class _Tile extends StatelessWidget {
  const _Tile({required this.kind, required this.title, required this.sub, required this.sign, required this.tall, required this.onTap});
  final PostKind kind;
  final String title, sub;
  final Widget sign;
  final bool tall;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final words = Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
      Text(title, style: signFont(20)),
      const SizedBox(height: 4),
      Text(sub, style: context.text.bodyMedium?.copyWith(color: PColors.ink)),
    ]);
    return Semantics(
      button: true,
      child: Material(
        color: kind.pop,
        borderRadius: PRadius.all(20),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: tall
              ? SizedBox(
                  height: 260,
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Expanded(child: Center(child: Padding(padding: const EdgeInsets.fromLTRB(14, 18, 14, 0), child: FittedBox(child: Padding(padding: const EdgeInsets.all(8), child: sign))))),
                    Padding(padding: const EdgeInsets.all(18), child: words),
                  ]),
                )
              : ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 112),
                  child: Row(children: [
                    Expanded(flex: 10, child: Padding(padding: const EdgeInsets.fromLTRB(18, 14, 8, 14), child: words)),
                    Expanded(flex: 9, child: Padding(padding: const EdgeInsets.fromLTRB(0, 10, 12, 10), child: FittedBox(child: Padding(padding: const EdgeInsets.all(8), child: sign)))),
                  ]),
                ),
        ),
      ),
    );
  }
}
