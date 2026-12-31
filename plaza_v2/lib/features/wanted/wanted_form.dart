import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException;
import '../../core/motion/celebrate.dart';
import '../../core/photos/photos.dart';
import '../../core/providers.dart';
import '../../core/widgets/post_filter.dart' show searchAreasProvider;
import '../../core/widgets/ui.dart';
import '../create/post_form.dart';
import '../create/post_signs.dart';
import '../create/post_style.dart';
import 'wanted_data.dart';

/// "Wanted": say what you need. [start] fills things in, e.g. from a search that found nothing.
class AskScreen extends ConsumerStatefulWidget {
  const AskScreen({super.key, this.start = const {}});
  final Map<String, String> start;
  @override
  ConsumerState<AskScreen> createState() => _AskScreenState();
}

class _AskScreenState extends ConsumerState<AskScreen> {
  final _form = GlobalKey<FormState>();
  late final _what = TextEditingController(text: _cut('what', 80));
  late final _price = TextEditingController(text: groupThousands((widget.start['max'] ?? '').replaceAll(RegExp(r'\D'), '')));
  late final _area = TextEditingController(text: _cut('area', 60));
  late final _note = TextEditingController(text: _cut('note', 300));
  final _none = PhotoSet(max: 0);
  late String _section = wantedSections.containsKey(widget.start['section']) ? widget.start['section']! : 'market';
  bool _busy = false, _tried = false;
  late final String _start = _all;

  String _cut(String key, int most) {
    final s = widget.start[key] ?? '';
    return s.characters.take(most).toString();
  }

  String get _all => [_what, _price, _area, _note].map((c) => c.text).join('|');

  @override
  void initState() {
    super.initState();
    _start;
  }

  @override
  void dispose() {
    for (final c in [_what, _price, _area, _note]) {
      c.dispose();
    }
    _none.dispose();
    super.dispose();
  }

  Future<void> _post() async {
    FocusScope.of(context).unfocus();
    setState(() => _tried = true);
    final say = ScaffoldMessenger.of(context)..hideCurrentSnackBar();
    if (!checkForm(_form)) return;
    setState(() => _busy = true);
    try {
      final max = nairaValue(_price.text);
      final id = await ref.read(supabaseProvider).rpc('post_wanted', params: {
        'p_section': _section, 'p_what': _what.text, 'p_area': _area.text, 'p_max': max == 0 ? null : max, 'p_note': _note.text, //
      });
      ref.invalidate(wantedFeedProvider);
      ref.invalidate(myWantedProvider);
      if (!mounted) return;
      context.pushReplacement('/wanted/$id');
      celebrate(context, 'You asked!', color: PostKind.wanted.pop);
    } catch (e) {
      if (!mounted) return;
      final full = e is PostgrestException && e.hint == 'post_wanted_full';
      final router = GoRouter.of(context);
      say.showSnackBar(SnackBar(content: Text(postProblem(e)), action: full ? SnackBarAction(label: 'See yours', onPressed: () => router.push('/wanted/mine')) : null));
      setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final sections = ref.watch(sectionsProvider).value ?? const <String, SectionInfo>{};
    final open = {for (final e in wantedSections.entries) if (sections[e.key]?.status != 'off' && (sections[e.key]?.status == null || sections[e.key]!.status == 'on') && (sections[e.key]?.canSee ?? true)) e.key: e.value};
    if (open.isNotEmpty && !open.containsKey(_section)) _section = open.keys.first;
    final areas = ref.watch(searchAreasProvider(_section)).value ?? const <String>[];
    const hints = {'market': 'A small fridge', 'housing': 'A self-contain with water', 'services': 'Someone to braid my hair'};
    return LeaveGuard(
      changed: () => _all != _start,
      busy: _busy,
      child: PostScaffold(
        kind: PostKind.wanted,
        title: 'Ask for something',
        onClose: () => Navigator.maybePop(context),
        sign: ListenableBuilder(
          listenable: Listenable.merge([_what, _price, _area]),
          builder: (_, _) => WantedPoster(what: _what.text, price: _price.text, place: _area.text),
        ),
        form: Form(
          key: _form,
          autovalidateMode: _tried ? AutovalidateMode.onUserInteraction : AutovalidateMode.disabled,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            PostSection('What do you need?', children: [
              if (open.length > 1)
                Choices(
                  options: open,
                  icons: const {'market': Icons.storefront_rounded, 'housing': Icons.apartment_rounded, 'services': Icons.handyman_rounded},
                  isOn: (k) => k == _section,
                  onPick: (k) => setState(() => _section = k),
                ),
              TextFormField(
                controller: _what,
                textCapitalization: TextCapitalization.sentences,
                inputFormatters: [LengthLimitingTextInputFormatter(80)],
                decoration: InputDecoration(labelText: 'I’m looking for', hintText: hints[_section]),
                validator: (v) => (v ?? '').trim().length < 3 ? 'Say what you need' : null,
              ),
              TextFormField(
                controller: _price,
                keyboardType: TextInputType.number,
                inputFormatters: [NairaFormatter()],
                decoration: InputDecoration(labelText: _section == 'housing' ? 'Most you’ll pay in rent (optional)' : 'Most you’ll pay (optional)', prefixText: '₦ '),
                validator: (v) => (v ?? '').isNotEmpty && (nairaValue(v!) == 0 || nairaValue(v) > 100000000) ? 'Check the price' : null,
              ),
            ]),
            PostSection('Where, and anything else', children: [
              TextFormField(
                controller: _area,
                textCapitalization: TextCapitalization.words,
                inputFormatters: [LengthLimitingTextInputFormatter(60)],
                decoration: const InputDecoration(labelText: 'Area (optional)', hintText: 'Anywhere near campus'),
              ),
              if (areas.isNotEmpty)
                Wrap(spacing: 8, runSpacing: 8, children: [for (final a in areas.take(8)) Pill(label: a, selected: _area.text == a, onTap: () => setState(() => _area.text = _area.text == a ? '' : a))]),
              TextFormField(
                controller: _note,
                maxLength: 300,
                minLines: 2,
                maxLines: 5,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(labelText: 'Details (optional)', hintText: 'Size, colour, when you need it', alignLabelWithHint: true),
              ),
              Text('It’s free and stays up for 30 days. Don’t put your phone number here. People will chat you on Plaza.', style: Theme.of(context).textTheme.bodySmall),
            ]),
          ]),
        ),
        bar: PublishBar(label: 'Ask for it', photos: _none, busy: _busy, onPressed: _post),
      ),
    );
  }
}
