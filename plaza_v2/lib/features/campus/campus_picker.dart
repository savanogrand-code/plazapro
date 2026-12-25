import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/front.dart';
import '../../core/campus.dart';
import '../../core/providers.dart';
import '../../core/theme/theme.dart';
import '../../core/theme/tokens.dart';

/// Lets someone pick an open campus. Returns null if they close it.
Future<Campus?> pickCampus(BuildContext context, {required Campus selected, required String title}) => showModalBottomSheet<Campus>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => _CampusSheet(selected: selected, title: title),
    );

class _CampusSheet extends ConsumerStatefulWidget {
  const _CampusSheet({required this.selected, required this.title});
  final Campus selected;
  final String title;
  @override
  ConsumerState<_CampusSheet> createState() => _CampusSheetState();
}

class _CampusSheetState extends ConsumerState<_CampusSheet> {
  final _name = TextEditingController();
  final _state = TextEditingController();
  bool _asking = false, _busy = false, _sent = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _state.dispose();
    super.dispose();
  }

  Future<void> _request() async {
    if (_name.text.trim().length < 3) return setState(() => _error = 'Enter the name of your campus.');
    setState(() => (_busy = true, _error = null));
    try {
      await ref.read(supabaseProvider).from('campus_requests').insert({
        'campus_name': _name.text.trim(),
        if (_state.text.trim().isNotEmpty) 'state': _state.text.trim(),
        'user_id': ?ref.read(currentUserIdProvider),
      });
      if (mounted) setState(() => _sent = true);
    } catch (_) {
      if (mounted) setState(() => _error = "That didn't send. Check your connection and try again.");
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final campuses = ref.watch(campusesProvider);
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(20, 24, 20, 20 + MediaQuery.viewInsetsOf(context).bottom + MediaQuery.paddingOf(context).bottom),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(_asking ? 'Which campus should we open?' : widget.title, style: context.text.headlineMedium),
        const SizedBox(height: 16),
        if (_sent) ...[
          Text('Thank you. This helps us decide which campus to open next.', style: context.text.bodyLarge),
          const SizedBox(height: 20),
          FilledButton(onPressed: () => Navigator.pop(context), child: const Text('Done')),
        ] else if (_asking) ...[
          TextField(controller: _name, autofocus: true, textCapitalization: TextCapitalization.words, decoration: const InputDecoration(labelText: 'Campus name')),
          const SizedBox(height: 12),
          TextField(controller: _state, textCapitalization: TextCapitalization.words, decoration: const InputDecoration(labelText: 'State (optional)')),
          if (_error != null) Padding(padding: const EdgeInsets.only(top: 12), child: Text(_error!, style: TextStyle(color: context.colors.error))),
          const SizedBox(height: 20),
          FilledButton(onPressed: _busy ? null : _request, child: Text(_busy ? 'Sending…' : 'Ask for this campus')),
          TextButton(onPressed: () => setState(() => _asking = false), child: const Text('Back to the list')),
        ] else ...[
          for (final c in campuses.value ?? [widget.selected])
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Material(
                color: c.id == widget.selected.id ? context.plaza.accentSoft : context.colors.surface,
                shape: RoundedRectangleBorder(
                  borderRadius: PRadius.all(PRadius.md),
                  side: BorderSide(color: c.id == widget.selected.id ? context.colors.primary : context.plaza.line),
                ),
                clipBehavior: Clip.antiAlias,
                child: ListTile(
                  selected: c.id == widget.selected.id,
                  selectedColor: context.colors.onSurface,
                  title: Text(c.name, style: context.text.titleMedium),
                  subtitle: c.place.isEmpty ? null : Text(c.place, style: context.text.bodySmall),
                  trailing: c.id == widget.selected.id ? Icon(Icons.check_rounded, color: context.colors.primary) : null,
                  onTap: () => Navigator.pop(context, c),
                ),
              ),
            ),
          if (campuses.isLoading) const LinearProgressIndicator(),
          TextButton(onPressed: () => setState(() => _asking = true), child: const Text("My campus isn't listed")),
        ],
      ]),
    );
  }
}

/// Small button showing the campus being looked at. Tap to change it.
class CampusChip extends ConsumerWidget {
  const CampusChip({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final campus = ref.watch(campusProvider);
    Future<void> pick() async {
      final c = await pickCampus(context, selected: campus, title: 'Which campus do you want to see?');
      if (c != null) await ref.read(campusProvider.notifier).choose(c);
    }

    onFrontAsk(context, ref, 'campus', pick);
    return Semantics(
      button: true,
      label: 'Campus: ${campus.name}. Change campus',
      excludeSemantics: true,
      child: InkWell(
        borderRadius: PRadius.all(PRadius.sm),
        onTap: pick,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(Icons.location_on_outlined, size: 17, color: context.plaza.accentText),
            const SizedBox(width: 3),
            Text(campus.shortName, style: context.text.titleSmall?.copyWith(color: context.plaza.accentText)),
            Icon(Icons.expand_more_rounded, size: 18, color: context.plaza.accentText),
          ]),
        ),
      ),
    );
  }
}

/// Form row for the campus someone belongs to.
class CampusField extends StatelessWidget {
  const CampusField({super.key, required this.value, required this.onChanged});
  final Campus value;
  final ValueChanged<Campus> onChanged;
  @override
  Widget build(BuildContext context) => InkWell(
        borderRadius: PRadius.all(PRadius.md),
        onTap: () async {
          final c = await pickCampus(context, selected: value, title: 'Which campus are you at or near?');
          if (c != null) onChanged(c);
        },
        child: InputDecorator(
          decoration: const InputDecoration(suffixIcon: Icon(Icons.expand_more_rounded)),
          child: Text(value.name, maxLines: 1, overflow: TextOverflow.ellipsis),
        ),
      );
}
