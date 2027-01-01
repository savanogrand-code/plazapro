import 'dart:async';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException;
import '../../core/campus.dart';
import '../../core/data/repositories/plaza_repository.dart' show PhotoFolder;
import '../../core/motion/celebrate.dart';
import '../../core/photos/photo_field.dart';
import '../../core/photos/photos.dart';
import '../../core/providers.dart';
import '../../core/theme/theme.dart';
import '../../core/theme/tokens.dart';
import '../../core/utils/format.dart';
import '../../core/video/tour.dart';
import '../../core/widgets/ui.dart';
import '../create/create_listing_screen.dart' show amenityOptions, postIcons;
import '../create/post_form.dart';
import '../create/post_signs.dart';
import '../create/post_style.dart';
import '../housing/housing_screens.dart' show housingCategories;
import '../map/housing_map_screen.dart' show LocationPickerScreen;
import 'takeover_data.dart';

/// 08012345678, however it was typed. Null when it isn't a Nigerian mobile number.
String? landlordNumber(String s) {
  final n = s.replaceAll(RegExp(r'\D'), '').replaceFirst(RegExp(r'^234'), '0');
  return RegExp(r'^0[789][01]\d{8}$').hasMatch(n) ? n : null;
}

/// Leaving before the rent ends: pass the room on for the time that's left. The landlord has to agree first.
class TakeoverForm extends ConsumerStatefulWidget {
  const TakeoverForm({super.key});
  @override
  ConsumerState<TakeoverForm> createState() => _TakeoverFormState();
}

class _TakeoverFormState extends ConsumerState<TakeoverForm> {
  final _form = GlobalKey<FormState>();
  final _scroll = ScrollController();
  final _days = GlobalKey();
  final _photos = PhotoSet();
  final _tour = TourVideo(null);
  final _title = TextEditingController(), _price = TextEditingController(), _place = TextEditingController(), _about = TextEditingController();
  final _find = TextEditingController(), _landlord = TextEditingController(), _phone = TextEditingController();
  final _amenities = <String>{};
  String _category = 'self_contained', _words = '';
  DateTime? _from, _until;
  LatLng? _pin;
  Lodge? _lodge;
  bool _busy = false, _tried = false, _typeIt = false;
  Timer? _wait;

  List<TextEditingController> get _boxes => [_title, _price, _place, _about, _find, _landlord, _phone];

  @override
  void dispose() {
    _wait?.cancel();
    for (final c in _boxes) {
      c.dispose();
    }
    _scroll.dispose();
    _photos.dispose();
    _tour.dispose();
    super.dispose();
  }

  void _say(String s, [SnackBarAction? action]) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(s), action: action));

  String get _stay => _until == null ? '' : stayLength(_from, _until!);

  Future<void> _day({required bool end}) async {
    final now = DateTime.now(), today = DateTime(now.year, now.month, now.day);
    final first = end ? (_from ?? today).add(const Duration(days: 21)) : today, last = today.add(Duration(days: end ? 729 : 119));
    final was = end ? _until : _from;
    final d = await showDatePicker(
      context: context,
      firstDate: first,
      lastDate: last,
      initialDate: was != null && !was.isBefore(first) ? was : end ? first.add(const Duration(days: 90)) : first,
      helpText: end ? 'Until when is the rent paid?' : 'When can they move in?',
    );
    if (d == null || !mounted) return;
    setState(() {
      end ? _until = d : _from = d;
      if (_until != null && _until!.isBefore((_from ?? today).add(const Duration(days: 21)))) _until = null;
    });
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    setState(() => _tried = true);
    final ok = checkForm(_form);
    if (_photos.isEmpty) {
      _scroll.animateTo(0, duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
      return _say('Add at least one photo');
    }
    if (!ok) return _say('Check the fields marked in red');
    if (_from == null || _until == null) {
      Scrollable.ensureVisible(_days.currentContext!, duration: const Duration(milliseconds: 250), alignment: .2, curve: Curves.easeOut);
      return _say('Choose both days');
    }
    if (_lodge == null && !_typeIt) return _say('Tell us who your landlord is');
    setState(() => _busy = true);
    final repo = ref.read(repoProvider);
    try {
      final photos = await _photos.upload((b) => repo.uploadPhoto(b, folder: PhotoFolder.listings));
      final video = await _tour.upload(repo.uploadTour);
      final id = await ref.read(supabaseProvider).rpc('post_takeover', params: {
        'p_title': _title.text.trim(), 'p_category': _category, 'p_price': nairaValue(_price.text), 'p_from': isoDay(_from!), 'p_until': isoDay(_until!), //
        'p_address': _place.text.trim(), 'p_photos': photos, 'p_about': _about.text.trim(), 'p_amenities': _amenities.toList(), 'p_video': video, //
        'p_lodge': _lodge?.id, 'p_landlord': _lodge == null ? _landlord.text.trim() : null, 'p_phone': _lodge == null ? landlordNumber(_phone.text) : null, //
        'p_lat': _pin?.latitude, 'p_lng': _pin?.longitude,
      }) as String;
      ref.invalidate(myListingsProvider);
      if (!mounted) return;
      context.pushReplacement('/takeover/$id');
      celebrate(context, 'Asked!', color: PostKind.place.pop);
    } catch (e) {
      if (!mounted) return;
      final router = GoRouter.of(context), open = e is PostgrestException && e.hint == 'post_takeover_open';
      _say(postProblem(e), open ? SnackBarAction(label: 'Your posts', onPressed: () => router.go('/profile')) : null);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final home = campusOf(ref, ref.watch(myProfileProvider).value?.campusId);
    final price = nairaValue(_price.text), months = _until == null ? 0.0 : _until!.difference(_from ?? DateTime.now()).inDays / 30.44;
    Widget day(String label, DateTime? d, {required bool end}) => OutlinedButton.icon(
          onPressed: () => _day(end: end),
          icon: Icon(end ? Icons.event_busy_outlined : Icons.login_rounded, size: 20),
          label: FittedBox(child: Text(d == null ? label : '${end ? 'Until' : 'From'} ${fullDay(d)}')),
        );
    return LeaveGuard(
      changed: () => !_photos.isEmpty || _tour.file != null || _from != null || _until != null || _lodge != null || _boxes.any((c) => c.text.isNotEmpty),
      busy: _busy,
      child: PostScaffold(
        kind: PostKind.place,
        title: 'Pass on your room',
        scroll: _scroll,
        onClose: () => context.canPop() ? Navigator.maybePop(context) : context.go('/'),
        sign: ListenableBuilder(
          listenable: Listenable.merge([_photos, _title, _price, _place]),
          builder: (_, _) => ToLetBoard(says: 'TAKE OVER', photo: coverOf(_photos), title: _title.text, price: _price.text, period: _stay.isEmpty ? 'for …' : 'for $_stay', place: _place.text),
        ),
        bar: PublishBar(label: 'Ask my landlord', photos: _photos, tour: _tour, busy: _busy, onPressed: _submit),
        form: Form(
          key: _form,
          autovalidateMode: _tried ? AutovalidateMode.onUserInteraction : AutovalidateMode.disabled,
          child: AbsorbPointer(
            absorbing: _busy,
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              PostSection('Photos', sub: 'Show the room as it is now. Tap a photo to make it the cover.', children: [PhotoField(photos: _photos, enabled: !_busy)]),
              PostSection('Video walkthrough (optional)', children: [TourField(tour: _tour, enabled: !_busy, hint: 'Walk from the gate to the room. Up to 2 minutes.')]),
              PostSection('The room', children: [
                TextFormField(
                  controller: _title,
                  textCapitalization: TextCapitalization.sentences,
                  maxLength: 70,
                  decoration: const InputDecoration(labelText: 'Title', hintText: 'Self-contain with steady water'),
                  validator: (v) => (v ?? '').trim().length < 5 ? 'Give it a clear title, at least 5 letters' : null,
                ),
                Choices(label: 'Type', options: {for (final e in housingCategories.entries) ?e.key: e.value}, icons: postIcons, isOn: (k) => k == _category, onPick: (k) => setState(() => _category = k)),
                TextFormField(
                  controller: _place,
                  decoration: const InputDecoration(labelText: 'Lodge name or area', hintText: 'Behind Permanent Site gate'),
                  validator: (v) => (v ?? '').trim().length < 3 ? 'Where is it?' : null,
                ),
                OutlinedButton.icon(
                  icon: Icon(_pin == null ? Icons.add_location_alt_outlined : Icons.location_on_rounded),
                  label: Text(_pin == null ? 'Pin it on the map (optional)' : 'Pinned · ${distanceFromCampus(_pin!.latitude, _pin!.longitude, home)}'),
                  onPressed: () async {
                    final p = await Navigator.of(context).push<LatLng>(MaterialPageRoute(builder: (_) => LocationPickerScreen(initial: _pin, campus: home)));
                    if (p != null && mounted) setState(() => _pin = p);
                  },
                ),
              ]),
              PostSection('The time that’s left', key: _days, children: [
                TwoUp(day('They can move in…', _from, end: false), day('Rent is paid until…', _until, end: true)),
                if (_tried && (_from == null || _until == null)) Text('Choose both days', style: context.text.bodyMedium?.copyWith(color: context.colors.error)),
                TextFormField(
                  controller: _price,
                  keyboardType: TextInputType.number,
                  inputFormatters: [NairaFormatter()],
                  onChanged: (_) => setState(() {}),
                  style: signFont(26, color: context.colors.onSurface),
                  decoration: InputDecoration(
                    labelText: 'What you want for it',
                    prefixText: '₦ ',
                    prefixStyle: signFont(26, color: context.colors.onSurface),
                    helperText: _stay.isEmpty ? 'For all the time left, not per year' : price > 0 && months >= 1.8 ? 'For $_stay. That’s about ${naira((price / months.round() / 100).round() * 100)} a month' : 'For $_stay',
                    helperMaxLines: 3,
                  ),
                  validator: (v) => nairaValue(v ?? '') > 0 ? null : 'Enter an amount',
                ),
              ]),
              PostSection('Your landlord', sub: 'The room goes up once they agree. Nobody else sees their name or number.', children: _landlordPart()),
              PostSection('What it has', children: [
                Choices(
                  options: {for (final a in amenityOptions) a: a == 'wifi' ? 'Wi-Fi' : titleCase(a)},
                  icons: postIcons,
                  isOn: _amenities.contains,
                  onPick: (a) => setState(() => _amenities.contains(a) ? _amenities.remove(a) : _amenities.add(a)),
                ),
              ]),
              PostSection('Anything else?', children: [
                TextFormField(
                  controller: _about,
                  minLines: 3,
                  maxLines: 8,
                  maxLength: 2000,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: const InputDecoration(labelText: 'Description (optional)', alignLabelWithHint: true, hintText: 'Why you’re leaving, and what stays in the room'),
                ),
              ]),
            ]),
          ),
        ),
      ),
    );
  }

  List<Widget> _landlordPart() {
    if (_lodge case final l?) {
      return [
        Card(
          child: ListTile(
            leading: ClipRRect(borderRadius: PRadius.all(10), child: SizedBox.square(dimension: 48, child: NetImage(l.photo, icon: Icons.apartment_rounded))),
            title: Text(l.title, maxLines: 2, overflow: TextOverflow.ellipsis),
            subtitle: const Text('We’ll ask this host on Plaza'),
            trailing: IconButton(tooltip: 'Choose another', icon: const Icon(Icons.close_rounded), onPressed: () => setState(() => _lodge = null)),
          ),
        ),
      ];
    }
    if (_typeIt) {
      return [
        TextFormField(
          controller: _landlord,
          textCapitalization: TextCapitalization.words,
          inputFormatters: [LengthLimitingTextInputFormatter(80)],
          decoration: const InputDecoration(labelText: 'Landlord or caretaker’s name'),
          validator: (v) => (v ?? '').trim().length < 2 ? 'Who should we call?' : null,
        ),
        TextFormField(
          controller: _phone,
          keyboardType: TextInputType.phone,
          decoration: const InputDecoration(labelText: 'Their phone number', hintText: '0803 123 4567', helperText: 'Our team calls them once. We delete the number after that.', helperMaxLines: 2),
          validator: (v) => landlordNumber(v ?? '') == null ? 'Check the number' : null,
        ),
        Align(alignment: Alignment.centerLeft, child: TextButton(onPressed: () => setState(() => _typeIt = false), child: const Text('Search for the lodge instead'))),
      ];
    }
    final found = ref.watch(lodgesHereProvider(_words)), none = _words.trim().length >= 3 && (found.value?.isEmpty ?? found.hasError);
    return [
      TextField(
        controller: _find,
        decoration: const InputDecoration(labelText: 'Find your lodge on Plaza', prefixIcon: Icon(Icons.search_rounded)),
        onChanged: (v) {
          _wait?.cancel();
          _wait = Timer(const Duration(milliseconds: 350), () => setState(() => _words = v));
        },
      ),
      for (final l in found.value ?? const <Lodge>[])
        Card(
          clipBehavior: Clip.antiAlias,
          child: ListTile(
            onTap: () {
              _find.clear();
              setState(() => (_lodge = l, _words = ''));
            },
            leading: ClipRRect(borderRadius: PRadius.all(10), child: SizedBox.square(dimension: 44, child: NetImage(l.photo, icon: Icons.apartment_rounded))),
            title: Text(l.title, maxLines: 1, overflow: TextOverflow.ellipsis),
            subtitle: Text(l.place, maxLines: 1, overflow: TextOverflow.ellipsis),
          ),
        ),
      if (none) Text('We don’t know that lodge yet.', style: context.text.bodyMedium),
      OutlinedButton(onPressed: () => setState(() => _typeIt = true), child: const Text('It’s not here. Type their number')),
    ];
  }
}
