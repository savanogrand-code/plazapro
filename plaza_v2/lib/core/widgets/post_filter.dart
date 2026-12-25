import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import '../front.dart';
import '../providers.dart';
import '../theme/theme.dart';
import '../utils/format.dart';
import '../utils/naira_input.dart';
import 'ui.dart';

/// Price, area and condition. The kind of room or item has its own row of pills.
typedef PostFilter = ({int? min, int? max, String area, String? condition});
const noFilter = (min: null, max: null, area: '', condition: null);

extension PostFilterInfo on PostFilter {
  int get count => (min != null || max != null ? 1 : 0) + (area.isNotEmpty ? 1 : 0) + (condition != null ? 1 : 0);
}

/// Places people post from most, to tap instead of typing.
final searchAreasProvider = FutureProvider.family<List<String>, String>((ref, section) => ref.watch(repoProvider).searchAreas(section), retry: (_, _) => null);

/// Shows how many filters are on, and opens them.
class FilterPill extends ConsumerWidget {
  const FilterPill({super.key, required this.filter, required this.section, required this.onChanged, this.conditions = const {}});
  final PostFilter filter;
  final String section;
  final Map<String, String> conditions;
  final ValueChanged<PostFilter> onChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    Future<void> open() async {
      final f = await showModalBottomSheet<PostFilter>(
        context: context,
        useRootNavigator: true, // above the bottom bar and the + button
        isScrollControlled: true,
        showDragHandle: true,
        useSafeArea: true,
        builder: (_) => _FilterSheet(filter, section, conditions),
      );
      if (f != null) onChanged(f);
    }

    onFrontAsk(context, ref, 'filters', open);
    return Pill(
      label: filter.count == 0 ? 'Filters' : 'Filters · ${filter.count}',
      icon: Icons.tune_rounded,
      selected: filter.count > 0,
      onTap: open,
    );
  }
}

class _FilterSheet extends ConsumerStatefulWidget {
  const _FilterSheet(this.start, this.section, this.conditions);
  final PostFilter start;
  final String section;
  final Map<String, String> conditions;
  @override
  ConsumerState<_FilterSheet> createState() => _FilterSheetState();
}

class _FilterSheetState extends ConsumerState<_FilterSheet> {
  static String _show(int? n) => n == null ? '' : naira(n).replaceFirst('₦', '');
  late final _min = TextEditingController(text: _show(widget.start.min));
  late final _max = TextEditingController(text: _show(widget.start.max));
  late final _area = TextEditingController(text: widget.start.area);
  late String? _condition = widget.start.condition;

  @override
  void dispose() {
    _min.dispose();
    _max.dispose();
    _area.dispose();
    super.dispose();
  }

  void _done() {
    int? n(TextEditingController c) => int.tryParse(c.text.replaceAll(RegExp(r'\D'), ''));
    var (min, max) = (n(_min), n(_max));
    if (min == 0) min = null;
    if (max == 0) max = null;
    if (min != null && max != null && min > max) (min, max) = (max, min); // typed the wrong way round
    Navigator.pop(context, (min: min, max: max, area: _area.text.trim(), condition: _condition));
  }

  Widget _price(TextEditingController c, String label) => Expanded(
        child: TextField(
          controller: c,
          keyboardType: TextInputType.number,
          inputFormatters: [LengthLimitingTextInputFormatter(13), NairaFormatter()],
          decoration: InputDecoration(labelText: label, prefixText: '₦ '),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final areas = ref.watch(searchAreasProvider(widget.section)).value ?? const <String>[];
    Widget title(String s) => Padding(padding: const EdgeInsets.only(top: 22, bottom: 10), child: Text(s, style: context.text.titleMedium));
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + MediaQuery.viewInsetsOf(context).bottom),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text('Filters', style: context.text.headlineSmall),
        title('Price'),
        Row(children: [_price(_min, 'From'), const SizedBox(width: 12), _price(_max, 'Up to')]),
        title('Area'),
        TextField(
          controller: _area,
          textCapitalization: TextCapitalization.words,
          inputFormatters: [LengthLimitingTextInputFormatter(60)],
          onChanged: (_) => setState(() {}),
          decoration: const InputDecoration(hintText: 'Any area', prefixIcon: Icon(Icons.place_outlined)),
        ),
        if (areas.isNotEmpty) ...[
          const SizedBox(height: 10),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final a in areas)
              Pill(label: a, selected: _area.text == a, onTap: () => setState(() => _area.text = _area.text == a ? '' : a)),
          ]),
        ],
        if (widget.conditions.isNotEmpty) ...[
          title('Condition'),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final c in widget.conditions.entries)
              Pill(label: c.value, selected: _condition == c.key, onTap: () => setState(() => _condition = _condition == c.key ? null : c.key)),
          ]),
        ],
        const SizedBox(height: 26),
        Row(children: [
          TextButton(onPressed: () => Navigator.pop(context, noFilter), child: const Text('Clear all')),
          const SizedBox(width: 12),
          Expanded(child: FilledButton(onPressed: _done, child: const Text('Show results'))),
        ]),
      ]),
    );
  }
}
