import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import '../providers.dart';
import 'ui.dart';
import '../../core/motion/plaza_line.dart';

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
    if (posting ? info.canPost || info.hint == 'sign_in' : info.canSee) return child;
    final verify = info.needsVerification, soon = info.status == 'soon' || info.status == 'testers';
    final name = section == 'market' ? 'The market' : '${section[0].toUpperCase()}${section.substring(1)}';
    return Scaffold(
      appBar: PlazaBar(),
      body: SingleChildScrollView(
        child: EmptyState(
          icon: verify ? Icons.verified_user_outlined : soon ? Icons.hourglass_top_rounded : Icons.lock_outline_rounded,
          title: verify ? 'Get verified first' : soon ? '$name is coming soon' : "$name isn't open to you yet",
          message: posting && info.message != null ? info.message : 'Please check back later.',
          action: verify ? 'Verify my account' : 'Go home',
          onAction: () => verify ? context.push('/verification') : context.go('/'),
        ),
      ),
    );
  }
}
