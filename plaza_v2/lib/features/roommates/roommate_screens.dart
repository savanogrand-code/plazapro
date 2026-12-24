import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/data/models/social.dart';
import '../../core/data/repositories/plaza_repository.dart';
import '../../core/photos/photo_field.dart';
import '../../core/photos/photos.dart';
import '../../core/feed.dart';
import '../../core/providers.dart';
import '../../core/tapped.dart';
import '../../core/theme/theme.dart';
import '../../core/theme/tokens.dart';
import '../../core/utils/format.dart';
import '../../core/widgets/person_menu.dart';
import '../../core/widgets/report.dart';
import '../../core/widgets/ui.dart';
import '../create/post_form.dart';
import '../create/post_signs.dart';
import '../create/post_style.dart';
import '../payments/boost.dart';

typedef RoommateQuery = ({bool? hasRoom, String? gender});

final roommateFeedProvider = AsyncNotifierProvider.family<FeedNotifier<RoommatePost>, Feed<RoommatePost>, RoommateQuery>((q) => FeedNotifier((ref) {
      final repo = ref.watch(socialRepoProvider);
      return (
        name: q.hasRoom == null && q.gender == null ? 'roommates.${repo.campusId}.all' : null,
        rows: (from) => repo.roommates(hasRoom: q.hasRoom, gender: q.gender, from: from),
      );
    }, read: RoommatePost.fromJson, id: (p) => p.id, owner: (p) => p.userId));
final roommateByIdProvider = FutureProvider.family<RoommatePost?, String>((ref, id) => ref.watch(socialRepoProvider).roommateById(id));
final myRoommatePostProvider = FutureProvider<RoommatePost?>((ref) {
  ref.watch(currentUserIdProvider);
  return ref.watch(socialRepoProvider).myActiveRoommatePost();
});
final handshakesProvider = FutureProvider<List<Handshake>>((ref) {
  ref.watch(currentUserIdProvider);
  return ref.watch(socialRepoProvider).handshakes();
});

/// My habits come from my own active post; without one there is nothing to compare.
({int score, List<String> shared})? _match(WidgetRef ref, RoommatePost other) {
  final mine = ref.watch(myRoommatePostProvider).value;
  if (mine == null || mine.userId == other.userId) return null;
  return mine.habits.compare(other.habits);
}

class RoommatesScreen extends ConsumerStatefulWidget {
  const RoommatesScreen({super.key});
  @override
  ConsumerState<RoommatesScreen> createState() => _RoommatesState();
}

class _RoommatesState extends ConsumerState<RoommatesScreen> {
  bool? _hasRoom;
  String? _gender;

  @override
  Widget build(BuildContext context) {
    final q = (hasRoom: _hasRoom, gender: _gender);
    final feed = ref.watch(roommateFeedProvider(q));
    final mine = ref.watch(myRoommatePostProvider);
    final pending = ref.watch(handshakesProvider).value?.where((h) => h.status == 'pending' && h.receiverId == ref.watch(currentUserIdProvider)).length ?? 0;

    return Scaffold(
      appBar: AppBar(
        title: Text('Roommates', style: context.text.headlineMedium),
        actions: [
          IconButton(
            tooltip: 'Requests',
            onPressed: () => context.push('/roommates/requests'),
            icon: Badge(isLabelVisible: pending > 0, label: Text('$pending'), child: const Icon(Icons.handshake_outlined)),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(myRoommatePostProvider);
          ref.invalidate(handshakesProvider);
          ref.invalidate(roommateFeedProvider(q));
          await ref.read(roommateFeedProvider(q).future);
        },
        child: MoreOnScroll(onMore: () => ref.read(roommateFeedProvider(q).notifier).more(), child: CustomScrollView(slivers: [
          SliverToBoxAdapter(
            child: mine.when(
              loading: () => const SizedBox(height: 8),
              error: (_, _) => const SizedBox.shrink(),
              data: (p) => p == null
                  ? Padding(
                      padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
                      child: Container(
                        padding: const EdgeInsets.all(18),
                        decoration: BoxDecoration(color: context.plaza.accentSoft, borderRadius: PRadius.all(PRadius.lg)),
                        child: Row(children: [
                          Expanded(
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Text('See your match scores', style: context.text.titleMedium),
                              const SizedBox(height: 4),
                              Text('Answer 7 quick lifestyle questions and post what you\'re looking for.',
                                  style: context.text.bodySmall?.copyWith(color: context.plaza.accentText)),
                            ]),
                          ),
                          const SizedBox(width: 12),
                          FilledButton(
                            style: FilledButton.styleFrom(minimumSize: const Size(0, 44)),
                            onPressed: () => context.push('/roommates/new'),
                            child: const Text('Start'),
                          ),
                        ]),
                      ),
                    )
                  : const SizedBox(height: 8),
            ),
          ),
          SliverToBoxAdapter(
            child: SizedBox(
              height: 40,
              child: ListView(scrollDirection: Axis.horizontal, padding: PSpace.page, children: [
                Pill(label: 'Everyone', selected: _hasRoom == null, onTap: () => setState(() => _hasRoom = null)),
                const SizedBox(width: 8),
                Pill(label: 'Has a room', icon: Icons.key_rounded, selected: _hasRoom == true, onTap: () => setState(() => _hasRoom = true)),
                const SizedBox(width: 8),
                Pill(label: 'Looking for a room', selected: _hasRoom == false, onTap: () => setState(() => _hasRoom = false)),
                const SizedBox(width: 16),
                Pill(label: 'Female', selected: _gender == 'female', onTap: () => setState(() => _gender = _gender == 'female' ? null : 'female')),
                const SizedBox(width: 8),
                Pill(label: 'Male', selected: _gender == 'male', onTap: () => setState(() => _gender = _gender == 'male' ? null : 'male')),
              ]),
            ),
          ),
          const SliverToBoxAdapter(child: SizedBox(height: 12)),
          ...feed.when(
            loading: () => [
              SliverList.separated(
                itemCount: 4,
                separatorBuilder: (_, _) => const SizedBox(height: 12),
                itemBuilder: (_, _) => const Padding(padding: PSpace.page, child: Skeleton(height: 150, radius: PRadius.lg)),
              ),
            ],
            error: (_, _) => [SliverFillRemaining(child: ErrorState(onRetry: () => ref.invalidate(roommateFeedProvider(q))))],
            data: (f) {
              final all = f.items;
              final me = ref.watch(currentUserIdProvider);
              // Best match first, page by page, so nothing already on screen jumps when more arrives
              final list = [
                for (var i = 0; i < all.length; i += feedPage)
                  ...(all.skip(i).take(feedPage).where((p) => p.userId != me).toList()
                    ..sort((a, b) => a.boosted || b.boosted
                        ? (a.boosted && b.boosted ? all.indexOf(a) - all.indexOf(b) : a.boosted ? -1 : 1) // boosted ones stay in the order the database gave
                        : (_match(ref, b)?.score ?? 0).compareTo(_match(ref, a)?.score ?? 0))),
              ];
              if (list.isEmpty && !f.more) {
                return [
                  const SliverFillRemaining(
                    hasScrollBody: false,
                    child: EmptyState(icon: Icons.people_outline_rounded, title: 'No one here yet', message: 'Post your own request and others will find you.'),
                  ),
                ];
              }
              return [
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 0),
                  sliver: SliverList.separated(
                    itemCount: list.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 12),
                    itemBuilder: (_, i) => _RoommateCard(list[i], match: _match(ref, list[i])),
                  ),
                ),
                FeedEnd(f, onRetry: () => ref.read(roommateFeedProvider(q).notifier).more(again: true)),
              ];
            },
          ),
        ])),
      ),
    );
  }
}

class MatchRing extends StatelessWidget {
  const MatchRing(this.score, {super.key, this.size = 52});
  final int score;
  final double size;
  @override
  Widget build(BuildContext context) {
    final c = score >= 75 ? context.plaza.verified : score >= 50 ? context.plaza.accentText : context.plaza.muted;
    return SizedBox(
      width: size,
      height: size,
      child: Stack(alignment: Alignment.center, children: [
        SizedBox.expand(child: CircularProgressIndicator(value: score / 100, strokeWidth: 4, color: c, backgroundColor: context.plaza.sunken)),
        Text('$score%', style: TextStyle(fontWeight: FontWeight.w800, fontSize: size * .25, color: c)),
      ]),
    );
  }
}

class _RoommateCard extends StatelessWidget {
  const _RoommateCard(this.p, {this.match});
  final RoommatePost p;
  final ({int score, List<String> shared})? match;

  @override
  Widget build(BuildContext context) {
    final name = p.userName ?? 'Plaza member';
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => openPost(context, '/roommates/${p.id}', p.id, p),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Avatar(url: p.userAvatar, initials: name.isEmpty ? '·' : name[0].toUpperCase(), size: 48),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    Flexible(child: Text(name, style: context.text.titleMedium, overflow: TextOverflow.ellipsis)),
                    if (p.isVerified) ...[const SizedBox(width: 4), Icon(Icons.verified_rounded, size: 15, color: context.plaza.verified)],
                  ]),
                  Text([p.department, if (p.level != null) '${p.level}L'].whereType<String>().join(' · ').ifEmptyThen('Plaza member'),
                      style: context.text.bodySmall),
                ]),
              ),
              if (match != null) MatchRing(match!.score),
            ]),
            const SizedBox(height: 12),
            Wrap(spacing: 6, runSpacing: 6, children: [
              if (p.boosted) const Tag('Featured', tone: BadgeTone.accent, icon: Icons.bolt_rounded),
              Tag(p.hasRoom ? 'Has a room' : 'Needs a room', tone: p.hasRoom ? BadgeTone.verified : BadgeTone.accent, icon: p.hasRoom ? Icons.key_rounded : Icons.search_rounded),
              if (p.budgetMax > 0) Tag('≤ ${naira(p.budgetMax)}'),
              if (p.preferredLocation != null) Tag(p.preferredLocation!, icon: Icons.place_outlined),
            ]),
            if ((p.bioNote ?? '').isNotEmpty) ...[
              const SizedBox(height: 10),
              Text(p.bioNote!, maxLines: 2, overflow: TextOverflow.ellipsis, style: context.text.bodyMedium?.copyWith(color: context.plaza.muted)),
            ],
          ]),
        ),
      ),
    );
  }
}

extension on String {
  String ifEmptyThen(String o) => isEmpty ? o : this;
}

class RoommateDetailScreen extends ConsumerWidget {
  const RoommateDetailScreen({super.key, required this.id});
  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(currentUserIdProvider);
    return ref.watch(roommateByIdProvider(id)).orTapped(id).when(
          loading: () => Scaffold(appBar: AppBar(), body: const Center(child: CircularProgressIndicator())),
          error: (_, _) => Scaffold(appBar: AppBar(), body: ErrorState(onRetry: () => ref.invalidate(roommateByIdProvider(id)))),
          data: (p) {
            if (p == null) return Scaffold(appBar: AppBar(), body: const EmptyState(icon: Icons.search_off_rounded, title: 'Post not found'));
            final match = _match(ref, p);
            final mineToo = p.userId == me;
            final already = ref.watch(handshakesProvider).value?.any((h) => h.requestId == p.id && h.senderId == me) ?? false;
            final h = p.habits.toJson();
            return Scaffold(
              appBar: AppBar(actions: [ReportButton(kind: 'roommates', id: p.id, ownerId: p.userId)]),
              body: ListView(padding: const EdgeInsets.fromLTRB(20, 0, 20, 120), children: [
                Row(children: [
                  Avatar(url: p.userAvatar, initials: (p.userName ?? '·')[0].toUpperCase(), size: 72),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(p.userName ?? 'Plaza member', style: context.text.headlineMedium),
                      Text([p.department, if (p.level != null) '${p.level} Level', if (p.gender != null) titleCase(p.gender!)].whereType<String>().join(' · '),
                          style: context.text.bodyMedium?.copyWith(color: context.plaza.muted)),
                    ]),
                  ),
                ]),
                if (match != null) ...[
                  const SizedBox(height: 20),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Row(children: [
                        MatchRing(match.score, size: 64),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text('Lifestyle match', style: context.text.titleMedium),
                            const SizedBox(height: 4),
                            Text(match.shared.isEmpty ? 'Different habits, but flexible on some.' : 'You both: ${match.shared.join(', ')}',
                                style: context.text.bodySmall),
                          ]),
                        ),
                      ]),
                    ),
                  ),
                ],
                const SizedBox(height: 20),
                Wrap(spacing: 6, runSpacing: 6, children: [
                  Tag(p.hasRoom ? 'Has a room${p.roomType != null ? ' · ${titleCase(p.roomType!)}' : ''}' : 'Looking for a room',
                      tone: p.hasRoom ? BadgeTone.verified : BadgeTone.accent),
                  if (p.budgetMax > 0) Tag(p.hasRoom ? 'Your share ${naira(p.budgetMax)}' : 'Budget up to ${naira(p.budgetMax)}'),
                  if (p.preferredLocation != null) Tag(p.preferredLocation!, icon: Icons.place_outlined),
                  if (p.moveInTimeline != null) Tag('Move in: ${titleCase(p.moveInTimeline!)}', icon: Icons.event_outlined),
                ]),
                if (p.photos.isNotEmpty) ...[
                  const SizedBox(height: 20),
                  SizedBox(
                    height: 180,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: p.photos.length,
                      separatorBuilder: (_, _) => const SizedBox(width: 10),
                      itemBuilder: (_, i) => Semantics(
                        button: true,
                        label: 'Room photo ${i + 1}',
                        child: GestureDetector(onTap: () => openPhotos(context, p.photos, i), child: SizedBox(width: 240, child: NetImage(p.photos[i], radius: PRadius.md))),
                      ),
                    ),
                  ),
                ],
                if ((p.bioNote ?? '').isNotEmpty) ...[
                  const SizedBox(height: 20),
                  Text('About', style: context.text.headlineSmall),
                  const SizedBox(height: 6),
                  Text(p.bioNote!, style: context.text.bodyLarge),
                ],
                const SizedBox(height: 20),
                Text('Living style', style: context.text.headlineSmall),
                const SizedBox(height: 8),
                Card(
                  child: Column(children: [
                    for (final (i, k) in Habits.questions.keys.indexed) ...[
                      if (i > 0) const Divider(indent: 16),
                      ListTile(
                        dense: true,
                        title: Text(Habits.questions[k]!, style: context.text.bodySmall),
                        trailing: Text(Habits.options[k]![h[k]] ?? '-', style: context.text.titleSmall),
                      ),
                    ],
                  ]),
                ),
              ]),
              bottomNavigationBar: SafeArea(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
                  child: mineToo && p.status == 'rejected'
                      ? Text('Our team took this post down. Contact support if you think that\'s wrong.', textAlign: TextAlign.center, style: context.text.bodyMedium)
                      : mineToo
                      ? Row(children: [
                          Expanded(child: OutlinedButton(
                          onPressed: () async {
                            await ref.read(socialRepoProvider).closeRoommatePost(p.id);
                            ref.invalidate(myRoommatePostProvider);
                            ref.invalidate(roommateFeedProvider);
                            if (context.mounted) context.pop();
                          },
                          child: const Text('Close my post'),
                          )),
                          if (p.status == 'active' && BoostButton.available) ...[
                            const SizedBox(width: 10),
                            Expanded(
                              child: BoostButton(
                                section: 'roommates',
                                id: p.id,
                                title: 'Roommate post',
                                boosted: p.boosted,
                                filled: true,
                                onBoosted: () => ref
                                  ..invalidate(roommateByIdProvider(p.id))
                                  ..invalidate(roommateFeedProvider),
                              ),
                            ),
                          ],
                        ])
                      : FilledButton.icon(
                          onPressed: already ? null : () => _handshakeSheet(context, ref, p, match),
                          icon: const Icon(Icons.handshake_outlined),
                          label: Text(already ? 'Request sent' : 'Send a handshake'),
                        ),
                ),
              ),
            );
          },
        );
  }
}

Future<void> _handshakeSheet(BuildContext context, WidgetRef ref, RoommatePost p, ({int score, List<String> shared})? match) async {
  if (ref.read(myRoommatePostProvider).value == null) {
    final go = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Post your own request first'),
        content: const Text('People want to see your habits before accepting. It takes about a minute.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Not now')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Create post')),
        ],
      ),
    );
    if (go == true && context.mounted) context.push('/roommates/new');
    return;
  }
  final note = TextEditingController();
  var refused = "Couldn't send. Check your connection and try again.";
  final sent = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    builder: (c) => Padding(
      padding: EdgeInsets.fromLTRB(20, 0, 20, MediaQuery.viewInsetsOf(c).bottom + 20),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Say hi to ${p.userName?.split(' ').first ?? 'them'}', style: c.text.headlineSmall),
        const SizedBox(height: 6),
        Text('If they accept, you\'ll both see each other\'s phone number.', style: c.text.bodySmall),
        const SizedBox(height: 16),
        TextField(
          controller: note,
          maxLines: 3,
          maxLength: 240,
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(hintText: 'I\'m in 200L Computer Science and I keep my space tidy…'),
        ),
        const SizedBox(height: 8),
        SizedBox(
          width: double.infinity,
          child: FilledButton(
            onPressed: () async {
              try {
                await ref.read(socialRepoProvider).sendHandshake(
                      to: p,
                      score: match?.score ?? 0,
                      shared: match?.shared ?? const [],
                      note: note.text.trim().isEmpty ? null : note.text.trim(),
                    );
                if (c.mounted) Navigator.pop(c, true);
              } catch (e) {
                refused = contactProblem(e, refused);
                if (c.mounted) Navigator.pop(c, false);
              }
            },
            child: const Text('Send handshake'),
          ),
        ),
      ]),
    ),
  );
  ref.invalidate(handshakesProvider);
  if (context.mounted && sent != null) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(sent ? 'Handshake sent' : refused)));
  }
}

class HandshakesScreen extends ConsumerWidget {
  const HandshakesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(currentUserIdProvider);
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Handshakes'),
          bottom: TabBar(
            indicatorColor: context.colors.primary,
            labelColor: context.colors.onSurface,
            unselectedLabelColor: context.plaza.muted,
            tabs: const [Tab(text: 'Received'), Tab(text: 'Sent')],
          ),
        ),
        body: ref.watch(handshakesProvider).when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (_, _) => ErrorState(onRetry: () => ref.invalidate(handshakesProvider)),
              data: (all) => TabBarView(children: [
                _HandshakeList(all.where((h) => h.receiverId == me).toList(), incoming: true),
                _HandshakeList(all.where((h) => h.senderId == me).toList(), incoming: false),
              ]),
            ),
      ),
    );
  }
}

class _HandshakeList extends ConsumerWidget {
  const _HandshakeList(this.items, {required this.incoming});
  final List<Handshake> items;
  final bool incoming;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (items.isEmpty) {
      return EmptyState(
        icon: Icons.handshake_outlined,
        title: incoming ? 'No requests yet' : 'You haven\'t sent any',
        message: incoming ? 'When someone wants to room with you, it shows up here.' : 'Browse roommates and send a handshake.',
      );
    }
    return ListView.separated(
      padding: const EdgeInsets.all(20),
      itemCount: items.length,
      separatorBuilder: (_, _) => const SizedBox(height: 12),
      itemBuilder: (_, i) {
        final h = items[i];
        final name = (incoming ? h.senderName : h.receiverName) ?? 'Plaza member';
        final avatar = incoming ? h.senderAvatar : h.receiverAvatar;
        final phone = incoming ? h.senderPhone : h.receiverPhone;
        return Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Avatar(url: avatar, initials: name[0].toUpperCase(), size: 44),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(name, style: context.text.titleMedium),
                    Text(timeAgo(h.createdAt), style: context.text.bodySmall),
                  ]),
                ),
                if (h.score > 0) MatchRing(h.score, size: 44),
              ]),
              if (h.introNote != null) ...[const SizedBox(height: 10), Text('“${h.introNote}”', style: context.text.bodyMedium)],
              const SizedBox(height: 12),
              switch (h.status) {
                'accepted' => Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(color: context.plaza.verifiedSoft, borderRadius: PRadius.all(PRadius.md)),
                    child: Row(children: [
                      Icon(Icons.check_circle_rounded, color: context.plaza.verified, size: 20),
                      const SizedBox(width: 8),
                      Expanded(child: Text(phone == null ? 'Accepted' : 'Accepted · $phone', style: context.text.titleSmall)),
                      if (phone != null)
                        IconButton(
                          tooltip: 'Copy number',
                          icon: const Icon(Icons.copy_rounded, size: 18),
                          onPressed: () {
                            Clipboard.setData(ClipboardData(text: phone));
                            ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Number copied')));
                          },
                        ),
                    ]),
                  ),
                'declined' => Tag('Declined'),
                _ when incoming => Row(children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () async {
                          await ref.read(socialRepoProvider).respondHandshake(h.id, false);
                          ref.invalidate(handshakesProvider);
                        },
                        child: const Text('Decline'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: FilledButton(
                        onPressed: () async {
                          await ref.read(socialRepoProvider).respondHandshake(h.id, true);
                          ref.invalidate(handshakesProvider);
                        },
                        child: const Text('Accept'),
                      ),
                    ),
                  ]),
                _ => const Tag('Waiting for reply', tone: BadgeTone.accent, icon: Icons.schedule_rounded),
              },
            ]),
          ),
        );
      },
    );
  }
}

class CreateRoommateScreen extends ConsumerStatefulWidget {
  const CreateRoommateScreen({super.key});
  @override
  ConsumerState<CreateRoommateScreen> createState() => _CreateRoommateState();
}

class _CreateRoommateState extends ConsumerState<CreateRoommateScreen> {
  bool _hasRoom = false;
  String? _gender;
  String _timeline = 'this_session';
  Habits _habits = const Habits();
  final _budget = TextEditingController();
  final _location = TextEditingController();
  final _bio = TextEditingController();
  final _photos = PhotoSet(max: 6);
  bool _busy = false;

  bool get _changed => _gender != null || _hasRoom || !_photos.isEmpty || [_budget, _location, _bio].any((c) => c.text.trim().isNotEmpty);

  @override
  void dispose() {
    for (final c in [_budget, _location, _bio]) {
      c.dispose();
    }
    _photos.dispose();
    super.dispose();
  }

  void _say(String s) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(s)));

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    if (_gender == null) return _say('Choose your gender to continue');
    if (nairaValue(_budget.text) == 0) return _say(_hasRoom ? 'Enter what your roommate would pay' : 'Enter the most you can pay');
    if (_hasRoom && _location.text.trim().isEmpty) return _say('Say where the room is');
    setState(() => _busy = true);
    try {
      final me = await ref.read(myProfileProvider.future);
      if (me == null) throw StateError('no profile');
      final repo = ref.read(repoProvider);
      final urls = _hasRoom ? await _photos.upload((b) => repo.uploadPhoto(b, folder: PhotoFolder.roommates)) : const <String>[];
      final id = await ref.read(socialRepoProvider).createRoommatePost(me, {
        'gender': _gender,
        'has_room': _hasRoom,
        'budget_max': nairaValue(_budget.text),
        'preferred_location': _location.text.trim().isEmpty ? 'Anywhere near campus' : _location.text.trim(),
        'photos': urls,
        'move_in_timeline': _timeline,
        'habits': _habits.toJson(),
        'bio_note': _bio.text.trim(),
      });
      ref.invalidate(myRoommatePostProvider);
      ref.invalidate(roommateFeedProvider);
      if (mounted) {
        context.pushReplacement('/roommates/$id');
        _say("Your post is live. We'll tell you when someone sends a request.");
      }
    } catch (e) {
      if (mounted) _say(postProblem(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _choice(String label, Map<String, String> opts, String value, ValueChanged<String> onPick) =>
      Choices(label: label, options: opts, isOn: (k) => k == value, onPick: onPick);

  @override
  Widget build(BuildContext context) {
    final h = _habits.toJson();
    return LeaveGuard(
      busy: _busy,
      changed: () => _changed,
      child: PostScaffold(
        kind: PostKind.roommate,
        title: 'Find a roommate',
        onClose: () => context.canPop() ? Navigator.maybePop(context) : context.go('/'),
        sign: ListenableBuilder(
          listenable: Listenable.merge([_photos, _budget, _location, _bio]),
          builder: (_, _) => RoomNote(hasRoom: _hasRoom, photo: coverOf(_photos), price: _budget.text, place: _location.text, about: _bio.text),
        ),
        bar: PublishBar(label: 'Pin it to the board', photos: _photos, busy: _busy, onPressed: _submit),
        form: AbsorbPointer(
          absorbing: _busy,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            PostSection('The basics', children: [
              Choices(
                options: const {'no': 'I need a room', 'yes': 'I have a room to share'},
                isOn: (k) => _hasRoom == (k == 'yes'),
                onPick: (v) => setState(() => _hasRoom = v == 'yes'),
              ),
              if (_hasRoom) ...[
                Text('Photos of the room (optional)', style: context.text.titleMedium),
                PhotoField(photos: _photos, enabled: !_busy),
              ],
              _choice('Your gender', const {'female': 'Female', 'male': 'Male'}, _gender ?? '', (v) => setState(() => _gender = v)),
              _choice('Move in', const {'asap': 'ASAP', 'this_session': 'This session', 'next_session': 'Next session'}, _timeline, (v) => setState(() => _timeline = v)),
              TwoUp(
                TextField(controller: _budget, keyboardType: TextInputType.number, inputFormatters: [NairaFormatter()], decoration: InputDecoration(labelText: _hasRoom ? "Your roommate's share" : 'Most you can pay', prefixText: '₦ ')),
                TextField(controller: _location, maxLength: 80, decoration: InputDecoration(counterText: '', labelText: _hasRoom ? 'Where the room is' : 'Preferred area (optional)', hintText: 'North Gate, Permanent Site…')),
              ),
            ]),
            PostSection('How you live', sub: 'Be honest. This is what your match score is based on.', children: [
              for (final k in Habits.questions.keys) _choice(Habits.questions[k]!, Habits.options[k]!, h[k]!, (v) => setState(() => _habits = _habits.copyWithKey(k, v))),
            ]),
            PostSection('About you', children: [
              TextField(
                controller: _bio,
                minLines: 3,
                maxLines: 6,
                maxLength: 300,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(labelText: 'A short note', alignLabelWithHint: true, hintText: 'Your course, what you like, what to expect'),
              ),
            ]),
          ]),
        ),
      ),
    );
  }
}
