import 'dart:async';
import 'dart:math';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:share_plus/share_plus.dart';
import '../../core/data/models/social.dart';
import '../../core/providers.dart';
import '../../core/theme/theme.dart';
import '../../core/theme/tokens.dart';
import '../../core/utils/format.dart';
import '../../core/widgets/ui.dart';
import 'event_money.dart';
import 'event_screens.dart' show eventByIdProvider;

/// Whether this person may check tickets, and how many guests are in.
typedef DoorStatus = ({String title, String? gate, int inside, int tickets});

final doorStatusProvider = FutureProvider.autoDispose.family<DoorStatus?, String>((ref, event) async {
  ref.watch(currentUserIdProvider);
  final j = await ref.watch(supabaseProvider).rpc('door_status', params: {'p_event': event}) as Map?;
  return j == null ? null : (title: '${j['title']}', gate: j['gate'] as String?, inside: (j['inside'] as num?)?.toInt() ?? 0, tickets: (j['tickets'] as num?)?.toInt() ?? 0);
});

final guestsProvider = FutureProvider.autoDispose.family<List<Map<String, dynamic>>, String>(
    (ref, event) => ref.watch(supabaseProvider).from('event_tickets').select('id,user_name,ticket_type,status,check_in_at,check_in_gate,price_paid').eq('event_id', event).order('user_name').limit(2000));

final doorPinsProvider = FutureProvider.autoDispose.family<List<Map<String, dynamic>>, String>(
    (ref, event) => ref.watch(supabaseProvider).from('event_gatekeeper_pins').select('id,pin_code,gate_label,expires_at').eq('event_id', event).eq('is_active', true).order('created_at'));

final myEventsProvider = FutureProvider.autoDispose<List<CampusEvent>>((ref) async {
  final me = ref.watch(currentUserIdProvider);
  if (me == null) return const [];
  final rows = await ref.watch(supabaseProvider).from('campus_events').select().eq('organizer_id', me).order('event_date', ascending: false).limit(100);
  return rows.map(CampusEvent.fromJson).toList();
});

/// What the door answered for one ticket.
typedef DoorAnswer = ({String status, String title, String detail});

DoorAnswer readAnswer(Map<dynamic, dynamic> j) {
  final who = [j['attendee_name'], if (j['ticket_type'] != null) titleCase('${j['ticket_type']}')].whereType<String>().join(' · ');
  final status = '${j['status']}', message = '${j['message'] ?? ''}';
  return switch (status) {
    'admitted' => (status: status, title: 'Let them in', detail: who),
    'already_used' => (status: status, title: 'Already used', detail: [who, message].where((s) => s.isNotEmpty).join('\n')),
    _ => (status: status, title: "Don't let them in", detail: [who, message].where((s) => s.isNotEmpty).join('\n')),
  };
}

/// The person at the door: enter the PIN once, then scan.
class DoorScreen extends ConsumerWidget {
  const DoorScreen({super.key, required this.id});
  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) => ref.watch(doorStatusProvider(id)).when(
        skipLoadingOnReload: true,
        skipLoadingOnRefresh: true,
        skipError: true, // losing the connection keeps the scanner open
        loading: () => Scaffold(appBar: PlazaBar(), body: const Center(child: CircularProgressIndicator())),
        error: (_, _) => Scaffold(appBar: PlazaBar(), body: ErrorState(onRetry: () => ref.invalidate(doorStatusProvider(id)))),
        data: (d) => d == null
            ? Scaffold(appBar: PlazaBar(), body: const EmptyState(icon: Icons.event_busy_outlined, title: 'Event not found'))
            : d.gate == null
                ? _PinPage(id, d)
                : _ScanPage(id, d),
      );
}

class _PinPage extends ConsumerStatefulWidget {
  const _PinPage(this.id, this.d);
  final String id;
  final DoorStatus d;
  @override
  ConsumerState<_PinPage> createState() => _PinState();
}

class _PinState extends ConsumerState<_PinPage> {
  final _pin = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _pin.dispose();
    super.dispose();
  }

  Future<void> _go() async {
    if (_pin.text.length != 6 || _busy) return;
    setState(() => (_busy = true, _error = null));
    try {
      final r = await ref.read(supabaseProvider).rpc('verify_gatekeeper_pin', params: {'p_event_id': widget.id, 'p_pin': _pin.text}) as Map;
      if (r['valid'] == true) {
        ref.invalidate(doorStatusProvider(widget.id));
      } else {
        _error = '${r['message']}';
        _pin.clear();
      }
    } catch (_) {
      _error = "Couldn't check the PIN. Check your connection and try again.";
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: PlazaBar(title: const Text('Door')),
        body: ListView(padding: const EdgeInsets.fromLTRB(24, 32, 24, 24), children: [
          Icon(Icons.door_front_door_outlined, size: 48, color: context.plaza.accentText),
          const SizedBox(height: 14),
          Text(widget.d.title, textAlign: TextAlign.center, style: context.text.headlineMedium),
          const SizedBox(height: 6),
          Text('Helping at the door? Type the PIN the organizer gave you.', textAlign: TextAlign.center, style: context.text.bodyLarge?.copyWith(color: context.plaza.muted)),
          const SizedBox(height: 24),
          TextField(
            controller: _pin,
            autofocus: true,
            readOnly: _busy, // keeps the keyboard up for another try
            textAlign: TextAlign.center,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(6)],
            style: context.text.displaySmall?.copyWith(letterSpacing: 10),
            decoration: InputDecoration(labelText: 'Door PIN', errorText: _error, errorMaxLines: 3),
            onChanged: (v) {
              setState(() {});
              if (v.length == 6) _go();
            },
          ),
          const SizedBox(height: 16),
          FilledButton(onPressed: _busy || _pin.text.length != 6 ? null : _go, child: Text(_busy ? 'Checking…' : 'Start scanning')),
        ]),
      );
}

class _ScanPage extends ConsumerStatefulWidget {
  const _ScanPage(this.id, this.d);
  final String id;
  final DoorStatus d;
  @override
  ConsumerState<_ScanPage> createState() => _ScanState();
}

class _ScanState extends ConsumerState<_ScanPage> {
  final _camera = MobileScannerController(formats: const [BarcodeFormat.qrCode]);
  bool _busy = false;
  DoorAnswer? _answer;
  String? _last;
  DateTime _lastSeen = DateTime(0);

  @override
  void dispose() {
    unawaited(_camera.dispose());
    super.dispose();
  }

  void _seen(BarcodeCapture c) {
    final code = c.barcodes.map((b) => b.rawValue?.trim()).whereType<String>().where((s) => s.isNotEmpty).firstOrNull;
    if (code == null) return;
    // The same ticket still in front of the camera isn't a second guest
    final again = code == _last && DateTime.now().difference(_lastSeen) < const Duration(seconds: 3);
    if (code == _last) _lastSeen = DateTime.now();
    if (!again) _check(code);
  }

  Future<void> _check(String code) async {
    if (_busy) return;
    setState(() => (_busy = true, _answer = null));
    DoorAnswer answer;
    try {
      final r = await ref.read(supabaseProvider).rpc('check_in_event_ticket', params: {'p_ticket_code': code, 'p_event_id': widget.id}).timeout(const Duration(seconds: 15)) as Map;
      answer = readAnswer(r);
      _last = code;
      _lastSeen = DateTime.now();
    } catch (_) {
      _last = null; // so the same ticket can be tried again at once
      answer = (status: 'offline', title: 'Not checked', detail: 'No answer from Plaza. Check your connection and scan again.');
    }
    answer.status == 'admitted' ? unawaited(HapticFeedback.mediumImpact()) : unawaited(HapticFeedback.vibrate());
    if (!mounted) return;
    setState(() => (_busy = false, _answer = answer));
    ref.invalidate(doorStatusProvider(widget.id)); // the count, and whether the PIN still works
  }

  Future<void> _type() async {
    final text = TextEditingController();
    final code = await showDialog<String>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Type the code'),
        content: TextField(controller: text, autofocus: true, textCapitalization: TextCapitalization.characters, autocorrect: false, decoration: const InputDecoration(labelText: 'Under the QR code'), onSubmitted: (v) => Navigator.pop(c, v)),
        actions: [TextButton(onPressed: () => Navigator.pop(c), child: const Text('Cancel')), FilledButton(onPressed: () => Navigator.pop(c, text.text), child: const Text('Check'))],
      ),
    );
    Future.delayed(const Duration(seconds: 1), text.dispose); // after the closing animation
    if (code != null && code.trim().isNotEmpty && mounted) await _check(code.trim());
  }

  @override
  Widget build(BuildContext context) {
    final a = _answer;
    final (color, icon) = switch (a?.status) {
      null => (PColors.ink, Icons.qr_code_scanner_rounded),
      'admitted' => (const Color(0xFF17603C), Icons.check_circle_rounded),
      'offline' => (const Color(0xFF7A4A00), Icons.wifi_off_rounded),
      _ => (const Color(0xFF9B1C1C), Icons.cancel_rounded),
    };
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: PlazaBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: Text(widget.d.title, style: const TextStyle(color: Colors.white)),
        actions: [
          ValueListenableBuilder(
            valueListenable: _camera,
            builder: (_, s, _) => s.torchState == TorchState.unavailable || !s.isRunning
                ? const SizedBox.shrink()
                : IconButton(tooltip: s.torchState == TorchState.on ? 'Light off' : 'Light on', onPressed: _camera.toggleTorch, icon: Icon(s.torchState == TorchState.on ? Icons.flash_on_rounded : Icons.flash_off_rounded)),
          ),
          IconButton(tooltip: 'Type a code', onPressed: _busy ? null : _type, icon: const Icon(Icons.keyboard_rounded)),
        ],
      ),
      body: Column(children: [
        Expanded(
          child: MobileScanner(
            controller: _camera,
            onDetect: _seen,
            errorBuilder: (context, e) => Center(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  const Icon(Icons.no_photography_outlined, color: Colors.white, size: 44),
                  const SizedBox(height: 14),
                  Text(
                    e.errorCode == MobileScannerErrorCode.permissionDenied ? 'Allow Plaza to use the camera in your phone settings, then come back.' : "The camera didn't start.",
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Colors.white, fontSize: 16),
                  ),
                  const SizedBox(height: 16),
                  FilledButton(onPressed: _busy ? null : _type, child: const Text('Type the code instead')),
                ]),
              ),
            ),
          ),
        ),
        Semantics(
          liveRegion: true,
          child: AnimatedContainer(
            duration: PMotion.fast,
            width: double.infinity,
            color: color,
            constraints: const BoxConstraints(minHeight: 168),
            padding: const EdgeInsets.fromLTRB(22, 20, 22, 14),
            child: SafeArea(
              top: false,
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  _busy ? const SizedBox.square(dimension: 34, child: CircularProgressIndicator(color: Colors.white)) : Icon(icon, color: Colors.white, size: 36),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(_busy ? 'Checking…' : a?.title ?? 'Point at a ticket', style: const TextStyle(color: Colors.white, fontSize: 25, height: 1.2, fontWeight: FontWeight.w800)),
                      if (!_busy && (a?.detail ?? '').isNotEmpty) Padding(padding: const EdgeInsets.only(top: 4), child: Text(a!.detail, style: const TextStyle(color: Colors.white, fontSize: 16, height: 1.35))),
                    ]),
                  ),
                ]),
                const SizedBox(height: 16),
                Text('${widget.d.inside} of ${widget.d.tickets} in · ${widget.d.gate}', style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w600)),
              ]),
            ),
          ),
        ),
      ]),
    );
  }
}

String eventStatusText(CampusEvent e) => switch (e.status) {
      'past' => 'Finished',
      'active' => e.isPast ? 'Finished' : 'Live',
      'awaiting_payment' => 'Not paid yet',
      'pending_approval' => 'Being checked',
      'rejected' => 'Not approved',
      'cancelled' => 'Cancelled',
      _ => 'Taken down',
    };

/// Every event this person organized, also the ones that aren't live.
class MyEventsScreen extends ConsumerWidget {
  const MyEventsScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
        appBar: PlazaBar(title: const Text('My events')),
        body: ref.watch(myEventsProvider).when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (_, _) => ErrorState(onRetry: () => ref.invalidate(myEventsProvider)),
              data: (list) => list.isEmpty
                  ? EmptyState(icon: Icons.event_outlined, title: 'No events yet', message: 'Events you post appear here.', action: 'Post an event', onAction: () => context.push('/events/new'))
                  : ListView(padding: const EdgeInsets.all(16), children: [
                      for (final e in list)
                        Card(
                          margin: const EdgeInsets.only(bottom: 10),
                          child: ListTile(
                            title: Text(e.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: context.text.titleMedium),
                            subtitle: Text('${eventStatusText(e)} · ${e.attendees} going'),
                            trailing: const Icon(Icons.chevron_right_rounded),
                            onTap: () => context.push({'active', 'past'}.contains(e.status) ? '/events/${e.id}/manage' : '/events/${e.id}'),
                          ),
                        ),
                    ]),
            ),
      );
}

/// For the organizer: the guest list, the scanner, and PINs for helpers.
class ManageEventScreen extends ConsumerStatefulWidget {
  const ManageEventScreen({super.key, required this.id});
  final String id;
  @override
  ConsumerState<ManageEventScreen> createState() => _ManageState();
}

class _ManageState extends ConsumerState<ManageEventScreen> {
  String _find = '';
  bool _busy = false;

  void _say(String s) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s)));

  Future<void> _addPin(CampusEvent e) async {
    final name = TextEditingController(text: 'Main gate');
    final gate = await showDialog<String>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Which door?'),
        content: TextField(controller: name, autofocus: true, maxLength: 40, textCapitalization: TextCapitalization.sentences),
        actions: [TextButton(onPressed: () => Navigator.pop(c), child: const Text('Cancel')), FilledButton(onPressed: () => Navigator.pop(c, name.text.trim()), child: const Text('Make a PIN'))],
      ),
    );
    Future.delayed(const Duration(seconds: 1), name.dispose);
    if (gate == null || gate.isEmpty || !mounted) return;
    setState(() => _busy = true);
    try {
      await ref.read(supabaseProvider).from('event_gatekeeper_pins').insert({
        'event_id': e.id,
        'pin_code': '${Random.secure().nextInt(1000000)}'.padLeft(6, '0'),
        'gate_label': gate,
        'created_by': ref.read(currentUserIdProvider),
        'expires_at': e.eventDate.add(const Duration(days: 1)).toUtc().toIso8601String(),
      });
      ref.invalidate(doorPinsProvider(e.id));
    } catch (_) {
      if (mounted) _say("Couldn't make a PIN. Try again.");
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _dropPin(String pin) async {
    try {
      await ref.read(supabaseProvider).from('event_gatekeeper_pins').update({'is_active': false}).eq('id', pin);
      if (mounted) _say('Switched off. Helpers with that PIN can no longer scan.');
    } catch (_) {
      if (mounted) _say("Couldn't switch it off. Try again.");
    }
    if (mounted) ref.invalidate(doorPinsProvider(widget.id));
  }

  @override
  Widget build(BuildContext context) {
    final event = ref.watch(eventByIdProvider(widget.id));
    final e = event.value;
    if (e == null) {
      return Scaffold(appBar: PlazaBar(), body: event.isLoading ? const Center(child: CircularProgressIndicator()) : ErrorState(onRetry: () => ref.invalidate(eventByIdProvider(widget.id))));
    }
    if (e.organizerId != ref.watch(currentUserIdProvider)) {
      return Scaffold(appBar: PlazaBar(), body: const EmptyState(icon: Icons.lock_outline_rounded, title: 'Only the organizer sees this'));
    }
    final guests = ref.watch(guestsProvider(widget.id));
    final all = [for (final g in guests.value ?? const <Map<String, dynamic>>[]) if (g['status'] != 'cancelled') g];
    final inside = all.where((g) => g['status'] == 'used').length;
    final paid = all.fold<int>(0, (n, g) => n + ((g['price_paid'] as num?)?.toInt() ?? 0));
    final shown = [for (final g in all) if ('${g['user_name']}'.toLowerCase().contains(_find.toLowerCase())) g];
    Widget number(String n, String what) => Expanded(child: Column(children: [Text(n, style: context.text.headlineMedium), Text(what, style: context.text.bodySmall)]));
    return Scaffold(
      appBar: PlazaBar(title: Text(e.title)),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
          child: FilledButton.icon(
            onPressed: () async {
              await context.push('/events/${e.id}/door');
              if (context.mounted) ref.invalidate(guestsProvider(widget.id));
            },
            icon: const Icon(Icons.qr_code_scanner_rounded),
            label: const Text('Scan tickets'),
          ),
        ),
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(doorPinsProvider(widget.id));
          ref.invalidate(eventMoneyProvider(widget.id));
          final _ = await ref.refresh(guestsProvider(widget.id).future);
        },
        child: CustomScrollView(slivers: [
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
            sliver: SliverList.list(children: [
              Row(children: [number('${all.length}', 'tickets'), number('$inside', 'inside'), if (!e.isFree) number(naira(paid), 'sold')]),
              if (!e.isFree) ...[const SizedBox(height: 22), Text('Your money', style: context.text.headlineSmall), const SizedBox(height: 8), EventMoneyCard(e.id)],
              const SizedBox(height: 26),
              Text('Door helpers', style: context.text.headlineSmall),
              const SizedBox(height: 4),
              Text('Give a helper a PIN. They open this event in Plaza, tap "Work at the door" and type it.', style: context.text.bodyMedium?.copyWith(color: context.plaza.muted)),
              const SizedBox(height: 8),
              for (final p in ref.watch(doorPinsProvider(widget.id)).value ?? const <Map<String, dynamic>>[])
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text('${p['pin_code']}', style: context.text.titleLarge?.copyWith(letterSpacing: 4)),
                  subtitle: Text('${p['gate_label'] ?? 'Main gate'}'),
                  trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                    IconButton(
                      tooltip: 'Send PIN ${p['pin_code']}',
                      icon: const Icon(Icons.ios_share_rounded),
                      onPressed: () => SharePlus.instance.share(ShareParams(text: 'You\'re helping at the door of "${e.title}". Open the event in Plaza, tap "Work at the door" and type ${p['pin_code']}. Please don\'t pass it on.')),
                    ),
                    IconButton(tooltip: 'Switch off PIN ${p['pin_code']}', icon: const Icon(Icons.close_rounded), onPressed: () => _dropPin('${p['id']}')),
                  ]),
                ),
              Align(alignment: Alignment.centerLeft, child: TextButton.icon(onPressed: _busy ? null : () => _addPin(e), icon: const Icon(Icons.add_rounded), label: const Text('Make a door PIN'))),
              const SizedBox(height: 18),
              Text('Guests', style: context.text.headlineSmall),
              const SizedBox(height: 10),
              if (all.length > 8)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: TextField(onChanged: (v) => setState(() => _find = v.trim()), decoration: const InputDecoration(hintText: 'Find a guest', prefixIcon: Icon(Icons.search_rounded))),
                ),
              if (guests.hasError) ErrorState(onRetry: () => ref.invalidate(guestsProvider(widget.id))),
              if (guests.hasValue && all.isEmpty) Text('Nobody has a ticket yet.', style: context.text.bodyLarge),
            ]),
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
            sliver: SliverList.builder(
              itemCount: shown.length,
              itemBuilder: (_, i) => ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text('${shown[i]['user_name'] ?? 'Guest'}'),
                subtitle: Text(titleCase('${shown[i]['ticket_type'] ?? 'regular'}')),
                trailing: shown[i]['status'] == 'used' ? const Tag('Inside', tone: BadgeTone.verified) : null,
              ),
            ),
          ),
        ]),
      ),
    );
  }
}
