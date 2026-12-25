import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import '../../core/campus.dart';
import '../../core/data/repositories/plaza_repository.dart';
import '../../core/photos/photo_field.dart';
import '../../core/photos/photos.dart';
import '../../core/providers.dart';
import '../../core/theme/theme.dart';
import '../../core/utils/contact.dart';
import '../../core/utils/format.dart';
import '../../core/widgets/section_gate.dart';
import '../../core/widgets/ui.dart';
import '../create/post_form.dart';
import '../create/post_signs.dart';
import '../create/post_style.dart';
import '../payments/boost.dart';
import 'food_data.dart';

/// Register a kitchen, wait for an admin, and keep the menu up to date.
class MyKitchenScreen extends ConsumerWidget {
  const MyKitchenScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) => ref.watch(myKitchenProvider).when(
        skipLoadingOnReload: true,
        loading: () => Scaffold(appBar: PlazaBar(), body: const Center(child: CircularProgressIndicator())),
        error: (_, _) => Scaffold(appBar: PlazaBar(), body: ErrorState(onRetry: () => ref.invalidate(myKitchenProvider))),
        data: (k) => k == null ? const SectionGate('food', posting: true, child: KitchenForm()) : _Kitchen(k),
      );
}

class _Kitchen extends ConsumerWidget {
  const _Kitchen(this.k);
  final Kitchen k;

  void _refresh(WidgetRef ref) => ref
    ..invalidate(myKitchenProvider)
    ..invalidate(menuProvider(k.id))
    ..invalidate(kitchenProvider(k.id))
    ..invalidate(kitchensProvider);

  Future<void> _do(BuildContext context, WidgetRef ref, Future<void> Function() work) async {
    final say = ScaffoldMessenger.of(context);
    try {
      await work();
    } catch (e) {
      say.showSnackBar(SnackBar(content: Text(postProblem(e))));
    }
    if (context.mounted) _refresh(ref);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final db = ref.read(supabaseProvider);
    final (icon, title, text) = switch (k.status) {
      'active' => (Icons.check_circle_outline_rounded, "You're approved", 'People see your kitchen when Food is open on your campus.'),
      'rejected' => (Icons.error_outline_rounded, 'Not approved', 'Your notifications say why. Change your details and we will look again.'),
      'archived' => (Icons.pause_circle_outline_rounded, 'Taken down', 'Contact support to open it again.'),
      _ => (Icons.hourglass_top_rounded, 'Waiting for approval', 'Our team is checking your kitchen. You can add your menu now.'),
    };
    void dish([Dish? d]) => Navigator.of(context).push(MaterialPageRoute<void>(fullscreenDialog: true, builder: (_) => DishForm(kitchen: k, dish: d)));

    return Scaffold(
      appBar: PlazaBar(title: Text(k.name), actions: [
        IconButton(tooltip: 'Edit details', icon: const Icon(Icons.edit_outlined), onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(fullscreenDialog: true, builder: (_) => KitchenForm(kitchen: k)))),
      ]),
      floatingActionButton: FloatingActionButton.extended(shape: const StadiumBorder(), onPressed: dish, icon: const Icon(Icons.add_rounded), label: const Text('Add a dish')),
      body: ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 100), children: [
        Card(child: ListTile(leading: Icon(icon, color: context.plaza.accentText), title: Text(title, style: context.text.titleMedium), subtitle: Text(text))),
        if (k.status == 'active')
          SwitchListTile(
            title: Text(k.open ? 'Taking orders' : 'Closed for now'),
            value: k.open,
            onChanged: (v) => _do(context, ref, () => db.from('kitchen_chefs').update({'is_open_now': v, 'is_open': v}).eq('id', k.id)),
          ),
        if (k.status == 'active' && BoostButton.available)
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 8, 4, 0),
            child: Align(alignment: Alignment.centerLeft, child: BoostButton(section: 'food', id: k.id, title: k.name, boosted: k.boosted, onBoosted: () => _refresh(ref))),
          ),
        Padding(padding: const EdgeInsets.fromLTRB(4, 20, 4, 8), child: Text('Menu', style: context.text.headlineSmall)),
        ...ref.watch(menuProvider(k.id)).when(
              skipLoadingOnReload: true,
              loading: () => [const Padding(padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator()))],
              error: (_, _) => [ErrorState(onRetry: () => ref.invalidate(menuProvider(k.id)))],
              data: (menu) => menu.isEmpty
                  ? [Padding(padding: const EdgeInsets.all(4), child: Text('No dishes yet. Add what you cook and its price.', style: context.text.bodyLarge))]
                  : [
                      for (final d in menu)
                        ListTile(
                          contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                          onTap: () => dish(d),
                          leading: SizedBox.square(dimension: 48, child: NetImage(d.photo, radius: 8, icon: Icons.ramen_dining_rounded)),
                          title: Text(d.name, maxLines: 1, overflow: TextOverflow.ellipsis),
                          subtitle: Text('${naira(d.price)}${d.available ? '' : ' · finished'}'),
                          trailing: Semantics(
                            label: '${d.name} available',
                            child: Switch(value: d.available, onChanged: (v) => _do(context, ref, () => db.from('food_items').update({'is_available': v}).eq('id', d.id))),
                          ),
                        ),
                    ],
            ),
      ]),
    );
  }
}

class KitchenForm extends ConsumerStatefulWidget {
  const KitchenForm({super.key, this.kitchen});
  final Kitchen? kitchen;
  @override
  ConsumerState<KitchenForm> createState() => _KitchenFormState();
}

class _KitchenFormState extends ConsumerState<KitchenForm> {
  final _form = GlobalKey<FormState>();
  late final _k = widget.kitchen;
  late final _name = TextEditingController(text: _k?.name);
  late final _place = TextEditingController(text: _k?.place);
  late final _food = TextEditingController(text: _k?.food);
  late final _phone = TextEditingController(text: _k?.number == null ? null : '+${_k!.number}');
  late final _fee = TextEditingController(text: _k == null ? '' : groupThousands('${_k.deliveryFee}'));
  late final _about = TextEditingController(text: _k?.about);
  late final _photo = PhotoSet(max: 1, saved: [if ((_k?.photo ?? '').isNotEmpty) _k!.photo]);
  late final _fields = [_name, _place, _food, _phone, _fee, _about];
  late final String _start = _now;
  bool _busy = false, _tried = false;

  String get _now => '${_fields.map((c) => c.text).join('|')}${_photo.items.firstOrNull.hashCode}';

  @override
  void initState() {
    super.initState();
    _start; // remember how it was
  }

  @override
  void dispose() {
    for (final c in _fields) {
      c.dispose();
    }
    _photo.dispose();
    super.dispose();
  }

  void _say(String s) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(s)));

  Future<void> _save() async {
    FocusScope.of(context).unfocus();
    setState(() => _tried = true);
    if (_photo.isEmpty) return _say('Add a photo of your food or kitchen');
    if (!checkForm(_form)) return _say('Check the fields marked in red');
    setState(() => _busy = true);
    try {
      final repo = ref.read(repoProvider);
      final photo = await _photo.upload((b) => repo.uploadPhoto(b, folder: PhotoFolder.food));
      final number = intlNumber(_phone.text)!, name = _name.text.trim();
      final data = {
        'name': name, 'kitchen_name': name, 'lodge_name': _place.text.trim(), 'specialty': _food.text.trim(), 'whatsapp_number': number, 'phone_number': number, //
        'delivery_fee': nairaValue(_fee.text), 'bio': _about.text.trim(), 'avatar_url': photo.first,
      };
      final db = ref.read(supabaseProvider).from('kitchen_chefs');
      if (_k != null) {
        await db.update(data).eq('id', _k.id);
      } else {
        await db.insert({...data, 'user_id': ref.read(currentUserIdProvider), 'campus_id': ref.read(campusProvider).id});
      }
      ref.invalidate(myKitchenProvider); // shows the kitchen in place of this form
      ref.invalidate(kitchensProvider);
      if (_k != null) ref.invalidate(kitchenProvider(_k.id));
      if (mounted) {
        _say(_k == null ? "Sent. We'll tell you when it's approved." : 'Saved');
        if (_k != null) Navigator.of(context).pop();
      }
    } catch (e) {
      if (mounted) _say(postProblem(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => LeaveGuard(
        busy: _busy,
        editing: _k != null,
        changed: () => _now != _start,
        child: PostScaffold(
          kind: PostKind.food,
          title: _k == null ? 'Register your kitchen' : 'Edit your kitchen',
          onClose: () => Navigator.of(context).canPop() ? Navigator.maybePop(context) : context.go('/food'),
          sign: ListenableBuilder(listenable: Listenable.merge([_photo, _name, _food, _place]), builder: (_, _) => MenuBoard(photo: coverOf(_photo), name: _name.text, food: _food.text, place: _place.text)),
          bar: PublishBar(label: _k == null ? 'Send for approval' : 'Save changes', photos: _photo, busy: _busy, onPressed: _save),
          form: Form(
            key: _form,
            autovalidateMode: _tried ? AutovalidateMode.onUserInteraction : AutovalidateMode.disabled,
            child: AbsorbPointer(
              absorbing: _busy,
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                if (_k == null) Padding(padding: const EdgeInsets.only(bottom: 16), child: Text('Our team checks every kitchen before people can order.', style: context.text.titleSmall)),
                PostSection('Photo', sub: 'Your food or your kitchen.', children: [PhotoField(photos: _photo, enabled: !_busy)]),
                PostSection('Your kitchen', children: [
                  TextFormField(controller: _name, maxLength: 80, textCapitalization: TextCapitalization.words, decoration: const InputDecoration(labelText: 'Kitchen name'), validator: (v) => (v ?? '').trim().length < 3 ? 'Give your kitchen a name' : null),
                  TextFormField(controller: _food, maxLength: 80, decoration: const InputDecoration(labelText: 'What do you cook?', hintText: 'Jollof, soups, small chops'), validator: (v) => (v ?? '').trim().isEmpty ? 'Say what you cook' : null),
                  TextFormField(controller: _place, maxLength: 80, decoration: const InputDecoration(labelText: 'Where do you cook?', hintText: 'Lodge or street'), validator: (v) => (v ?? '').trim().isEmpty ? 'Where is it?' : null),
                ]),
                PostSection('Orders', children: [
                  TextFormField(controller: _phone, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: 'WhatsApp number for orders', helperText: 'People order here, so keep it on.', helperMaxLines: 3), validator: checkPhone),
                  TextFormField(controller: _fee, keyboardType: TextInputType.number, inputFormatters: [NairaFormatter()], decoration: const InputDecoration(labelText: 'Delivery fee', prefixText: '₦ ', hintText: '0 if free'), validator: (v) => nairaValue(v ?? '') > 100000 ? 'That is too much' : null),
                  TextFormField(controller: _about, minLines: 3, maxLines: 6, maxLength: 1000, textCapitalization: TextCapitalization.sentences, decoration: const InputDecoration(labelText: 'Anything else? (optional)', alignLabelWithHint: true)),
                ]),
              ]),
            ),
          ),
        ),
      );
}

class _ExtraRow {
  _ExtraRow([Extra? e]) : name = TextEditingController(text: e?.name), price = TextEditingController(text: e == null ? '' : groupThousands('${e.price}'));
  final TextEditingController name, price;
}

class DishForm extends ConsumerStatefulWidget {
  const DishForm({super.key, required this.kitchen, this.dish});
  final Kitchen kitchen;
  final Dish? dish;
  @override
  ConsumerState<DishForm> createState() => _DishFormState();
}

class _DishFormState extends ConsumerState<DishForm> {
  final _form = GlobalKey<FormState>();
  late final _d = widget.dish;
  late final _name = TextEditingController(text: _d?.name);
  late final _price = TextEditingController(text: _d == null ? '' : groupThousands('${_d.price}'));
  late final _about = TextEditingController(text: _d?.about);
  late final _photo = PhotoSet(max: 1, saved: [if ((_d?.photo ?? '').isNotEmpty) _d!.photo]);
  late final _extras = [for (final e in _d?.extras ?? const <Extra>[]) _ExtraRow(e)];
  late String _category = _d?.category ?? 'rice';
  bool _busy = false, _tried = false;

  String get _now => [_name, _price, _about, for (final e in _extras) ...[e.name, e.price]].map((c) => c.text).join('|') + _category + _photo.items.firstOrNull.hashCode.toString();
  late final String _start = _now;

  @override
  void initState() {
    super.initState();
    _start;
  }

  @override
  void dispose() {
    for (final c in [_name, _price, _about, for (final e in _extras) ...[e.name, e.price]]) {
      c.dispose();
    }
    _photo.dispose();
    super.dispose();
  }

  void _say(String s) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(s)));

  Future<void> _run(Future<void> Function() work, String said) async {
    setState(() => _busy = true);
    try {
      await work();
      ref.invalidate(menuProvider(widget.kitchen.id));
      if (!mounted) return;
      Navigator.of(context).pop();
      _say(said);
    } catch (e) {
      if (mounted) _say(postProblem(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _save() async {
    FocusScope.of(context).unfocus();
    setState(() => _tried = true);
    if (!checkForm(_form)) return _say('Check the fields marked in red');
    await _run(() async {
      final repo = ref.read(repoProvider), db = ref.read(supabaseProvider).from('food_items');
      final photo = await _photo.upload((b) => repo.uploadPhoto(b, folder: PhotoFolder.food));
      final data = {
        'name': _name.text.trim(), 'price': nairaValue(_price.text), 'description': _about.text.trim(), 'category': _category, 'photo_url': photo.firstOrNull ?? '', //
        'extra_options': [for (final e in _extras) {'name': e.name.text.trim(), 'price': nairaValue(e.price.text)}],
      };
      _d == null ? await db.insert({...data, 'kitchen_id': widget.kitchen.id}) : await db.update(data).eq('id', _d.id);
    }, _d == null ? 'Added to your menu' : 'Saved');
  }

  Future<void> _delete() async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(title: Text('Delete ${_d!.name}?'), actions: [
        TextButton(onPressed: () => Navigator.pop(c), child: const Text('Keep it')),
        FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Delete')),
      ]),
    );
    if (yes == true && mounted) await _run(() => ref.read(supabaseProvider).from('food_items').delete().eq('id', _d!.id), 'Deleted');
  }

  @override
  Widget build(BuildContext context) => LeaveGuard(
        busy: _busy,
        editing: _d != null,
        changed: () => _now != _start,
        child: PostScaffold(
          kind: PostKind.food,
          title: _d == null ? 'Add a dish' : 'Edit dish',
          onClose: () => Navigator.maybePop(context),
          sign: ListenableBuilder(listenable: Listenable.merge([_photo, _name, _price]), builder: (_, _) => MenuBoard(photo: coverOf(_photo), name: _name.text.isEmpty ? 'Your dish' : _name.text, food: '₦${_price.text.isEmpty ? ' ?' : _price.text}', place: widget.kitchen.name)),
          bar: PublishBar(label: 'Save', photos: _photo, busy: _busy, onPressed: _save),
          form: Form(
            key: _form,
            autovalidateMode: _tried ? AutovalidateMode.onUserInteraction : AutovalidateMode.disabled,
            child: AbsorbPointer(
              absorbing: _busy,
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                PostSection('Photo (optional)', children: [PhotoField(photos: _photo, enabled: !_busy)]),
                PostSection('The dish', children: [
                  TextFormField(controller: _name, maxLength: 80, textCapitalization: TextCapitalization.sentences, decoration: const InputDecoration(labelText: 'Dish', hintText: 'Jollof rice and chicken'), validator: (v) => (v ?? '').trim().length < 2 ? 'Give the dish a name' : null),
                  TextFormField(controller: _price, keyboardType: TextInputType.number, inputFormatters: [NairaFormatter()], decoration: const InputDecoration(labelText: 'Price', prefixText: '₦ '), validator: (v) => nairaValue(v ?? '') < 1 ? 'Enter a price' : nairaValue(v!) > 1000000 ? 'That is too much' : null),
                  Choices(label: 'Type', options: foodCategories, isOn: (k) => k == _category, onPick: (k) => setState(() => _category = k)),
                  TextFormField(controller: _about, minLines: 2, maxLines: 4, maxLength: 300, textCapitalization: TextCapitalization.sentences, decoration: const InputDecoration(labelText: "What's in it? (optional)", alignLabelWithHint: true)),
                ]),
                PostSection('Extras (optional)', sub: 'Things people can add, like extra meat.', children: [
                  for (final (i, e) in _extras.indexed)
                    Row(key: ObjectKey(e), crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Expanded(flex: 3, child: TextFormField(controller: e.name, inputFormatters: [LengthLimitingTextInputFormatter(60)], decoration: InputDecoration(labelText: 'Extra ${i + 1}'), validator: (v) => (v ?? '').trim().isEmpty ? 'Name it' : null)),
                      const SizedBox(width: 10),
                      Expanded(flex: 2, child: TextFormField(controller: e.price, keyboardType: TextInputType.number, inputFormatters: [NairaFormatter()], decoration: const InputDecoration(labelText: 'Price', prefixText: '₦ '))),
                      IconButton(tooltip: 'Remove extra ${i + 1}', onPressed: () => setState(() => _extras.removeAt(i)), icon: const Icon(Icons.close_rounded)),
                    ]),
                  if (_extras.length < 10) Align(alignment: Alignment.centerLeft, child: TextButton.icon(onPressed: () => setState(() => _extras.add(_ExtraRow())), icon: const Icon(Icons.add_rounded), label: const Text('Add an extra'))),
                ]),
                if (_d != null) Align(alignment: Alignment.centerLeft, child: TextButton.icon(onPressed: _delete, icon: const Icon(Icons.delete_outline_rounded), label: const Text('Delete this dish'))),
              ]),
            ),
          ),
        ),
      );
}
