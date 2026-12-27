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

  void _go(int i) => shell.goBranch(i, initialLocation: i == shell.currentIndex);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final wide = MediaQuery.sizeOf(context).width >= 840;
    void create() => ref.read(currentUserIdProvider) == null ? showSignInPrompt(context, 'Sign in to post') : showCreateSheet(context);
    onFrontAsk(context, ref, 'create', create);
    final fab = FloatingActionButton(
      tooltip: 'Create',
      onPressed: create,
      elevation: 2,
      shape: const CircleBorder(),
      child: const Icon(Icons.add_rounded, size: 28),
    );

    final unread = ref.watch(unreadMessagesProvider);
    Widget icon(IconData i) => unread > 0 && (i == Icons.chat_bubble_outline_rounded || i == Icons.chat_bubble_rounded)
        ? Badge(label: Text(unread > 99 ? '99+' : '$unread', semanticsLabel: '$unread unread'), child: Icon(i))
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
              for (final d in _dest) NavigationRailDestination(icon: icon(d.$1), selectedIcon: icon(d.$2), label: Text(d.$3)),
            ],
          ),
          VerticalDivider(width: 1, color: context.plaza.line),
          Expanded(child: Column(children: [if (Env.lite) const GetAppBanner(), Expanded(child: shell)])),
        ]),
      );
    }

    return Scaffold(
      body: Column(children: [if (Env.lite) const GetAppBanner(), Expanded(child: shell)]),
      floatingActionButton: shell.currentIndex == 3 ? null : fab,
      bottomNavigationBar: DecoratedBox(
        decoration: BoxDecoration(border: Border(top: BorderSide(color: context.plaza.line))),
        child: NavigationBar(
          selectedIndex: shell.currentIndex,
          onDestinationSelected: _go,
          destinations: [
            for (final d in _dest) NavigationDestination(icon: icon(d.$1), selectedIcon: icon(d.$2), label: d.$3),
          ],
        ),
      ),
    );
  }
}
