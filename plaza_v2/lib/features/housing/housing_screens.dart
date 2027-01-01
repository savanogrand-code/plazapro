import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/motion/moves.dart';
import '../../core/front.dart';
import '../../core/router/deferred.dart';
import '../map/listing_mini_map.dart' deferred as mini_map;
import '../../core/data/models/models.dart';
import '../../core/feed.dart';
import '../../core/providers.dart';
import '../../core/tapped.dart';
import '../../core/campus.dart';
import '../../core/theme/theme.dart';
import '../../core/utils/format.dart';
import '../../core/widgets/listing_card.dart';
import '../../core/widgets/listing_detail.dart';
import '../../core/widgets/post_filter.dart';
import '../../core/widgets/ui.dart';
import '../../core/widgets/sign_in_prompt.dart';
import '../moving/moving_data.dart' show movingReadyProvider;
import '../wanted/wanted_widgets.dart';

typedef HousingQuery = ({String? category, bool verifiedOnly, bool takeover, String query, PostFilter filter});

final housingFeedProvider = AsyncNotifierProvider.family<FeedNotifier<HousingListing>, Feed<HousingListing>, HousingQuery>((q) => FeedNotifier((ref) {
      final repo = ref.watch(repoProvider);
      return (
        name: q.query.trim().isEmpty && !q.verifiedOnly && !q.takeover && q.filter == noFilter ? 'housing.${repo.campusId}.${q.category ?? 'all'}' : null,
        rows: (from) => repo.housing(category: q.category, verifiedOnly: q.verifiedOnly, takeover: q.takeover, query: q.query, filter: q.filter, from: from),
      );
    }, read: HousingListing.fromJson, id: (l) => l.id, owner: (l) => l.ownerId));

/// Every lodge, newest first. Home shows the start of it.
const HousingQuery _takeovers = (category: null, verifiedOnly: false, takeover: true, query: '', filter: noFilter);
const HousingQuery allHousing = (category: null, verifiedOnly: false, takeover: false, query: '', filter: noFilter);

/// The map shows them all at once.
final housingMapProvider = FutureProvider.family<List<HousingListing>, String?>((ref, category) {
  final repo = ref.watch(repoProvider);
  return withoutBlocked(ref, () async => [for (final r in await repo.housing(category: category, limit: 300)) HousingListing.fromJson(r)], (l) => l.ownerId);
});
final housingByIdProvider = FutureProvider.family<HousingListing?, String>((ref, id) => ref.watch(repoProvider).housingById(id));

const housingCategories = {
  null: 'All',
  'hostel': 'Hostels',
  'self_contained': 'Self-contain',
  'single_room': 'Rooms',
  'apartment': 'Apartments',
};

class HousingScreen extends ConsumerStatefulWidget {
  const HousingScreen({super.key});
  @override
  ConsumerState<HousingScreen> createState() => _HousingScreenState();
}

class _HousingScreenState extends ConsumerState<HousingScreen> {
  String? _category;
  bool _verified = false;
  String _query = '';
  PostFilter _filter = noFilter;
  bool _takeover = false;
  Timer? _debounce;

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final q = (category: _category, verifiedOnly: _verified, takeover: _takeover, query: _query, filter: _filter);
    final feed = ref.watch(housingFeedProvider(q));
    final search = (section: 'housing', words: _query, category: _category, filter: _filter);
    for (final c in housingCategories.keys) {
      onFrontAsk(context, ref, 'category:${c ?? ''}', () => setState(() => _category = c));
    }
    onFrontAsk(context, ref, 'verified', () => setState(() => _verified = true));
    return Scaffold(
      body: PlazaRefresh(
        onRefresh: () => ref.refresh(housingFeedProvider(q).future),
        child: MoreOnScroll(onMore: () => ref.read(housingFeedProvider(q).notifier).more(), child: CustomScrollView(slivers: [
          SliverAppBar(
            pinned: true,
            titleSpacing: 16,
            title: Text('Housing', style: context.text.headlineMedium),
            actions: [
              Padding(
                padding: const EdgeInsets.only(right: 12),
                child: TextButton.icon(
                  onPressed: () => context.push('/housing/map'),
                  icon: const Icon(Icons.map_outlined, size: 18),
                  label: const Text('Map'),
                ),
              ),
            ],
          ),
          SliverToBoxAdapter(
            child: SearchField(
              hint: 'Search by name or area',
              onChanged: (v) {
                _debounce?.cancel();
                _debounce = Timer(const Duration(milliseconds: 350), () => setState(() => _query = v));
              },
            ),
          ),
          const SliverToBoxAdapter(child: SizedBox(height: 12)),
          SliverToBoxAdapter(
            child: PillRow(options: housingCategories, selected: _category, onSelect: (v) => setState(() => _category = v)),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 10, 16, 0),
              child: Row(children: [
                Expanded(
                  child: Text(
                    feed.value?.count('place', 'places') ?? ' ',
                    style: context.text.bodySmall,
                  ),
                ),
                Pill(
                  label: 'Verified',
                  icon: Icons.verified_outlined,
                  selected: _verified,
                  onTap: () => setState(() => _verified = !_verified),
                ),
                const SizedBox(width: 8),
                FilterPill(filter: _filter, section: 'housing', onChanged: (f) => setState(() => _filter = f)),
              ]),
            ),
          ),
          if (_takeover || (ref.watch(movingReadyProvider) && (ref.watch(housingFeedProvider(_takeovers)).value?.items.isNotEmpty ?? false)))
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Pill(label: 'Rooms to take over', icon: Icons.key_rounded, selected: _takeover, onTap: () => setState(() => _takeover = !_takeover)),
                ),
              ),
            ),
          SliverToBoxAdapter(child: SearchTools(search)),
          ...feed.when(
            loading: () => [const ListingGrid(items: [], loading: true)],
            error: (e, _) => [SliverFillRemaining(child: ErrorState(onRetry: () => ref.invalidate(housingFeedProvider(q))))],
            data: (f) => f.items.isEmpty && !f.more
                ? [
                    SliverFillRemaining(
                      hasScrollBody: false,
                      child: _takeover
                          ? EmptyState(
                              icon: Icons.key_rounded,
                              title: 'No rooms to take over right now',
                              message: 'Leaving before your rent ends? Pass your room on to someone.',
                              action: 'Pass on my room',
                              onAction: () => ref.read(currentUserIdProvider) == null ? showSignInPrompt(context, 'Sign in to pass on your room') : context.push('/takeover/new'),
                            )
                          : NothingMatches(
                              search,
                              icon: Icons.apartment_outlined,
                              title: 'No places match',
                              message: 'Try a different category or clear your search.',
                              onClear: () => setState(() => _filter = noFilter),
                            ),
                    ),
                  ]
                : [ListingGrid(items: f.items, bottom: 0), FeedEnd(f, onRetry: () => ref.read(housingFeedProvider(q).notifier).more(again: true))],
          ),
        ])),
      ),
    );
  }
}

class HousingDetailScreen extends ConsumerWidget {
  const HousingDetailScreen({super.key, required this.id});
  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ref.watch(housingByIdProvider(id)).orTapped(id).when(
          loading: () => const DetailLoading(),
          error: (_, _) => Scaffold(appBar: PlazaBar(), body: ErrorState(onRetry: () => ref.invalidate(housingByIdProvider(id)))),
          data: (l) => l == null
              ? Scaffold(appBar: PlazaBar(), body: const EmptyState(icon: Icons.search_off_rounded, title: 'Listing not found', message: 'It may have been taken down.'))
              : ListingDetail(
                  listing: l,
                  headline: '${naira(l.price)} ${periodOf(l)}',
                  tags: [
                    if (l.isTakeover) const Tag('Take over this room', tone: BadgeTone.accent, icon: Icons.key_rounded),
                    Tag(titleCase(l.category)),
                    if (statusLabel(l) case final s?) Tag(s, tone: BadgeTone.dark),
                    if (l.isVerified) const Tag('Verified host', tone: BadgeTone.verified, icon: Icons.verified_rounded),
                    if (l.noSuddenIncrement) const Tag('No sudden increment', tone: BadgeTone.accent, icon: Icons.lock_outline_rounded),
                  ],
                  facts: [
                    if (l.place != null) (Icons.place_outlined, 'Location', l.place!),
                    if (l.isTakeover) ...[
                      (Icons.login_rounded, 'Move in', l.takeoverFrom == null || l.takeoverFrom!.isBefore(DateTime.now()) ? 'Now' : 'From ${fullDay(l.takeoverFrom!)}'),
                      (Icons.event_busy_outlined, 'Rent is paid until', fullDay(l.takeoverUntil!)),
                      (Icons.handshake_outlined, 'The landlord', l.status == 'pending_approval' ? 'Hasn’t agreed yet' : 'Agreed to this'),
                    ] else
                      (Icons.calendar_today_outlined, 'Rent period', titleCase(l.rentPeriod)),
                    if (l.availabilityDate != null && !l.isTakeover)
                      (Icons.event_available_outlined, 'Available from', '${l.availabilityDate!.day}/${l.availabilityDate!.month}/${l.availabilityDate!.year}'),
                  ],
                  map: l.latitude == null || l.longitude == null
                      ? null
                      : (
                          widget: Deferred(
                            mini_map.loadLibrary,
                            (_) => mini_map.ListingMiniMap(lat: l.latitude!, lng: l.longitude!, campus: campusOf(ref, l.campusId)),
                            inline: true,
                          ),
                          caption: distanceFromCampus(l.latitude!, l.longitude!, campusOf(ref, l.campusId)),
                        ),
                  chips: l.amenities.map(titleCase).toList(),
                  chipsTitle: 'Amenities',
                  extraTitle: l.houseRules == null ? null : 'House rules',
                  extraBody: l.houseRules,
                  primaryAction: l.status == 'active' ? (l.isTakeover ? 'Message' : 'Message host') : null,
                  onChanged: () {
                    ref.invalidate(housingFeedProvider);
                    ref.invalidate(housingMapProvider);
                    ref.invalidate(housingByIdProvider(id));
                    ref.invalidate(myListingsProvider);
                  },
                ),
        );
  }
}
