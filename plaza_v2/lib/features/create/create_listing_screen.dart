import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:latlong2/latlong.dart';
import '../../core/data/models/models.dart';
import '../../core/data/repositories/plaza_repository.dart';
import '../../core/photos/photo_field.dart';
import '../../core/photos/photos.dart';
import '../../core/providers.dart';
import '../../core/campus.dart';
import '../../core/theme/theme.dart';
import '../../core/utils/format.dart';
import '../../core/widgets/ui.dart';
import '../housing/housing_screens.dart';
import '../map/housing_map_screen.dart';
import '../marketplace/market_screens.dart';
import 'post_form.dart';

/// After a post changes, everything that shows it loads again.
void refreshListing(WidgetRef ref, ListingKind kind, String id) {
  if (kind == ListingKind.housing) {
    ref.invalidate(housingFeedProvider);
    ref.invalidate(housingByIdProvider(id));
  } else {
    ref.invalidate(marketFeedProvider);
    ref.invalidate(marketByIdProvider(id));
  }
  ref.invalidate(myListingsProvider);
}

/// Opens the form on a post you already made.
class EditListingScreen extends ConsumerWidget {
  const EditListingScreen({super.key, required this.kind, required this.id});
  final ListingKind kind;
  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AsyncValue<Listing?> post = kind == ListingKind.housing ? ref.watch(housingByIdProvider(id)) : ref.watch(marketByIdProvider(id));
    final me = ref.watch(currentUserIdProvider);
    // Keep the form once it's open, even while the post reloads behind it.
    if (post.value case final l? when l.ownerId == me) return CreateListingScreen(key: ValueKey(id), kind: kind, existing: l);
    return Scaffold(
      appBar: AppBar(),
      body: post.isLoading
          ? const Center(child: CircularProgressIndicator())
          : post.hasError
          ? ErrorState(onRetry: () => ref.invalidate(kind == ListingKind.housing ? housingByIdProvider(id) : marketByIdProvider(id)))
          : const EmptyState(icon: Icons.lock_outline_rounded, title: "You can't edit this post", message: 'Only the person who posted it can.'),
    );
  }
}

/// One form for both listing types; fields switch on [kind]. With [existing] it edits that post.
class CreateListingScreen extends ConsumerStatefulWidget {
  const CreateListingScreen({super.key, required this.kind, this.existing});
  final ListingKind kind;
  final Listing? existing;
  @override
  ConsumerState<CreateListingScreen> createState() => _CreateListingState();
}

class _CreateListingState extends ConsumerState<CreateListingScreen> {
  final _form = GlobalKey<FormState>();
  final _scroll = ScrollController();
  late final Listing? _old = widget.existing;
  late final HousingListing? _oldHome = _old is HousingListing ? _old : null;
  late final MarketItem? _oldItem = _old is MarketItem ? _old : null;
  late final _title = TextEditingController(text: _old?.title);
  late final _desc = TextEditingController(text: _old?.description);
  late final _price = TextEditingController(text: _old == null ? '' : groupThousands('${_old.price}'));
  late final _place = TextEditingController(text: _old?.place);
  late final _photos = PhotoSet(max: _old != null && _old.photos.length > 8 ? _old.photos.length : 8, saved: _old?.photos ?? const []);
  late String _category = _oldHome?.category ?? _oldItem?.category ?? (_housing ? 'self_contained' : 'electronics');
  late String _condition = _oldItem?.condition ?? 'good';
  late String _period = _oldHome?.rentPeriod ?? 'yearly';
  late bool _noIncrement = _oldHome?.noSuddenIncrement ?? false;
  late final _amenities = <String>{...?_oldHome?.amenities};
  late LatLng? _pin = _oldHome?.latitude == null || _oldHome?.longitude == null ? null : LatLng(_oldHome!.latitude!, _oldHome.longitude!);
  bool _busy = false, _tried = false;
  late final String _start = _snapshot;

  bool get _housing => widget.kind == ListingKind.housing;
  static const _amenityOptions = ['water', 'electricity', 'prepaid_meter', 'security', 'fenced', 'tiled', 'wardrobe', 'kitchen', 'parking', 'wifi'];
  static const _periods = {'yearly': 'Year', 'session': 'Session', 'semester': 'Semester', 'monthly': 'Month'};

  String get _snapshot => [
        _title.text, _desc.text, _price.text, _place.text, _category, _condition, _period, _noIncrement, _pin, //
        ..._amenities, '|', for (final p in _photos.items) p.url ?? identityHashCode(p),
      ].join('\n');

  @override
  void initState() {
    super.initState();
    _start; // remembers how the form opened
  }

  @override
  void dispose() {
    for (final c in [_title, _desc, _price, _place]) {
      c.dispose();
    }
    _scroll.dispose();
    _photos.dispose();
    super.dispose();
  }

  void _say(String s) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(s)));

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    setState(() => _tried = true); // from now on, errors clear as they're fixed
    final valid = _form.currentState!.validate();
    if (_photos.isEmpty) {
      _scroll.animateTo(0, duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
      return _say('Add at least one photo');
    }
    if (!valid) return _say('Check the fields marked in red');
    setState(() => _busy = true);
    final repo = ref.read(repoProvider);
    try {
      final urls = await _photos.upload((b) => repo.uploadPhoto(b, folder: _housing ? PhotoFolder.listings : PhotoFolder.marketplace));
      final data = <String, dynamic>{
        'title': _title.text.trim(),
        'description': _desc.text.trim(),
        'category': _category,
        'photos': urls,
        if (_housing) ...{
          'rent_amount': nairaValue(_price.text),
          'rent_period': _period,
          'address': _place.text.trim(),
          'amenities': _amenities.toList(),
          'no_sudden_increment': _noIncrement,
          'latitude': _pin?.latitude,
          'longitude': _pin?.longitude,
        } else ...{
          'condition': _condition,
          'price': nairaValue(_price.text),
          'location_text': _place.text.trim(),
        },
      };
      final id = _old?.id ?? (_housing ? await repo.createHousing(data) : await repo.createMarketItem(data));
      if (_old != null) await repo.updateListing(widget.kind, id, data);
      if (!mounted) return;
      refreshListing(ref, widget.kind, id);
      if (_old != null && context.canPop()) {
        context.pop();
      } else {
        context.pushReplacement(_housing ? '/housing/$id' : '/market/$id');
      }
      _say(_old == null ? "It's live. People can see it now." : 'Changes saved');
    } catch (e) {
      if (mounted) _say(postProblem(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final home = campusOf(ref, ref.watch(myProfileProvider).value?.campusId); // posts go to your own campus
    // Older posts can carry a choice that's no longer offered; keep it until they pick another.
    final cats = {
      for (final e in (_housing ? housingCategories : marketCategories).entries) ?e.key: e.value,
    }..putIfAbsent(_category, () => titleCase(_category));
    final periods = {..._periods}..putIfAbsent(_period, () => titleCase(_period));
    final conds = {...conditions}..putIfAbsent(_condition, () => titleCase(_condition));
    return LeaveGuard(
      busy: _busy,
      editing: _old != null,
      changed: () => _snapshot != _start,
      child: Scaffold(
      appBar: AppBar(
        leading: context.canPop() ? null : CloseButton(onPressed: () => context.go('/')),
        title: Text(_old != null ? 'Edit post' : _housing ? 'List a place' : 'Sell an item'),
      ),
      body: Form(
        key: _form,
        autovalidateMode: _tried ? AutovalidateMode.onUserInteraction : AutovalidateMode.disabled,
        child: AbsorbPointer(absorbing: _busy, child: SingleChildScrollView(controller: _scroll, padding: const EdgeInsets.fromLTRB(20, 8, 20, 32), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('Photos', style: context.text.titleMedium),
          const SizedBox(height: 4),
          Text('Use clear photos you took yourself. Tap one to make it the cover.', style: context.text.bodySmall),
          const SizedBox(height: 12),
          PhotoField(photos: _photos, enabled: !_busy),
          const SizedBox(height: 24),
          TextFormField(
            controller: _title,
            textCapitalization: TextCapitalization.sentences,
            maxLength: 70,
            textInputAction: TextInputAction.next,
            decoration: InputDecoration(labelText: 'Title', hintText: _housing ? 'Self-contain near North Gate' : 'iPhone 12, 128GB'),
            validator: (v) => (v ?? '').trim().length < 5 ? 'Give it a clear title, at least 5 letters' : null,
          ),
          const SizedBox(height: 16),
          DropdownButtonFormField<String>(
            initialValue: _category,
            decoration: const InputDecoration(labelText: 'Category'),
            items: [for (final e in cats.entries) DropdownMenuItem(value: e.key, child: Text(e.value))],
            onChanged: (v) => setState(() => _category = v!),
          ),
          const SizedBox(height: 16),
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(
              child: TextFormField(
                controller: _price,
                keyboardType: TextInputType.number,
                inputFormatters: [NairaFormatter()],
                decoration: InputDecoration(labelText: _housing ? 'Rent' : 'Price', prefixText: '₦ '),
                validator: (v) => nairaValue(v ?? '') > 0 ? null : 'Enter an amount',
              ),
            ),
            if (_housing) ...[
              const SizedBox(width: 12),
              Expanded(
                child: DropdownButtonFormField<String>(
                  initialValue: _period,
                  decoration: const InputDecoration(labelText: 'Per'),
                  items: [for (final e in periods.entries) DropdownMenuItem(value: e.key, child: Text(e.value))],
                  onChanged: (v) => setState(() => _period = v!),
                ),
              ),
            ],
          ]),
          if (!_housing) ...[
            const SizedBox(height: 20),
            Text('Condition', style: context.text.titleSmall),
            const SizedBox(height: 8),
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final e in conds.entries)
                ChoiceChip(label: Text(e.value), selected: _condition == e.key, onSelected: (_) => setState(() => _condition = e.key)),
            ]),
          ],
          const SizedBox(height: 16),
          TextFormField(
            controller: _place,
            decoration: InputDecoration(labelText: _housing ? 'Address / area' : 'Meet-up spot', hintText: _housing ? 'Behind Permanent Site gate' : 'Faculty of Science'),
            validator: (v) => _housing && (v ?? '').trim().isEmpty ? 'Where is it?' : null,
          ),
          if (_housing) ...[
            const SizedBox(height: 12),
            OutlinedButton.icon(
              icon: Icon(_pin == null ? Icons.add_location_alt_outlined : Icons.location_on_rounded, color: _pin == null ? null : context.colors.primary),
              label: Text(_pin == null ? 'Pin it on the map (recommended)' : 'Pinned · ${distanceFromCampus(_pin!.latitude, _pin!.longitude, home)}'),
              onPressed: () async {
                final p = await Navigator.of(context).push<LatLng>(MaterialPageRoute(builder: (_) => LocationPickerScreen(initial: _pin, campus: home)));
                if (p != null) setState(() => _pin = p);
              },
            ),
          ],
          const SizedBox(height: 16),
          TextFormField(
            controller: _desc,
            minLines: 4,
            maxLines: 8,
            maxLength: 2000,
            textCapitalization: TextCapitalization.sentences,
            decoration: InputDecoration(
              labelText: 'Description',
              alignLabelWithHint: true,
              hintText: _housing ? 'Water, light, how far from school, what the rent covers' : 'Any faults, what comes with it, why you\'re selling',
            ),
          ),
          if (_housing) ...[
            const SizedBox(height: 20),
            Text('Amenities', style: context.text.titleSmall),
            const SizedBox(height: 8),
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final a in {..._amenityOptions, ..._amenities})
                FilterChip(
                  label: Text(titleCase(a)),
                  selected: _amenities.contains(a),
                  onSelected: (on) => setState(() => on ? _amenities.add(a) : _amenities.remove(a)),
                ),
            ]),
            const SizedBox(height: 12),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('No sudden rent increment'),
              subtitle: const Text('Promise tenants the price is locked for their stay'),
              value: _noIncrement,
              onChanged: (v) => setState(() => _noIncrement = v),
            ),
          ],
        ]))),
      ),
      bottomNavigationBar: PublishBar(label: _old == null ? 'Publish' : 'Save changes', photos: _photos, busy: _busy, onPressed: _submit),
      ),
    );
  }
}
