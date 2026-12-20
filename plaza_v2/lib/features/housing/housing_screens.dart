import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import '../../core/widgets/plaza_map.dart';
import '../../core/data/models/models.dart';
import '../../core/providers.dart';
import '../../core/theme/theme.dart';
import '../../core/utils/format.dart';
import '../../core/widgets/listing_card.dart';
import '../../core/widgets/listing_detail.dart';
import '../../core/widgets/ui.dart';

typedef HousingQuery = ({String? category, bool verifiedOnly, String query});

final housingFeedProvider = FutureProvider.family<List<HousingListing>, HousingQuery>(
  (ref, q) => ref.watch(repoProvider).housing(category: q.category, verifiedOnly: q.verifiedOnly, query: q.query),
);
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
  Timer? _debounce;

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final q = (category: _category, verifiedOnly: _verified, query: _query);
    final feed = ref.watch(housingFeedProvider(q));
    return Scaffold(
      body: RefreshIndicator(
        onRefresh: () => ref.refresh(housingFeedProvider(q).future),
        child: CustomScrollView(slivers: [
          SliverAppBar(
            pinned: true,
            expandedHeight: 108,
            actions: [
              Padding(
                padding: const EdgeInsets.only(right: 12),
                child: FilledButton.tonalIcon(
                  onPressed: () => context.push('/housing/map'),
                  icon: const Icon(Icons.map_outlined, size: 18),
                  label: const Text('Map'),
                  style: FilledButton.styleFrom(minimumSize: const Size(0, 40), backgroundColor: context.plaza.accentSoft, foregroundColor: context.plaza.accentText),
                ),
              ),
            ],
            flexibleSpace: FlexibleSpaceBar(
              titlePadding: const EdgeInsetsDirectional.only(start: 20, bottom: 14),
              title: Text('Housing', style: context.text.headlineMedium),
            ),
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
          const SliverToBoxAdapter(child: SizedBox(height: 14)),
          SliverToBoxAdapter(
            child: PillRow(options: housingCategories, selected: _category, onSelect: (v) => setState(() => _category = v)),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 10, 20, 0),
              child: Row(children: [
                Expanded(
                  child: Text(
                    feed.whenOrNull(data: (d) => '${d.length} ${d.length == 1 ? 'place' : 'places'}') ?? ' ',
                    style: context.text.bodySmall,
                  ),
                ),
                Pill(
                  label: 'Verified only',
                  icon: Icons.verified_outlined,
                  selected: _verified,
                  onTap: () => setState(() => _verified = !_verified),
                ),
              ]),
            ),
          ),
          ...feed.when(
            loading: () => [const ListingGrid(items: [], loading: true)],
            error: (e, _) => [SliverFillRemaining(child: ErrorState(onRetry: () => ref.invalidate(housingFeedProvider(q))))],
            data: (items) => items.isEmpty
                ? [
                    const SliverFillRemaining(
                      hasScrollBody: false,
                      child: EmptyState(
                        icon: Icons.apartment_outlined,
                        title: 'No places match',
                        message: 'Try a different category or clear your search.',
                      ),
                    ),
                  ]
                : [ListingGrid(items: items)],
          ),
        ]),
      ),
    );
  }
}

class HousingDetailScreen extends ConsumerWidget {
  const HousingDetailScreen({super.key, required this.id});
  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ref.watch(housingByIdProvider(id)).when(
          loading: () => const DetailLoading(),
          error: (_, _) => Scaffold(appBar: AppBar(), body: ErrorState(onRetry: () => ref.invalidate(housingByIdProvider(id)))),
          data: (l) => l == null
              ? Scaffold(appBar: AppBar(), body: const EmptyState(icon: Icons.search_off_rounded, title: 'Listing not found', message: 'It may have been taken down.'))
              : ListingDetail(
                  listing: l,
                  headline: '${naira(l.price)} ${rentPeriodLabel(l.rentPeriod)}',
                  tags: [
                    Tag(titleCase(l.category)),
                    if (l.isVerified) const Tag('Verified host', tone: BadgeTone.verified, icon: Icons.verified_rounded),
                    if (l.noSuddenIncrement) const Tag('No sudden increment', tone: BadgeTone.accent, icon: Icons.lock_outline_rounded),
                  ],
                  facts: [
                    if (l.place != null) (Icons.place_outlined, 'Location', l.place!),
                    (Icons.calendar_today_outlined, 'Rent period', titleCase(l.rentPeriod)),
                    if (l.availabilityDate != null)
                      (Icons.event_available_outlined, 'Available from', '${l.availabilityDate!.day}/${l.availabilityDate!.month}/${l.availabilityDate!.year}'),
                  ],
                  map: l.latitude == null || l.longitude == null
                      ? null
                      : (
                          widget: PlazaMap(
                            center: LatLng(l.latitude!, l.longitude!),
                            zoom: 15.5,
                            interactive: false,
                            layers: [
                              MarkerLayer(markers: [
                                campusMarker(context),
                                Marker(point: LatLng(l.latitude!, l.longitude!), width: 44, height: 44, alignment: Alignment.topCenter, child: const PlazaPin()),
                              ]),
                            ],
                          ),
                          caption: distanceFromCampus(l.latitude!, l.longitude!),
                        ),
                  chips: l.amenities.map(titleCase).toList(),
                  chipsTitle: 'Amenities',
                  extraTitle: l.houseRules == null ? null : 'House rules',
                  extraBody: l.houseRules,
                  primaryAction: 'Message host',
                ),
        );
  }
}
