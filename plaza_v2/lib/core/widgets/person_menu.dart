import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException;
import '../providers.dart';
import '../theme/theme.dart';
import 'report.dart';
import 'sign_in_prompt.dart';

/// What to say when contacting someone didn't work: the server's own words when it refused, else [other].
String contactProblem(Object e, String other) => e is PostgrestException && const {'blocked', 'person_gone', 'block_self'}.contains(e.hint) ? e.message : other;

/// Report and block, for app bars. Shows nothing on yourself.
class PersonMenu extends ConsumerWidget {
  const PersonMenu({super.key, required this.id, this.name, this.inChat = false});

  /// A chat shows the change in place of its message box, so it needs no note over that.
  final bool inChat;
  final String id;
  final String? name;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (id == ref.watch(currentUserIdProvider)) return const SizedBox.shrink();
    final blocked = ref.watch(blockedProvider).value?.contains(id) ?? false;
    return PopupMenuButton<String>(
      tooltip: 'More',
      icon: const Icon(Icons.more_vert_rounded),
      onSelected: (v) => switch (v) {
        'report' => showReportSheet(context, ref, kind: 'user', id: id, name: name),
        'block' => showBlockSheet(context, ref, id: id, name: name, quiet: inChat),
        _ => setBlocked(context, ref, id: id, name: name, on: false, quiet: inChat),
      },
      itemBuilder: (_) => [
        _item('report', Icons.outlined_flag_rounded, 'Report'),
        blocked ? _item('unblock', Icons.lock_open_rounded, 'Unblock') : _item('block', Icons.block_rounded, 'Block'),
      ],
    );
  }

  PopupMenuItem<String> _item(String v, IconData icon, String text) =>
      PopupMenuItem(value: v, child: Row(children: [Icon(icon, size: 21), const SizedBox(width: 12), Text(text)]));
}

Future<void> showBlockSheet(BuildContext context, WidgetRef ref, {required String id, String? name, bool quiet = false}) async {
  if (ref.read(currentUserIdProvider) == null) return showSignInPrompt(context, 'Sign in to block someone');
  final who = name ?? 'this person';
  final yes = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (c) => SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('Block $who?', style: c.text.headlineSmall),
          const SizedBox(height: 8),
          Text('They can’t message you or ask to be your roommate, and you won’t see their posts. We don’t tell them.', style: c.text.bodyLarge),
          const SizedBox(height: 20),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: c.colors.error, foregroundColor: c.colors.onError),
            onPressed: () => Navigator.pop(c, true),
            child: const Text('Block'),
          ),
          const SizedBox(height: 8),
          OutlinedButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
        ]),
      ),
    ),
  );
  if (yes == true && context.mounted) await setBlocked(context, ref, id: id, name: name, on: true, quiet: quiet);
}

Future<void> setBlocked(BuildContext context, WidgetRef ref, {required String id, String? name, required bool on, bool quiet = false}) async {
  final say = ScaffoldMessenger.of(context);
  final router = GoRouter.of(context);
  // The page this started from may be gone by the time the server answers
  final all = ProviderScope.containerOf(context, listen: false);
  try {
    await ref.read(repoProvider).setBlocked(id, on);
    all.invalidate(blockedProvider);
    if (quiet) return;
    say
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text(on ? 'Blocked ${name ?? 'them'}' : 'Unblocked ${name ?? 'them'}'),
        action: on ? SnackBarAction(label: 'See list', onPressed: () => router.push('/settings/blocked')) : null,
      ));
  } catch (e) {
    say.showSnackBar(SnackBar(content: Text(contactProblem(e, 'That didn’t work. Check your connection and try again.'))));
  }
}
