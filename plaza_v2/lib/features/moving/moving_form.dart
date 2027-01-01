import 'dart:math' as math;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException;
import '../../core/data/repositories/plaza_repository.dart' show PhotoFolder;
import '../../core/motion/celebrate.dart';
import '../../core/motion/motion.dart';
import '../../core/motion/plaza_line.dart';
import '../../core/photos/photo_field.dart';
import '../../core/photos/photos.dart';
import '../../core/providers.dart';
import '../../core/theme/theme.dart';
import '../../core/theme/tokens.dart';
import '../../core/utils/format.dart';
import '../../core/widgets/ui.dart';
import '../create/post_form.dart';
import '../create/post_signs.dart';
import '../create/post_style.dart';
import '../marketplace/market_screens.dart' show conditions, marketCategories, marketFeedProvider;
import 'moving_data.dart';

/// One photo, one thing: its name, its price and how good it is.
class _Thing {
  _Thing(this.photo);
  final PhotoItem photo;
  final title = TextEditingController(), price = TextEditingController();
  String condition = 'good';
  String? chosen;
  String get category => chosen ?? guessCategory(title.text);

  void dispose() {
    title.dispose();
    price.dispose();
  }
}

/// Sell a whole room at once. With [old], change the pickup day and the other details of a sale that's up.
class MovingForm extends ConsumerStatefulWidget {
  const MovingForm({super.key, this.old});
  final MovingSale? old;
  @override
  ConsumerState<MovingForm> createState() => _MovingFormState();
}

class _MovingFormState extends ConsumerState<MovingForm> {
  final _form = GlobalKey<FormState>();
  final _scroll = ScrollController();
  final _days = GlobalKey();
  final _photos = PhotoSet(max: 20);
  final _things = <_Thing>[];
  late final _old = widget.old;
  late final _area = TextEditingController(text: _old?.area);
  late final _note = TextEditingController(text: _old?.note);
  late final _all = TextEditingController(text: _old?.allPrice == null ? '' : groupThousands('${_old!.allPrice}'));
  late DateTime? _day = _old?.day;
  bool _busy = false, _tried = false;
  late final String _start = _snapshot;

  int get _sum => _old?.total ?? _things.fold(0, (n, t) => n + nairaValue(t.price.text));
  String get _snapshot => [_area.text, _note.text, _all.text, _day, for (final t in _things) ...[identityHashCode(t), t.title.text, t.price.text]].join('|');

  @override
  void initState() {
    super.initState();
    _start;
    _photos.addListener(_match);
    lostPhotos().then((f) {
      if (mounted && f.isNotEmpty && _old == null) _add(f);
    });
  }

  @override
  void dispose() {
    for (final t in _things) {
      t.dispose();
    }
    for (final c in [_area, _note, _all]) {
      c.dispose();
    }
    _scroll.dispose();
    _photos.dispose();
    super.dispose();
  }

  /// A card for every photo, and none for a photo that couldn't be used.
  void _match() {
    if (!mounted) return;
    setState(() {
      _things.removeWhere((t) {
        final gone = !_photos.items.contains(t.photo);
        if (gone) WidgetsBinding.instance.addPostFrameCallback((_) => t.dispose());
        return gone;
      });
      for (final p in _photos.items) {
        if (!_things.any((t) => t.photo == p)) _things.add(_Thing(p));
      }
    });
  }

  void _say(String s, [SnackBarAction? action]) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(s), action: action));

  Future<void> _pick() async {
    final List<XFile> files;
    try {
      files = await pickPhotos(context, room: math.max(1, _photos.max - _photos.items.length));
    } catch (_) {
      return _say('Plaza can\'t open your photos. Allow photo and camera access in your phone settings.');
    }
    if (files.isNotEmpty) await _add(files);
  }

  Future<void> _add(List<XFile> files) async {
    final note = await _photos.add(files);
    if (note != null && mounted) _say(note);
  }

  Future<void> _chooseDay() async {
    final now = DateTime.now();
    final d = await showDatePicker(context: context, firstDate: now, lastDate: now.add(const Duration(days: 89)), initialDate: _day == null || _day!.isBefore(now) ? now : _day!);
    if (d != null && mounted) setState(() => _day = d);
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    setState(() => _tried = true);
    final ok = checkForm(_form);
    if (_old == null && _things.length < 2) {
      _scroll.animateTo(0, duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
      return _say('Add at least 2 things. For one thing, use “Sell an item”.');
    }
    if (!ok) return _say('Check the fields marked in red');
    if (_day == null) {
      Scrollable.ensureVisible(_days.currentContext!, duration: const Duration(milliseconds: 250), alignment: .2, curve: Curves.easeOut);
      return _say('Choose a pickup day');
    }
    setState(() => _busy = true);
    final db = ref.read(supabaseProvider), all = nairaValue(_all.text);
    final common = {'p_day': isoDay(_day!), 'p_area': _area.text, 'p_note': _note.text, 'p_all': all == 0 ? null : all};
    try {
      if (_old != null) {
        await db.rpc('change_moving', params: {'p_id': _old.id, ...common});
      } else {
        final repo = ref.read(repoProvider);
        await _photos.upload((b) => repo.uploadPhoto(b, folder: PhotoFolder.marketplace));
      }
      final id = _old?.id ??
          await db.rpc('post_moving', params: {
            ...common,
            'p_items': [
              for (final t in _things) {'title': t.title.text.trim(), 'price': nairaValue(t.price.text), 'condition': t.condition, 'category': t.category, 'photos': [t.photo.url]},
            ],
          }) as String;
      ref.invalidate(movingFeedProvider);
      ref.invalidate(movingByIdProvider(id));
      ref.invalidate(myMovingProvider);
      if (_old == null) {
        ref.invalidate(marketFeedProvider);
        ref.invalidate(myListingsProvider);
      }
      if (!mounted) return;
      if (_old != null) {
        context.canPop() ? context.pop() : context.go('/sale/$id');
        return _say('Changes saved');
      }
      context.pushReplacement('/sale/$id');
      celebrate(context, 'Everything’s up!', color: PostKind.moving.pop);
      _say('Your sale is live. Share the link and clear the room.');
    } catch (e) {
      if (!mounted) return;
      final router = GoRouter.of(context), open = e is PostgrestException && e.hint == 'post_sale_open';
      final mine = open ? await ref.read(myMovingProvider.future).then<String?>((s) => s?.id).catchError((_) => null) : null;
      if (mounted) _say(postProblem(e), mine == null ? null : SnackBarAction(label: 'See it', onPressed: () => router.push('/sale/$mine')));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final days = weekendDays(DateTime.now());
    final other = _day != null && !days.any((d) => d == _day);
    return LeaveGuard(
      changed: () => _snapshot != _start,
      busy: _busy,
      editing: _old != null,
      child: PostScaffold(
        kind: PostKind.moving,
        title: _old != null ? 'Change your sale' : 'Moving out sale',
        scroll: _scroll,
        onClose: () => context.canPop() ? Navigator.maybePop(context) : context.go('/'),
        sign: ListenableBuilder(
          listenable: Listenable.merge([_all, for (final t in _things) t.price]),
          builder: (_, _) => MovingBox(
            photos: _old != null
                ? [for (final p in _old.photos) NetImage(p)]
                : [for (final t in _things.take(4)) if (t.photo.bytes != null) Image.memory(t.photo.bytes!, fit: BoxFit.cover, cacheWidth: 300, gaplessPlayback: true)],
            day: _day == null ? '' : dayName(_day!),
            count: _old?.left ?? _things.length,
            price: nairaValue(_all.text) > 0 ? _all.text : _sum > 0 ? groupThousands('$_sum') : '',
          ),
        ),
        bar: PublishBar(label: _old != null ? 'Save changes' : _things.length < 2 ? 'Start the sale' : 'Put up all ${_things.length} things', photos: _photos, busy: _busy, onPressed: _submit),
        form: Form(
          key: _form,
          autovalidateMode: _tried ? AutovalidateMode.onUserInteraction : AutovalidateMode.disabled,
          child: AbsorbPointer(
            absorbing: _busy,
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              if (_old == null)
                PostSection('What are you leaving behind?', sub: 'One photo for each thing. Pick them all at once, then name them.', children: [
                  for (final t in _things) Enter(key: ObjectKey(t), rise: 26, child: _card(t)),
                  if (!_photos.isFull) _addTile(),
                ]),
              PostSection('Pickup day', key: _days, sub: 'Everyone comes that day, so you carry nothing.', children: [
                Wrap(spacing: 8, runSpacing: 8, children: [
                  for (final d in days) Pill(label: dayName(d), selected: _day == d, onTap: () => setState(() => _day = d)),
                  Pill(label: other ? dayName(_day!) : 'Another day', icon: Icons.event_rounded, selected: other, onTap: _chooseDay),
                ]),
                if (_tried && _day == null) Text('Choose a day', style: context.text.bodyMedium?.copyWith(color: context.colors.error)),
                TextFormField(
                  controller: _area,
                  textCapitalization: TextCapitalization.words,
                  inputFormatters: [LengthLimitingTextInputFormatter(60)],
                  decoration: const InputDecoration(labelText: 'Where (optional)', hintText: 'Your lodge or the nearest landmark'),
                ),
              ]),
              PostSection('One price for everything', sub: 'Optional. A small discount gets the whole room gone in one go.', children: [
                TextFormField(
                  controller: _all,
                  keyboardType: TextInputType.number,
                  inputFormatters: [NairaFormatter()],
                  style: signFont(24, color: context.colors.onSurface),
                  decoration: InputDecoration(labelText: 'For all of it', prefixText: '₦ ', prefixStyle: signFont(24, color: context.colors.onSurface), helperText: _sum > 0 ? 'Added up it’s ${naira(_sum)}' : null),
                  validator: (v) {
                    final n = nairaValue(v ?? '');
                    return n > 0 && _sum > 0 && n >= _sum ? 'Make it less than ${naira(_sum)}' : null;
                  },
                ),
                TextFormField(
                  controller: _note,
                  minLines: 2,
                  maxLines: 5,
                  maxLength: 300,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: const InputDecoration(labelText: 'Anything else? (optional)', hintText: 'Come with a friend to carry the bed', alignLabelWithHint: true),
                ),
              ]),
            ]),
          ),
        ),
      ),
    );
  }

  // A Builder: the post's own colors are only known inside its page
  Widget _addTile() => Builder(
        builder: (context) => Semantics(
          button: true,
          child: Material(
            color: context.plaza.accentSoft,
            shape: RoundedRectangleBorder(borderRadius: PRadius.all(16), side: BorderSide(color: PostKind.moving.deep, width: 1.8)),
            child: InkWell(
              borderRadius: PRadius.all(16),
              onTap: _pick,
              child: Padding(
                padding: EdgeInsets.symmetric(vertical: _things.isEmpty ? 34 : 18, horizontal: 16),
                child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  Icon(Icons.add_a_photo_rounded, color: context.plaza.accentText, size: 28),
                  const SizedBox(width: 12),
                  Flexible(child: Text(_things.isEmpty ? 'Add photos of your things' : 'Add more things', style: context.text.titleLarge?.copyWith(color: context.plaza.accentText))),
                ]),
              ),
            ),
          ),
        ),
      );

  Widget _card(_Thing t) {
    final p = t.photo, wait = p.state == PhotoState.preparing || p.state == PhotoState.uploading, n = _things.indexOf(t) + 1;
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 12, 4, 12),
      decoration: BoxDecoration(color: context.colors.surface, borderRadius: PRadius.all(18), border: Border.all(color: context.plaza.line, width: 1.5)),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        ClipRRect(
          borderRadius: PRadius.all(12),
          child: SizedBox.square(
            dimension: 84,
            child: Stack(fit: StackFit.expand, children: [
              p.bytes == null ? ColoredBox(color: context.plaza.sunken) : Image.memory(p.bytes!, fit: BoxFit.cover, cacheWidth: 260, gaplessPlayback: true, semanticLabel: 'Photo of thing $n'),
              if (wait || p.state == PhotoState.failed) const ColoredBox(color: Colors.black38),
              if (wait) const Center(child: SizedBox.square(dimension: 22, child: CircularProgressIndicator(strokeWidth: 2.4, color: Colors.white))),
              if (p.state == PhotoState.failed) const Icon(Icons.cloud_off_rounded, color: Colors.white),
            ]),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            TextFormField(
              controller: t.title,
              textCapitalization: TextCapitalization.sentences,
              textInputAction: TextInputAction.next,
              inputFormatters: [LengthLimitingTextInputFormatter(70)],
              decoration: const InputDecoration(labelText: 'What is it?', hintText: 'Standing fan', isDense: true),
              validator: (v) => (v ?? '').trim().length < 3 ? 'Name it, at least 3 letters' : null,
            ),
            const SizedBox(height: 10),
            TextFormField(
              controller: t.price,
              keyboardType: TextInputType.number,
              textInputAction: TextInputAction.next,
              inputFormatters: [NairaFormatter()],
              decoration: const InputDecoration(labelText: 'Price', prefixText: '₦ ', isDense: true),
              validator: (v) => nairaValue(v ?? '') > 0 ? null : 'Enter a price',
            ),
            const SizedBox(height: 8),
            ListenableBuilder(
              listenable: t.title,
              builder: (_, _) => Wrap(spacing: 8, runSpacing: 8, children: [
                _menu(conditions[t.condition]!, 'How good it is', conditions, (v) => setState(() => t.condition = v)),
                _menu(marketCategories[t.category]!, 'Kind', {for (final e in marketCategories.entries) ?e.key: e.value}, (v) => setState(() => t.chosen = v)),
              ]),
            ),
          ]),
        ),
        IconButton(tooltip: 'Remove thing $n', icon: const Icon(Icons.close_rounded), onPressed: () => _photos.remove(p)),
      ]),
    );
  }

  Widget _menu(String now, String tip, Map<String, String> all, ValueChanged<String> pick) => PopupMenuButton<String>(
        tooltip: tip,
        onSelected: pick,
        itemBuilder: (_) => [for (final e in all.entries) PopupMenuItem(value: e.key, child: Text(e.value))],
        child: Container(
          constraints: const BoxConstraints(minHeight: 40),
          padding: const EdgeInsets.fromLTRB(12, 8, 6, 8),
          decoration: BoxDecoration(color: context.plaza.sunken, borderRadius: PRadius.all(12)),
          child: Row(mainAxisSize: MainAxisSize.min, children: [Flexible(child: Text(now, style: context.text.titleSmall)), const Icon(Icons.arrow_drop_down_rounded)]),
        ),
      );
}

/// The form on a sale that's up.
class EditMovingScreen extends ConsumerWidget {
  const EditMovingScreen({super.key, required this.id});
  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sale = ref.watch(movingByIdProvider(id));
    if (sale.value case final s? when s.userId == ref.watch(currentUserIdProvider) && s.live) return MovingForm(key: ValueKey(id), old: s);
    return Scaffold(
      appBar: PlazaBar(),
      body: sale.isLoading
          ? const PlazaLoader()
          : sale.hasError
          ? ErrorState(onRetry: () => ref.invalidate(movingByIdProvider(id)))
          : const EmptyState(icon: Icons.lock_outline_rounded, title: 'You can’t change this sale', message: 'It has ended, or someone else made it.'),
    );
  }
}
