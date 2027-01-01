import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import '../../features/create/post_style.dart';
import '../motion/kind_art.dart';
import '../motion/motion.dart';
import '../motion/plaza_line.dart';
import '../providers.dart';
import '../theme/theme.dart';
import '../theme/tokens.dart';
import 'ui.dart';

/// Shows [child], or why this part of Plaza isn't open to this person.
class SectionGate extends ConsumerWidget {
  const SectionGate(this.section, {super.key, this.posting = false, required this.child});
  final String section;
  final bool posting;
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final all = ref.watch(sectionsProvider);
    if (posting && all.isLoading && !all.hasValue) return const Scaffold(body: PlazaLoader());
    final info = all.value?[section] ?? const SectionInfo();
    // Signed-out people keep the page's own "sign in" step
    if (posting ? info.canPost || (info.hint == 'sign_in' && info.status == 'on') : info.canSee) return child;
    final verify = info.needsVerification;
    if (!verify && (info.status == 'soon' || info.status == 'testers')) return _Soon(section);
    final name = section == 'market' ? 'The market' : '${section[0].toUpperCase()}${section.substring(1)}';
    return Scaffold(
      appBar: PlazaBar(),
      body: SingleChildScrollView(
        child: EmptyState(
          icon: verify ? Icons.verified_user_outlined : Icons.lock_outline_rounded,
          title: verify ? 'Get verified first' : "$name isn't open to you yet",
          message: posting && info.message != null ? info.message : 'Please check back later.',
          action: verify ? 'Verify my account' : 'Go home',
          onAction: () => verify ? context.push('/verification') : context.go('/'),
        ),
      ),
    );
  }
}

/// A part that opens later. Looks again when it appears, so it opens by itself once an admin has turned it on.
class _Soon extends ConsumerStatefulWidget {
  const _Soon(this.section);
  final String section;
  @override
  ConsumerState<_Soon> createState() => _SoonState();
}

class _SoonState extends ConsumerState<_Soon> {
  final _art = GlobalKey<KindArtState>();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref.invalidate(sectionsProvider);
      _art.currentState?.play();
    });
  }

  @override
  Widget build(BuildContext context) {
    final (kind, art, title, about) = switch (widget.section) {
      'events' => (PostKind.event, Art.party, 'Events are coming soon', 'Parties, shows and talks near you, with your ticket on your phone.'),
      'services' => (PostKind.service, Art.scissors, 'Services are coming soon', 'Barbers, braiders, repairers and tutors around you, with photos of their work.'),
      'food' => (PostKind.food, Art.pot, 'Food is coming soon', 'Menus from kitchens near you that our team has approved.'),
      'study' => (PostKind.paper, Art.book, 'Study is coming soon', 'Past questions you can read on your phone, checked by our team.'),
      'housing' => (PostKind.place, Art.lodge, 'Housing is coming soon', 'Lodges and rooms near campus.'),
      'roommates' => (PostKind.roommate, Art.mates, 'Roommates is coming soon', 'Find someone you can live with.'),
      _ => (PostKind.item, Art.market, 'The market is coming soon', 'Buy and sell with people nearby.'),
    };
    final open = ref.watch(sectionsProvider).value ?? const <String, SectionInfo>{};
    return Scaffold(
      appBar: PlazaBar(),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Enter(
                rise: 30,
                child: Press(
                  onDown: () => _art.currentState?.play(),
                  child: Container(
                    padding: const EdgeInsets.fromLTRB(22, 34, 22, 26),
                    decoration: BoxDecoration(color: kind.pop, borderRadius: PRadius.all(28)),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Center(child: KindArt(art, key: _art, deep: kind.deep, size: 150)),
                      const SizedBox(height: 26),
                      Semantics(header: true, child: Text(title, style: signFont(30))),
                      const SizedBox(height: 8),
                      Text(about, style: context.text.bodyLarge?.copyWith(color: PColors.ink)),
                    ]),
                  ),
                ),
              ),
              const SizedBox(height: 18),
              if (widget.section == 'food') ...[
                FilledButton(onPressed: () => context.push('/food/mine'), child: const Text('Register your kitchen')),
                const SizedBox(height: 10),
              ],
              if (widget.section != 'market' && (open['market']?.canSee ?? true))
                widget.section == 'food'
                    ? OutlinedButton(onPressed: () => context.go('/market'), child: const Text('See the market'))
                    : FilledButton(onPressed: () => context.go('/market'), child: const Text('See the market')),
              const SizedBox(height: 10),
              TextButton(onPressed: () => context.go('/'), child: const Text('Go home')),
            ]),
          ),
        ),
      ),
    );
  }
}
