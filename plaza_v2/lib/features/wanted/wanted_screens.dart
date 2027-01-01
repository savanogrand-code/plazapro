import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException;
import '../../core/motion/moves.dart';
import '../../core/campus.dart';
import '../../core/data/models/models.dart';
import '../../core/feed.dart';
import '../../core/motion/motion.dart';
import '../../core/motion/plaza_line.dart';
import '../../core/providers.dart';
import '../../core/tapped.dart';
import '../../core/theme/theme.dart';
import '../../core/theme/tokens.dart';
import '../../core/utils/format.dart';
import '../../core/utils/naira_input.dart';
import '../../core/widgets/listing_card.dart';
import '../../core/widgets/person_menu.dart';
import '../../core/widgets/report.dart';
import '../../core/widgets/sign_in_prompt.dart';
import '../../core/widgets/ui.dart';
import '../create/post_signs.dart';
import '../create/post_style.dart';
import '../housing/housing_screens.dart' show housingFeedProvider;
import '../marketplace/market_screens.dart' show marketFeedProvider;
import '../services/service_data.dart';
import 'wanted_data.dart';
import 'wanted_widgets.dart';

void _ask(BuildContext context, WidgetRef ref, [String path = '/wanted/new']) =>
    ref.read(currentUserIdProvider) == null ? showSignInPrompt(context, 'Sign in to ask for something') : context.push(path);

/// Everything people on this campus are looking for.
class WantedScreen extends ConsumerStatefulWidget {
  const WantedScreen({super.key, this.section, this.words = ''});
  final String? section;
  final String words;
  @override
  ConsumerState<WantedScreen> createState() => _WantedScreenState();
}

class _WantedScreenState extends ConsumerState<WantedScreen> {
  late String? _section = wantedSections.containsKey(widget.section) ? widget.section : null;
  late String _words = widget.words;
  late final _box = TextEditingController(text: widget.words);
  Timer? _wait;

  @override
  void dispose() {
    _wait?.cancel();
    _box.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final q = (section: _section, words: _words), feed = ref.watch(wantedFeedProvider(q));
    final wide = MediaQuery.sizeOf(context).width, big = MediaQuery.textScalerOf(context).scale(14) > 18;
    final cols = wide > 1000 ? 4 : wide > 620 ? 3 : wide >= 350 && !big ? 2 : 1;
    return Scaffold(
      appBar: PlazaBar(title: Text('Wanted', style: context.text.headlineMedium), actions: [TextButton(onPressed: () => ref.read(currentUserIdProvider) == null ? showSignInPrompt(context, 'Sign in to see yours') : context.push('/wanted/mine'), child: const Text('Yours')), const SizedBox(width: 8)]),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: PostKind.wanted.pop,
        foregroundColor: PColors.ink,
        onPressed: () => _ask(context, ref, _section == null ? '/wanted/new' : askPath(section: _section!)),
        icon: const Icon(Icons.campaign_rounded),
        label: const Text('Ask for something'),
      ),
      body: PlazaRefresh(
        onRefresh: () => ref.refresh(wantedFeedProvider(q).future),
        child: MoreOnScroll(
          onMore: () => ref.read(wantedFeedProvider(q).notifier).more(),
          child: CustomScrollView(slivers: [
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 14),
                child: Text('Got one of these? Tap it and chat the person.', style: context.text.bodyMedium?.copyWith(color: context.plaza.muted)),
              ),
            ),
            SliverToBoxAdapter(
              child: Padding(
                padding: PSpace.page,
                child: TextField(
                  controller: _box,
                  textInputAction: TextInputAction.search,
                  onChanged: (v) {
                    _wait?.cancel();
                    _wait = Timer(const Duration(milliseconds: 350), () => setState(() => _words = v));
                  },
                  decoration: InputDecoration(hintText: 'Search what people want', prefixIcon: Icon(Icons.search_rounded, color: context.plaza.muted)),
                ),
              ),
            ),
            const SliverToBoxAdapter(child: SizedBox(height: 12)),
            SliverToBoxAdapter(
              child: PillRow(options: {null: 'All', 'market': 'To buy', 'housing': 'Places', if (wantedSections.containsKey('services')) 'services': 'Help'}, selected: _section, onSelect: (v) => setState(() => _section = v)),
            ),
            const SliverToBoxAdapter(child: SizedBox(height: 16)),
            ...feed.when(
              loading: () => [const SliverToBoxAdapter(child: Padding(padding: PSpace.page, child: Column(children: [Skeleton(height: 150, radius: 18), SizedBox(height: 12), Skeleton(height: 150, radius: 18)])))],
              error: (_, _) => [SliverFillRemaining(child: ErrorState(onRetry: () => ref.invalidate(wantedFeedProvider(q))))],
              data: (f) => f.items.isEmpty && !f.more
                  ? [
                      SliverFillRemaining(
                        hasScrollBody: false,
                        child: EmptyState(
                          icon: Icons.campaign_outlined,
                          title: _words.trim().isEmpty ? 'Nobody is asking right now' : 'Nobody is asking for that',
                          message: 'Need something yourself? Ask, and people who have it will chat you.',
                        ),
                      ),
                    ]
                  : [
                      SliverPadding(
                        padding: PSpace.page,
                        sliver: SliverGrid.builder(
                          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: cols, mainAxisExtent: wantedCardHeight(context), mainAxisSpacing: 12, crossAxisSpacing: 12),
                          itemCount: f.items.length,
                          itemBuilder: (_, i) => Enter(id: 'wantedlist:${f.items[i].id}', index: i, child: WantedCard(f.items[i])),
                        ),
                      ),
                      FeedEnd(f, onRetry: () => ref.read(wantedFeedProvider(q).notifier).more(again: true)),
                    ],
            ),
          ]),
        ),
      ),
    );
  }
}

/// One thing someone needs. Others can say they have it; the person who asked can close it.
class WantedPage extends ConsumerWidget {
  const WantedPage({super.key, required this.id});
  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) => ref.watch(wantedByIdProvider(id)).orTapped(id).when(
        loading: () => Scaffold(appBar: PlazaBar(), body: const PlazaLoader()),
        error: (_, _) => Scaffold(appBar: PlazaBar(), body: ErrorState(onRetry: () => ref.invalidate(wantedByIdProvider(id)))),
        data: (w) => w == null
            ? Scaffold(
                appBar: PlazaBar(),
                body: EmptyState(icon: Icons.campaign_outlined, title: 'No longer needed', message: 'They found it, or the post ended.', action: 'See what others want', onAction: () => context.pushReplacement('/wanted')),
              )
            : _page(context, ref, w),
      );

  Future<void> _close(BuildContext context, WidgetRef ref) async {
    final say = ScaffoldMessenger.of(context);
    try {
      await ref.read(supabaseProvider).rpc('close_wanted', params: {'p_id': id});
      say.showSnackBar(const SnackBar(content: Text('Closed. People can’t see it any more.')));
      ref.invalidate(wantedByIdProvider(id));
      ref.invalidate(wantedFeedProvider);
      ref.invalidate(myWantedProvider);
    } catch (_) {
      say.showSnackBar(const SnackBar(content: Text('That didn’t work. Check your connection and try again.')));
    }
  }

  Widget _page(BuildContext context, WidgetRef ref, Wanted w) {
    final mine = w.userId == ref.watch(currentUserIdProvider);
    final Widget? bar = mine
        ? switch (w.state) {
            'live' => OutlinedButton(onPressed: () => _close(context, ref), child: const Text('I found it. Close this')),
            'closed' => FilledButton(onPressed: () => context.push(w.again), child: const Text('Ask again')),
            _ => null,
          }
        : !w.live
        ? null
        : Row(children: [
            if (w.chat != null && w.answered) ...[
              Expanded(child: OutlinedButton(onPressed: () => context.push('/chats/${w.chat}'), child: const FittedBox(child: Text('Open the chat')))),
              const SizedBox(width: 12),
            ],
            Expanded(
              child: FilledButton.icon(
                icon: const Icon(Icons.check_rounded),
                onPressed: () => ref.read(currentUserIdProvider) == null ? showSignInPrompt(context, 'Sign in to chat ${w.name.split(' ').first}') : showIHaveThis(context, w),
                label: FittedBox(child: Text(w.answered ? 'I have another' : 'I have this')),
              ),
            ),
          ]);
    return Theme(
      data: postTheme(Theme.of(context), PostKind.wanted),
      child: Builder(
        builder: (context) => Scaffold(
          appBar: PlazaBar(
            backgroundColor: PostKind.wanted.pop,
            foregroundColor: PColors.ink,
            actions: [ReportButton(kind: 'wanted', id: w.id, ownerId: w.userId)],
          ),
          bottomNavigationBar: bar == null ? null : SafeArea(child: Center(heightFactor: 1, child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 640), child: Padding(padding: const EdgeInsets.fromLTRB(20, 8, 20, 12), child: SizedBox(width: double.infinity, child: bar))))),
          body: ListView(padding: const EdgeInsets.only(bottom: 32), children: [
            ColoredBox(
              color: PostKind.wanted.pop,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 6, 20, 30),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 420),
                    child: SizedBox(width: double.infinity, child: FittedBox(child: Padding(padding: const EdgeInsets.all(6), child: Swing(degrees: 3, child: WantedPoster(what: w.what, price: w.maxPrice == null ? '' : groupThousands('${w.maxPrice}'), place: w.area))))),
                  ),
                ),
              ),
            ),
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 640),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    if (w.state == 'down') const _Note('Our team took this down. Contact support if you think that’s wrong.'),
                    if (w.state == 'closed') const _Note('This is closed. People can’t see it any more.'),
                    Semantics(header: true, child: Text(w.what, style: context.text.headlineMedium)),
                    const SizedBox(height: 4),
                    Text([w.price, if (w.area.isNotEmpty) w.area].join(' · '), style: context.text.titleMedium?.copyWith(color: context.plaza.accentText)),
                    if (w.note.isNotEmpty) ...[const SizedBox(height: 14), Text(w.note, style: context.text.bodyLarge)],
                    const SizedBox(height: 14),
                    Text(
                      [
                        w.answers == 0 ? 'No answers yet' : w.answers == 1 ? '1 person has it' : '${w.answers} people have it',
                        if (w.live) w.daysLeft <= 1 ? 'last day' : '${w.daysLeft} days left',
                      ].join(' · '),
                      style: context.text.bodySmall,
                    ),
                    const SizedBox(height: 18),
                    if (!mine)
                      Card(
                        child: ListTile(
                          onTap: () => context.push('/people/${w.userId}'),
                          leading: Avatar(url: w.photo, initials: w.name.isEmpty ? '·' : w.name[0].toUpperCase()),
                          title: Row(children: [
                            Flexible(child: Text(w.name, style: context.text.titleMedium, overflow: TextOverflow.ellipsis)),
                            if (w.verified) Padding(padding: const EdgeInsets.only(left: 4), child: Icon(Icons.verified_rounded, size: 16, color: context.plaza.verified)),
                          ]),
                          subtitle: Text(askedWhen(w.createdAt)),
                          trailing: const Icon(Icons.chevron_right_rounded),
                        ),
                      )
                    else if (w.live)
                      Text('When someone has it, they’ll chat you here on Plaza. See it before you pay.', style: context.text.bodyMedium?.copyWith(color: context.plaza.muted)),
                  ]),
                ),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}

class _Note extends StatelessWidget {
  const _Note(this.text);
  final String text;
  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.only(bottom: 16),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(color: context.plaza.sunken, borderRadius: PRadius.all(14)),
        child: Text(text, style: context.text.bodyMedium),
      );
}

typedef _Mine = ({String id, String title, int price, String? photo});

/// My own posts that are up now in this section. What sounds like the request comes first.
final _haveProvider = FutureProvider.autoDispose.family<List<_Mine>, (String, String)>((ref, about) async {
  final (section, what) = about;
  final me = ref.watch(currentUserIdProvider);
  if (me == null) return const [];
  final List<_Mine> all;
  if (section == 'services') {
    final rows = await ref.watch(supabaseProvider).from('campus_services').select().eq('provider_id', me).eq('status', 'active').order('created_at', ascending: false);
    all = [for (final s in rows.map(Service.fromJson)) (id: s.id, title: s.title, price: s.price, photo: s.photos.firstOrNull)];
  } else {
    final kind = section == 'housing' ? ListingKind.housing : ListingKind.marketplace;
    all = [for (final l in await ref.watch(repoProvider).activeListingsOf(me)) if (l.kind == kind) (id: l.id, title: l.title, price: l.price, photo: l.cover)];
  }
  return nearestFirst(all, what, (p) => p.title);
});

/// "I have this": choose which of your posts, and the chat opens with it.
Future<void> showIHaveThis(BuildContext context, Wanted w) => showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      showDragHandle: true,
      useSafeArea: true,
      constraints: const BoxConstraints(maxWidth: 640),
      builder: (_) => _HaveSheet(w, GoRouter.of(context), ScaffoldMessenger.of(context)),
    );

class _HaveSheet extends ConsumerStatefulWidget {
  const _HaveSheet(this.w, this.router, this.say);
  final Wanted w;
  final GoRouter router;
  final ScaffoldMessengerState say;
  @override
  ConsumerState<_HaveSheet> createState() => _HaveSheetState();
}

class _HaveSheetState extends ConsumerState<_HaveSheet> {
  String? _busy, _problem;

  Future<void> _pick(_Mine p) async {
    if (_busy != null) return;
    setState(() => (_busy = p.id, _problem = null));
    try {
      final chat = await ref.read(supabaseProvider).rpc('answer_wanted', params: {'p_id': widget.w.id, 'p_post': p.id});
      ref.invalidate(wantedByIdProvider(widget.w.id));
      if (!mounted) return;
      Navigator.pop(context);
      unawaited(widget.router.push('/chats/$chat'));
    } catch (e) {
      final known = e is PostgrestException && (e.hint ?? '').isNotEmpty;
      if (mounted) setState(() => (_busy = null, _problem = known ? e.message : contactProblem(e, 'That didn’t work. Check your connection and try again.')));
    }
  }

  void _new() {
    Navigator.pop(context);
    unawaited(widget.router.push(switch (widget.w.section) { 'housing' => '/create/housing', 'services' => '/services/new', _ => '/create/item' }));
  }

  @override
  Widget build(BuildContext context) {
    final mine = ref.watch(_haveProvider((widget.w.section, widget.w.what)));
    final first = widget.w.name.split(' ').first;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text('Which one is it?', style: context.text.headlineSmall),
        const SizedBox(height: 4),
        Text('We’ll open a chat with $first about it.', style: context.text.bodyMedium?.copyWith(color: context.plaza.muted)),
        const SizedBox(height: 14),
        ...mine.when(
          loading: () => const [Skeleton(height: 68, radius: 14), SizedBox(height: 8), Skeleton(height: 68, radius: 14)],
          error: (_, _) => [OutlinedButton(onPressed: () => ref.invalidate(_haveProvider), child: const Text('Your posts didn’t load. Try again'))],
          data: (all) => [
            if (all.isEmpty) Text('You need a post for it first. Add one with photos, then come back here and send it to $first.', style: context.text.bodyLarge),
            for (final p in all)
              Card(
                margin: const EdgeInsets.only(bottom: 8),
                clipBehavior: Clip.antiAlias,
                child: ListTile(
                  onTap: () => _pick(p),
                  leading: SizedBox.square(dimension: 48, child: NetImage(p.photo, radius: 10)),
                  title: Text(p.title, maxLines: 1, overflow: TextOverflow.ellipsis),
                  subtitle: p.price > 0 ? Text(naira(p.price)) : null,
                  trailing: _busy == p.id ? const SizedBox.square(dimension: 22, child: CircularProgressIndicator(strokeWidth: 2.4)) : const Icon(Icons.chat_bubble_outline_rounded),
                ),
              ),
            const SizedBox(height: 8),
            if (all.isEmpty) FilledButton(onPressed: _new, child: const Text('Post it now')) else TextButton(onPressed: _new, child: const Text('It’s not here yet. Post it')),
          ],
        ),
        if (_problem != null)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Semantics(liveRegion: true, child: Text(_problem!, style: context.text.bodyMedium?.copyWith(color: context.colors.error))),
          ),
      ]),
    );
  }
}

/// What I asked for, and what I want to hear about.
class MyWantedScreen extends ConsumerWidget {
  const MyWantedScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final asked = ref.watch(myWantedProvider), alerts = ref.watch(savedSearchesProvider);
    Widget wait() => const Padding(padding: PSpace.page, child: Skeleton(height: 72, radius: 14));
    Widget failed(VoidCallback again) => Padding(padding: PSpace.page, child: OutlinedButton(onPressed: again, child: const Text('This didn’t load. Try again')));
    Widget words(String s) => Padding(padding: const EdgeInsets.fromLTRB(16, 0, 16, 12), child: Text(s, style: context.text.bodyMedium?.copyWith(color: context.plaza.muted)));
    return Scaffold(
      appBar: PlazaBar(title: Text('Looking for', style: context.text.headlineMedium)),
      body: PlazaRefresh(
        onRefresh: () async => (ref.refresh(myWantedProvider.future), ref.refresh(savedSearchesProvider.future)).wait,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: ListView(padding: const EdgeInsets.only(bottom: 40), children: [
              SectionHeader('What you asked for', action: 'Ask', onAction: () => context.push('/wanted/new')),
              ...asked.when(
                loading: () => [wait()],
                error: (_, _) => [failed(() => ref.invalidate(myWantedProvider))],
                data: (all) => all.isEmpty
                    ? [words('Can’t find something? Ask for it, and people who have it will chat you. It’s free.')]
                    : [
                        for (final w in all)
                          _MineRow(
                            icon: Icons.campaign_rounded,
                            title: w.what,
                            sub: [w.state == 'down' ? 'Taken down' : w.state == 'closed' ? 'Closed' : '${w.daysLeft} ${w.daysLeft == 1 ? 'day' : 'days'} left', w.answers == 0 ? 'no answers yet' : w.answers == 1 ? '1 person has it' : '${w.answers} people have it'].join(' · '),
                            faded: !w.live,
                            onTap: () => openWanted(context, w),
                          ),
                      ],
              ),
              const SectionHeader('Your alerts'),
              ...alerts.when(
                loading: () => [wait()],
                error: (_, _) => [failed(() => ref.invalidate(savedSearchesProvider))],
                data: (all) => all.isEmpty
                    ? [words('Search for something, then tap “Tell me when one is posted”. We’ll alert you, once a day at most.')]
                    : [
                        for (final s in all)
                          _MineRow(
                            icon: Icons.notifications_active_rounded,
                            title: s.title,
                            sub: s.about,
                            badge: s.fresh == 0 ? null : '${s.fresh} new',
                            onTap: () => context.push('/alerts/${s.id}'),
                            onRemove: () async {
                              final say = ScaffoldMessenger.of(context);
                              try {
                                await ref.read(savedSearchesProvider.notifier).remove(s.id);
                                say.showSnackBar(const SnackBar(content: Text('Alert removed')));
                              } catch (_) {
                                say.showSnackBar(const SnackBar(content: Text('That didn’t work. Check your connection and try again.')));
                              }
                            },
                          ),
                      ],
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

class _MineRow extends StatelessWidget {
  const _MineRow({required this.icon, required this.title, required this.sub, required this.onTap, this.badge, this.onRemove, this.faded = false});
  final IconData icon;
  final String title, sub;
  final String? badge;
  final bool faded;
  final VoidCallback onTap;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
        child: Card(
          clipBehavior: Clip.antiAlias,
          margin: EdgeInsets.zero,
          child: ListTile(
            onTap: onTap,
            contentPadding: const EdgeInsets.only(left: 14, right: 6),
            leading: Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(color: faded ? context.plaza.sunken : PostKind.wanted.pop, borderRadius: PRadius.all(12)),
              child: Icon(icon, size: 21, color: faded ? context.plaza.muted : PostKind.wanted.deep),
            ),
            title: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: context.text.titleMedium),
            subtitle: Text(sub, maxLines: 2, overflow: TextOverflow.ellipsis),
            trailing: Row(mainAxisSize: MainAxisSize.min, children: [
              if (badge != null) Tag(badge!, tone: BadgeTone.accent),
              if (onRemove != null) IconButton(tooltip: 'Remove alert', icon: const Icon(Icons.close_rounded, size: 20), onPressed: onRemove) else const Padding(padding: EdgeInsets.only(right: 8), child: Icon(Icons.chevron_right_rounded)),
            ]),
          ),
        ),
      );
}

/// What a saved search finds now. An alert opens this when there is more than one.
class AlertScreen extends ConsumerStatefulWidget {
  const AlertScreen({super.key, required this.id});
  final String id;
  @override
  ConsumerState<AlertScreen> createState() => _AlertScreenState();
}

class _AlertScreenState extends ConsumerState<AlertScreen> {
  bool _told = false;

  @override
  Widget build(BuildContext context) => ref.watch(savedSearchesProvider).when(
        loading: () => Scaffold(appBar: PlazaBar(), body: const PlazaLoader()),
        error: (_, _) => Scaffold(appBar: PlazaBar(), body: ErrorState(onRetry: () => ref.invalidate(savedSearchesProvider))),
        data: (all) {
          final s = all.where((x) => x.id == widget.id).firstOrNull;
          if (s == null) return Scaffold(appBar: PlazaBar(), body: EmptyState(icon: Icons.notifications_off_outlined, title: 'You removed this alert', action: 'Your alerts', onAction: () => context.pushReplacement('/wanted/mine')));
          if (!_told && s.fresh > 0) {
            _told = true;
            WidgetsBinding.instance.addPostFrameCallback((_) {
              // Made before these were posted, so the list is asked again
              ref.invalidate(marketFeedProvider);
              ref.invalidate(housingFeedProvider);
              unawaited(ref.read(savedSearchesProvider.notifier).seen(s.id).catchError((_) {}));
            });
          }
          // Results are for the campus being looked at, so an alert from another one says so
          final elsewhere = s.campus != ref.watch(campusProvider.select((c) => c.id));
          return Scaffold(
            appBar: PlazaBar(
              title: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                Text(s.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: context.text.titleLarge),
                Text(s.about, maxLines: 1, overflow: TextOverflow.ellipsis, style: context.text.bodySmall),
              ]),
            ),
            body: elsewhere
                ? const EmptyState(icon: Icons.school_outlined, title: 'This alert is for another campus', message: 'Change campus on Home to see what it finds.')
                : CustomScrollView(slivers: [const SliverToBoxAdapter(child: SizedBox(height: 8)), ..._found(context, s)]),
          );
        },
      );

  List<Widget> _found(BuildContext context, SavedSearch s) {
    if (s.section == 'services') {
      final feed = ref.watch(servicesProvider((category: s.category, text: '${s.words} ${s.filter.area}'.trim())));
      return _grid(feed, () => ref.invalidate(servicesProvider), (items) => SliverList.builder(
            itemCount: items.length,
            itemBuilder: (_, i) => _MineRow(icon: Icons.handyman_rounded, title: items[i].title, sub: 'From ${naira(items[i].price)} · ${items[i].ownerName}', onTap: () => openPost(context, '/services/${items[i].id}', items[i].id, items[i])),
          ));
    }
    if (s.section == 'housing') {
      final q = (category: s.category, verifiedOnly: false, takeover: false, query: s.words, filter: s.filter);
      return _grid(ref.watch(housingFeedProvider(q)), () => ref.invalidate(housingFeedProvider(q)), (items) => ListingGrid(items: items));
    }
    final q = (category: s.category, query: s.words, filter: s.filter);
    return _grid(ref.watch(marketFeedProvider(q)), () => ref.invalidate(marketFeedProvider(q)), (items) => ListingGrid(items: items));
  }

  List<Widget> _grid<T>(AsyncValue<Feed<T>> feed, VoidCallback again, Widget Function(List<T>) show) => feed.when(
        loading: () => [const ListingGrid(items: [], loading: true)],
        error: (_, _) => [SliverFillRemaining(child: ErrorState(onRetry: again))],
        data: (f) => f.items.isEmpty
            ? [const SliverFillRemaining(hasScrollBody: false, child: EmptyState(icon: Icons.hourglass_empty_rounded, title: 'Nothing yet', message: 'We’ll tell you when one is posted.'))]
            : [show(f.items)],
      );
}
