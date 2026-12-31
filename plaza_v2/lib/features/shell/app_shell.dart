import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/front.dart';
import '../../core/providers.dart';
import '../../core/widgets/sign_in_prompt.dart';
import '../../core/theme/theme.dart';
import '../create/create_sheet.dart';
import '../../core/config/env.dart';
import '../../core/widgets/get_app_banner.dart';
import 'package:flutter/services.dart';
import '../../core/motion/motion.dart';
import '../../core/motion/moves.dart';

/// Bottom navigation on phones, a navigation rail on tablets/desktop web.
class AppShell extends ConsumerWidget {
  const AppShell({super.key, required this.shell});
  final StatefulNavigationShell shell;

  static const _dest = [
    (Icons.home_outlined, Icons.home_rounded, 'Home'),
    (Icons.apartment_outlined, Icons.apartment_rounded, 'Housing'),
    (Icons.storefront_outlined, Icons.storefront_rounded, 'Market'),
    (Icons.chat_bubble_outline_rounded, Icons.chat_bubble_rounded, 'Chats'),
    (Icons.person_outline_rounded, Icons.person_rounded, 'Profile'),
  ];

  void _go(int i) {
    if (i != shell.currentIndex) HapticFeedback.selectionClick().ignore();
    shell.goBranch(i, initialLocation: i == shell.currentIndex);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final wide = MediaQuery.sizeOf(context).width >= 840;
    Future<void> create() async => ref.read(currentUserIdProvider) == null ? showSignInPrompt(context, 'Sign in to post') : await showCreateSheet(context);
    onFrontAsk(context, ref, 'create', create);
    final fab = _Plus(create);

    final page = TabTurn(index: shell.currentIndex, child: shell);
    final unread = ref.watch(unreadMessagesProvider);
    Widget icon(IconData i) => unread > 0 && (i == Icons.chat_bubble_outline_rounded || i == Icons.chat_bubble_rounded)
        ? Badge(label: Pop(value: unread, first: true, child: Text(unread > 99 ? '99+' : '$unread', semanticsLabel: '$unread unread')), child: Icon(i))
        : Icon(i);

    if (wide) {
      return Scaffold(
        body: Row(children: [
          NavigationRail(
            selectedIndex: shell.currentIndex,
            onDestinationSelected: _go,
            labelType: NavigationRailLabelType.all,
            backgroundColor: context.colors.surface,
            indicatorColor: context.plaza.accentSoft,
            leading: Padding(padding: const EdgeInsets.symmetric(vertical: 16), child: fab),
            destinations: [
              for (final d in _dest) NavigationRailDestination(icon: icon(d.$1), selectedIcon: Pop(first: true, child: icon(d.$2)), label: Text(d.$3)),
            ],
          ),
          VerticalDivider(width: 1, color: context.plaza.line),
          Expanded(child: Column(children: [if (Env.lite) const GetAppBanner(), Expanded(child: page)])),
        ]),
      );
    }

    return Scaffold(
      body: Column(children: [if (Env.lite) const GetAppBanner(), Expanded(child: page)]),
      floatingActionButton: shell.currentIndex == 3 ? null : fab,
      bottomNavigationBar: DecoratedBox(
        decoration: BoxDecoration(border: Border(top: BorderSide(color: context.plaza.line))),
        child: Stack(children: [
          NavigationBar(
          selectedIndex: shell.currentIndex,
          onDestinationSelected: _go,
          destinations: [
            for (final d in _dest) NavigationDestination(icon: icon(d.$1), selectedIcon: Pop(first: true, child: icon(d.$2)), label: d.$3),
          ],
          ),
          Positioned(top: 0, left: 0, right: 0, child: TabMark(index: shell.currentIndex, count: _dest.length)),
        ]),
      ),
    );
  }
}

/// The + button. It turns into an x while the Create menu is open.
class _Plus extends StatefulWidget {
  const _Plus(this.create);
  final Future<void> Function() create;
  @override
  State<_Plus> createState() => _PlusState();
}

class _PlusState extends State<_Plus> {
  bool _open = false;

  Future<void> _tap() async {
    setState(() => _open = true);
    await widget.create();
    if (mounted) setState(() => _open = false);
  }

  @override
  Widget build(BuildContext context) => Press(
        depth: .12,
        child: FloatingActionButton(
          tooltip: 'Create',
          onPressed: _tap,
          elevation: 2,
          shape: const CircleBorder(),
          child: AnimatedRotation(turns: _open ? .375 : 0, duration: motion(context, 320), curve: Curves.easeOutBack, child: const Icon(Icons.add_rounded, size: 28)),
        ),
      );
}
