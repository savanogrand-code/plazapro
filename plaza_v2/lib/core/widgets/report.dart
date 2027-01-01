import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException;
import '../providers.dart';
import '../theme/theme.dart';
import '../theme/tokens.dart';
import 'sign_in_prompt.dart';

Duration _ms(BuildContext context, int ms) => MediaQuery.disableAnimationsOf(context) ? Duration.zero : Duration(milliseconds: ms);

/// What someone can say is wrong, for each kind of thing. The keys are the ones the server knows.
Map<String, String> reportReasons(String kind) => switch (kind) {
      'user' => const {
          'scam': 'They tried to scam me',
          'money': 'They asked for money before we met',
          'fake': 'They’re pretending to be someone else',
          'rude': 'Insults, threats or harassment',
          'banned': 'They sell something illegal or dangerous',
          'other': 'Something else',
        },
      'study' => const {
          'wrong': 'The questions are wrong or can’t be read',
          'fake': 'It’s not the paper it says it is',
          'banned': 'It shouldn’t be shared',
          'other': 'Something else',
        },
      _ => {
          'scam': 'It looks like a scam',
          'money': 'They asked for money before we met',
          'fake': kind == 'wanted' ? 'They aren’t really looking for this' : 'The photos or details aren’t true',
          if (kind != 'food' && kind != 'events' && kind != 'wanted') 'gone': kind == 'housing' || kind == 'roommates' ? 'It’s already taken' : 'It’s no longer available',
          'rude': 'Insults, threats or harassment',
          'banned': 'It’s illegal or dangerous',
          'other': 'Something else',
        },
    };

/// A flag for app bars. Shows nothing on your own posts.
class ReportButton extends ConsumerWidget {
  const ReportButton({super.key, required this.kind, required this.id, required this.ownerId, this.name});
  final String kind, id;
  final String? ownerId, name;

  @override
  Widget build(BuildContext context, WidgetRef ref) => ownerId != null && ownerId == ref.watch(currentUserIdProvider)
      ? const SizedBox.shrink()
      : IconButton(tooltip: 'Report', icon: const Icon(Icons.outlined_flag_rounded), onPressed: () => showReportSheet(context, ref, kind: kind, id: id, name: name));
}

/// [kind]: housing, market, roommates, events, services, food, study, wanted, moving or user.
Future<void> showReportSheet(BuildContext context, WidgetRef ref, {required String kind, required String id, String? name}) async {
  if (ref.read(currentUserIdProvider) == null) return showSignInPrompt(context, 'Sign in to report this');
  final say = ScaffoldMessenger.of(context);
  final sent = await showModalBottomSheet<bool>(context: context, isScrollControlled: true, useSafeArea: true, builder: (_) => _ReportSheet(kind: kind, id: id, name: name));
  if (sent == true) say.showSnackBar(const SnackBar(content: Text('Report sent. We’ll check it and let you know.')));
}

class _ReportSheet extends ConsumerStatefulWidget {
  const _ReportSheet({required this.kind, required this.id, this.name});
  final String kind, id;
  final String? name;
  @override
  ConsumerState<_ReportSheet> createState() => _ReportSheetState();
}

class _ReportSheetState extends ConsumerState<_ReportSheet> {
  final _details = TextEditingController();
  String? _reason, _problem;
  bool _busy = false;

  @override
  void dispose() {
    _details.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    if (_reason == null) return setState(() => _problem = 'Choose what’s wrong.');
    if (_reason == 'other' && _details.text.trim().isEmpty) return setState(() => _problem = 'Tell us what’s wrong.');
    setState(() => (_busy = true, _problem = null));
    try {
      await ref.read(supabaseProvider).rpc('send_report', params: {'p_kind': widget.kind, 'p_id': widget.id, 'p_reason': _reason, 'p_details': _details.text.trim()});
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      final known = e is PostgrestException && (e.hint?.startsWith('report_') ?? false);
      if (mounted) setState(() => (_busy = false, _problem = known ? e.message : 'Your report didn’t go through. Check your connection and try again.'));
    }
  }

  @override
  Widget build(BuildContext context) {
    final title = widget.name != null ? 'Report ${widget.name}' : widget.kind == 'user' ? 'Report this person' : widget.kind == 'study' ? 'Report this paper' : 'Report this post';
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + MediaQuery.viewInsetsOf(context).bottom),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(title, style: context.text.headlineSmall),
        const SizedBox(height: 4),
        Text('What’s wrong? They won’t know it was you.', style: context.text.bodyMedium?.copyWith(color: context.plaza.muted)),
        const SizedBox(height: 14),
        for (final r in reportReasons(widget.kind).entries) _reasonRow(r.key, r.value),
        AnimatedSize(
          duration: _ms(context, 180),
          alignment: Alignment.topCenter,
          child: _reason == null
              ? const SizedBox(width: double.infinity)
              : Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: TextField(
                    controller: _details,
                    maxLength: 500,
                    minLines: 2,
                    maxLines: 5,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: InputDecoration(counterText: '', alignLabelWithHint: true, labelText: _reason == 'other' ? 'What’s wrong?' : 'What happened? (optional)'),
                  ),
                ),
        ),
        if (_problem != null)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Semantics(liveRegion: true, child: Text(_problem!, style: context.text.bodyMedium?.copyWith(color: context.colors.error))),
          ),
        const SizedBox(height: 16),
        FilledButton(onPressed: _busy ? null : _send, child: Text(_busy ? 'Sending…' : 'Send report')),
      ]),
    );
  }

  Widget _reasonRow(String key, String text) {
    final on = _reason == key;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Semantics(
        inMutuallyExclusiveGroup: true,
        checked: on,
        child: InkWell(
          borderRadius: PRadius.all(14),
          onTap: () => setState(() => (_reason = key, _problem = null)),
          child: AnimatedContainer(
            duration: _ms(context, 140),
            constraints: const BoxConstraints(minHeight: 48),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
            decoration: BoxDecoration(
              color: on ? context.plaza.accentSoft : context.colors.surface,
              borderRadius: PRadius.all(14),
              border: Border.all(color: on ? context.colors.primary : context.plaza.line, width: 1.5),
            ),
            child: Row(children: [
              Expanded(child: Text(text, style: context.text.bodyLarge)),
              Icon(on ? Icons.check_circle_rounded : Icons.circle_outlined, size: 22, color: on ? context.colors.primary : context.plaza.muted),
            ]),
          ),
        ),
      ),
    );
  }
}
