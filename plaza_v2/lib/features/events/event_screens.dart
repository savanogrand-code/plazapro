import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/motion/motion.dart';
import '../../core/motion/moves.dart';
import '../../core/campus.dart';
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
import '../../core/widgets/report.dart';
import '../../core/widgets/ui.dart';
import '../create/post_form.dart';
import '../create/post_signs.dart';
import '../create/post_style.dart';
import '../payments/boost.dart';
import '../payments/checkout_sheet.dart';
import 'event_feed.dart';
import 'event_money.dart';
import '../../core/utils/share.dart';
import '../../core/motion/celebrate.dart';
import '../../core/motion/plaza_line.dart';

final eventByIdProvider = FutureProvider.family<CampusEvent?, String>((ref, id) => ref.watch(socialRepoProvider).eventById(id));
final myTicketsProvider = FutureProvider<List<EventTicket>>((ref) {
  ref.watch(currentUserIdProvider);
  return ref.watch(socialRepoProvider).myTickets();
});

/// Pays the posting fee for an event that is saved but not live.
Future<bool> payForEvent(BuildContext context, String id, String title, int fee) async =>
    (await showCheckout(context, title: 'Post your event', subtitle: title, amount: fee, purpose: 'posting_fee', metadata: {'section': 'events', 'post_id': id}))?.ok ?? false;

String _priceLabel(CampusEvent e) => e.isFree ? 'Free' : 'From ${naira(e.regularPrice)}';

class _DateBlock extends StatelessWidget {
  const _DateBlock(this.d);
  final DateTime d;
  @override
  Widget build(BuildContext context) => Container(
        width: 52,
        padding: const EdgeInsets.symmetric(vertical: 6),
        decoration: BoxDecoration(color: context.colors.surface, borderRadius: PRadius.all(PRadius.md)),
        child: Column(children: [
          Text(DateFormat('MMM').format(d).toUpperCase(),
              style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: context.plaza.accentText, letterSpacing: .8)),
          Text('${d.day}', style: context.text.headlineSmall?.copyWith(height: 1.1)),
        ]),
      );
}

class EventsScreen extends ConsumerStatefulWidget {
  const EventsScreen({super.key});
  @override
  ConsumerState<EventsScreen> createState() => _EventsState();
}

class _EventsState extends ConsumerState<EventsScreen> {
  String? _cat;

  @override
  Widget build(BuildContext context) {
    final feed = ref.watch(eventFeedProvider(_cat));
    return Scaffold(
      appBar: PlazaBar(
        title: Text('Events', style: context.text.headlineMedium),
        actions: [
          TextButton.icon(onPressed: () => context.push('/tickets'), icon: const Icon(Icons.confirmation_number_outlined), label: const Text('My tickets')),
          IconButton(tooltip: 'My events', onPressed: () => context.push('/events/mine'), icon: const Icon(Icons.edit_calendar_outlined)),
          const SizedBox(width: 8),
        ],
      ),
      body: PlazaRefresh(
        onRefresh: () => ref.refresh(eventFeedProvider(_cat).future),
        child: MoreOnScroll(onMore: () => ref.read(eventFeedProvider(_cat).notifier).more(), child: CustomScrollView(slivers: [
          SliverToBoxAdapter(child: PillRow(options: eventCategories, selected: _cat, onSelect: (v) => setState(() => _cat = v))),
          const SliverToBoxAdapter(child: SizedBox(height: 16)),
          ...feed.when(
            loading: () => [
              SliverList.separated(
                itemCount: 3,
                separatorBuilder: (_, _) => const SizedBox(height: 16),
                itemBuilder: (_, _) => const Padding(padding: PSpace.page, child: Skeleton(height: 240, radius: PRadius.xl)),
              ),
            ],
            error: (_, _) => [SliverFillRemaining(child: ErrorState(onRetry: () => ref.invalidate(eventFeedProvider(_cat))))],
            data: (f) => f.items.isEmpty && !f.more
                ? [
                    SliverFillRemaining(
                      hasScrollBody: false,
                      child: EmptyState(
                        icon: Icons.event_outlined,
                        title: 'No upcoming events',
                        message: 'Hosting something? Put it on Plaza.',
                        action: 'Post an event',
                        onAction: () => context.push('/events/new'),
                      ),
                    ),
                  ]
                : [
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(20, 0, 20, 0),
                      sliver: SliverList.separated(
                        itemCount: f.items.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 20),
                        itemBuilder: (_, i) => _EventCard(f.items[i]),
                      ),
                    ),
                    FeedEnd(f, onRetry: () => ref.read(eventFeedProvider(_cat).notifier).more(again: true)),
                  ],
          ),
        ])),
      ),
    );
  }
}

class _EventCard extends StatelessWidget {
  const _EventCard(this.e);
  final CampusEvent e;
  @override
  Widget build(BuildContext context) => InkWell(
        borderRadius: PRadius.all(PRadius.xl),
        onTap: () => openPost(context, '/events/${e.id}', e.id, e),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          AspectRatio(
            aspectRatio: 16 / 9,
            child: Stack(fit: StackFit.expand, children: [
              NetImage(e.bannerUrl, radius: PRadius.xl, icon: Icons.celebration_outlined),
              Positioned(left: 12, top: 12, child: _DateBlock(e.eventDate)),
              if (e.boosted) const Positioned(left: 12, bottom: 12, child: Tag('Featured', tone: BadgeTone.accent, icon: Icons.bolt_rounded)),
              Positioned(
                right: 12,
                top: 12,
                child: Tag(e.soldOut ? 'Full' : _priceLabel(e), tone: e.soldOut ? BadgeTone.dark : (e.isFree ? BadgeTone.verified : BadgeTone.accent)),
              ),
            ]),
          ),
          const SizedBox(height: 12),
          Text(e.title, style: context.text.titleLarge, maxLines: 2, overflow: TextOverflow.ellipsis),
          const SizedBox(height: 4),
          Row(children: [
            Icon(Icons.schedule_rounded, size: 14, color: context.plaza.muted),
            const SizedBox(width: 4),
            Flexible(child: Text('${DateFormat('EEE d MMM').format(e.eventDate.toLocal())}${e.timeString != null ? ' · ${e.timeString}' : ''}', maxLines: 1, overflow: TextOverflow.ellipsis, style: context.text.bodySmall)),
            const SizedBox(width: 12),
            Icon(Icons.place_outlined, size: 14, color: context.plaza.muted),
            const SizedBox(width: 4),
            Flexible(child: Text(e.venue, style: context.text.bodySmall, maxLines: 1, overflow: TextOverflow.ellipsis)),
          ]),
        ]),
      );
}

class EventDetailScreen extends ConsumerStatefulWidget {
  const EventDetailScreen({super.key, required this.id});
  final String id;
  @override
  ConsumerState<EventDetailScreen> createState() => _EventDetailState();
}

class _EventDetailState extends ConsumerState<EventDetailScreen> {
  bool _busy = false;

  Future<void> _rsvp(CampusEvent e) async {
    if (ref.read(currentUserIdProvider) == null) return context.go('/welcome');
    setState(() => _busy = true);
    try {
      final me = ref.read(myProfileProvider).value;
      final t = await ref.read(socialRepoProvider).rsvpFree(e.id, me?.displayName ?? 'Guest');
      ref.invalidate(myTicketsProvider);
      ref.invalidate(eventByIdProvider(e.id));
      if (mounted) context.push('/tickets/${t.id}');
    } on PostgrestException catch (err) {
      final msg = err.code == 'PGRST202' || err.message.contains('claim_free_event_ticket')
          ? 'Free RSVP isn\'t switched on yet on the server.'
          : err.message;
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Couldn't RSVP. Try again.")));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _buy(CampusEvent e) async {
    if (ref.read(currentUserIdProvider) == null) return context.go('/welcome');
    var tier = 'regular';
    if (e.vipPrice > 0) {
      final picked = await showModalBottomSheet<String>(
        context: context,
        builder: (c) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Choose a pass', style: c.text.headlineSmall),
              const SizedBox(height: 12),
              for (final (id, label, price) in [('regular', 'Regular', e.regularPrice), ('vip', 'VIP', e.vipPrice)])
                Card(
                  margin: const EdgeInsets.only(bottom: 10),
                  child: ListTile(
                    title: Text(label, style: c.text.titleMedium),
                    trailing: Text(naira(price), style: c.text.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
                    onTap: () => Navigator.pop(c, id),
                  ),
                ),
            ]),
          ),
        ),
      );
      if (picked == null) return;
      tier = picked;
    }
    if (!mounted) return;
    final me = ref.read(myProfileProvider).value;
    final r = await showCheckout(
      context,
      title: '${tier == 'vip' ? 'VIP' : 'Regular'} pass',
      subtitle: '${e.title} · ${e.venue}',
      amount: tier == 'vip' ? e.vipPrice : e.regularPrice,
      purpose: 'event_ticket',
      metadata: {'event_id': e.id, 'ticket_type': tier, 'user_name': me?.displayName ?? 'Guest'},
    );
    if (r == null || !r.ok) return;
    ref.invalidate(myTicketsProvider);
    ref.invalidate(eventByIdProvider(e.id));
    final id = r.ticket?['id'] as String?;
    if (mounted && id != null) context.push('/tickets/$id');
  }

  @override
  Widget build(BuildContext context) {
    return ref.watch(eventByIdProvider(widget.id)).orTapped(widget.id).when(
          loading: () => Scaffold(appBar: PlazaBar(), body: const PlazaLoader()),
          error: (_, _) => Scaffold(appBar: PlazaBar(), body: ErrorState(onRetry: () => ref.invalidate(eventByIdProvider(widget.id)))),
          data: (e) {
            if (e == null) return Scaffold(appBar: PlazaBar(), body: const EmptyState(icon: Icons.event_busy_outlined, title: 'Event not found'));
            final ticket = ref.watch(myTicketsProvider).value?.where((t) => t.eventId == e.id).firstOrNull;
            final fill = e.capacity > 0 ? (e.attendees / e.capacity).clamp(0.0, 1.0) : null;

            final mine = e.organizerId == ref.watch(currentUserIdProvider);

            Widget cta;
            if (mine && {'active', 'past'}.contains(e.status)) {
              final manage = FilledButton.icon(onPressed: () => context.push('/events/${e.id}/manage'), icon: const Icon(Icons.groups_2_outlined), label: Text(e.isFree ? 'Guests' : 'Manage'));
              cta = e.eventDate.isBefore(DateTime.now()) || !BoostButton.available
                  ? manage
                  : Row(children: [
                      Expanded(
                        child: BoostButton(section: 'events', id: e.id, title: e.title, boosted: e.boosted, onBoosted: () => ref
                          ..invalidate(eventByIdProvider(e.id))
                          ..invalidate(eventFeedProvider)),
                      ),
                      const SizedBox(width: 10),
                      Expanded(child: manage),
                    ]);
            } else if (ticket != null) {
              cta = FilledButton.icon(onPressed: () => context.push('/tickets/${ticket.id}'), icon: const Icon(Icons.qr_code_rounded), label: const Text('View my ticket'));
            } else if (e.status == 'awaiting_payment') {
              final fee = ref.watch(sectionsProvider).value?['events']?.fee ?? 0;
              cta = FilledButton(
                onPressed: fee == 0
                    ? null
                    : () async {
                        if (await payForEvent(context, e.id, e.title, fee)) ref.invalidate(eventByIdProvider(e.id));
                      },
                child: Text(fee == 0 ? 'Not live yet' : 'Pay ${naira(fee)} to post it'),
              );
            } else if (e.status != 'active') {
              cta = OutlinedButton(onPressed: null, child: Text(e.status == 'pending_approval' ? 'Waiting for our team to check it' : e.status == 'past' ? 'This event has ended' : 'This event is closed'));
            } else if (e.isPast) {
              cta = const OutlinedButton(onPressed: null, child: Text('This event has ended'));
            } else if (e.soldOut) {
              cta = const OutlinedButton(onPressed: null, child: Text('Event is full'));
            } else if (e.isFree) {
              cta = FilledButton(onPressed: _busy ? null : () => _rsvp(e), child: Text(_busy ? 'Reserving…' : 'RSVP for free'));
            } else {
              cta = FilledButton(onPressed: () => _buy(e), child: Text('Get tickets · from ${naira(e.regularPrice)}'));
            }

            return Scaffold(
              body: CustomScrollView(slivers: [
                SliverAppBar(
                  leading: PlazaBar.wayOut(context),
                  expandedHeight: 260,
                  pinned: true,
                  actions: [
                    Builder(
                      builder: (bctx) => IconButton(
                        tooltip: 'Share',
                        icon: const Icon(Icons.ios_share_rounded),
                        onPressed: () => sharePlaza(bctx, path: '/events/${e.id}', text: '${e.title} · ${_priceLabel(e)} on Plaza'),
                      ),
                    ),
                    ReportButton(kind: 'events', id: e.id, ownerId: e.organizerId),
                  ],
                  flexibleSpace: FlexibleSpaceBar(background: NetImage(e.bannerUrl, icon: Icons.celebration_outlined)),
                ),
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(20, 20, 20, 120),
                  sliver: SliverList.list(children: [
                    Wrap(spacing: 6, children: [
                      Tag(eventCategories[e.category] ?? titleCase(e.category)),
                      Tag(_priceLabel(e), tone: e.isFree ? BadgeTone.verified : BadgeTone.accent),
                    ]),
                    const SizedBox(height: 12),
                    Text(e.title, style: context.text.displaySmall),
                    const SizedBox(height: 20),
                    Card(
                      child: Column(children: [
                        ListTile(
                          leading: Icon(Icons.event_outlined, color: context.plaza.accentText),
                          title: Text(DateFormat('EEEE, d MMMM y').format(e.eventDate.toLocal()), style: context.text.titleMedium),
                          subtitle: e.timeString == null ? null : Text(e.timeString!),
                        ),
                        const Divider(indent: 56),
                        ListTile(leading: Icon(Icons.place_outlined, color: context.plaza.accentText), title: Text(e.venue, style: context.text.titleMedium)),
                        if (!e.isFree) ...[
                          const Divider(indent: 56),
                          ListTile(
                            leading: Icon(Icons.confirmation_number_outlined, color: context.plaza.accentText),
                            title: Text('Regular ${naira(e.regularPrice)}${e.vipPrice > 0 ? ' · VIP ${naira(e.vipPrice)}' : ''}', style: context.text.titleMedium),
                          ),
                        ],
                      ]),
                    ),
                    if (fill != null) ...[
                      const SizedBox(height: 16),
                      Row(children: [
                        Text('${e.attendees} going', style: context.text.titleSmall),
                        const Spacer(),
                        Text(e.capacity - e.attendees == 1 ? '1 spot left' : '${e.capacity > e.attendees ? e.capacity - e.attendees : 'No'} spots left', style: context.text.bodySmall),
                      ]),
                      const SizedBox(height: 6),
                      ClipRRect(
                        borderRadius: PRadius.all(4),
                        child: LinearProgressIndicator(value: fill, minHeight: 6, backgroundColor: context.plaza.sunken),
                      ),
                    ],
                    if ((e.description ?? '').isNotEmpty) ...[
                      const SizedBox(height: 24),
                      Text('About', style: context.text.headlineSmall),
                      const SizedBox(height: 8),
                      Text(e.description!, style: context.text.bodyLarge),
                    ],
                    const SizedBox(height: 24),
                    Text('Hosted by', style: context.text.headlineSmall),
                    const SizedBox(height: 10),
                    Card(
                      child: ListTile(
                        leading: Avatar(url: e.organizerAvatar, initials: (e.organizerName ?? '·')[0].toUpperCase()),
                        title: Row(children: [
                          Flexible(child: Text(e.organizerName ?? 'Organizer', style: context.text.titleMedium)),
                          if (e.organizerVerified) ...[const SizedBox(width: 4), Icon(Icons.verified_rounded, size: 16, color: context.plaza.verified)],
                        ]),
                      ),
                    ),
                    if (!mine && e.status == 'active' && !e.isPast) ...[
                      const SizedBox(height: 12),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: TextButton.icon(onPressed: () => context.push('/events/${e.id}/door'), icon: const Icon(Icons.door_front_door_outlined), label: const Text('Work at the door')),
                      ),
                    ],
                  ]),
                ),
              ]),
              bottomNavigationBar: SafeArea(
                child: Padding(padding: const EdgeInsets.fromLTRB(20, 8, 20, 12), child: SizedBox(width: double.infinity, child: cta)),
              ),
            );
          },
        );
  }
}

class TicketsScreen extends ConsumerWidget {
  const TicketsScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
        appBar: PlazaBar(title: const Text('My tickets')),
        body: ref.watch(myTicketsProvider).when(
              loading: () => const PlazaLoader(),
              error: (_, _) => ErrorState(onRetry: () => ref.invalidate(myTicketsProvider)),
              data: (all) {
                if (all.isEmpty) {
                  return EmptyState(
                    icon: Icons.confirmation_number_outlined,
                    title: 'No tickets yet',
                    message: 'RSVP to an event and your pass appears here.',
                    action: 'Browse events',
                    onAction: () => context.go('/events'),
                  );
                }
                final now = DateTime.now().subtract(const Duration(hours: 12));
                final upcoming = all.where((t) => t.eventDate.isAfter(now)).toList();
                final past = all.where((t) => !t.eventDate.isAfter(now)).toList().reversed.toList();
                return ListView(padding: const EdgeInsets.all(20), children: [
                  if (upcoming.isNotEmpty) ...[Text('UPCOMING', style: context.text.labelSmall), const SizedBox(height: 10)],
                  for (final (i, t) in upcoming.indexed) Enter(id: 'ticket:${t.id}', index: i, child: _TicketRow(t)),
                  if (past.isNotEmpty) ...[const SizedBox(height: 16), Text('PAST', style: context.text.labelSmall), const SizedBox(height: 10)],
                  for (final t in past) Opacity(opacity: .6, child: _TicketRow(t)),
                ]);
              },
            ),
      );
}

class _TicketRow extends StatelessWidget {
  const _TicketRow(this.t);
  final EventTicket t;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Card(
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => context.push('/tickets/${t.id}'),
            child: Row(children: [
              SizedBox(width: 88, height: 88, child: NetImage(t.bannerUrl, icon: Icons.celebration_outlined)),
              const SizedBox(width: 14),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(t.eventTitle, style: context.text.titleMedium, maxLines: 1, overflow: TextOverflow.ellipsis),
                  const SizedBox(height: 2),
                  Text(DateFormat('EEE d MMM').format(t.eventDate.toLocal()), style: context.text.bodySmall),
                  const SizedBox(height: 6),
                  Tag(t.status == 'used' ? 'Checked in' : titleCase(t.ticketType),
                      tone: t.status == 'used' ? BadgeTone.neutral : BadgeTone.accent),
                ]),
              ),
              const Icon(Icons.qr_code_2_rounded),
              const SizedBox(width: 16),
            ]),
          ),
        ),
      );
}

class TicketPassScreen extends ConsumerWidget {
  const TicketPassScreen({super.key, required this.id});
  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final all = ref.watch(myTicketsProvider);
    final t = all.value?.where((t) => t.id == id).firstOrNull;
    if (t == null && !all.isLoading) {
      return Scaffold(
        appBar: PlazaBar(title: const Text('Ticket')),
        body: all.hasError && !all.hasValue
            ? ErrorState(onRetry: () => ref.invalidate(myTicketsProvider))
            : EmptyState(icon: Icons.confirmation_number_outlined, title: 'Ticket not found', message: "It isn't on this account.", action: 'My tickets', onAction: () => context.go('/tickets')),
      );
    }
    return Scaffold(
      backgroundColor: PColors.ink,
      appBar: PlazaBar(backgroundColor: PColors.ink, foregroundColor: Colors.white, title: const Text('Ticket', style: TextStyle(color: Colors.white))),
      body: t == null
          ? const PlazaLoader()
          : Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 380),
                  child: HandCard(child: Gleam(radius: PRadius.xl, wait: 750, child: Container(
                    decoration: BoxDecoration(color: PColors.cream, borderRadius: PRadius.all(PRadius.xl)),
                    clipBehavior: Clip.antiAlias,
                    child: Column(children: [
                      SizedBox(height: 140, width: double.infinity, child: NetImage(t.bannerUrl, icon: Icons.celebration_outlined)),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(24, 20, 24, 8),
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(t.eventTitle, style: context.text.headlineMedium?.copyWith(color: PColors.ink)),
                          const SizedBox(height: 12),
                          Row(children: [
                            Expanded(child: _kv('DATE', DateFormat('EEE d MMM').format(t.eventDate.toLocal()))),
                            Expanded(child: _kv('TIME', t.timeString ?? '-')),
                          ]),
                          const SizedBox(height: 12),
                          Row(children: [
                            Expanded(child: _kv('VENUE', t.venue ?? '-')),
                            Expanded(child: _kv('PASS', titleCase(t.ticketType))),
                          ]),
                        ]),
                      ),
                      const _Perforation(),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
                        child: Column(children: [
                          if (t.status == 'used')
                            const Padding(padding: EdgeInsets.only(bottom: 12), child: Tag('Already checked in', tone: BadgeTone.neutral)),
                          QrImageView(data: t.code, size: 200, backgroundColor: Colors.white, padding: const EdgeInsets.all(12)),
                          const SizedBox(height: 10),
                          SelectableText(t.code, style: const TextStyle(fontFamily: 'monospace', fontWeight: FontWeight.w700, letterSpacing: 1.5, color: PColors.ink)),
                          const SizedBox(height: 4),
                          const Text('Show this at the gate', style: TextStyle(color: PColors.inkMuted, fontSize: 12)),
                        ]),
                      ),
                    ]),
                  ))),
                ),
              ),
            ),
    );
  }

  Widget _kv(String k, String v) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(k, style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, letterSpacing: 1, color: PColors.inkMuted)),
        const SizedBox(height: 2),
        Text(v, style: const TextStyle(fontWeight: FontWeight.w700, color: PColors.ink)),
      ]);
}

class _Perforation extends StatelessWidget {
  const _Perforation();
  @override
  Widget build(BuildContext context) => SizedBox(
        height: 24,
        child: Row(children: [
          Container(width: 12, height: 24, decoration: const BoxDecoration(color: PColors.ink, borderRadius: BorderRadius.horizontal(right: Radius.circular(12)))),
          Expanded(
            child: LayoutBuilder(
              builder: (_, c) => Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: List.generate((c.maxWidth / 10).floor(), (_) => Container(width: 5, height: 1.5, color: PColors.line)),
              ),
            ),
          ),
          Container(width: 12, height: 24, decoration: const BoxDecoration(color: PColors.ink, borderRadius: BorderRadius.horizontal(left: Radius.circular(12)))),
        ]),
      );
}

class CreateEventScreen extends ConsumerStatefulWidget {
  const CreateEventScreen({super.key});
  @override
  ConsumerState<CreateEventScreen> createState() => _CreateEventState();
}

class _CreateEventState extends ConsumerState<CreateEventScreen> {
  final _form = GlobalKey<FormState>();
  final _title = TextEditingController();
  final _venue = TextEditingController();
  final _desc = TextEditingController();
  final _price = TextEditingController();
  final _vip = TextEditingController();
  final _capacity = TextEditingController();
  String _category = 'party';
  DateTime? _date;
  TimeOfDay? _time;
  bool _free = true;
  final _banner = PhotoSet(max: 1);
  bool _busy = false, _tried = false;

  bool get _changed => !_banner.isEmpty || _date != null || [_title, _venue, _desc, _price, _vip, _capacity].any((c) => c.text.trim().isNotEmpty);

  @override
  void dispose() {
    for (final c in [_title, _venue, _desc, _price, _vip, _capacity]) {
      c.dispose();
    }
    _banner.dispose();
    super.dispose();
  }

  void _say(String s) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(s)));

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    setState(() => _tried = true); // from now on, errors clear as they're fixed
    if (!checkForm(_form)) return _say('Check the fields marked in red');
    if (_date == null || _time == null) return _say('Pick the date and time');
    final when = DateTime(_date!.year, _date!.month, _date!.day, _time!.hour, _time!.minute);
    if (when.isBefore(DateTime.now())) return _say('That time has passed. Pick a later one.');
    final timeLabel = _time?.format(context);
    setState(() => _busy = true);
    try {
      final me = await ref.read(myProfileProvider.future);
      if (me == null) throw StateError('no profile');
      final fee = (await ref.read(sectionsProvider.future))['events']?.fee ?? 0;
      final repo = ref.read(repoProvider);
      final banner = await _banner.upload((b) => repo.uploadPhoto(b, folder: PhotoFolder.events));
      final made = await ref.read(socialRepoProvider).createEvent(me, {
        'title': _title.text.trim(),
        'description': _desc.text.trim(),
        'category': _category,
        'venue': _venue.text.trim(),
        'event_date': when.toUtc().toIso8601String(),
        'time_string': timeLabel,
        'banner_url': banner.firstOrNull ?? '',
        'is_free': _free,
        'regular_price': _free ? 0 : nairaValue(_price.text),
        'vip_price': _free ? 0 : nairaValue(_vip.text),
        'capacity': int.tryParse(_capacity.text.trim()) ?? 0,
        'attendees_count': 0,
      }, mustPay: fee > 0);
      ref.invalidate(eventFeedProvider);
      if (mounted) {
        final unpaid = made.status == 'awaiting_payment';
        final paid = unpaid && await payForEvent(context, made.id, _title.text.trim(), fee);
        if (!mounted) return;
        context.pushReplacement('/events/${made.id}');
        if (!unpaid || paid) celebrate(context, made.status == 'active' && _free && !unpaid ? "It's up!" : 'Sent!', color: PostKind.event.pop);
        _say(unpaid && !paid
            ? "Saved, but not live. Pay for it on the event's page."
            : made.status == 'pending_approval' || !_free
                ? 'Sent. Our team checks events that sell tickets before they go live.'
                : unpaid
                    ? "Paid. We'll tell you as soon as it's live."
                    : "It's live. People can see it now.");
      }
    } catch (e) {
      if (mounted) _say(postProblem(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cats = {for (final e in eventCategories.entries) ?e.key: e.value};
    return LeaveGuard(
      busy: _busy,
      changed: () => _changed,
      child: PostScaffold(
        kind: PostKind.event,
        title: 'Post an event',
        onClose: () => context.canPop() ? Navigator.maybePop(context) : context.go('/'),
        sign: ListenableBuilder(
          listenable: Listenable.merge([_banner, _title, _venue, _price]),
          builder: (context, _) => TicketSign(
            photo: coverOf(_banner),
            title: _title.text,
            when: [if (_date != null) DateFormat('EEE d MMM').format(_date!), if (_time != null) _time!.format(context)].join(', '),
            venue: _venue.text,
            price: _free ? 'FREE' : '₦${_price.text.isEmpty ? ' ?' : _price.text}',
          ),
        ),
        bar: PublishBar(label: 'Publish event', photos: _banner, busy: _busy, onPressed: _submit),
        form: Form(
          key: _form,
          autovalidateMode: _tried ? AutovalidateMode.onUserInteraction : AutovalidateMode.disabled,
          child: AbsorbPointer(
            absorbing: _busy,
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                if ((ref.watch(sectionsProvider).value?['events']?.fee ?? 0) case final fee when fee > 0)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 16),
                    child: Text('Posting costs ${naira(fee)}, also for free events. You pay at the end, then it goes up.', style: context.text.titleSmall),
                  ),
              PostSection('Photo (optional)', sub: 'A wide one works best.', children: [PhotoField(photos: _banner, enabled: !_busy)]),
              PostSection('The event', children: [
                TextFormField(
                  controller: _title,
                  maxLength: 80,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: const InputDecoration(labelText: 'Event name'),
                  validator: (v) => (v ?? '').trim().length < 4 ? 'Give it a name' : null,
                ),
                Choices(label: 'Type', options: cats, icons: _eventIcons, isOn: (k) => k == _category, onPick: (k) => setState(() => _category = k)),
              ]),
              PostSection('When and where', children: [
                Row(children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      icon: const Icon(Icons.event_outlined, size: 20),
                      label: Text(_date == null ? 'Date' : DateFormat('d MMM y').format(_date!)),
                      onPressed: () async {
                        final now = DateTime.now();
                        final d = await showDatePicker(context: context, firstDate: now, lastDate: now.add(const Duration(days: 365)), initialDate: _date ?? now);
                        if (d != null && mounted) setState(() => _date = d);
                      },
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: OutlinedButton.icon(
                      icon: const Icon(Icons.schedule_rounded, size: 20),
                      label: Text(_time == null ? 'Time' : _time!.format(context)),
                      onPressed: () async {
                        final t = await showTimePicker(context: context, initialTime: _time ?? const TimeOfDay(hour: 16, minute: 0));
                        if (t != null && mounted) setState(() => _time = t);
                      },
                    ),
                  ),
                ]),
                TextFormField(
                  controller: _venue,
                  decoration: const InputDecoration(labelText: 'Venue', hintText: 'Main Auditorium, Permanent Site'),
                  validator: (v) => (v ?? '').trim().isEmpty ? 'Where is it?' : null,
                ),
              ]),
              PostSection('Tickets', children: [
                Choices(options: const {'free': 'Free', 'paid': 'Paid'}, isOn: (k) => _free == (k == 'free'), onPick: (k) => setState(() => _free = k == 'free')),
                Text(_free ? 'Guests RSVP and get a QR pass.' : 'Guests pay with Paystack. Our team checks paid events before they go live.', style: context.text.bodyMedium?.copyWith(color: context.plaza.muted)),
                if (!_free)
                  TwoUp(
                    TextFormField(controller: _price, keyboardType: TextInputType.number, inputFormatters: [NairaFormatter()], validator: (v) => _free || nairaValue(v ?? '') > 0 ? null : 'Enter a price', decoration: const InputDecoration(labelText: 'Regular ticket', prefixText: '₦ ')),
                    TextFormField(controller: _vip, keyboardType: TextInputType.number, inputFormatters: [NairaFormatter()], decoration: const InputDecoration(labelText: 'VIP (optional)', prefixText: '₦ ')),
                    from: 300,
                  ),
                if (!_free) _Share(_price, _vip),
                TextFormField(controller: _capacity, keyboardType: TextInputType.number, inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(6)], decoration: const InputDecoration(labelText: 'How many people? (optional)', hintText: 'Leave empty for no limit')),
              ]),
              PostSection('Anything else?', children: [
                TextFormField(controller: _desc, minLines: 4, maxLines: 8, maxLength: 2000, textCapitalization: TextCapitalization.sentences, decoration: const InputDecoration(labelText: 'Description', alignLabelWithHint: true)),
              ]),
            ]),
          ),
        ),
      ),
    );
  }
}

/// What the organizer keeps of each ticket, while they type the price.
class _Share extends ConsumerWidget {
  const _Share(this.price, this.vip);
  final TextEditingController price, vip;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final String campus = ref.watch(myProfileProvider).value?.campusId ?? ref.watch(campusProvider.select((c) => c.id));
    final percent = ref.watch(ticketShareProvider(campus)).value;
    if (percent == null) return const SizedBox.shrink();
    return ListenableBuilder(
      listenable: Listenable.merge([price, vip]),
      builder: (context, _) {
        final p = nairaValue(price.text), v = nairaValue(vip.text);
        return Text(
          [
            percent == 0 ? 'You keep all of the ticket money.' : 'Plaza keeps ${percentText(percent)} of each ticket.',
            if (p > 0 && percent > 0) 'You get ${naira(organizerShare(p, percent))} for each regular ticket${v > 0 ? ' and ${naira(organizerShare(v, percent))} for each VIP' : ''}.',
            'We send your money after the event.',
          ].join(' '),
          style: context.text.titleSmall,
        );
      },
    );
  }
}

const _eventIcons = {
  'party': Icons.celebration_rounded, 'academic': Icons.school_rounded, 'tech': Icons.memory_rounded, 'sports': Icons.sports_soccer_rounded, //
  'faith': Icons.volunteer_activism_rounded, 'dinner': Icons.restaurant_rounded, 'other': Icons.category_rounded, //
};
