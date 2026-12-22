import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import '../../core/data/models/models.dart';
import '../../core/providers.dart';
import '../../core/campus.dart';
import '../../core/theme/theme.dart';
import '../../core/theme/tokens.dart';
import '../../core/utils/format.dart';
import 'package:latlong2/latlong.dart';
import '../housing/housing_screens.dart';
import '../map/housing_map_screen.dart';
import '../marketplace/market_screens.dart';

/// One form for both listing types; fields switch on [kind].
class CreateListingScreen extends ConsumerStatefulWidget {
  const CreateListingScreen({super.key, required this.kind});
  final ListingKind kind;
  @override
  ConsumerState<CreateListingScreen> createState() => _CreateListingState();
}

class _CreateListingState extends ConsumerState<CreateListingScreen> {
  final _form = GlobalKey<FormState>();
  final _title = TextEditingController();
  final _desc = TextEditingController();
  final _price = TextEditingController();
  final _place = TextEditingController();
  final _photos = <XFile>[];
  late String _category = widget.kind == ListingKind.housing ? 'self_contained' : 'electronics';
  String _condition = 'good';
  String _period = 'yearly';
  bool _noIncrement = false;
  final _amenities = <String>{};
  bool _busy = false;
  LatLng? _pin;

  bool get _housing => widget.kind == ListingKind.housing;
  static const _amenityOptions = ['water', 'electricity', 'prepaid_meter', 'security', 'fenced', 'tiled', 'wardrobe', 'kitchen', 'parking', 'wifi'];

  Future<void> _pick() async {
    final files = await ImagePicker().pickMultiImage(imageQuality: 82, maxWidth: 1800);
    setState(() => _photos.addAll(files.take(8 - _photos.length)));
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    if (_photos.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Add at least one photo')));
      return;
    }
    setState(() => _busy = true);
    final repo = ref.read(repoProvider);
    try {
      final urls = <String>[];
      for (final f in _photos) {
        urls.add(await repo.uploadPhoto(f.name, await f.readAsBytes(), kind: widget.kind));
      }
      final price = int.parse(_price.text.replaceAll(RegExp(r'[^0-9]'), ''));
      final String id;
      if (_housing) {
        id = await repo.createHousing({
          'title': _title.text.trim(),
          'description': _desc.text.trim(),
          'category': _category,
          'rent_amount': price,
          'rent_period': _period,
          'address': _place.text.trim(),
          'amenities': _amenities.toList(),
          'no_sudden_increment': _noIncrement,
          'photos': urls,
          if (_pin != null) 'latitude': _pin!.latitude,
          if (_pin != null) 'longitude': _pin!.longitude,
        });
        ref.invalidate(housingFeedProvider);
      } else {
        id = await repo.createMarketItem({
          'title': _title.text.trim(),
          'description': _desc.text.trim(),
          'category': _category,
          'condition': _condition,
          'price': price,
          'location_text': _place.text.trim(),
          'photos': urls,
        });
        ref.invalidate(marketFeedProvider);
      }
      ref.invalidate(myListingsProvider);
      if (mounted) context.pushReplacement(_housing ? '/housing/$id' : '/market/$id');
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Couldn't publish. Check your connection and try again.")));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final home = campusOf(ref, ref.watch(myProfileProvider).value?.campusId); // posts go to your own campus
    final cats = Map.of(_housing ? housingCategories : marketCategories)..remove(null);
    return Scaffold(
      appBar: AppBar(title: Text(_housing ? 'List a place' : 'Sell an item')),
      body: Form(
        key: _form,
        child: ListView(padding: const EdgeInsets.fromLTRB(20, 8, 20, 120), children: [
          Text('Photos', style: context.text.titleMedium),
          const SizedBox(height: 4),
          Text('Bright, real photos get 3× more messages. Up to 8.', style: context.text.bodySmall),
          const SizedBox(height: 12),
          SizedBox(
            height: 96,
            child: ListView(scrollDirection: Axis.horizontal, children: [
              if (_photos.length < 8)
                InkWell(
                  onTap: _pick,
                  borderRadius: PRadius.all(PRadius.md),
                  child: Container(
                    width: 96,
                    decoration: BoxDecoration(
                      color: context.plaza.accentSoft,
                      borderRadius: PRadius.all(PRadius.md),
                      border: Border.all(color: context.plaza.accentText.withValues(alpha: .4)),
                    ),
                    child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                      Icon(Icons.add_a_photo_outlined, color: context.plaza.accentText),
                      const SizedBox(height: 4),
                      Text('Add', style: context.text.titleSmall?.copyWith(color: context.plaza.accentText)),
                    ]),
                  ),
                ),
              for (var i = 0; i < _photos.length; i++)
                Padding(
                  padding: const EdgeInsets.only(left: 10),
                  child: Stack(children: [
                    ClipRRect(
                      borderRadius: PRadius.all(PRadius.md),
                      child: FutureBuilder(
                        future: _photos[i].readAsBytes(),
                        builder: (_, s) => s.hasData
                            ? Image.memory(s.data!, width: 96, height: 96, fit: BoxFit.cover)
                            : Container(width: 96, height: 96, color: context.plaza.sunken),
                      ),
                    ),
                    Positioned(
                      right: 4,
                      top: 4,
                      child: InkWell(
                        onTap: () => setState(() => _photos.removeAt(i)),
                        child: const CircleAvatar(radius: 12, backgroundColor: Colors.black54, child: Icon(Icons.close, size: 14, color: Colors.white)),
                      ),
                    ),
                  ]),
                ),
            ]),
          ),
          const SizedBox(height: 24),
          TextFormField(
            controller: _title,
            textCapitalization: TextCapitalization.sentences,
            maxLength: 70,
            decoration: InputDecoration(labelText: 'Title', hintText: _housing ? 'Self-contain near North Gate' : 'iPhone 12, 128GB'),
            validator: (v) => (v ?? '').trim().length < 5 ? 'Give it a clear title' : null,
          ),
          const SizedBox(height: 8),
          DropdownButtonFormField<String>(
            initialValue: _category,
            decoration: const InputDecoration(labelText: 'Category'),
            items: [for (final e in cats.entries) DropdownMenuItem(value: e.key, child: Text(e.value))],
            onChanged: (v) => setState(() => _category = v!),
          ),
          const SizedBox(height: 16),
          Row(children: [
            Expanded(
              child: TextFormField(
                controller: _price,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(labelText: _housing ? 'Rent' : 'Price', prefixText: '₦ '),
                validator: (v) => (int.tryParse((v ?? '').replaceAll(RegExp(r'[^0-9]'), '')) ?? 0) > 0 ? null : 'Enter an amount',
              ),
            ),
            if (_housing) ...[
              const SizedBox(width: 12),
              Expanded(
                child: DropdownButtonFormField<String>(
                  initialValue: _period,
                  decoration: const InputDecoration(labelText: 'Per'),
                  items: const [
                    DropdownMenuItem(value: 'yearly', child: Text('Year')),
                    DropdownMenuItem(value: 'session', child: Text('Session')),
                    DropdownMenuItem(value: 'semester', child: Text('Semester')),
                    DropdownMenuItem(value: 'monthly', child: Text('Month')),
                  ],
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
              for (final e in conditions.entries)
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
            maxLines: 5,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(labelText: 'Description', alignLabelWithHint: true),
          ),
          if (_housing) ...[
            const SizedBox(height: 20),
            Text('Amenities', style: context.text.titleSmall),
            const SizedBox(height: 8),
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final a in _amenityOptions)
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
        ]),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
          child: FilledButton(
            onPressed: _busy ? null : _submit,
            child: _busy
                ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.4, color: Colors.white))
                : const Text('Publish listing'),
          ),
        ),
      ),
    );
  }
}
