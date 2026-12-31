import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../core/data/models/models.dart';
import '../../core/data/models/offer.dart';
import '../../core/providers.dart';
import '../../core/seen.dart';
import '../../core/theme/theme.dart';
import '../../core/theme/tokens.dart';
import '../../core/utils/format.dart';
import '../../core/utils/chat_content.dart';
import '../../core/widgets/listing_card.dart';
import '../../core/widgets/person_menu.dart';
import '../../core/widgets/ui.dart';
import '../housing/housing_screens.dart' show housingByIdProvider;
import '../marketplace/market_screens.dart' show marketByIdProvider;
import '../profile/account_screens.dart' show offerAlerts;
import '../../core/router/deferred.dart';
import 'chat_cards.dart';
import 'chat_tools.dart';
import 'chat_reply.dart';
import 'voice_note_player.dart';
import 'voice_recorder.dart' deferred as recorder;
import '../../core/motion/motion.dart';
import '../../core/motion/moves.dart';
import '../../core/motion/plaza_line.dart';

/// The app opens with who I was talking to last time. Not on the web, which can be someone else's computer.
final conversationsProvider = StreamProvider<List<Conversation>>((ref) async* {
  final me = ref.watch(currentUserIdProvider);
  final live = ref.watch(repoProvider).conversations();
  if (kIsWeb) {
    yield* live;
    return;
  }
  final name = 'my.$me.chats';
  if (!ref.isRefresh) {
    if (seenRows(name, Conversation.fromJson) case final before?) yield before;
  }
  await for (final now in live) {
    if (ref.mounted) keepSeen(name, [for (final c in now.take(60)) c.kept]);
    yield now;
  }
});

/// Everyone I have a chat with, in one request. Asked again when there is someone new, not at every message.
final chatPeopleProvider = AsyncNotifierProvider<SeenNotifier<Map<String, Profile>>, Map<String, Profile>>(() => SeenNotifier((ref, first) {
      final me = ref.watch(currentUserIdProvider), repo = ref.watch(repoProvider);
      if (me == null) return const {};
      final who = ref.watch(conversationsProvider.selectAsync((all) => ({for (final c in all) c.otherUser(me)}.toList()..sort()).join(' ')));
      return first(
        kIsWeb ? null : 'my.$me.people',
        () async => repo.people((await who).split(' ').where((id) => id.isNotEmpty)),
        (rows) => {for (final r in rows as List) (r as Map)['id'] as String: Profile.fromJson(r as Map<String, dynamic>)},
      );
    }));

final messagesProvider = StreamProvider.family<List<Message>, String>((ref, id) => ref.watch(repoProvider).messages(id));
// Not kept: a chat moves to the newest listing when it's reopened from one
final conversationProvider = FutureProvider.autoDispose.family<Conversation?, String>((ref, id) => ref.watch(repoProvider).conversationById(id));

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
                skipError: true, // no connection: the list stays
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
                  final unread = ref.watch(unreadChatsProvider).value ?? const <String, int>{};
                  return ListView.separated(
                    itemCount: list.length,
                    separatorBuilder: (_, _) => const Divider(indent: 84),
                    itemBuilder: (_, i) {
                      final c = list[i];
                      final p = people[c.otherUser(me)];
                      final mine = c.lastMessageSenderId == me, waiting = unread[c.id] ?? 0;
                      return Enter(id: 'chat:${c.id}', index: i, child: ListTile(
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
                                '${mine ? 'You: ' : ''}${messagePreview(c.lastMessageText ?? 'Say hello')}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: waiting > 0 ? context.text.bodyMedium?.copyWith(fontWeight: FontWeight.w700) : context.text.bodyMedium?.copyWith(color: context.plaza.muted),
                              ),
                            ),
                            if (waiting > 0) Padding(padding: const EdgeInsets.only(left: 8), child: Pop(value: waiting, first: true, child: Badge(backgroundColor: context.colors.primary, textColor: context.colors.onPrimary, label: Text(waiting > 99 ? '99+' : '$waiting', semanticsLabel: '$waiting unread')))),
                          ]),
                        ),
                        onTap: () => context.push('/chats/${c.id}'),
                      ));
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
  final _box = FocusNode(), _scroll = ScrollController();
  final _spots = <String, GlobalKey>{};
  bool _sending = false, _recording = false, _empty = true;
  Message? _answering;
  String? _lit;
  Set<String>? _there;

  @override
  void initState() {
    super.initState();
    _input.addListener(() {
      if (_input.text.trim().isEmpty != _empty) setState(() => _empty = !_empty);
    });
    _read();
  }

  Future<void> _read() async {
    final all = ProviderScope.containerOf(context, listen: false); // still there when they leave at once
    try {
      await ref.read(repoProvider).markRead(widget.id);
      all.invalidate(unreadChatsProvider);
    } catch (_) {}
  }

  void _answer(Message m) {
    setState(() => _answering = m);
    _box.requestFocus();
  }

  void _say(String s) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      behavior: SnackBarBehavior.floating,
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 88), // above the message box
      content: Text(s),
    ));

  /// Goes up to an older message and lights it for a moment.
  Future<void> _showMessage(String id) async {
    // Only what's near the screen has been drawn, so go up a page at a time until it has
    for (var n = 0; n < 60 && mounted && _spots[id]?.currentContext == null; n++) {
      final p = _scroll.position;
      if (p.pixels >= p.maxScrollExtent) break;
      _scroll.jumpTo((p.pixels + p.viewportDimension * .8).clamp(0, p.maxScrollExtent));
      await WidgetsBinding.instance.endOfFrame;
    }
    final at = _spots[id]?.currentContext;
    if (at == null || !at.mounted) return;
    await Scrollable.ensureVisible(at, alignment: .5, duration: PMotion.base);
    if (!mounted) return;
    setState(() => _lit = id);
    await Future<void>.delayed(const Duration(milliseconds: 1200));
    if (mounted && _lit == id) setState(() => _lit = null);
  }

  @override
  void dispose() {
    _input.dispose();
    _box.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final text = _input.text, answering = _answering;
    if (text.trim().isEmpty || _sending) return;
    setState(() {
      _sending = true;
      _answering = null;
    });
    _input.clear();
    try {
      await ref.read(repoProvider).send(widget.id, text, replyTo: answering?.id);
      if (mounted) offerAlerts(context, ref).ignore();
    } catch (e) {
      if (mounted) {
        _input.text = [text, if (!_empty) _input.text].join('\n'); // keeps what they typed meanwhile
        setState(() => _answering = answering);
        _say(contactProblem(e, 'Message not sent. Tap send to try again.'));
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  /// In place of the message box, when writing isn't possible.
  Widget? _closed(String other) {
    final person = ref.watch(profileProvider(other));
    final blocked = ref.watch(blockedProvider).value?.contains(other) ?? false;
    final gone = person.hasValue && person.value == null;
    if (!blocked && !gone) return null;
    final name = person.value?.displayName;
    return DecoratedBox(
      decoration: BoxDecoration(color: context.colors.surface, border: Border(top: BorderSide(color: context.plaza.line))),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 12, 12),
          child: Row(children: [
            Expanded(child: Text(gone ? 'This person is no longer on Plaza.' : 'You blocked ${name ?? 'this person'}.', style: context.text.bodyLarge)),
            if (!gone)
              OutlinedButton(
                style: OutlinedButton.styleFrom(minimumSize: const Size(0, 44)),
                onPressed: () => setBlocked(context, ref, id: other, name: name, on: false, quiet: true),
                child: const Text('Unblock'),
              ),
          ]),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final me = ref.watch(currentUserIdProvider)!;
    // The list already knows this chat, so its header doesn't wait
    final conv = ref.watch(conversationProvider(widget.id)).value ?? ref.watch(conversationsProvider).value?.where((c) => c.id == widget.id).firstOrNull;

    ref.listen(messagesProvider(widget.id), (before, next) {
      final last = next.value?.lastOrNull;
      // A picture that arrived, or a number that was shared
      if (before?.value?.length != next.value?.length) {
        final sent = ref.read(outboxProvider).map((p) => p.id).toSet();
        for (final m in next.value ?? const <Message>[]) {
          if (sent.contains(m.id)) ref.read(outboxProvider.notifier).drop(m.id);
        }
        if (before?.hasValue ?? false) ref.invalidate(chatNumbersProvider(widget.id));
      }
      if (last != null && last.senderId != me && !last.isRead) _read();
    });

    final found = ref.watch(conversationProvider(widget.id));
    if (conv == null && !found.isLoading && !found.hasError) {
      return const Scaffold(appBar: PlazaBar(), body: EmptyState(icon: Icons.forum_outlined, title: 'Chat not found', message: "It may have been deleted, or it's on another account."));
    }

    final closed = conv == null ? null : _closed(conv.otherUser(me));
    final name = conv == null ? '' : ref.watch(profileProvider(conv.otherUser(me))).value?.displayName ?? 'them';
    final offers = {for (final o in ref.watch(offersProvider(widget.id)).value ?? const <Offer>[]) ?o.messageId: o};
    final sending = ref.watch(outboxProvider).where((p) => p.chat == widget.id).toList();

    // Keeps a voice note playing while its bubble is scrolled away
    ref.listen(voiceProvider, (_, _) {});

    return Scaffold(
      appBar: PlazaBar(
        titleSpacing: 0,
        title: conv == null ? null : _PersonHeader(conv.otherUser(me)),
        actions: [if (conv != null) CallButton(chat: conv.id, name: name), if (conv != null) PersonMenu(id: conv.otherUser(me), inChat: true, name: ref.watch(profileProvider(conv.otherUser(me))).value?.displayName)],
        bottom: PreferredSize(preferredSize: const Size.fromHeight(1), child: Divider(color: context.plaza.line)),
      ),
      body: Column(children: [
        if (conv != null) _ListingStrip(conv),
        if (conv != null) AgreedStrip(conv),
        Expanded(
          child: ref.watch(messagesProvider(widget.id)).when(
                loading: () => const PlazaLoader(),
                error: (_, _) => ErrorState(onRetry: () => ref.invalidate(messagesProvider(widget.id))),
                data: (msgs) {
                  final byId = {for (final m in msgs) m.id: m};
                  // What was there when the chat opened just stands there. What comes after that arrives
                  _there ??= byId.keys.toSet();
                  Widget quote(Message m, bool mine) {
                    final q = byId[m.replyTo];
                    return QuotedMessage(
                      message: q,
                      name: q?.senderId == me ? 'You' : name,
                      color: mine ? context.colors.onPrimary : context.colors.onSurface,
                      onTap: q == null ? null : () => _showMessage(q.id),
                    );
                  }

                  return msgs.isEmpty && sending.isEmpty
                    ? const EmptyState(icon: Icons.waving_hand_outlined, title: 'Start the conversation', message: 'Ask about availability, price or a time to inspect.')
                    : ListView.builder(
                        controller: _scroll,
                        reverse: true,
                        padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                        itemCount: msgs.length + sending.length,
                        itemBuilder: (_, n) {
                          if (n < sending.length) return Arrive(key: ValueKey(sending[sending.length - 1 - n].id), mine: true, child: SendingBubble(sending[sending.length - 1 - n]));
                          final i = n - sending.length;
                          final m = msgs[msgs.length - 1 - i];
                          final prev = i + 1 < msgs.length ? msgs[msgs.length - 2 - i] : null;
                          final newDay = prev == null || !DateUtils.isSameDay(prev.createdAt, m.createdAt);
                          return Column(children: [
                            if (newDay)
                              Padding(
                                padding: const EdgeInsets.symmetric(vertical: 12),
                                child: Text(DateFormat('EEE, d MMM').format(m.createdAt.toLocal()), style: context.text.labelSmall),
                              ),
                            MessageTouch(
                              key: _spots.putIfAbsent(m.id, GlobalKey.new),
                              onReply: closed == null && conv != null ? () => _answer(m) : null,
                              copy: switch (ChatContent.of(m)) { ChatText(:final text) => text, _ => null },
                              lit: _lit == m.id,
                              child: Arrive(
                                mine: m.senderId == me,
                                on: !_there!.contains(m.id) && (m.senderId != me || ChatContent.of(m) is ChatText),
                                child: _Bubble(m, mine: m.senderId == me, offer: offers[m.id], quote: m.replyTo == null ? null : quote(m, m.senderId == me)),
                              ),
                            ),
                          ]);
                        },
                      );
                },
              ),
        ),
        if (closed != null)
          closed
        else
        DecoratedBox(
          decoration: BoxDecoration(color: context.colors.surface, border: Border(top: BorderSide(color: context.plaza.line))),
          child: SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(4, 8, 8, 8),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                if (_recording)
                  Deferred(recorder.loadLibrary, inline: true, (_) => recorder.VoiceRecorderBar(
                      onSend: (bytes, ending) => ref.read(outboxProvider.notifier).send(widget.id, bytes, ending: ending),
                      onClose: ([problem]) {
                        setState(() => _recording = false);
                        if (problem != null) _say(problem);
                      },
                    )),
                if (!_recording) Column(mainAxisSize: MainAxisSize.min, children: [
                AnimatedSize(
                  duration: motion(context, 180),
                  curve: Curves.easeOutCubic,
                  alignment: Alignment.bottomCenter,
                  child: _answering == null ? const SizedBox(width: double.infinity) : Padding(
                    padding: const EdgeInsets.fromLTRB(8, 0, 0, 8),
                    child: Row(children: [
                      Expanded(child: QuotedMessage(message: _answering!, name: _answering!.senderId == me ? 'You' : name, color: context.plaza.accentText)),
                      IconButton(tooltip: "Don't reply to this", onPressed: () => setState(() => _answering = null), icon: const Icon(Icons.close_rounded)),
                    ]),
                  ),
                ),
                Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                if (conv != null) ChatTools(conv: conv, name: name, listing: ref.watch(_listingProvider((conv.listingType, conv.listingId))).value) else const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    controller: _input,
                    focusNode: _box,
                    minLines: 1,
                    maxLines: 5,
                    textCapitalization: TextCapitalization.sentences,
                    onSubmitted: (_) => _send(),
                    decoration: const InputDecoration(hintText: 'Message', contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 12)),
                  ),
                ),
                const SizedBox(width: 6),
                Morph(child: _empty && !_sending && conv != null
                  ? IconButton.filled(
                    key: const ValueKey('mic'),
                    tooltip: 'Record a voice note',
                    onPressed: () {
                      ref.read(voiceProvider.notifier).hush();
                      setState(() {
                        _recording = true;
                        _answering = null;
                      });
                    },
                    icon: const Icon(Icons.mic_rounded),
                  )
                  : IconButton.filled(
                    key: const ValueKey('send'),
                    tooltip: 'Send',
                    onPressed: _sending ? null : _send,
                    icon: const Icon(Icons.arrow_upward_rounded),
                  )),
              ]),
              ]),
              ]),
            ),
          ),
        ),
      ]),
    );
  }
}

/// Who you're talking to. Opens their public profile.
class _PersonHeader extends ConsumerWidget {
  const _PersonHeader(this.id);
  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final person = ref.watch(profileProvider(id));
    final p = person.value ?? ref.watch(chatPeopleProvider).value?[id];
    if (p == null && person.isLoading) {
      return const Row(children: [Skeleton(width: 40, height: 40, radius: 20), SizedBox(width: 12), Skeleton(width: 130)]);
    }
    return InkWell(
      borderRadius: PRadius.all(PRadius.md),
      onTap: () => context.push('/people/$id'),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(children: [
          Avatar(url: p?.avatarUrl, initials: p?.initials ?? '·', size: 40),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Flexible(child: Text(p?.displayName ?? 'Plaza user', style: context.text.titleMedium, overflow: TextOverflow.ellipsis)),
                if (p?.isVerified ?? false) ...[
                  const SizedBox(width: 5),
                  Icon(Icons.verified_rounded, size: 16, color: context.plaza.verified, semanticLabel: 'Verified'),
                ],
              ]),
              Text('View profile', style: context.text.bodySmall?.copyWith(color: context.plaza.accentText, fontWeight: FontWeight.w600)),
            ]),
          ),
          const SizedBox(width: 12),
        ]),
      ),
    );
  }
}

final _listingProvider = Provider.autoDispose.family<AsyncValue<Listing?>, (String, String)>((ref, about) => switch (about.$1) {
      'housing' => ref.watch(housingByIdProvider(about.$2)),
      'marketplace' => ref.watch(marketByIdProvider(about.$2)),
      _ => const AsyncData(null),
    });

/// The lodge or item the chat is about.
class _ListingStrip extends ConsumerWidget {
  const _ListingStrip(this.conv);
  final Conversation conv;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!const {'housing', 'marketplace'}.contains(conv.listingType)) return const SizedBox.shrink();
    final found = ref.watch(_listingProvider((conv.listingType, conv.listingId)));
    if (!found.hasValue) return const SizedBox.shrink(); // loading or offline: the chat still works
    final l = found.value;
    return Material(
      color: context.colors.surface,
      shape: Border(bottom: BorderSide(color: context.plaza.line)),
      child: InkWell(
        onTap: l == null ? null : () => openListing(context, l),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: l == null
              ? Row(children: [
                  Icon(Icons.info_outline_rounded, size: 18, color: context.plaza.muted),
                  const SizedBox(width: 10),
                  Expanded(child: Text('This listing is no longer available', style: context.text.bodyMedium?.copyWith(color: context.plaza.muted))),
                ])
              : Row(children: [
                  SizedBox.square(dimension: 40, child: NetImage(l.photos.firstOrNull, radius: PRadius.sm)),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(l.title, style: context.text.bodyMedium?.copyWith(fontWeight: FontWeight.w600), maxLines: 1, overflow: TextOverflow.ellipsis),
                      Text(naira(l.price), style: context.text.bodySmall),
                    ]),
                  ),
                  Icon(Icons.chevron_right_rounded, color: context.plaza.muted),
                ]),
        ),
      ),
    );
  }
}

class _Bubble extends StatelessWidget {
  const _Bubble(this.m, {required this.mine, this.offer, this.quote});
  final Widget? quote;
  final Message m;
  final Offer? offer;
  final bool mine;

  @override
  Widget build(BuildContext context) {
    final bg = mine ? context.colors.primary : context.colors.surface;
    final fg = mine ? context.colors.onPrimary : context.colors.onSurface;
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
            // The answer starts on the left, under what it answers
            Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 6, children: [
              ?quote,
              ChatBody(ChatContent.of(m), id: m.id, mine: mine, color: fg, offer: offer),
            ]),
            const SizedBox(height: 2),
            Row(mainAxisSize: MainAxisSize.min, children: [
              Text(DateFormat('HH:mm').format(m.createdAt.toLocal()), style: TextStyle(fontSize: 11, color: fg.withValues(alpha: .7))),
              if (mine) ...[
                const SizedBox(width: 4),
                Pop(value: m.isRead, child: Icon(m.isRead ? Icons.done_all_rounded : Icons.done_rounded, size: 14, color: fg.withValues(alpha: .8))),
              ],
            ]),
          ]),
        ),
      ),
    );
  }
}
