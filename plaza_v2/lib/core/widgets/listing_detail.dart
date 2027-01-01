import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../front.dart';
import '../data/models/models.dart';
import '../providers.dart';
import '../theme/theme.dart';
import '../theme/tokens.dart';
import 'listing_card.dart';
import 'person_menu.dart';
import 'report.dart';
import 'ui.dart';
import 'sign_in_prompt.dart';
import '../config/env.dart';
import '../utils/format.dart';
import '../utils/share.dart';
import '../video/tour.dart';
import '../../features/payments/boost.dart' deferred as boost;
import '../../features/shop/status_picture.dart' deferred as status;
import '../../features/shop/whatsapp.dart';
import '../motion/motion.dart';
import '../motion/moves.dart';
import '../motion/celebrate.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException;

typedef Fact = (IconData icon, String label, String value);

class ListingDetail extends ConsumerStatefulWidget {
  const ListingDetail({
    super.key,
    required this.listing,
    required this.headline,
    this.tags = const [],
    this.facts = const [],
    this.chips = const [],
    this.chipsTitle,
    this.extraTitle,
    this.extraBody,
    this.primaryAction,
    this.onChanged,
    this.map,
    this.banner,
  });

  final Listing listing;
  final String headline;
  final List<Widget> tags;
  final List<Fact> facts;
  final List<String> chips;
  final String? chipsTitle, extraTitle, extraBody, primaryAction;

  /// Called after the owner changes the post, so the page can reload it.
  final VoidCallback? onChanged;
  final ({Widget widget, String caption})? map;

  /// Something bigger this post is part of, right under the title.
  final Widget? banner;

  @override
  ConsumerState<ListingDetail> createState() => _ListingDetailState();
}

class _ListingDetailState extends ConsumerState<ListingDetail> {
  int _page = 0;
  bool _opening = false;

  Future<void> _message() async {
    if (ref.read(currentUserIdProvider) == null) return showSignInPrompt(context, 'Sign in to message the seller');
    setState(() => _opening = true);
    try {
      final c = await ref.read(repoProvider).openConversation(listing: widget.listing);
      if (mounted) context.push('/chats/${c.id}');
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(contactProblem(e, "Couldn't start the chat. Check your connection and try again."))));
    } finally {
      if (mounted) setState(() => _opening = false);
    }
  }

  void _edit() => context.push('/${widget.listing.kind == ListingKind.housing ? 'housing' : 'market'}/${widget.listing.id}/edit');

  Future<void> _setStatus(String status, String done) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      await ref.read(repoProvider).updateListing(widget.listing.kind, widget.listing.id, {'status': status});
      if (mounted) {
        widget.onChanged?.call();
        if (status == 'sold') celebrate(context, 'Sold!');
        if (status == 'rented') celebrate(context, 'Rented!');
      }
      messenger.showSnackBar(SnackBar(content: Text(done)));
    } catch (_) {
      messenger.showSnackBar(const SnackBar(content: Text("Couldn't change your post. Check your connection and try again.")));
    }
  }

  /// A room that was passed on goes back up only if its landlord has agreed, so the server decides.
  Future<void> _passOnAgain() async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      await ref.read(supabaseProvider).rpc('set_takeover', params: {'p_id': widget.listing.id, 'p_up': true});
      if (mounted) widget.onChanged?.call();
      messenger.showSnackBar(const SnackBar(content: Text("It's live again")));
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(e is PostgrestException && (e.hint ?? '').isNotEmpty ? e.message : "Couldn't change your post. Check your connection and try again.")));
    }
  }

  void _manage() {
    final l = widget.listing;
    final home = l.kind == ListingKind.housing, passOn = l is HousingListing && l.isTakeover;
    showModalBottomSheet<void>(
      context: context,
      builder: (c) {
        Widget row(IconData icon, String title, String sub, VoidCallback run) => ListTile(
              leading: Icon(icon),
              title: Text(title),
              subtitle: Text(sub),
              onTap: () {
                Navigator.pop(c);
                run();
              },
            );
        return SafeArea(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            row(Icons.edit_outlined, 'Edit', 'Photos, price and details', _edit),
            if (l.status == 'active') ...[
              row(Icons.check_circle_outline_rounded, passOn ? 'Someone took it' : home ? 'Mark as rented' : 'Mark as sold', 'People can no longer message you about it',
                  () => _setStatus(home ? 'rented' : 'sold', home ? 'Marked as rented' : 'Marked as sold')),
              row(Icons.visibility_off_outlined, 'Take down', 'Hide it. You can put it back any time', () => _setStatus('archived', 'Taken down')),
            ] else
              row(Icons.visibility_outlined, 'Put it back up', 'People can see it and message you again', () => passOn ? _passOnAgain() : _setStatus('active', "It's live again")),
          ]),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = widget.listing;
    final isOwner = ref.watch(currentUserIdProvider) == l.ownerId;
    void report() => showReportSheet(context, ref, kind: l.kind == ListingKind.housing ? 'housing' : 'market', id: l.id);
    onFrontAsk(context, ref, 'message', _message);
    onFrontAsk(context, ref, 'report', report);
    final ownerAsync = ref.watch(profileProvider(l.ownerId));
    final owner = ownerAsync.value;
    final onWhatsApp = !isOwner && (ref.watch(shopProvider(l.ownerId)).value?.whatsapp ?? false);
    final photos = l.photos.isEmpty ? <String?>[null] : l.photos;
    final wide = MediaQuery.sizeOf(context).width > 900;

    final gallery = AspectRatio(
      aspectRatio: wide ? 4 / 3 : 1,
      child: Stack(children: [
        PageView.builder(
          allowImplicitScrolling: true, // the next photo is ready before the swipe
          itemCount: photos.length,
          onPageChanged: (i) => setState(() => _page = i),
          itemBuilder: (_, i) => GestureDetector(
            onTap: photos[i] == null ? null : () => openPhotos(context, l.photos, i),
            child: i == 0 ? FlyTo(id: l.id, url: photos[0], enabled: _page == 0, child: NetImage(photos[0])) : NetImage(photos[i]),
          ),
        ),
        if (isOurVideo(l.videoUrl))
          Positioned(
            left: 14,
            bottom: photos.length > 1 ? 32 : 14,
            child: FilledButton.icon(
              style: FilledButton.styleFrom(backgroundColor: Colors.white, foregroundColor: PColors.ink, minimumSize: const Size(0, 44), padding: const EdgeInsets.fromLTRB(12, 0, 16, 0)),
              onPressed: () => openTour(context, l.videoUrl!, l.title),
              icon: const Icon(Icons.play_circle_fill_rounded, size: 24),
              label: const Text('Watch video'),
            ),
          ),
        if (photos.length > 1)
          Positioned(
            bottom: 14,
            left: 0,
            right: 0,
            child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              for (var i = 0; i < photos.length; i++)
                AnimatedContainer(
                  duration: PMotion.fast,
                  margin: const EdgeInsets.symmetric(horizontal: 3),
                  width: i == _page ? 18 : 6,
                  height: 6,
                  decoration: BoxDecoration(color: Colors.white.withValues(alpha: i == _page ? 1 : .6), borderRadius: PRadius.all(3)),
                ),
            ]),
          ),
      ]),
    );

    final parts = <Widget>[
      Wrap(spacing: 6, runSpacing: 6, children: widget.tags),
      const SizedBox(height: 14),
      Text(widget.headline, style: context.text.headlineLarge),
      const SizedBox(height: 6),
      Text(l.title, style: context.text.titleLarge?.copyWith(fontWeight: FontWeight.w600)),
      if (widget.banner != null) Padding(padding: const EdgeInsets.only(top: 16), child: widget.banner),
      const SizedBox(height: 20),
      if (widget.facts.isNotEmpty)
        Card(
          child: Column(children: [
            for (var i = 0; i < widget.facts.length; i++) ...[
              if (i > 0) const Divider(indent: 52),
              ListTile(
                leading: Icon(widget.facts[i].$1, color: context.plaza.accentText),
                title: Text(widget.facts[i].$2, style: context.text.bodySmall),
                subtitle: Text(widget.facts[i].$3, style: context.text.titleMedium),
              ),
            ],
          ]),
        ),
      if (isOurVideo(l.videoUrl)) ...[
        const SizedBox(height: 24),
        Text(l.kind == ListingKind.housing ? 'Video walkthrough' : 'Video', style: context.text.headlineSmall),
        const SizedBox(height: 10),
        TourCard(url: l.videoUrl!, title: l.title),
      ],
      if ((l.description ?? '').isNotEmpty) ...[
        const SizedBox(height: 24),
        Text('About', style: context.text.headlineSmall),
        const SizedBox(height: 8),
        Text(l.description!, style: context.text.bodyLarge),
      ],
      if (widget.map != null) ...[
        const SizedBox(height: 24),
        Row(children: [
          Expanded(child: Text('Location', style: context.text.headlineSmall)),
          Tag(widget.map!.caption, icon: Icons.directions_walk_rounded),
        ]),
        const SizedBox(height: 10),
        ClipRRect(borderRadius: PRadius.all(PRadius.lg), child: SizedBox(height: 180, child: widget.map!.widget)),
      ],
      if (widget.chips.isNotEmpty) ...[
        const SizedBox(height: 24),
        Text(widget.chipsTitle ?? '', style: context.text.headlineSmall),
        const SizedBox(height: 10),
        Wrap(spacing: 8, runSpacing: 8, children: [for (final c in widget.chips) Tag(c, icon: Icons.check_rounded)]),
      ],
      if (widget.extraBody != null) ...[
        const SizedBox(height: 24),
        Text(widget.extraTitle ?? '', style: context.text.headlineSmall),
        const SizedBox(height: 8),
        Text(widget.extraBody!, style: context.text.bodyLarge),
      ],
      if (isOwner && l.status == 'active') ...[
        const SizedBox(height: 24),
        StatusTile(
          title: 'Put it on your WhatsApp Status',
          sub: 'A picture with the price and your link, ready to post',
          onTap: () async {
            await status.loadLibrary();
            if (context.mounted) await status.openStatusPicture(context, l);
          },
        ),
      ],
      const SizedBox(height: 24),
      Text(l.kind == ListingKind.housing ? 'Listed by' : 'Seller', style: context.text.headlineSmall),
      const SizedBox(height: 10),
      Card(
        clipBehavior: Clip.antiAlias,
        child: ListTile(
          onTap: owner == null ? null : () => context.push('/people/${owner.id}'),
          trailing: owner == null ? null : Icon(Icons.chevron_right_rounded, color: context.plaza.muted),
          contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
          leading: Avatar(url: owner?.avatarUrl, initials: owner?.initials ?? '·', size: 44),
          title: Row(children: [
            Flexible(child: Text(owner?.displayName ?? (ownerAsync.isLoading ? 'Loading…' : 'Plaza member'), style: context.text.titleMedium, overflow: TextOverflow.ellipsis)),
            if (owner?.isVerified ?? false) ...[
              const SizedBox(width: 6),
              Icon(Icons.verified_rounded, size: 16, color: context.plaza.verified),
            ],
          ]),
          subtitle: Text(
            owner == null ? '' : 'On Plaza since ${owner.createdAt.year}${owner.department != null ? ' · ${owner.department}' : ''}',
            style: context.text.bodySmall,
          ),
        ),
      ),
      const SizedBox(height: 16),
      Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(color: context.plaza.accentSoft, borderRadius: PRadius.all(PRadius.md)),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(Icons.shield_outlined, size: 20, color: context.plaza.accentText),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              l.kind == ListingKind.housing
                  ? l is HousingListing && l.isTakeover
                      ? 'See the room and meet the landlord before you pay. Get it in writing that the room is yours until the rent ends.'
                      : 'Inspect the property in person before paying anything.'
                  : 'Meet in a public place on campus and check the item before paying.',
              style: context.text.bodyMedium?.copyWith(color: context.plaza.accentText),
            ),
          ),
        ]),
      ),
      if (!isOwner)
        Center(
          child: Padding(
            padding: const EdgeInsets.only(top: 8),
            child: TextButton.icon(
              style: TextButton.styleFrom(foregroundColor: context.plaza.muted),
              onPressed: report,
              icon: const Icon(Icons.outlined_flag_rounded, size: 20),
              label: const Text('Report this post'),
            ),
          ),
        ),
      const SizedBox(height: 120),
    ];
    // The first screenful comes in one after the other; what's further down just stands there
    final body = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      for (final (i, w) in parts.indexed) i < 8 && w is! SizedBox ? Enter(index: i, rise: 26, fade: false, child: w) : w,
    ]);

    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: PlazaBar(
        backgroundColor: Colors.transparent,
        leading: Padding(
          padding: const EdgeInsets.all(8),
          child: CircleAvatar(
            backgroundColor: Colors.white.withValues(alpha: .92),
            child: IconButton(
              tooltip: 'Back',
              icon: const Icon(Icons.arrow_back_rounded, color: PColors.ink, size: 20),
              onPressed: () => context.canPop() ? context.pop() : context.go('/'),
            ),
          ),
        ),
        actions: [
          CircleAvatar(
            backgroundColor: Colors.white.withValues(alpha: .92),
            child: Builder(
              builder: (bctx) => IconButton(
                tooltip: 'Share',
                icon: const Icon(Icons.ios_share_rounded, color: PColors.ink, size: 20),
                onPressed: () => sharePlaza(bctx,
                    path: '/${l.kind == ListingKind.housing ? 'housing' : 'market'}/${l.id}',
                    text: '${l.title} · ${naira(l.price)} on Plaza'),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Padding(padding: const EdgeInsets.only(right: 12), child: SaveButton(l)),
        ],
      ),
      body: wide
          ? Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1200),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(24, 88, 24, 0),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Expanded(flex: 6, child: ClipRRect(borderRadius: PRadius.all(PRadius.xl), child: gallery)),
                    const SizedBox(width: 32),
                    Expanded(flex: 5, child: SingleChildScrollView(child: body)),
                  ]),
                ),
              ),
            )
          : ListView(padding: EdgeInsets.zero, children: [
              Drift(child: gallery),
              Padding(padding: const EdgeInsets.fromLTRB(20, 20, 20, 0), child: body),
            ]),
      bottomNavigationBar: _BottomBar(
        child: isOwner
            ? l.status == 'delisted' || l.status == 'rejected'
                ? Text('Our team took this post down. Contact support if you think that\'s wrong.', textAlign: TextAlign.center, style: context.text.bodyMedium)
                : l is HousingListing && l.isTakeover && l.status == 'pending_approval'
                ? FilledButton(onPressed: () => context.push('/takeover/${l.id}'), child: const Text('See your landlord’s answer'))
                : Row(children: [
                Expanded(child: OutlinedButton(onPressed: _manage, child: const Text('Manage'))),
                const SizedBox(width: 10),
                if (Env.lite || l.status != 'active')
                  Expanded(child: FilledButton.icon(onPressed: _edit, icon: const Icon(Icons.edit_outlined, size: 20), label: const Text('Edit')))
                else
                Expanded(
                  child: FilledButton.icon(
                    onPressed: () async {
                      await boost.loadLibrary();
                      if (!context.mounted) return;
                      final ok = await boost.showBoostSheet(context, section: l.kind == ListingKind.housing ? 'housing' : 'market', id: l.id, title: l.title);
                      if (ok) {
                        ref.invalidate(myListingsProvider);
                        widget.onChanged?.call();
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Your boost is on. It's at the top now.")));
                        }
                      }
                    },
                    icon: const Icon(Icons.bolt_rounded, size: 20),
                    label: Text(l.isFeatured ? 'Extend boost' : 'Boost'),
                  ),
                ),
              ])
            : widget.primaryAction == null
                ? Text('No longer available', textAlign: TextAlign.center, style: context.text.titleMedium)
                : Row(children: [
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: _opening ? null : _message,
                        icon: const Icon(Icons.chat_bubble_outline_rounded, size: 20),
                        label: Text(onWhatsApp ? 'Message' : widget.primaryAction!),
                      ),
                    ),
                    if (onWhatsApp) ...[
                      const SizedBox(width: 10),
                      Expanded(child: WhatsAppButton(owner: l.ownerId, name: owner?.displayName, listing: l)),
                    ],
                  ]),
      ),
    );
  }
}

class _BottomBar extends StatelessWidget {
  const _BottomBar({required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: BoxDecoration(
          color: context.colors.surface,
          border: Border(top: BorderSide(color: context.plaza.line)),
        ),
        child: SafeArea(
          top: false,
          child: Padding(padding: const EdgeInsets.fromLTRB(20, 12, 20, 12), child: SizedBox(width: double.infinity, child: child)),
        ),
      );
}

class DetailLoading extends StatelessWidget {
  const DetailLoading({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: PlazaBar(),
        body: ListView(padding: const EdgeInsets.all(20), children: const [
          AspectRatio(aspectRatio: 1, child: Skeleton(radius: PRadius.xl)),
          SizedBox(height: 20),
          Skeleton(width: 180, height: 28),
          SizedBox(height: 10),
          Skeleton(width: 240),
          SizedBox(height: 24),
          Skeleton(height: 120, radius: PRadius.lg),
        ]),
      );
}
