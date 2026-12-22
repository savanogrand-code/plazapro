import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../core/data/models/models.dart';
import '../../core/providers.dart';
import '../../core/theme/theme.dart';
import '../../core/theme/tokens.dart';
import '../../core/utils/format.dart';
import '../../core/utils/voice_note.dart';
import '../../core/widgets/ui.dart';
import 'voice_note_player.dart';

final conversationsProvider = StreamProvider<List<Conversation>>((ref) {
  ref.watch(currentUserIdProvider);
  return ref.watch(repoProvider).conversations();
});

/// Batch-fetches all counterpart profiles in one query (no N+1).
final chatPeopleProvider = FutureProvider<Map<String, Profile>>((ref) async {
  final me = ref.watch(currentUserIdProvider);
  final convs = await ref.watch(conversationsProvider.future);
  return ref.watch(repoProvider).profiles(convs.map((c) => c.otherUser(me!)));
});

final messagesProvider = StreamProvider.family<List<Message>, String>((ref, id) => ref.watch(repoProvider).messages(id));
final conversationProvider = FutureProvider.family<Conversation?, String>((ref, id) => ref.watch(repoProvider).conversationById(id));

class ChatsScreen extends ConsumerStatefulWidget {
  const ChatsScreen({super.key});
  @override
  ConsumerState<ChatsScreen> createState() => _ChatsScreenState();
}

class _ChatsScreenState extends ConsumerState<ChatsScreen> {
  String? _filter;

  @override
  Widget build(BuildContext context) {
    final me = ref.watch(currentUserIdProvider)!;
    final people = ref.watch(chatPeopleProvider).value ?? const {};
    return Scaffold(
      appBar: AppBar(title: Text('Chats', style: context.text.headlineMedium), toolbarHeight: 72),
      body: Column(children: [
        PillRow(
          options: const {null: 'All', 'housing': 'Housing', 'marketplace': 'Marketplace'},
          selected: _filter,
          onSelect: (v) => setState(() => _filter = v),
        ),
        const SizedBox(height: 8),
        Expanded(
          child: ref.watch(conversationsProvider).when(
                loading: () => ListView(children: List.generate(6, (_) => const _RowSkeleton())),
                error: (_, _) => ErrorState(onRetry: () => ref.invalidate(conversationsProvider)),
                data: (all) {
                  final list = _filter == null ? all : all.where((c) => c.listingType == _filter).toList();
                  if (list.isEmpty) {
                    return EmptyState(
                      icon: Icons.forum_outlined,
                      title: 'No conversations yet',
                      message: 'Message a host or seller from any listing and it will show up here.',
                      action: 'Browse housing',
                      onAction: () => context.go('/housing'),
                    );
                  }
                  return ListView.separated(
                    itemCount: list.length,
                    separatorBuilder: (_, _) => const Divider(indent: 84),
                    itemBuilder: (_, i) {
                      final c = list[i];
                      final p = people[c.otherUser(me)];
                      final mine = c.lastMessageSenderId == me;
                      return ListTile(
                        contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
                        leading: Avatar(url: p?.avatarUrl, initials: p?.initials ?? '·', size: 48),
                        title: Row(children: [
                          Expanded(child: Text(p?.displayName ?? 'Plaza user', style: context.text.titleMedium, overflow: TextOverflow.ellipsis)),
                          Text(timeAgo(c.sortKey), style: context.text.bodySmall),
                        ]),
                        subtitle: Padding(
                          padding: const EdgeInsets.only(top: 3),
                          child: Row(children: [
                            Icon(c.listingType == 'housing' ? Icons.apartment_rounded : Icons.storefront_rounded,
                                size: 14, color: context.plaza.muted),
                            const SizedBox(width: 5),
                            Expanded(
                              child: Text(
                                '${mine ? 'You: ' : ''}${messagePreview(c.lastMessageText ?? 'Say hello 👋')}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: context.text.bodyMedium?.copyWith(color: context.plaza.muted),
                              ),
                            ),
                          ]),
                        ),
                        onTap: () => context.push('/chats/${c.id}'),
                      );
                    },
                  );
                },
              ),
        ),
      ]),
    );
  }
}

class _RowSkeleton extends StatelessWidget {
  const _RowSkeleton();
  @override
  Widget build(BuildContext context) => const Padding(
        padding: EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        child: Row(children: [
          Skeleton(width: 48, height: 48, radius: 24),
          SizedBox(width: 16),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Skeleton(width: 140), SizedBox(height: 8), Skeleton(height: 12)])),
        ]),
      );
}

class ChatThreadScreen extends ConsumerStatefulWidget {
  const ChatThreadScreen({super.key, required this.id});
  final String id;
  @override
  ConsumerState<ChatThreadScreen> createState() => _ChatThreadState();
}

class _ChatThreadState extends ConsumerState<ChatThreadScreen> {
  final _input = TextEditingController();
  bool _sending = false;

  @override
  void initState() {
    super.initState();
    ref.read(repoProvider).markRead(widget.id).ignore();
  }

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final text = _input.text;
    if (text.trim().isEmpty || _sending) return;
    setState(() => _sending = true);
    _input.clear();
    try {
      await ref.read(repoProvider).send(widget.id, text);
    } catch (_) {
      _input.text = text;
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Message not sent — tap send to retry')));
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final me = ref.watch(currentUserIdProvider)!;
    final conv = ref.watch(conversationProvider(widget.id)).value;
    final other = conv == null ? null : ref.watch(profileProvider(conv.otherUser(me))).value;

    ref.listen(messagesProvider(widget.id), (_, next) {
      final last = next.value?.lastOrNull;
      if (last != null && last.senderId != me && !last.isRead) ref.read(repoProvider).markRead(widget.id).ignore();
    });

    // Keeps a voice note playing while its bubble is scrolled away
    ref.listen(voiceProvider, (_, _) {});

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: Row(children: [
          Avatar(url: other?.avatarUrl, initials: other?.initials ?? '·', size: 36),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(other?.displayName ?? '', style: context.text.titleMedium, overflow: TextOverflow.ellipsis),
              if (conv != null)
                InkWell(
                  onTap: () => context.push(conv.listingType == 'housing' ? '/housing/${conv.listingId}' : '/market/${conv.listingId}'),
                  child: Text('View listing', style: context.text.bodySmall?.copyWith(color: context.plaza.accentText, fontWeight: FontWeight.w600)),
                ),
            ]),
          ),
        ]),
        bottom: PreferredSize(preferredSize: const Size.fromHeight(1), child: Divider(color: context.plaza.line)),
      ),
      body: Column(children: [
        Expanded(
          child: ref.watch(messagesProvider(widget.id)).when(
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (_, _) => ErrorState(onRetry: () => ref.invalidate(messagesProvider(widget.id))),
                data: (msgs) => msgs.isEmpty
                    ? const EmptyState(icon: Icons.waving_hand_outlined, title: 'Start the conversation', message: 'Ask about availability, price or a time to inspect.')
                    : ListView.builder(
                        reverse: true,
                        padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                        itemCount: msgs.length,
                        itemBuilder: (_, i) {
                          final m = msgs[msgs.length - 1 - i];
                          final prev = i + 1 < msgs.length ? msgs[msgs.length - 2 - i] : null;
                          final newDay = prev == null || !DateUtils.isSameDay(prev.createdAt, m.createdAt);
                          return Column(children: [
                            if (newDay)
                              Padding(
                                padding: const EdgeInsets.symmetric(vertical: 12),
                                child: Text(DateFormat('EEE, d MMM').format(m.createdAt.toLocal()), style: context.text.labelSmall),
                              ),
                            _Bubble(m, mine: m.senderId == me),
                          ]);
                        },
                      ),
              ),
        ),
        DecoratedBox(
          decoration: BoxDecoration(color: context.colors.surface, border: Border(top: BorderSide(color: context.plaza.line))),
          child: SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
              child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                Expanded(
                  child: TextField(
                    controller: _input,
                    minLines: 1,
                    maxLines: 5,
                    textCapitalization: TextCapitalization.sentences,
                    onSubmitted: (_) => _send(),
                    decoration: const InputDecoration(hintText: 'Message', contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 12)),
                  ),
                ),
                const SizedBox(width: 6),
                IconButton.filled(
                  tooltip: 'Send',
                  onPressed: _sending ? null : _send,
                  icon: const Icon(Icons.arrow_upward_rounded),
                ),
              ]),
            ),
          ),
        ),
      ]),
    );
  }
}

class _Bubble extends StatelessWidget {
  const _Bubble(this.m, {required this.mine});
  final Message m;
  final bool mine;

  @override
  Widget build(BuildContext context) {
    final bg = mine ? context.colors.primary : context.colors.surface;
    final fg = mine ? context.colors.onPrimary : context.colors.onSurface;
    final voice = VoiceNote.parse(m.content);
    return Align(
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * .76),
        child: Container(
          margin: const EdgeInsets.symmetric(vertical: 3),
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 8),
          decoration: BoxDecoration(
            color: bg,
            border: mine ? null : Border.all(color: context.plaza.line),
            borderRadius: BorderRadius.only(
              topLeft: const Radius.circular(PRadius.lg),
              topRight: const Radius.circular(PRadius.lg),
              bottomLeft: Radius.circular(mine ? PRadius.lg : 4),
              bottomRight: Radius.circular(mine ? 4 : PRadius.lg),
            ),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
            if (voice != null)
              VoiceNotePlayer(id: m.id, note: voice, color: fg)
            else
              Text(m.content, style: context.text.bodyLarge?.copyWith(color: fg)),
            const SizedBox(height: 2),
            Row(mainAxisSize: MainAxisSize.min, children: [
              Text(DateFormat('HH:mm').format(m.createdAt.toLocal()), style: TextStyle(fontSize: 11, color: fg.withValues(alpha: .7))),
              if (mine) ...[
                const SizedBox(width: 4),
                Icon(m.isRead ? Icons.done_all_rounded : Icons.done_rounded, size: 14, color: fg.withValues(alpha: .8)),
              ],
            ]),
          ]),
        ),
      ),
    );
  }
}
