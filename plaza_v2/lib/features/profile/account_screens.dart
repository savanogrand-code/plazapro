import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException, SignOutScope;
import '../../core/data/models/models.dart';
import '../../core/data/models/post_check.dart';
import '../../core/providers.dart';
import '../../core/services/push_service.dart';
import '../notifications/notification_screens.dart' show turnOnAlerts;
import '../../core/theme/theme.dart';
import '../../core/theme/tokens.dart';
import '../../core/utils/format.dart';
import '../../core/widgets/person_menu.dart';
import '../../core/widgets/ui.dart';
import '../create/post_form.dart' show postProblem;

// ── People I blocked ──────────────────────────────────────

final _blockedPeopleProvider = FutureProvider.autoDispose<List<Profile>>((ref) async {
  final repo = ref.watch(repoProvider);
  // Its own request, so being offline shows as a problem and not as an empty list
  final ids = [for (final r in await repo.blocked()) r['blocked_id'] as String];
  ref.listen(blockedProvider, (_, _) => ref.invalidateSelf());
  return (await repo.profiles(ids)).values.toList()..sort((a, b) => a.displayName.compareTo(b.displayName));
});

class BlockedPeopleScreen extends ConsumerWidget {
  const BlockedPeopleScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
        appBar: PlazaBar(title: const Text('Blocked people')),
        body: ref.watch(_blockedPeopleProvider).when(
              skipLoadingOnRefresh: true,
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (_, _) => ErrorState(onRetry: () => ref.invalidate(_blockedPeopleProvider)),
              data: (people) => people.isEmpty
                  ? const EmptyState(icon: Icons.block_rounded, title: 'You haven’t blocked anyone', message: 'To block someone, open your chat with them or their profile and tap the three dots.')
                  : ListView(children: [
                      for (final p in people)
                        ListTile(
                          contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
                          leading: Avatar(url: p.avatarUrl, initials: p.initials, size: 44),
                          title: Text(p.displayName, style: context.text.titleMedium, overflow: TextOverflow.ellipsis),
                          trailing: OutlinedButton(
                            style: OutlinedButton.styleFrom(minimumSize: const Size(0, 44)),
                            onPressed: () => setBlocked(context, ref, id: p.id, name: p.displayName, on: false),
                            child: const Text('Unblock'),
                          ),
                        ),
                    ]),
            ),
      );
}

// ── Still available? ──────────────────────────────────────

class StillAvailableScreen extends ConsumerStatefulWidget {
  const StillAvailableScreen({super.key});
  @override
  ConsumerState<StillAvailableScreen> createState() => _StillAvailableState();
}

class _StillAvailableState extends ConsumerState<StillAvailableScreen> {
  final _busy = <String>{};

  /// What I just answered, so the row can say so before it goes.
  final _answered = <String, String>{};

  Future<void> _answer(PostCheck p, bool here) async {
    setState(() => _busy.add(p.id));
    try {
      await ref.read(repoProvider).answerPostCheck(p, here);
      if (!mounted) return;
      setState(() => (_busy.remove(p.id), _answered[p.id] = !here ? 'Closed' : p.hidden ? 'Back up' : 'Staying up'));
      ref
        ..invalidate(postChecksProvider)
        ..invalidate(myListingsProvider);
    } catch (e) {
      if (!mounted) return;
      setState(() => _busy.remove(p.id));
      final refused = e is PostgrestException && e.hint != null && e.hint!.isNotEmpty;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(refused && e.hint == 'post_gone' ? e.message : refused ? postProblem(e) : 'That didn’t work. Check your connection and try again.')));
    }
  }

  // Rows I answered stay where they were until I leave the page
  List<PostCheck> _shown = const [];

  @override
  Widget build(BuildContext context) {
    final checks = ref.watch(postChecksProvider);
    if (checks.value case final now?) {
      final ids = {for (final p in now) p.id};
      _shown = [..._shown.where((p) => _answered.containsKey(p.id) || ids.contains(p.id)), ...now.where((p) => !_shown.any((o) => o.id == p.id))];
    }
    return Scaffold(
      appBar: PlazaBar(
        title: const Text('Still available?'),
        leading: IconButton(tooltip: 'Back', icon: const Icon(Icons.arrow_back_rounded), onPressed: () => context.canPop() ? context.pop() : context.go('/profile')),
      ),
      body: _shown.isEmpty
          ? checks.isLoading
              ? const Center(child: CircularProgressIndicator())
              : checks.hasError
                  ? ErrorState(onRetry: () => ref.invalidate(postChecksProvider))
                  : const EmptyState(icon: Icons.check_circle_outline_rounded, title: 'All your posts are up to date', message: 'We ask about a post when it’s been up for a month.')
          : RefreshIndicator(
              onRefresh: () => ref.refresh(postChecksProvider.future),
              child: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 32), children: [
                Text('These have been up for over a month. A quick answer saves everyone a wasted trip.', style: context.text.bodyLarge?.copyWith(color: context.plaza.muted)),
                const SizedBox(height: 16),
                for (final p in _shown) _row(p),
              ]),
            ),
    );
  }

  Widget _row(PostCheck p) {
    final done = _answered[p.id];
    final busy = _busy.contains(p.id);
    final note = p.note(DateTime.now());
    final still = MediaQuery.disableAnimationsOf(context);
    return Card(
      key: ValueKey(p.id),
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            SizedBox.square(dimension: 64, child: NetImage(p.photo, radius: PRadius.md)),
            const SizedBox(width: 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(p.title, style: context.text.titleMedium, maxLines: 2, overflow: TextOverflow.ellipsis),
                if ((p.price ?? 0) > 0) Text(naira(p.price!), style: context.text.bodyMedium),
                if (note != null && done == null) Text(note, style: context.text.bodySmall?.copyWith(color: p.hidden ? context.colors.error : context.plaza.muted)),
              ]),
            ),
          ]),
          const SizedBox(height: 12),
          AnimatedSwitcher(
            duration: still ? Duration.zero : const Duration(milliseconds: 220),
            child: done != null
                ? SizedBox(
                    key: const ValueKey('done'),
                    height: 48,
                    child: Semantics(
                      liveRegion: true,
                      child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                        Icon(Icons.check_circle_rounded, color: context.plaza.verified),
                        const SizedBox(width: 8),
                        Text(done, style: context.text.titleMedium),
                      ]),
                    ),
                  )
                : Row(key: const ValueKey('ask'), children: [
                    Expanded(child: OutlinedButton(onPressed: busy ? null : () => _answer(p, false), child: Text(p.gone, textAlign: TextAlign.center))),
                    const SizedBox(width: 10),
                    Expanded(child: FilledButton(onPressed: busy ? null : () => _answer(p, true), child: Text(p.hidden ? 'Put it back' : 'Still here', textAlign: TextAlign.center))),
                  ]),
          ),
        ]),
      ),
    );
  }
}

/// On my profile, while Plaza is waiting for an answer.
class PostCheckBanner extends ConsumerWidget {
  const PostCheckBanner({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final n = ref.watch(postChecksProvider).value?.length ?? 0;
    if (n == 0) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
      child: Material(
        color: context.plaza.accentSoft,
        borderRadius: PRadius.all(PRadius.lg),
        child: InkWell(
          borderRadius: PRadius.all(PRadius.lg),
          onTap: () => context.push('/still-available'),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
            child: Row(children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('Still available?', style: context.text.titleMedium?.copyWith(color: context.plaza.accentText)),
                  Text(n == 1 ? 'Tell us about 1 older post' : 'Tell us about $n older posts', style: context.text.bodyMedium?.copyWith(color: context.plaza.accentText)),
                ]),
              ),
              Icon(Icons.chevron_right_rounded, color: context.plaza.accentText),
            ]),
          ),
        ),
      ),
    );
  }
}

// ── Deleting my account ───────────────────────────────────

final _deleteProblemProvider = FutureProvider.autoDispose<String?>((ref) => ref.watch(repoProvider).deleteProblem());

class DeleteAccountScreen extends ConsumerStatefulWidget {
  const DeleteAccountScreen({super.key});
  @override
  ConsumerState<DeleteAccountScreen> createState() => _DeleteAccountState();
}

class _DeleteAccountState extends ConsumerState<DeleteAccountScreen> {
  final _word = TextEditingController();
  bool _busy = false;
  String? _problem;

  @override
  void dispose() {
    _word.dispose();
    super.dispose();
  }

  Future<void> _delete() async {
    FocusScope.of(context).unfocus();
    setState(() => (_busy = true, _problem = null));
    final router = GoRouter.of(context);
    final say = ScaffoldMessenger.of(context);
    final auth = ref.read(supabaseProvider).auth;
    try {
      await ref.read(repoProvider).deleteAccount(_word.text);
    } catch (e) {
      final ours = e is PostgrestException && (e.hint?.startsWith('delete_') ?? false);
      if (mounted) setState(() => (_busy = false, _problem = ours ? e.message : 'Your account wasn’t deleted. Check your connection and try again.'));
      return;
    }
    // The server has already ended every sign-in; this clears the one kept on this phone
    try {
      await auth.signOut(scope: SignOutScope.local);
    } catch (_) {}
    router.go('/welcome');
    say.showSnackBar(const SnackBar(content: Text('Your account is deleted.')));
  }

  @override
  Widget build(BuildContext context) {
    final stop = ref.watch(_deleteProblemProvider);
    Widget line(IconData icon, String text) => Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(icon, size: 22, color: context.plaza.muted),
            const SizedBox(width: 12),
            Expanded(child: Text(text, style: context.text.bodyLarge)),
          ]),
        );
    return PopScope(
      canPop: !_busy,
      child: Scaffold(
        appBar: PlazaBar(title: const Text('Delete account')),
        body: stop.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (_, _) => ErrorState(onRetry: () => ref.invalidate(_deleteProblemProvider)),
          data: (why) => why != null
              ? EmptyState(icon: Icons.lock_clock_outlined, title: 'You can’t delete it yet', message: why, action: 'Back', onAction: () => context.canPop() ? context.pop() : context.go('/settings'))
              : ListView(padding: const EdgeInsets.fromLTRB(20, 8, 20, 32), children: [
                  Text('This can’t be undone', style: context.text.headlineMedium),
                  const SizedBox(height: 16),
                  line(Icons.delete_outline_rounded, 'Your profile, posts, photos, ID documents, saved items and tickets go for good.'),
                  line(Icons.chat_bubble_outline_rounded, 'People you chatted with keep the words you sent, without your name, pictures or voice notes.'),
                  line(Icons.receipt_long_outlined, 'We keep records of payments, because the law asks us to. Study papers you shared stay, without your name.'),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _word,
                    enabled: !_busy,
                    autocorrect: false,
                    enableSuggestions: false,
                    textCapitalization: TextCapitalization.characters,
                    onChanged: (_) => setState(() {}),
                    decoration: const InputDecoration(labelText: 'Type DELETE to confirm'),
                  ),
                  if (_problem != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 12),
                      child: Semantics(liveRegion: true, child: Text(_problem!, style: context.text.bodyMedium?.copyWith(color: context.colors.error))),
                    ),
                  const SizedBox(height: 18),
                  FilledButton(
                    style: FilledButton.styleFrom(backgroundColor: context.colors.error, foregroundColor: context.colors.onError),
                    onPressed: _busy || _word.text.trim().toUpperCase() != 'DELETE' ? null : _delete,
                    child: Text(_busy ? 'Deleting…' : 'Delete my account'),
                  ),
                ]),
        ),
      ),
    );
  }
}

// ── Asking to turn on alerts ──────────────────────────────

/// After someone writes to a person, when a reply is worth hearing about. Asked once on each phone.
Future<void> offerAlerts(BuildContext context, WidgetRef ref) async {
  final push = ref.read(pushServiceProvider);
  if (!await push.shouldOffer() || !context.mounted) return;
  final yes = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (c) => SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('Know when they reply', style: c.text.headlineSmall),
          const SizedBox(height: 8),
          Text('Turn on alerts and your phone tells you about new messages, even when Plaza is closed.', style: c.text.bodyLarge),
          const SizedBox(height: 20),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Turn on alerts')),
          const SizedBox(height: 8),
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Not now')),
        ]),
      ),
    ),
  );
  if (yes == true && context.mounted) await turnOnAlerts(context, ref);
}
