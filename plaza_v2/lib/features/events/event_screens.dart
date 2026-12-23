import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/data/models/social.dart';
import '../../core/data/repositories/plaza_repository.dart';
import '../../core/photos/photo_field.dart';
import '../../core/photos/photos.dart';
import '../../core/providers.dart';
import '../../core/theme/theme.dart';
import '../../core/theme/tokens.dart';
import '../../core/utils/format.dart';
import '../../core/widgets/ui.dart';
import '../create/post_form.dart';
import '../payments/checkout_sheet.dart';
import '../../core/utils/share.dart';

final eventFeedProvider = FutureProvider.family<List<CampusEvent>, String?>((ref, c) => ref.watch(socialRepoProvider).events(category: c));
final eventByIdProvider = FutureProvider.family<CampusEvent?, String>((ref, id) => ref.watch(socialRepoProvider).eventById(id));
final myTicketsProvider = FutureProvider<List<EventTicket>>((ref) {
  ref.watch(currentUserIdProvider);
  return ref.watch(socialRepoProvider).myTickets();
});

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
      appBar: AppBar(
        title: Text('Events', style: context.text.headlineMedium),
        actions: [
          TextButton.icon(onPressed: () => context.push('/tickets'), icon: const Icon(Icons.confirmation_number_outlined), label: const Text('My tickets')),
          const SizedBox(width: 8),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () => ref.refresh(eventFeedProvider(_cat).future),
        child: CustomScrollView(slivers: [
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
            data: (list) => list.isEmpty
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
                      padding: const EdgeInsets.fromLTRB(20, 0, 20, 100),
                      sliver: SliverList.separated(
                        itemCount: list.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 20),
                        itemBuilder: (_, i) => _EventCard(list[i]),
                      ),
                    ),
                  ],
          ),
        ]),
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
        onTap: () => context.push('/events/${e.id}'),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          AspectRatio(
            aspectRatio: 16 / 9,
            child: Stack(fit: StackFit.expand, children: [
              NetImage(e.bannerUrl, radius: PRadius.xl, icon: Icons.celebration_outlined),
              Positioned(left: 12, top: 12, child: _DateBlock(e.eventDate)),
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
            Text('${DateFormat('EEE d MMM').format(e.eventDate.toLocal())}${e.timeString != null ? ' · ${e.timeString}' : ''}', style: context.text.bodySmall),
            const SizedBox(width: 12),
            Icon(Icons.place_outlined, size: 14, color: context.plaza.muted),
            const SizedBox(width: 4),
            Expanded(child: Text(e.venue, style: context.text.bodySmall, overflow: TextOverflow.ellipsis)),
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
    return ref.watch(eventByIdProvider(widget.id)).when(
          loading: () => Scaffold(appBar: AppBar(), body: const Center(child: CircularProgressIndicator())),
          error: (_, _) => Scaffold(appBar: AppBar(), body: ErrorState(onRetry: () => ref.invalidate(eventByIdProvider(widget.id)))),
          data: (e) {
            if (e == null) return Scaffold(appBar: AppBar(), body: const EmptyState(icon: Icons.event_busy_outlined, title: 'Event not found'));
            final ticket = ref.watch(myTicketsProvider).value?.where((t) => t.eventId == e.id).firstOrNull;
            final fill = e.capacity > 0 ? (e.attendees / e.capacity).clamp(0.0, 1.0) : null;

            Widget cta;
            if (ticket != null) {
              cta = FilledButton.icon(onPressed: () => context.push('/tickets/${ticket.id}'), icon: const Icon(Icons.qr_code_rounded), label: const Text('View my ticket'));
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
                        Text('${e.capacity - e.attendees} spots left', style: context.text.bodySmall),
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
        appBar: AppBar(title: const Text('My tickets')),
        body: ref.watch(myTicketsProvider).when(
              loading: () => const Center(child: CircularProgressIndicator()),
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
                  for (final t in upcoming) _TicketRow(t),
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
    final t = ref.watch(myTicketsProvider).value?.where((t) => t.id == id).firstOrNull;
    return Scaffold(
      backgroundColor: PColors.ink,
      appBar: AppBar(backgroundColor: PColors.ink, foregroundColor: Colors.white, title: const Text('Ticket')),
      body: t == null
          ? const Center(child: CircularProgressIndicator())
          : Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 380),
                  child: Container(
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
                  ),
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

  Future<void> _pickBanner() async {
    try {
      final f = await pickPhotos(context, room: 1);
      if (f.isEmpty) return;
      final before = _banner.items.firstOrNull;
      if (before != null) _banner.remove(before);
      final note = await _banner.add(f);
      if (note != null && mounted) _say(note);
    } catch (_) {
      if (mounted) _say('Plaza can\'t open your photos. Allow photo and camera access in your phone settings.');
    }
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    setState(() => _tried = true); // from now on, errors clear as they're fixed
    if (!_form.currentState!.validate()) return _say('Check the fields marked in red');
    if (_date == null || _time == null) return _say('Pick the date and time');
    final when = DateTime(_date!.year, _date!.month, _date!.day, _time!.hour, _time!.minute);
    if (when.isBefore(DateTime.now())) return _say('That time has passed. Pick a later one.');
    final timeLabel = _time?.format(context);
    setState(() => _busy = true);
    try {
      final me = await ref.read(myProfileProvider.future);
      if (me == null) throw StateError('no profile');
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
      });
      ref.invalidate(eventFeedProvider);
      if (mounted) {
        context.pushReplacement('/events/${made.id}');
        _say(made.waiting ? 'Sent. Our team checks paid events before they go live.' : "It's live. People can see it now.");
      }
    } catch (e) {
      if (mounted) _say(postProblem(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cats = Map.of(eventCategories)..remove(null);
    return LeaveGuard(
      busy: _busy,
      changed: () => _changed,
      child: Scaffold(
      appBar: AppBar(title: const Text('Post an event')),
      body: Form(
        key: _form,
        autovalidateMode: _tried ? AutovalidateMode.onUserInteraction : AutovalidateMode.disabled,
        child: AbsorbPointer(absorbing: _busy, child: SingleChildScrollView(padding: const EdgeInsets.fromLTRB(20, 8, 20, 32), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          InkWell(
            borderRadius: PRadius.all(PRadius.lg),
            onTap: _pickBanner,
            child: AspectRatio(
              aspectRatio: 16 / 9,
              child: Container(
                decoration: BoxDecoration(color: context.plaza.accentSoft, borderRadius: PRadius.all(PRadius.lg)),
                clipBehavior: Clip.antiAlias,
                child: ListenableBuilder(listenable: _banner, builder: (context, _) => _banner.isEmpty
                    ? Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                        Icon(Icons.add_photo_alternate_outlined, size: 32, color: context.plaza.accentText),
                        const SizedBox(height: 6),
                        Text('Add a wide photo (optional)', style: context.text.titleSmall?.copyWith(color: context.plaza.accentText)),
                      ])
                    : _banner.items.first.bytes == null
                    ? const Center(child: CircularProgressIndicator())
                    : Image.memory(_banner.items.first.bytes!, fit: BoxFit.cover, semanticLabel: 'Event photo, tap to change')),
              ),
            ),
          ),
          const SizedBox(height: 20),
          TextFormField(
            controller: _title,
            maxLength: 80,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(labelText: 'Event name'),
            validator: (v) => (v ?? '').trim().length < 4 ? 'Give it a name' : null,
          ),
          const SizedBox(height: 16),
          DropdownButtonFormField<String>(
            initialValue: _category,
            decoration: const InputDecoration(labelText: 'Category'),
            items: [for (final e in cats.entries) DropdownMenuItem(value: e.key, child: Text(e.value))],
            onChanged: (v) => setState(() => _category = v!),
          ),
          const SizedBox(height: 16),
          Row(children: [
            Expanded(
              child: OutlinedButton.icon(
                icon: const Icon(Icons.event_outlined, size: 18),
                label: Text(_date == null ? 'Date' : DateFormat('d MMM y').format(_date!)),
                onPressed: () async {
                  final now = DateTime.now();
                  final d = await showDatePicker(context: context, firstDate: now, lastDate: now.add(const Duration(days: 365)), initialDate: _date ?? now);
                  if (d != null) setState(() => _date = d);
                },
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: OutlinedButton.icon(
                icon: const Icon(Icons.schedule_rounded, size: 18),
                label: Text(_time == null ? 'Time' : _time!.format(context)),
                onPressed: () async {
                  final t = await showTimePicker(context: context, initialTime: _time ?? const TimeOfDay(hour: 16, minute: 0));
                  if (t != null) setState(() => _time = t);
                },
              ),
            ),
          ]),
          const SizedBox(height: 16),
          TextFormField(
            controller: _venue,
            decoration: const InputDecoration(labelText: 'Venue', hintText: 'Main Auditorium, Permanent Site'),
            validator: (v) => (v ?? '').trim().isEmpty ? 'Where is it?' : null,
          ),
          const SizedBox(height: 16),
          TextFormField(controller: _capacity, keyboardType: TextInputType.number, inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(6)], decoration: const InputDecoration(labelText: 'Capacity (optional)', hintText: 'Leave empty for unlimited')),
          const SizedBox(height: 16),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Free event'),
            subtitle: Text(_free ? 'Guests RSVP and get a QR pass' : 'Guests pay with Paystack. Our team checks paid events before they go live'),
            value: _free,
            onChanged: (v) => setState(() => _free = v),
          ),
          if (!_free) ...[
            const SizedBox(height: 8),
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(child: TextFormField(controller: _price, keyboardType: TextInputType.number, inputFormatters: [NairaFormatter()], validator: (v) => _free || nairaValue(v ?? '') > 0 ? null : 'Enter a price', decoration: const InputDecoration(labelText: 'Regular', prefixText: '₦ '))),
              const SizedBox(width: 12),
              Expanded(child: TextFormField(controller: _vip, keyboardType: TextInputType.number, inputFormatters: [NairaFormatter()], decoration: const InputDecoration(labelText: 'VIP (optional)', prefixText: '₦ '))),
            ]),
          ],
          const SizedBox(height: 16),
          TextFormField(controller: _desc, maxLines: 5, maxLength: 2000, textCapitalization: TextCapitalization.sentences, decoration: const InputDecoration(labelText: 'Description', alignLabelWithHint: true)),
        ]))),
      ),
      bottomNavigationBar: PublishBar(label: 'Publish event', photos: _banner, busy: _busy, onPressed: _submit),
      ),
    );
  }
}
