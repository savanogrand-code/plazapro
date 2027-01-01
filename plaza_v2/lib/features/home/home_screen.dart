import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/motion/moves.dart';
import '../../core/data/models/models.dart';
import '../../core/feed.dart';
import '../../core/providers.dart';
import '../../core/theme/theme.dart';
import '../../core/theme/tokens.dart';
import '../../core/utils/format.dart';
import '../../core/widgets/listing_card.dart';
import '../../core/widgets/sign_in_prompt.dart';
import '../../core/widgets/ui.dart';
import '../campus/campus_picker.dart';
import '../housing/housing_screens.dart' show housingFeedProvider, allHousing;
import '../marketplace/market_screens.dart' show marketFeedProvider, allMarket;
import '../create/create_sheet.dart';
import '../create/post_style.dart';
import '../events/event_feed.dart';
import '../food/food_data.dart' show kitchensProvider;
import '../notifications/notification_screens.dart';
import '../roommates/roommate_feed.dart';
import '../services/service_data.dart';
import '../../core/config/env.dart';
import '../../core/widgets/plaza_logo.dart';
import 'home_cards.dart';
import '../friday/friday_data.dart';
import '../friday/friday_widgets.dart';
import '../moving/moving_data.dart';
import '../moving/moving_widgets.dart';
import '../wanted/wanted_data.dart';
import '../wanted/wanted_widgets.dart';
import 'home_posts.dart';
import '../../core/motion/kind_art.dart';
import '../../core/motion/motion.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  String _greeting() {
    final h = DateTime.now().hour;
    return h < 12 ? 'Good morning' : h < 17 ? 'Good afternoon' : 'Good evening';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(myFaceProvider);
    final firstName = me?.displayName.split(' ').first;
    final signedIn = ref.watch(currentUserIdProvider) != null;
    final sections = ref.watch(sectionsProvider).value ?? const <String, SectionInfo>{};
    SectionInfo at(String s) => sections[s] ?? const SectionInfo();
    // Before it's known whether a section is open, its row stays away
    bool open(String s) => sections[s]?.status == 'on' && sections[s]!.canSee;

    final lodgeFeed = ref.watch(housingFeedProvider(allHousing)), itemFeed = ref.watch(marketFeedProvider(allMarket));
    final lodges = _live(at('housing').canSee ? lodgeFeed : null), items = _live(at('market').canSee ? itemFeed : null);
    final events = [if (open('events')) ...?ref.watch(eventFeedProvider(null)).value?.items].map(HomePost.event).toList();
    final services = [if (open('services')) ...?ref.watch(servicesProvider((category: null, text: ''))).value?.items].map(HomePost.service).toList();
    final kitchens = [if (open('food')) ...?ref.watch(kitchensProvider).value].map(HomePost.kitchen).toList();
    // Looking at roommates needs an account
    final mates = [if (open('roommates') && signedIn) ...?ref.watch(roommateFeedProvider((hasRoom: null, gender: null))).value?.items].map(HomePost.roommate).toList();

    final waiting = lodgeFeed.isLoading && !lodgeFeed.hasValue || itemFeed.isLoading && !itemFeed.hasValue;
    final up = stage([events, [for (final l in items) HomePost.listing(l)], [for (final l in lodges) HomePost.listing(l)], services, kitchens, mates], DateTime.now());
    // What stands on the stage isn't repeated right below it, unless little is left
    List<T> rest<T>(List<T> all, String Function(T) id, int least) {
      final others = [for (final x in all) if (!up.any((u) => u.id == id(x))) x];
      return others.length >= least ? others : all;
    }

    final others = rest(items, (l) => l.id, 6);
    final cheap = others.where((l) => l.price > 0 && l.price <= _cheap).take(10).toList();
    final fresh = cheap.length < 4 ? others : [for (final l in others) if (!cheap.contains(l)) l];
    void create() => signedIn ? showCreateSheet(context) : showSignInPrompt(context, 'Sign in to post');
    final wide = MediaQuery.sizeOf(context).width;
    final cols = wide > 1100 ? 4 : wide > 720 ? 3 : 2;

    List<Widget> rail(String title, List<HomePost> posts, String route) => posts.isEmpty
        ? const []
        : [
            SliverToBoxAdapter(child: SectionHeader(title, action: 'See all', onAction: () => route == '/housing' ? context.go(route) : context.push(route))),
            SliverToBoxAdapter(child: HomeRail(posts.take(10).toList())),
          ];

    return Scaffold(
      body: PlazaRefresh(
        onRefresh: () async {
          ref.invalidate(sectionsProvider);
          ref.invalidate(wantedFeedProvider(allWanted));
          ref.invalidate(movingFeedProvider);
          ref.invalidate(leavingSeasonProvider);
          ref.invalidate(fridayProvider);
          if (open('events')) ref.invalidate(eventFeedProvider(null));
          if (open('services')) ref.invalidate(servicesProvider);
          if (open('food')) ref.invalidate(kitchensProvider);
          if (open('roommates') && signedIn) ref.invalidate(roommateFeedProvider);
          await (ref.refresh(housingFeedProvider(allHousing).future), ref.refresh(marketFeedProvider(allMarket).future)).wait;
        },
        child: CustomScrollView(slivers: [
          SliverSafeArea(
            bottom: false,
            sliver: SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 4, 0),
                child: Row(children: [
                  const PlazaMark(size: 30),
                  const SizedBox(width: 6),
                  const Expanded(child: Align(alignment: Alignment.centerLeft, child: CampusChip())),
                  IconButton(tooltip: 'Saved', onPressed: () => context.push('/saved'), icon: const Icon(Icons.favorite_border_rounded)),
                  if (signedIn) const NotificationBell(),
                ]),
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 6, 16, 14),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${_greeting()}${firstName != null ? ', $firstName' : ''}',
                    maxLines: 1, overflow: TextOverflow.ellipsis, style: context.text.bodyMedium?.copyWith(color: context.plaza.muted)),
                Semantics(header: true, label: 'Wetin you dey find?', excludeSemantics: true, child: const _Headline()),
              ]),
            ),
          ),
          SliverToBoxAdapter(child: _FindBox(onTap: () => context.go('/market'))),
          const SliverToBoxAdapter(child: SizedBox(height: 18)),
          SliverToBoxAdapter(child: waiting ? const _StageWait() : HomeStage(up, onPost: create)),
          SliverToBoxAdapter(child: _tiles(sections)),
          if (lodgeFeed.hasError && !lodgeFeed.hasValue && itemFeed.hasError && !itemFeed.hasValue)
            SliverToBoxAdapter(
              child: ErrorState(onRetry: () {
                ref.invalidate(housingFeedProvider(allHousing));
                ref.invalidate(marketFeedProvider(allMarket));
              }),
            ),
          if (at('market').canSee) const SliverToBoxAdapter(child: FridayRail()),
          ...rail('Happening soon', events, '/events'),
          if (open('events') && events.isEmpty && !Env.lite && ref.watch(eventFeedProvider(null)).hasValue)
            SliverToBoxAdapter(
              child: PostStrip(kind: PostKind.event, title: 'Hosting something?', sub: 'Put it on Plaza and sell tickets.', action: 'Post it', onTap: () => context.push('/events/new')),
            ),
          ...rail('Lodges near campus', [for (final l in rest(lodges, (l) => l.id, 3)) HomePost.listing(l)], '/housing'),
          if (cheap.length >= 4) ...[
            SliverToBoxAdapter(child: SectionHeader('Under ${naira(_cheap)}')),
            SliverToBoxAdapter(
              child: SizedBox(
                height: 164 + 72 * MediaQuery.textScalerOf(context).scale(14) / 14,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  padding: PSpace.page,
                  itemCount: cheap.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 12),
                  itemBuilder: (_, i) => Enter(id: 'cheap:${cheap[i].id}', index: i, child: ListingCard(cheap[i], width: 156)),
                ),
              ),
            ),
          ],
          if (at('market').canSee && ref.watch(leavingSeasonProvider).value == true)
            const SliverToBoxAdapter(child: LeavingCard(padding: EdgeInsets.fromLTRB(16, 28, 16, 0))),
          const SliverToBoxAdapter(child: WantedRail()),
          ...rail('Roommates looking now', mates, '/roommates'),
          ...rail('People who can help', services, '/services'),
          ...rail('Hungry?', kitchens, '/food'),
          SliverToBoxAdapter(
            child: PostStrip(kind: PostKind.item, title: 'Not using it? Sell it.', sub: 'Snap it, name your price, done.', action: 'Sell', onTap: create),
          ),
          if (fresh.isNotEmpty || waiting) ...[
            SliverToBoxAdapter(child: SectionHeader('Fresh in the market', action: 'See all', onAction: () => context.go('/market'))),
            ListingGrid(items: fresh.take(cols * (cols == 2 ? 5 : 3)).toList(), loading: fresh.isEmpty, bottom: 0),
          ],
          SliverToBoxAdapter(child: _TrustNote()),
          const SliverToBoxAdapter(child: SizedBox(height: 100)),
        ]),
      ),
    );
  }

  List<Listing> _live(AsyncValue<Feed<Listing>>? feed) => [for (final l in feed?.value?.items ?? const <Listing>[]) if (l.status == 'active') l];

  Widget _tiles(Map<String, SectionInfo> sections) => KindTiles([
        for (final (kind, art, label, route, section) in [
          (PostKind.place, Art.lodge, 'Lodges', '/housing', 'housing'),
          (PostKind.item, Art.market, 'Market', '/market', 'market'),
          (PostKind.roommate, Art.mates, 'Roommates', '/roommates', 'roommates'),
          if (!Env.lite) ...[
            (PostKind.event, Art.party, 'Events', '/events', 'events'),
            (PostKind.paper, Art.book, 'Study', '/study', 'study'),
            (PostKind.food, Art.pot, 'Food', '/food', 'food'),
            (PostKind.service, Art.scissors, 'Services', '/services', 'services'),
          ],
          (Env.lite ? PostKind.service : PostKind.place, Art.map, 'Map', '/housing/map', 'housing'),
        ])
          if (sections[section]?.status != 'off' || sections[section]!.canSee)
            (kind: kind, art: art, label: label, route: route, soon: sections[section]?.status == 'soon'),
      ]);
}

/// The words are hung up one by one, like signs, the first time Plaza opens.
class _Headline extends StatelessWidget {
  const _Headline();
  @override
  Widget build(BuildContext context) => FittedBox(
        fit: BoxFit.scaleDown,
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          for (final (i, w) in const ['Wetin ', 'you ', 'dey ', 'find?'].indexed) Enter(id: 'headline:$w', index: i * 2, rise: -22, child: Text(w, style: signFont(29, color: context.colors.onSurface))),
        ]),
      );
}

/// Looks like the search box, and gives ideas of what people look for.
class _FindBox extends StatelessWidget {
  const _FindBox({required this.onTap});
  final VoidCallback onTap;
  static const _first = 'Search lodges, gadgets, books…';

  @override
  Widget build(BuildContext context) {
    final style = context.text.bodyLarge?.merge(Theme.of(context).inputDecorationTheme.hintStyle);
    return Padding(
      padding: PSpace.page,
      child: Semantics(
        button: true,
        label: _first,
        excludeSemantics: true,
        onTap: onTap,
        child: Press(
          depth: .02,
          child: InkWell(
            borderRadius: PRadius.all(PRadius.md),
            onTap: onTap,
            child: InputDecorator(
              decoration: InputDecoration(prefixIcon: Icon(Icons.search_rounded, color: context.plaza.muted)),
              child: RollingWords(const [_first, 'Try “self contain”', 'Try “standing fan”', 'Try “iPhone”', 'Try “sneakers”', 'Try “mini fridge”'], style: style),
            ),
          ),
        ),
      ),
    );
  }
}

/// What counts as cheap in the market.
const _cheap = 20000;

class _StageWait extends StatelessWidget {
  const _StageWait();
  @override
  Widget build(BuildContext context) => const Padding(padding: EdgeInsets.fromLTRB(16, 0, 16, 18), child: Skeleton(height: 348, radius: 22));
}

class _TrustNote extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 28, 16, 0),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(Icons.shield_outlined, size: 18, color: context.plaza.muted),
          const SizedBox(width: 8),
          Expanded(
            child: Text('Inspect before you pay. Never send rent before seeing the place in person.',
                style: context.text.bodySmall?.copyWith(color: context.plaza.muted)),
          ),
        ]),
      );
}
