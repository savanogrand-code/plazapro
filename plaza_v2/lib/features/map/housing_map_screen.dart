import 'package:material_ui/material_ui.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:latlong2/latlong.dart';
import '../../core/data/models/models.dart';
import '../../core/campus.dart';
import '../../core/theme/theme.dart';
import '../../core/theme/tokens.dart';
import '../../core/utils/format.dart';
import '../../core/widgets/listing_card.dart';
import '../../core/widgets/plaza_map.dart';
import '../../core/widgets/ui.dart';
import '../housing/housing_screens.dart';

/// All active lodges with coordinates, as price pins around campus.
class HousingMapScreen extends ConsumerStatefulWidget {
  const HousingMapScreen({super.key});
  @override
  ConsumerState<HousingMapScreen> createState() => _HousingMapState();
}

class _HousingMapState extends ConsumerState<HousingMapScreen> {
  final _map = MapController();
  String? _category;
  HousingListing? _selected;

  String _short(int n) => n >= 1000000 ? '₦${(n / 1000000).toStringAsFixed(n % 1000000 == 0 ? 0 : 1)}m' : '₦${(n / 1000).round()}k';

  @override
  Widget build(BuildContext context) {
    final campus = ref.watch(campusProvider);
    final center = LatLng(campus.lat, campus.lng);
    final q = (category: _category, verifiedOnly: false, query: '');
    final feed = ref.watch(housingFeedProvider(q));
    final all = feed.value ?? const <HousingListing>[];
    final pinned = all.where((l) => l.latitude != null && l.longitude != null).toList();

    return Scaffold(
      body: Stack(children: [
        PlazaMap(
          controller: _map,
          center: center,
          onTap: (_) => setState(() => _selected = null),
          layers: [
            MarkerLayer(markers: [
              campusMarker(context, campus),
              for (final l in pinned)
                Marker(
                  point: LatLng(l.latitude!, l.longitude!),
                  width: 84,
                  height: 36,
                  child: _PricePin(
                    label: _short(l.price),
                    selected: _selected?.id == l.id,
                    verified: l.isVerified,
                    onTap: () {
                      setState(() => _selected = l);
                      _map.move(LatLng(l.latitude!, l.longitude!), _map.camera.zoom);
                    },
                  ),
                ),
            ]),
          ],
        ),
        SafeArea(
          child: Column(children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
              child: Row(children: [
                Material(
                  color: context.colors.surface,
                  shape: const CircleBorder(),
                  elevation: 2,
                  child: IconButton(tooltip: 'Back', icon: const Icon(Icons.arrow_back_rounded), onPressed: () => Navigator.of(context).maybePop()),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Material(
                    color: context.colors.surface,
                    borderRadius: PRadius.all(PRadius.pill),
                    elevation: 2,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                      child: Text(
                        feed.isLoading ? 'Loading lodges…' : '${pinned.length} on the map${all.length > pinned.length ? ' · ${all.length - pinned.length} without a location' : ''}',
                        style: context.text.titleSmall,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                ),
              ]),
            ),
            const SizedBox(height: 10),
            PillRow(options: housingCategories, selected: _category, onSelect: (v) => setState(() => (_category = v, _selected = null))),
          ]),
        ),
        Positioned(
          right: 16,
          bottom: (_selected == null ? 24 : 196) + MediaQuery.paddingOf(context).bottom,
          child: FloatingActionButton.small(
            heroTag: 'recenter',
            tooltip: 'Back to campus',
            backgroundColor: context.colors.surface,
            foregroundColor: context.colors.onSurface,
            onPressed: () => _map.move(center, 14.5),
            child: const Icon(Icons.my_location_rounded),
          ),
        ),
        AnimatedPositioned(
          duration: PMotion.base,
          curve: PMotion.curve,
          left: 16,
          right: 16,
          bottom: _selected == null ? -200 : 16 + MediaQuery.paddingOf(context).bottom,
          child: _selected == null ? const SizedBox.shrink() : _SelectedCard(_selected!),
        ),
      ]),
    );
  }
}

class _PricePin extends StatelessWidget {
  const _PricePin({required this.label, required this.selected, required this.verified, required this.onTap});
  final String label;
  final bool selected, verified;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final bg = selected ? context.colors.onSurface : context.colors.surface;
    final fg = selected ? context.colors.surface : context.colors.onSurface;
    return Center(
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedScale(
          scale: selected ? 1.12 : 1,
          duration: PMotion.fast,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: bg,
              borderRadius: PRadius.all(PRadius.pill),
              border: Border.all(color: selected ? Colors.transparent : context.plaza.line),
              boxShadow: const [BoxShadow(color: Colors.black26, blurRadius: 6, offset: Offset(0, 2))],
            ),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              if (verified) ...[Icon(Icons.verified_rounded, size: 12, color: selected ? fg : context.plaza.verified), const SizedBox(width: 3)],
              Text(label, style: TextStyle(fontWeight: FontWeight.w800, fontSize: 12.5, color: fg)),
            ]),
          ),
        ),
      ),
    );
  }
}

class _SelectedCard extends ConsumerWidget {
  const _SelectedCard(this.l);
  final HousingListing l;
  @override
  Widget build(BuildContext context, WidgetRef ref) => Material(
        color: context.colors.surface,
        borderRadius: PRadius.all(PRadius.lg),
        elevation: 6,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => openListing(context, l),
          child: SizedBox(
            height: 156,
            child: Row(children: [
              SizedBox(width: 130, child: NetImage(l.cover)),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(priceLine(l), style: context.text.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
                    const SizedBox(height: 2),
                    Text(l.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: context.text.bodyMedium),
                    const Spacer(),
                    Row(children: [
                      Icon(Icons.directions_walk_rounded, size: 14, color: context.plaza.muted),
                      const SizedBox(width: 4),
                      Expanded(child: Text(distanceFromCampus(l.latitude!, l.longitude!, campusOf(ref, l.campusId)), style: context.text.bodySmall)),
                    ]),
                    const SizedBox(height: 6),
                    Wrap(spacing: 6, children: [
                      Tag(titleCase(l.category)),
                      if (l.isVerified) const Tag('Verified', tone: BadgeTone.verified),
                    ]),
                  ]),
                ),
              ),
            ]),
          ),
        ),
      );
}

/// Full-screen picker used by the create-listing form.
class LocationPickerScreen extends StatefulWidget {
  const LocationPickerScreen({super.key, this.initial, required this.campus});
  final LatLng? initial;
  final Campus campus;
  @override
  State<LocationPickerScreen> createState() => _LocationPickerState();
}

class _LocationPickerState extends State<LocationPickerScreen> {
  final _map = MapController();
  late LatLng _center = widget.initial ?? LatLng(widget.campus.lat, widget.campus.lng);

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Pin the location')),
        body: Stack(alignment: Alignment.center, children: [
          PlazaMap(
            controller: _map,
            center: _center,
            zoom: 16,
            layers: [
              MarkerLayer(markers: [campusMarker(context, widget.campus)]),
            ],
          ),
          // Fixed centre pin; the map moves underneath it.
          const IgnorePointer(child: Padding(padding: EdgeInsets.only(bottom: 40), child: PlazaPin())),
          Positioned(
            top: 12,
            left: 16,
            right: 16,
            child: Material(
              color: context.colors.surface,
              borderRadius: PRadius.all(PRadius.md),
              elevation: 2,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Text('Drag the map so the pin sits on the building entrance.', style: context.text.bodyMedium, textAlign: TextAlign.center),
              ),
            ),
          ),
        ]),
        bottomNavigationBar: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
            child: FilledButton(
              onPressed: () {
                _center = _map.camera.center;
                Navigator.pop(context, _center);
              },
              child: const Text('Use this location'),
            ),
          ),
        ),
      );
}
