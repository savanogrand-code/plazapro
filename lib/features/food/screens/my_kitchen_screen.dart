import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/providers/campus_provider.dart';
import '../../../core/services/cloudinary_service.dart';
import '../../../core/utils/currency_helper.dart';
import '../../auth/providers/auth_provider.dart';
import '../../sections/sections.dart';
import '../models/food_model.dart';
import '../providers/food_provider.dart';

/// The person's own kitchen on this campus, as it is in the database, or null.
final myKitchenProvider = FutureProvider.autoDispose<Map<String, dynamic>?>((ref) async {
  final me = ref.watch(authUserProvider.select((u) => u.value?.id));
  final campus = ref.watch(activeCampusProvider.select((c) => c.id));
  if (me == null) return null;
  return Supabase.instance.client.from('kitchen_chefs').select().eq('user_id', me).eq('campus_id', campus).limit(1).maybeSingle();
});

/// Every dish, also the ones that are switched off.
final myMenuProvider = FutureProvider.autoDispose.family<List<FoodItem>, String>((ref, kitchenId) async {
  final rows = await Supabase.instance.client.from('food_items').select().eq('kitchen_id', kitchenId).order('created_at');
  return rows.map(FoodItem.fromJson).toList();
});

/// Register a kitchen, wait for an admin, and keep the menu up to date.
class MyKitchenScreen extends ConsumerWidget {
  const MyKitchenScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => ref.watch(myKitchenProvider).when(
        loading: () => Scaffold(appBar: AppBar(), body: const Center(child: CircularProgressIndicator())),
        error: (_, _) => Scaffold(
          appBar: AppBar(),
          body: Center(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              const Text("Couldn't load your kitchen."),
              TextButton(onPressed: () => ref.invalidate(myKitchenProvider), child: const Text('Try again')),
            ]),
          ),
        ),
        data: (k) => k == null ? const SectionGate('food', posting: true, child: KitchenForm()) : _Kitchen(k),
      );
}

class _Kitchen extends ConsumerWidget {
  const _Kitchen(this.k);
  final Map<String, dynamic> k;

  String get id => k['id'] as String;

  Future<void> _do(BuildContext context, WidgetRef ref, Future<void> Function(SupabaseClient db) work) async {
    try {
      await work(Supabase.instance.client);
    } catch (e) {
      if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(postProblem(e))));
    }
    ref
      ..invalidate(myKitchenProvider)
      ..invalidate(myMenuProvider(id))
      ..invalidate(chefsFeedProvider)
      ..invalidate(foodFeedProvider);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final status = k['status'] as String? ?? 'active';
    final open = k['is_open_now'] as bool? ?? true;
    final menu = ref.watch(myMenuProvider(id));
    final (icon, title, text) = switch (status) {
      'active' => (Icons.check_circle_outline_rounded, "You're approved", 'People see your kitchen when Food is open on your campus.'),
      'rejected' => (Icons.error_outline_rounded, 'Not approved', 'Check your notifications for the reason, change your details and we will look again.'),
      'archived' => (Icons.pause_circle_outline_rounded, 'Taken down', 'Contact support to open it again.'),
      _ => (Icons.hourglass_top_rounded, 'Waiting for approval', 'Our team is checking your kitchen. You can add your menu now.'),
    };
    Future<void> dish([FoodItem? item]) async {
      final saved = await showModalBottomSheet<bool>(context: context, isScrollControlled: true, useSafeArea: true, builder: (_) => DishForm(kitchenId: id, dish: item));
      if (saved == true && context.mounted) await _do(context, ref, (_) async {});
    }

    return Scaffold(
      appBar: AppBar(title: Text(k['name'] as String? ?? 'My kitchen'), actions: [
        IconButton(
          tooltip: 'Edit details',
          icon: const Icon(Icons.edit_outlined),
          onPressed: () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => KitchenForm(kitchen: k))),
        ),
      ]),
      floatingActionButton: FloatingActionButton.extended(shape: const StadiumBorder(), onPressed: dish, icon: const Icon(Icons.add_rounded), label: const Text('Add a dish')),
      body: ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 100), children: [
        Card(child: ListTile(leading: Icon(icon), title: Text(title), subtitle: Text(text))),
        if (status == 'active')
          SwitchListTile(
            title: Text(open ? 'Taking orders' : 'Closed for now'),
            value: open,
            onChanged: (v) => _do(context, ref, (db) => db.from('kitchen_chefs').update({'is_open_now': v, 'is_open': v}).eq('id', id)),
          ),
        const SizedBox(height: 12),
        Text('Menu', style: Theme.of(context).textTheme.titleMedium),
        ...menu.when(
          loading: () => [const Padding(padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator()))],
          error: (_, _) => [TextButton(onPressed: () => ref.invalidate(myMenuProvider(id)), child: const Text("Couldn't load the menu. Try again"))],
          data: (items) => items.isEmpty
              ? [const Padding(padding: EdgeInsets.symmetric(vertical: 24), child: Text('No dishes yet. Add what you cook and its price.'))]
              : [
                  for (final d in items)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      onTap: () => dish(d),
                      title: Text(d.name),
                      subtitle: Text('${PlazaCurrency.format(d.price)}${d.isAvailable ? '' : ' · finished'}'),
                      trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                        Semantics(
                          label: '${d.name} available',
                          child: Switch(value: d.isAvailable, onChanged: (v) => _do(context, ref, (db) => db.from('food_items').update({'is_available': v}).eq('id', d.id))),
                        ),
                        IconButton(
                          tooltip: 'Delete ${d.name}',
                          icon: const Icon(Icons.delete_outline_rounded),
                          onPressed: () async {
                            final yes = await showDialog<bool>(
                              context: context,
                              builder: (c) => AlertDialog(title: Text('Delete ${d.name}?'), actions: [
                                TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Keep it')),
                                FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Delete')),
                              ]),
                            );
                            if (yes == true && context.mounted) await _do(context, ref, (db) => db.from('food_items').delete().eq('id', d.id));
                          },
                        ),
                      ]),
                    ),
                ],
        ),
      ]),
    );
  }
}

/// A photo from the phone, sent to Plaza's own storage when picked.
class _PhotoPick extends StatefulWidget {
  const _PhotoPick({required this.url, required this.label, required this.onChanged});
  final String url, label;
  final ValueChanged<String> onChanged;
  @override
  State<_PhotoPick> createState() => _PhotoPickState();
}

class _PhotoPickState extends State<_PhotoPick> {
  bool _busy = false;

  Future<void> _pick() async {
    final photo = await ImagePicker().pickImage(source: ImageSource.gallery, imageQuality: 85, maxWidth: 1600);
    if (photo == null || !mounted) return;
    setState(() => _busy = true);
    final url = await CloudinaryService.uploadListingPhoto(photo, folder: 'plaza/food');
    if (!mounted) return;
    setState(() => _busy = false);
    if (url != null) return widget.onChanged(url);
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("The photo didn't upload. Try again.")));
  }

  @override
  Widget build(BuildContext context) => Row(children: [
        if (widget.url.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: ClipRRect(borderRadius: BorderRadius.circular(12), child: Image.network(widget.url, width: 72, height: 72, fit: BoxFit.cover, errorBuilder: (_, _, _) => const SizedBox(width: 72, height: 72, child: Icon(Icons.image_outlined)))),
          ),
        Flexible(
          child: OutlinedButton.icon(
            onPressed: _busy ? null : _pick,
            icon: const Icon(Icons.add_a_photo_outlined),
            label: Text(_busy ? 'Uploading…' : widget.url.isEmpty ? widget.label : 'Change photo'),
          ),
        ),
      ]);
}

Widget _field(TextEditingController c, String label, {String? hint, bool number = false, int lines = 1, String? Function(String v)? check}) => Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: TextFormField(
        controller: c,
        maxLines: lines,
        keyboardType: number ? TextInputType.phone : null,
        decoration: InputDecoration(labelText: label, hintText: hint, border: const OutlineInputBorder()),
        validator: check == null ? null : (v) => check((v ?? '').trim()),
      ),
    );

String _digits(String s) => s.replaceAll(RegExp(r'\D'), '');

class KitchenForm extends ConsumerStatefulWidget {
  const KitchenForm({super.key, this.kitchen});
  final Map<String, dynamic>? kitchen;
  @override
  ConsumerState<KitchenForm> createState() => _KitchenFormState();
}

class _KitchenFormState extends ConsumerState<KitchenForm> {
  final _form = GlobalKey<FormState>();
  late final _k = widget.kitchen ?? const <String, dynamic>{};
  late final _name = TextEditingController(text: _k['name'] as String?);
  late final _place = TextEditingController(text: _k['lodge_name'] as String?);
  late final _food = TextEditingController(text: _k['specialty'] as String?);
  late final _phone = TextEditingController(text: _k['whatsapp_number'] as String?);
  late final _fee = TextEditingController(text: _k['delivery_fee'] == null ? '' : '${_k['delivery_fee']}');
  late final _about = TextEditingController(text: _k['bio'] as String?);
  late String _photo = _k['avatar_url'] as String? ?? '';
  bool _busy = false;

  @override
  void dispose() {
    for (final c in [_name, _place, _food, _phone, _fee, _about]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    if (_photo.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Add a photo of your food or kitchen')));
      return;
    }
    setState(() => _busy = true);
    final db = Supabase.instance.client.from('kitchen_chefs');
    var number = _digits(_phone.text);
    if (number.startsWith('0')) number = '234${number.substring(1)}'; // as WhatsApp links need it
    final data = {
      'name': _name.text.trim(), 'kitchen_name': _name.text.trim(), 'lodge_name': _place.text.trim(), 'specialty': _food.text.trim(), //
      'whatsapp_number': number, 'phone_number': number, 'delivery_fee': int.tryParse(_digits(_fee.text)) ?? 0, 'bio': _about.text.trim(), 'avatar_url': _photo,
    };
    try {
      if (widget.kitchen != null) {
        await db.update(data).eq('id', _k['id'] as String);
      } else {
        await db.insert({...data, 'user_id': Supabase.instance.client.auth.currentUser!.id, 'campus_id': ref.read(activeCampusProvider).id});
      }
      ref.invalidate(myKitchenProvider); // shows the kitchen in place of this form
      if (mounted && widget.kitchen != null) Navigator.pop(context);
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(postProblem(e))));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(widget.kitchen == null ? 'Register your kitchen' : 'Edit your kitchen')),
        body: Form(
          key: _form,
          child: ListView(padding: const EdgeInsets.all(16), children: [
            if (widget.kitchen == null)
              const Padding(padding: EdgeInsets.only(bottom: 16), child: Text('Tell us about your kitchen. Our team checks it before people can order.')),
            _PhotoPick(url: _photo, label: 'Add a photo', onChanged: (u) => setState(() => _photo = u)),
            const SizedBox(height: 16),
            _field(_name, 'Kitchen name', check: (v) => v.length < 3 ? 'Give your kitchen a name' : null),
            _field(_place, 'Where do you cook?', hint: 'Lodge or street', check: (v) => v.isEmpty ? 'Where is it?' : null),
            _field(_food, 'What do you cook?', hint: 'Jollof, soups, small chops', check: (v) => v.isEmpty ? 'Say what you cook' : null),
            _field(_phone, 'WhatsApp number for orders', number: true, check: (v) => _digits(v).length < 10 || _digits(v).length > 15 ? 'Enter the full number' : null),
            _field(_fee, 'Delivery fee in naira', hint: '0 if free', number: true),
            _field(_about, 'Anything else? (optional)', lines: 3),
            FilledButton(onPressed: _busy ? null : _save, child: Text(_busy ? 'Saving…' : widget.kitchen == null ? 'Send for approval' : 'Save changes')),
          ]),
        ),
      );
}

class DishForm extends StatefulWidget {
  const DishForm({super.key, required this.kitchenId, this.dish});
  final String kitchenId;
  final FoodItem? dish;
  @override
  State<DishForm> createState() => _DishFormState();
}

class _DishFormState extends State<DishForm> {
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.dish?.name);
  late final _price = TextEditingController(text: widget.dish == null ? '' : '${widget.dish!.price}');
  late final _about = TextEditingController(text: widget.dish?.description);
  late FoodCategory _category = widget.dish?.category ?? FoodCategory.rice;
  late String _photo = widget.dish?.photoUrl ?? '';
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    for (final c in [_name, _price, _about]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() => (_busy = true, _error = null));
    final db = Supabase.instance.client.from('food_items');
    final data = {'name': _name.text.trim(), 'price': int.parse(_digits(_price.text)), 'description': _about.text.trim(), 'category': _category.name, 'photo_url': _photo};
    try {
      widget.dish == null ? await db.insert({...data, 'kitchen_id': widget.kitchenId}) : await db.update(data).eq('id', widget.dish!.id);
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) setState(() => (_busy = false, _error = postProblem(e)));
    }
  }

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(16, 20, 16, 20 + MediaQuery.viewInsetsOf(context).bottom),
        child: Form(
          key: _form,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
            Text(widget.dish == null ? 'Add a dish' : 'Edit dish', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 16),
            _PhotoPick(url: _photo, label: 'Add a photo (optional)', onChanged: (u) => setState(() => _photo = u)),
            const SizedBox(height: 16),
            _field(_name, 'Dish', hint: 'Jollof rice and chicken', check: (v) => v.length < 2 ? 'Give the dish a name' : null),
            _field(_price, 'Price in naira', number: true, check: (v) => (int.tryParse(_digits(v)) ?? 0) < 1 ? 'Enter a price' : null),
            Wrap(spacing: 8, children: [
              for (final c in FoodCategory.values) ChoiceChip(label: Text(c.displayName), selected: c == _category, onSelected: (_) => setState(() => _category = c)),
            ]),
            const SizedBox(height: 14),
            _field(_about, "What's in it? (optional)", lines: 2),
            if (_error != null) Padding(padding: const EdgeInsets.only(bottom: 12), child: Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error))),
            FilledButton(onPressed: _busy ? null : _save, child: Text(_busy ? 'Saving…' : 'Save')),
          ]),
        ),
      );
}
