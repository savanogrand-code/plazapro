import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/data/models/notification.dart';
import '../../core/providers.dart';
import '../../core/theme/theme.dart';
import '../../core/utils/format.dart';
import '../../core/utils/chat_content.dart';
import '../../core/motion/motion.dart';
import '../../core/widgets/ui.dart';
import '../../core/services/push_service.dart';
import 'package:firebase_messaging/firebase_messaging.dart' show AuthorizationStatus;

({IconData icon, bool accent}) _look(String type) => switch (type) {
      'chat' => (icon: Icons.chat_bubble_outline_rounded, accent: true),
      'roommate' => (icon: Icons.people_alt_outlined, accent: true),
      'ticket' => (icon: Icons.confirmation_number_outlined, accent: true),
      'search' => (icon: Icons.search_rounded, accent: true),
      'post_check' => (icon: Icons.schedule_rounded, accent: true),
      'report' => (icon: Icons.outlined_flag_rounded, accent: false),
      'verification' => (icon: Icons.verified_outlined, accent: false),
      'listing_bump' || 'payment' => (icon: Icons.bolt_rounded, accent: true),
      _ => (icon: Icons.notifications_none_rounded, accent: false),
    };

/// Asks for permission. After two refusals Android won't ask again, so this opens Plaza's page in the phone settings instead.
Future<void> turnOnAlerts(BuildContext context, WidgetRef ref) async {
  final say = ScaffoldMessenger.of(context);
  final push = ref.read(pushServiceProvider);
  final on = await push.enable();
  if (context.mounted) ref.invalidate(pushStatusProvider);
  if (on) {
    say.showSnackBar(const SnackBar(content: Text('Alerts are on')));
    return;
  }
  say.showSnackBar(SnackBar(
    content: const Text('Alerts are off for Plaza on this phone.'),
    action: PushService.canOpenSettings ? SnackBarAction(label: 'Settings', onPressed: push.openSettings) : null,
  ));
}

/// Bell with unread dot, for app bars.
class NotificationBell extends ConsumerWidget {
  const NotificationBell({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final n = ref.watch(unreadCountProvider);
    return IconButton(
      tooltip: n > 0 ? '$n unread notifications' : 'Notifications',
      onPressed: () => context.push('/notifications'),
      icon: Badge(
        isLabelVisible: n > 0,
        label: Pop(value: n, first: true, child: Text(n > 9 ? '9+' : '$n')),
        backgroundColor: context.colors.primary,
        // Rings when something new comes in
        child: n > 0 ? Swing(key: ValueKey(n), degrees: 24, child: const Icon(Icons.notifications_none_rounded)) : const Icon(Icons.notifications_none_rounded),
      ),
    );
  }
}

class NotificationsScreen extends ConsumerWidget {
  const NotificationsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final repo = ref.read(notificationRepoProvider);
    final unread = ref.watch(unreadCountProvider);
    return Scaffold(
      appBar: PlazaBar(
        title: const Text('Notifications'),
        actions: [if (unread > 0) TextButton(onPressed: repo.markAllRead, child: const Text('Mark all read'))],
      ),
      body: ref.watch(notificationsProvider).when(
            loading: () => ListView(children: [for (var i = 0; i < 6; i++) const _SkeletonRow()]),
            error: (e, _) => ErrorState(onRetry: () => ref.invalidate(notificationsProvider), error: e),
            data: (items) {
              if (items.isEmpty) {
                return const EmptyState(
                  icon: Icons.notifications_none_rounded,
                  title: "You're all caught up",
                  message: 'Messages, roommate requests, tickets and verification updates will show up here.',
                );
              }
              final groups = <String, List<PlazaNotification>>{};
              for (final n in items) {
                groups.putIfAbsent(_bucket(n.createdAt), () => []).add(n);
              }
              return ListView(padding: const EdgeInsets.only(bottom: 40), children: [
                const _PushBanner(),
                for (final g in groups.entries) ...[
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 16, 20, 6),
                    child: Text(g.key.toUpperCase(), style: context.text.labelSmall?.copyWith(color: context.plaza.muted, letterSpacing: 1.1)),
                  ),
                  for (final (i, n) in g.value.indexed)
                    Dismissible(
                      key: ValueKey(n.id),
                      direction: DismissDirection.endToStart,
                      background: Container(
                        alignment: Alignment.centerRight,
                        padding: const EdgeInsets.only(right: 24),
                        color: context.colors.errorContainer,
                        child: Icon(Icons.delete_outline_rounded, color: context.colors.onErrorContainer),
                      ),
                      onDismissed: (_) => repo.delete(n.id),
                      child: Enter(id: 'note:${n.id}', index: i, child: _Row(n)),
                    ),
                ],
              ]);
            },
          ),
    );
  }

  static String _bucket(DateTime t) {
    final now = DateTime.now();
    final d = DateTime(now.year, now.month, now.day).difference(DateTime(t.year, t.month, t.day)).inDays;
    return d <= 0 ? 'Today' : d == 1 ? 'Yesterday' : d < 7 ? 'This week' : 'Earlier';
  }
}

class _Row extends ConsumerWidget {
  const _Row(this.n);
  final PlazaNotification n;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final look = _look(n.type);
    return Material(
      color: n.isRead ? Colors.transparent : context.plaza.accentSoft.withValues(alpha: .35),
      child: InkWell(
        onTap: () {
          if (!n.isRead) ref.read(notificationRepoProvider).markRead(n.id);
          if (n.route != null) context.push(n.route!);
        },
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 16, 12),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: look.accent ? context.plaza.accentSoft : context.plaza.verifiedSoft,
                shape: BoxShape.circle,
              ),
              child: Icon(look.icon, size: 20, color: look.accent ? context.plaza.accentText : context.plaza.verified),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Expanded(
                    child: Text(n.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: context.text.titleSmall?.copyWith(fontWeight: n.isRead ? FontWeight.w500 : FontWeight.w700)),
                  ),
                  const SizedBox(width: 8),
                  Text(timeAgo(n.createdAt), style: context.text.bodySmall?.copyWith(color: context.plaza.muted)),
                ]),
                const SizedBox(height: 3),
                Text(messagePreview(n.body), maxLines: 2, overflow: TextOverflow.ellipsis, style: context.text.bodyMedium?.copyWith(color: context.plaza.muted)),
              ]),
            ),
            if (!n.isRead)
              Padding(
                padding: const EdgeInsets.only(left: 8, top: 6),
                child: Container(width: 8, height: 8, decoration: BoxDecoration(color: context.colors.primary, shape: BoxShape.circle)),
              ),
          ]),
        ),
      ),
    );
  }
}

class _SkeletonRow extends StatelessWidget {
  const _SkeletonRow();
  @override
  Widget build(BuildContext context) => const Padding(
        padding: EdgeInsets.fromLTRB(20, 12, 20, 12),
        child: Row(children: [
          Skeleton(width: 42, height: 42, radius: 21),
          SizedBox(width: 14),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Skeleton(width: 160, height: 14),
            SizedBox(height: 8),
            Skeleton(height: 12),
          ])),
        ]),
      );
}

/// Soft prompt to turn on push, shown until permission is decided.
class _PushBanner extends ConsumerWidget {
  const _PushBanner();
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!PushService.supported) return const SizedBox.shrink();
    final s = ref.watch(pushStatusProvider).value;
    if (s != AuthorizationStatus.notDetermined) return const SizedBox.shrink();
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      padding: const EdgeInsets.fromLTRB(16, 14, 8, 14),
      decoration: BoxDecoration(color: context.plaza.accentSoft, borderRadius: BorderRadius.circular(16)),
      child: Row(children: [
        Icon(Icons.notifications_active_outlined, color: context.plaza.accentText),
        const SizedBox(width: 12),
        Expanded(
          child: Text("Don't miss replies and tickets. Turn on push notifications.",
              style: context.text.bodyMedium?.copyWith(color: context.plaza.accentText)),
        ),
        TextButton(
          onPressed: () => turnOnAlerts(context, ref),
          child: const Text('Turn on'),
        ),
      ]),
    );
  }
}
