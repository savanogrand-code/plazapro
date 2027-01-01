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
import '../../core/video/tour.dart';
import '../../core/widgets/ui.dart';
import '../housing/housing_screens.dart';
import '../map/housing_map_screen.dart';
import '../marketplace/market_screens.dart';
import '../moving/moving_data.dart';
import 'post_form.dart';
import 'post_signs.dart';
import 'post_style.dart';
import '../../core/motion/celebrate.dart';
import '../../core/motion/plaza_line.dart';

/// After a post changes, everything that shows it loads again.
void refreshListing(WidgetRef ref, ListingKind kind, String id) {
  if (kind == ListingKind.housing) {
    ref.invalidate(housingFeedProvider);
    ref.invalidate(housingMapProvider);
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
      appBar: PlazaBar(),
      body: post.isLoading
          ? const PlazaLoader()
          : post.hasError
          ? ErrorState(onRetry: () => ref.invalidate(kind == ListingKind.housing ? housingByIdProvider(id) : marketByIdProvider(id)))
          : const EmptyState(icon: Icons.lock_outline_rounded, title: "You can't edit this post", message: 'Only the person who posted it can.'),
    );
  }
}

/// One form for both listing types; fields switch on [kind]. With [existing] it edits that post.
class CreateListingScreen extends ConsumerStatefulWidget {
  const CreateListingScreen({super.key, required this.kind, this.existing, this.sale});
  final ListingKind kind;

  /// The moving out sale a new item goes into.
  final String? sale;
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
  late final _tour = TourVideo(isOurVideo(_old?.videoUrl) ? _old!.videoUrl : null);
  late String _category = _oldHome?.category ?? _oldItem?.category ?? (_housing ? 'self_contained' : 'electronics');
  late String _condition = _oldItem?.condition ?? 'good';
  late String _period = _oldHome?.rentPeriod ?? 'yearly';
  late bool _noIncrement = _oldHome?.noSuddenIncrement ?? false;
  late final _amenities = <String>{...?_oldHome?.amenities};
  late LatLng? _pin = _oldHome?.latitude == null || _oldHome?.longitude == null ? null : LatLng(_oldHome!.latitude!, _oldHome.longitude!);
  bool _busy = false, _tried = false;
  late final String _start = _snapshot;

  bool get _housing => widget.kind == ListingKind.housing;
  /// The landlord agreed to this room and these dates, so only the words, photos and price can change.
  bool get _passOn => _oldHome?.isTakeover ?? false;
  static const _amenityOptions = amenityOptions;
  static const _periods = {'yearly': 'Year', 'session': 'Session', 'semester': 'Semester', 'monthly': 'Month'};

  String get _snapshot => [
        _title.text, _desc.text, _price.text, _place.text, _category, _condition, _period, _noIncrement, _pin, //
        ..._amenities, _tour.url, _tour.file?.path, '|', for (final p in _photos.items) p.url ?? identityHashCode(p),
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
    _tour.dispose();
    super.dispose();
  }

  void _say(String s) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(s)));

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    setState(() => _tried = true); // from now on, errors clear as they're fixed
    final valid = checkForm(_form);
    if (_photos.isEmpty) {
      _scroll.animateTo(0, duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
      return _say('Add at least one photo');
    }
    if (!valid) return _say('Check the fields marked in red');
    setState(() => _busy = true);
    final repo = ref.read(repoProvider);
    try {
      final urls = await _photos.upload((b) => repo.uploadPhoto(b, folder: _housing ? PhotoFolder.listings : PhotoFolder.marketplace));
      final video = await _tour.upload(repo.uploadTour);
      final data = <String, dynamic>{
        'title': _title.text.trim(),
        'description': _desc.text.trim(),
        'category': _category,
        'photos': urls,
        if (video != _old?.videoUrl) 'video_url': video,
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
          'sale_id': ?widget.sale,
        },
      };
      final id = _old?.id ?? (_housing ? await repo.createHousing(data) : await repo.createMarketItem(data));
      if (_old != null) await repo.updateListing(widget.kind, id, data);
      if (!mounted) return;
      refreshListing(ref, widget.kind, id);
      if (widget.sale ?? _oldItem?.saleId case final sale?) {
        ref.invalidate(movingByIdProvider(sale));
        ref.invalidate(movingFeedProvider);
      }
      if (_old != null && context.canPop()) {
        context.pop();
      } else {
        widget.sale != null && context.canPop() ? context.pop() : context.pushReplacement(_housing ? '/housing/$id' : '/market/$id');
      }
      if (_old == null) celebrate(context, "It's up!", color: _housing ? PostKind.place.pop : PostKind.item.pop);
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
      child: PostScaffold(
        kind: _housing ? PostKind.place : PostKind.item,
        title: _old != null ? 'Edit your post' : _housing ? 'List a place' : 'Sell an item',
        scroll: _scroll,
        onClose: () => context.canPop() ? Navigator.maybePop(context) : context.go('/'),
        sign: ListenableBuilder(
          listenable: Listenable.merge([_photos, _title, _price, _place]),
          builder: (_, _) => _housing
              ? ToLetBoard(photo: coverOf(_photos), title: _title.text, price: _price.text, period: _passOn ? periodOf(_oldHome!) : periods[_period]!.toLowerCase(), place: _place.text, says: _passOn ? 'TAKE OVER' : 'TO LET')
              : PriceTag(photo: coverOf(_photos), title: _title.text, price: _price.text, note: conds[_condition]!),
        ),
        bar: PublishBar(label: _old != null ? 'Save changes' : _housing ? 'Put up the board' : 'Put it up for sale', photos: _photos, tour: _tour, busy: _busy, onPressed: _submit),
        form: Form(
          key: _form,
          autovalidateMode: _tried ? AutovalidateMode.onUserInteraction : AutovalidateMode.disabled,
          child: AbsorbPointer(
            absorbing: _busy,
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              PostSection('Photos', sub: 'Clear ones you took yourself. Tap a photo to make it the cover.', children: [PhotoField(photos: _photos, enabled: !_busy)]),
              PostSection(
                _housing ? 'Video walkthrough (optional)' : 'Video (optional)',
                sub: _housing ? 'People trust a place more when they can look around it.' : 'People buy faster when they can see that it works.',
                children: [TourField(tour: _tour, enabled: !_busy, hint: _housing ? 'Walk from the gate to the room. Up to 2 minutes.' : 'Show it from all sides, and switch it on. Up to 2 minutes.')],
              ),
              PostSection(_housing ? 'The place' : 'The item', children: [
                TextFormField(
                  controller: _title,
                  textCapitalization: TextCapitalization.sentences,
                  maxLength: 70,
                  textInputAction: TextInputAction.next,
                  decoration: InputDecoration(labelText: 'Title', hintText: _housing ? 'Self-contain near North Gate' : 'iPhone 12, 128GB'),
                  validator: (v) => (v ?? '').trim().length < 5 ? 'Give it a clear title, at least 5 letters' : null,
                ),
                if (!_passOn) Choices(label: 'Type', options: cats, icons: postIcons, isOn: (k) => k == _category, onPick: (k) => setState(() => _category = k)),
                if (!_housing) Choices(label: 'Condition', options: conds, isOn: (k) => k == _condition, onPick: (k) => setState(() => _condition = k)),
              ]),
              PostSection(_passOn ? 'What you want for it' : _housing ? 'Rent' : 'Price', children: [
                TextFormField(
                  controller: _price,
                  keyboardType: TextInputType.number,
                  inputFormatters: [NairaFormatter()],
                  style: signFont(26, color: context.colors.onSurface),
                  decoration: InputDecoration(labelText: _passOn ? 'For all the time left' : _housing ? 'Rent' : 'Price', prefixText: '₦ ', prefixStyle: signFont(26, color: context.colors.onSurface)),
                  validator: (v) => nairaValue(v ?? '') > 0 ? null : 'Enter an amount',
                ),
                if (_housing && !_passOn) ...[
                  Choices(label: 'Paid every', options: periods, isOn: (k) => k == _period, onPick: (k) => setState(() => _period = k)),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('No sudden rent increase'),
                    subtitle: const Text('Promise tenants the price is locked for their stay'),
                    value: _noIncrement,
                    onChanged: (v) => setState(() => _noIncrement = v),
                  ),
                ],
              ]),
              if (!_passOn) PostSection(_housing ? 'Where it is' : 'Where to meet', children: [
                TextFormField(
                  controller: _place,
                  decoration: InputDecoration(labelText: _housing ? 'Address or area' : 'Meet-up spot (optional)', hintText: _housing ? 'Behind Permanent Site gate' : 'Faculty of Science'),
                  validator: (v) => _housing && (v ?? '').trim().isEmpty ? 'Where is it?' : null,
                ),
                if (_housing)
                  OutlinedButton.icon(
                    icon: Icon(_pin == null ? Icons.add_location_alt_outlined : Icons.location_on_rounded),
                    label: Text(_pin == null ? 'Pin it on the map (recommended)' : 'Pinned · ${distanceFromCampus(_pin!.latitude, _pin!.longitude, home)}'),
                    onPressed: () async {
                      final p = await Navigator.of(context).push<LatLng>(MaterialPageRoute(builder: (_) => LocationPickerScreen(initial: _pin, campus: home)));
                      if (p != null && mounted) setState(() => _pin = p);
                    },
                  ),
              ]),
              if (_housing)
                PostSection('What it has', children: [
                  Choices(
                    options: {for (final a in {..._amenityOptions, ..._amenities}) a: a == 'wifi' ? 'Wi-Fi' : titleCase(a)},
                    icons: postIcons,
                    isOn: _amenities.contains,
                    onPick: (a) => setState(() => _amenities.contains(a) ? _amenities.remove(a) : _amenities.add(a)),
                  ),
                ]),
              PostSection('Anything else?', children: [
                TextFormField(
                  controller: _desc,
                  minLines: 4,
                  maxLines: 8,
                  maxLength: 2000,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: InputDecoration(
                    labelText: 'Description',
                    alignLabelWithHint: true,
                    hintText: _housing ? 'Water, light, how far from school, what the rent covers' : "Any faults, what comes with it, why you're selling",
                  ),
                ),
              ]),
              if (!_housing && widget.existing == null && widget.sale == null && ref.watch(movingReadyProvider))
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    onPressed: () => context.push('/sale/new'),
                    icon: const Icon(Icons.inventory_2_outlined, size: 20),
                    label: const Text('Selling everything in your room? Do it in one go'),
                  ),
                ),
            ]),
          ),
        ),
      ),
    );
  }
}

const amenityOptions = ['water', 'electricity', 'prepaid_meter', 'security', 'fenced', 'tiled', 'wardrobe', 'kitchen', 'parking', 'wifi'];

const postIcons = {
  'electronics': Icons.devices_rounded, 'books': Icons.menu_book_rounded, 'furniture': Icons.chair_rounded, 'appliances': Icons.kitchen_rounded, //
  'fashion': Icons.checkroom_rounded, 'other': Icons.category_rounded, //
  'hostel': Icons.apartment_rounded, 'self_contained': Icons.home_rounded, 'single_room': Icons.bed_rounded, 'apartment': Icons.holiday_village_rounded, //
  'water': Icons.water_drop_rounded, 'electricity': Icons.bolt_rounded, 'prepaid_meter': Icons.electric_meter_rounded, 'security': Icons.security_rounded, //
  'fenced': Icons.fence_rounded, 'tiled': Icons.grid_view_rounded, 'wardrobe': Icons.door_sliding_rounded, 'kitchen': Icons.soup_kitchen_rounded, //
  'parking': Icons.local_parking_rounded, 'wifi': Icons.wifi_rounded, //
};
