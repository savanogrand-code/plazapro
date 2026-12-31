import 'dart:async';
import 'dart:math';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException;
import '../../core/motion/celebrate.dart';
import '../../core/data/models/models.dart';
import '../../core/data/models/offer.dart';
import '../../core/photos/photo_field.dart';
import '../../core/photos/photos.dart';
import '../../core/providers.dart';
import '../../core/theme/theme.dart';
import '../../core/theme/tokens.dart';
import '../../core/utils/contact.dart';
import '../../core/utils/format.dart';
import '../../core/utils/naira_input.dart';
import '../../core/widgets/ui.dart';

final offersProvider = StreamProvider.autoDispose.family<List<Offer>, String>((ref, chat) => ref.watch(repoProvider).offers(chat));
final chatNumbersProvider = FutureProvider.autoDispose.family<ChatNumbers, String>((ref, chat) => ref.watch(repoProvider).chatNumbers(chat));
final meetupSpotsProvider = FutureProvider<List<String>>((ref) => ref.watch(repoProvider).meetupSpots());

String newId() {
  final r = Random.secure(), b = [for (var i = 0; i < 16; i++) r.nextInt(256)];
  b[6] = b[6] & 0x0f | 0x40;
  b[8] = b[8] & 0x3f | 0x80;
  final h = b.map((x) => x.toRadixString(16).padLeft(2, '0')).join();
  return '${h.substring(0, 8)}-${h.substring(8, 12)}-${h.substring(12, 16)}-${h.substring(16, 20)}-${h.substring(20)}';
}

/// The server explains its own refusals; anything else is most likely the connection.
String chatProblem(Object e, String other) =>
    e is PostgrestException && (const {'blocked', 'person_gone', 'no_phone'}.contains(e.hint) || (e.hint ?? '').startsWith('offer_')) ? e.message : other;

// ── Pictures and voice notes on their way ───────────────────────────────────
class Outgoing {
  const Outgoing(this.id, this.chat, this.bytes, {this.ending = 'jpg', this.problem});
  final String id, chat;
  final Uint8List bytes;

  /// Of the file: jpg for a picture, m4a or webm for a voice note.
  final String ending;
  bool get voice => ending != 'jpg';

  /// Null while it's being sent.
  final String? problem;
}

/// Pictures and voice notes that haven't arrived yet. They stay when someone leaves the chat, so a failed one can be sent again.
class Outbox extends Notifier<List<Outgoing>> {
  @override
  List<Outgoing> build() {
    ref.watch(currentUserIdProvider); // another account starts empty
    return const [];
  }

  Future<void> send(String chat, Uint8List bytes, {String ending = 'jpg'}) => _go(Outgoing(newId(), chat, bytes, ending: ending));
  Future<void> again(Outgoing p) => _go(Outgoing(p.id, p.chat, p.bytes, ending: p.ending));
  void drop(String id) => state = [for (final p in state) if (p.id != id) p];

  Future<void> _go(Outgoing p) async {
    state = [for (final x in state) if (x.id != p.id) x, p];
    final repo = ref.read(repoProvider);
    try {
      // Slow data gets two minutes. After that it's better to say so.
      final message = await repo.uploadChatFile(p.chat, p.id, p.bytes, p.ending).timeout(const Duration(minutes: 2));
      await repo.sendOnce(p.chat, p.id, message).timeout(const Duration(seconds: 30));
      // It stays until the chat shows the real one; this is for when live updates are off
      Timer(const Duration(seconds: 8), () {
        if (ref.mounted) drop(p.id);
      });
    } catch (e) {
      if (!ref.mounted || !state.any((x) => x.id == p.id)) return;
      state = [for (final x in state) x.id == p.id ? Outgoing(p.id, p.chat, p.bytes, ending: p.ending, problem: chatProblem(e, 'Not sent')) : x];
    }
  }
}

final outboxProvider = NotifierProvider<Outbox, List<Outgoing>>(Outbox.new);

class SendingBubble extends ConsumerWidget {
  const SendingBubble(this.p, {super.key});
  final Outgoing p;

  @override
  Widget build(BuildContext context, WidgetRef ref) => Align(
        alignment: Alignment.centerRight,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 3),
          child: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
            if (p.voice)
              Container(
                padding: const EdgeInsets.fromLTRB(14, 12, 18, 12),
                decoration: BoxDecoration(color: context.colors.primary.withValues(alpha: .6), borderRadius: PRadius.all(PRadius.lg)),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Icon(Icons.mic_rounded, color: context.colors.onPrimary),
                  const SizedBox(width: 10),
                  Text('Voice note', style: TextStyle(color: context.colors.onPrimary, fontWeight: FontWeight.w600)),
                ]),
              )
            else
            Semantics(
              image: true,
              label: p.problem == null ? 'Picture, sending' : 'Picture, not sent',
              child: ClipRRect(
                borderRadius: PRadius.all(PRadius.lg),
                child: Stack(alignment: Alignment.center, children: [
                  Image.memory(p.bytes, width: 220, height: 180, fit: BoxFit.cover, opacity: const AlwaysStoppedAnimation(.6), gaplessPlayback: true),
                  if (p.problem == null) const SizedBox.square(dimension: 34, child: CircularProgressIndicator(strokeWidth: 3, color: Colors.white)),
                ]),
              ),
            ),
            if (p.problem == null)
              Padding(padding: const EdgeInsets.only(top: 4), child: Text('Sending…', style: context.text.bodySmall))
            else
              Row(mainAxisSize: MainAxisSize.min, children: [
                Flexible(child: Text(p.problem!, style: context.text.bodySmall?.copyWith(color: context.colors.error))),
                TextButton(onPressed: () => ref.read(outboxProvider.notifier).again(p), child: const Text('Try again')),
                IconButton(tooltip: p.voice ? 'Remove voice note' : 'Remove picture', onPressed: () => ref.read(outboxProvider.notifier).drop(p.id), icon: const Icon(Icons.close_rounded, size: 20)),
              ]),
          ]),
        ),
      );
}

// ── The + button ────────────────────────────────────────────
class ChatTools extends ConsumerWidget {
  const ChatTools({super.key, required this.conv, required this.name, this.listing});
  final Conversation conv;
  final String name;
  final Listing? listing;

  @override
  Widget build(BuildContext context, WidgetRef ref) => IconButton(
        tooltip: 'Photo, offer and more',
        icon: const Icon(Icons.add_circle_outline_rounded),
        onPressed: () async {
          FocusScope.of(context).unfocus();
          final l = listing, me = ref.read(currentUserIdProvider);
          final shared = ref.read(chatNumbersProvider(conv.id)).value?.mine ?? false;
          final agreed = (ref.read(offersProvider(conv.id)).value ?? const []).any((o) => o.agreed && o.listingId == l?.id && o.buyerId == me);
          final pick = await showModalBottomSheet<String>(
            context: context,
            showDragHandle: true,
            useSafeArea: true,
            isScrollControlled: true,
            builder: (c) {
              Widget row(String key, IconData icon, String title, String sub) => ListTile(
                    contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 2),
                    leading: Container(
                      width: 46,
                      height: 46,
                      decoration: BoxDecoration(color: c.plaza.accentSoft, borderRadius: PRadius.all(PRadius.md)),
                      child: Icon(icon, color: c.plaza.accentText),
                    ),
                    title: Text(title, style: c.text.titleMedium),
                    subtitle: Text(sub, style: c.text.bodySmall),
                    onTap: () => Navigator.pop(c, key),
                  );
              return SingleChildScrollView(
                padding: const EdgeInsets.only(bottom: 16),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  row('photo', Icons.photo_camera_outlined, 'Photo', 'Only the two of you can see it'),
                  if (l != null && l.ownerId != me && l.status == 'active' && !agreed) row('offer', Icons.sell_outlined, 'Send an offer', 'Asking price: ${naira(l.price)}'),
                  row('meet', Icons.place_outlined, 'Suggest a place to meet', 'Somewhere busy, in daylight'),
                  shared
                      ? row('hide', Icons.phone_disabled_outlined, 'Stop sharing my number', '$name can see it now')
                      : row('number', Icons.phone_outlined, 'Share my number', 'Only $name will see it'),
                ]),
              );
            },
          );
          if (pick == null || !context.mounted) return;
          switch (pick) {
            case 'photo':
              await _photo(context, ref);
            case 'offer':
              await _sheet(context, (_) => _OfferSheet(conv.id, l!));
            case 'meet':
              await _sheet(context, (_) => _MeetSheet(conv.id));
            default:
              await _number(context, ref, pick == 'number');
          }
        },
      );

  Future<void> _sheet(BuildContext context, WidgetBuilder b) => showModalBottomSheet<void>(context: context, isScrollControlled: true, showDragHandle: true, useSafeArea: true, builder: b);

  Future<void> _photo(BuildContext context, WidgetRef ref) async {
    final outbox = ref.read(outboxProvider.notifier);
    try {
      final f = (await pickPhotos(context, room: 1)).firstOrNull;
      if (f == null) return;
      final jpeg = await preparePhoto(f, maxSide: 1280);
      if (!context.mounted) return;
      final yes = await showModalBottomSheet<bool>(
        context: context,
        isScrollControlled: true,
        showDragHandle: true,
        useSafeArea: true,
        builder: (c) => Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Flexible(child: ClipRRect(borderRadius: PRadius.all(PRadius.lg), child: Image.memory(jpeg, fit: BoxFit.contain, semanticLabel: 'The picture you chose'))),
            const SizedBox(height: 16),
            FilledButton.icon(onPressed: () => Navigator.pop(c, true), icon: const Icon(Icons.arrow_upward_rounded), label: Text('Send to $name')),
          ]),
        ),
      );
      if (yes == true) unawaited(outbox.send(conv.id, jpeg));
    } catch (e) {
      if (context.mounted) _say(context, e is PhotoProblem ? e.message : 'Couldn’t open that photo. Try again.');
    }
  }

  Future<void> _number(BuildContext context, WidgetRef ref, bool on) async {
    final mine = ref.read(myProfileProvider).value?.phoneNumber ?? '';
    if (on) {
      final add = mine.isEmpty;
      final yes = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          title: Text(add ? 'Add your number first' : 'Share your number with $name?'),
          content: Text(add ? 'Your profile has no phone number yet.' : 'They’ll be able to call $mine or message it on WhatsApp. You can stop sharing later, but they may have saved it.'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
            FilledButton(onPressed: () => Navigator.pop(c, true), child: Text(add ? 'Open my profile' : 'Share it')),
          ],
        ),
      );
      if (yes != true || !context.mounted) return;
      if (add) return context.push('/profile/edit').ignore();
    }
    try {
      await ref.read(repoProvider).shareNumber(conv.id, on);
      if (context.mounted) ref.invalidate(chatNumbersProvider(conv.id));
      if (context.mounted && !on) _say(context, '$name can’t see your number here any more.');
    } catch (e) {
      if (context.mounted) _say(context, chatProblem(e, 'That didn’t work. Check your connection and try again.'));
    }
  }
}

void _say(BuildContext context, String s) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      behavior: SnackBarBehavior.floating,
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 88), // above the message box
      content: Text(s),
    ));

class _OfferSheet extends ConsumerStatefulWidget {
  const _OfferSheet(this.chat, this.listing);
  final String chat;
  final Listing listing;
  @override
  ConsumerState<_OfferSheet> createState() => _OfferSheetState();
}

class _OfferSheetState extends ConsumerState<_OfferSheet> {
  final _amount = TextEditingController();
  bool _busy = false;
  String? _problem;

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  /// 5, 10 and 15 percent off, in round numbers.
  List<int> get _ideas {
    final p = widget.listing.price, step = p >= 100000 ? 5000 : p >= 20000 ? 1000 : p >= 2000 ? 100 : 50;
    return {for (final off in const [.95, .9, .85]) (p * off / step).round() * step}.where((x) => x > 0 && x < p).toList();
  }

  Future<void> _send() async {
    final n = nairaValue(_amount.text);
    if (n < 1) return setState(() => _problem = 'Enter how much you want to pay.');
    setState(() => (_busy = true, _problem = null));
    try {
      await ref.read(repoProvider).makeOffer(widget.chat, n);
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) setState(() => (_busy = false, _problem = chatProblem(e, 'Your offer didn’t go through. Check your connection and try again.')));
    }
  }

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + MediaQuery.viewInsetsOf(context).bottom),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('Send an offer', style: context.text.headlineSmall),
          const SizedBox(height: 4),
          Text('${widget.listing.title} is listed for ${naira(widget.listing.price)}.', style: context.text.bodyMedium?.copyWith(color: context.plaza.muted)),
          const SizedBox(height: 16),
          TextField(
            controller: _amount,
            autofocus: true,
            keyboardType: TextInputType.number,
            inputFormatters: [NairaFormatter()],
            style: context.text.headlineMedium,
            onSubmitted: (_) => _busy ? null : _send(),
            decoration: const InputDecoration(labelText: 'Your offer', prefixText: '₦ '),
          ),
          const SizedBox(height: 12),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final n in _ideas) Pill(label: naira(n), selected: nairaValue(_amount.text) == n, onTap: () => setState(() => _amount.text = groupThousands('$n'))),
          ]),
          if (_problem != null)
            Padding(padding: const EdgeInsets.only(top: 12), child: Semantics(liveRegion: true, child: Text(_problem!, style: context.text.bodyMedium?.copyWith(color: context.colors.error)))),
          const SizedBox(height: 18),
          FilledButton(onPressed: _busy ? null : _send, child: Text(_busy ? 'Sending…' : 'Send offer')),
          const SizedBox(height: 10),
          Text('No money moves in Plaza. See it in person before you pay.', textAlign: TextAlign.center, style: context.text.bodySmall),
        ]),
      );
}

class _MeetSheet extends ConsumerStatefulWidget {
  const _MeetSheet(this.chat);
  final String chat;
  @override
  ConsumerState<_MeetSheet> createState() => _MeetSheetState();
}

class _MeetSheetState extends ConsumerState<_MeetSheet> {
  final _place = TextEditingController();
  final _id = newId();
  bool _busy = false;
  String? _problem;

  @override
  void dispose() {
    _place.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final place = _place.text.replaceAll(RegExp(r'[\[\]\s]+'), ' ').trim();
    if (place.isEmpty) return setState(() => _problem = 'Choose a place, or type one.');
    setState(() => (_busy = true, _problem = null));
    try {
      await ref.read(repoProvider).sendOnce(widget.chat, _id, '[MEETUP:$place]');
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) setState(() => (_busy = false, _problem = chatProblem(e, 'That didn’t go through. Check your connection and try again.')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final spots = ref.watch(meetupSpotsProvider).value ?? const <String>[];
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + MediaQuery.viewInsetsOf(context).bottom),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text('Where should you meet?', style: context.text.headlineSmall),
        const SizedBox(height: 4),
        Text('Pick somewhere busy, in daylight. Take a friend along if you can.', style: context.text.bodyMedium?.copyWith(color: context.plaza.muted)),
        const SizedBox(height: 16),
        if (spots.isNotEmpty) ...[
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final s in spots) Pill(label: s, icon: Icons.place_outlined, selected: _place.text == s, onTap: () => setState(() => _place.text = s)),
          ]),
          const SizedBox(height: 14),
        ],
        TextField(
          controller: _place,
          textCapitalization: TextCapitalization.sentences,
          inputFormatters: [LengthLimitingTextInputFormatter(100)],
          onChanged: (_) => setState(() {}),
          decoration: const InputDecoration(labelText: 'Place and time', hintText: 'Library gate, 2pm tomorrow'),
        ),
        if (_problem != null)
          Padding(padding: const EdgeInsets.only(top: 12), child: Semantics(liveRegion: true, child: Text(_problem!, style: context.text.bodyMedium?.copyWith(color: context.colors.error)))),
        const SizedBox(height: 18),
        FilledButton(onPressed: _busy ? null : _send, child: Text(_busy ? 'Sending…' : 'Suggest it')),
      ]),
    );
  }
}

// ── What the other side sees ────────────────────────────────
/// The state of an offer inside its bubble, with the buttons that person may use.
class OfferState extends ConsumerStatefulWidget {
  const OfferState(this.offer, {super.key, required this.color});
  final Offer offer;
  final Color color;
  @override
  ConsumerState<OfferState> createState() => _OfferStateState();
}

class _OfferStateState extends ConsumerState<OfferState> {
  bool _busy = false;

  Future<bool> _do(Future<void> Function() run) async {
    setState(() => _busy = true);
    var done = false;
    try {
      await run();
      done = true;
    } catch (e) {
      if (mounted) _say(context, chatProblem(e, 'That didn’t work. Check your connection and try again.'));
    }
    if (!mounted) return done;
    // The live update normally brings the answer; this is for when it doesn't
    final chat = GoRouterState.of(context).pathParameters['id'];
    if (chat != null) ref.invalidate(offersProvider(chat));
    setState(() => _busy = false);
    return done;
  }

  Future<void> _accept(Offer o) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text('Accept ${naira(o.amount)}?'),
        content: const Text('Both of you will see that the price is agreed. Then choose a place to meet.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Not yet')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Accept')),
        ],
      ),
    );
    if (yes != true || !mounted) return;
    if (await _do(() => ref.read(repoProvider).answerOffer(o.id, true)) && mounted) celebrate(context, 'Deal!');
  }

  @override
  Widget build(BuildContext context) {
    final o = widget.offer, repo = ref.read(repoProvider), seller = o.sellerId == ref.watch(currentUserIdProvider);
    final small = TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: widget.color.withValues(alpha: .85));
    if (o.waiting && seller) {
      return Padding(
        padding: const EdgeInsets.only(top: 10),
        child: Wrap(spacing: 8, runSpacing: 8, children: [
          FilledButton(style: FilledButton.styleFrom(minimumSize: const Size(0, 44)), onPressed: _busy ? null : () => _accept(o), child: const Text('Accept')),
          OutlinedButton(style: OutlinedButton.styleFrom(minimumSize: const Size(0, 44)), onPressed: _busy ? null : () => _do(() => repo.answerOffer(o.id, false)), child: const Text('Say no')),
        ]),
      );
    }
    if (o.waiting) {
      return Row(mainAxisSize: MainAxisSize.min, children: [
        Flexible(child: Text('Waiting for an answer', style: small)),
        TextButton(
          style: TextButton.styleFrom(foregroundColor: widget.color, minimumSize: const Size(0, 44)),
          onPressed: _busy ? null : () => _do(() => repo.withdrawOffer(o.id)),
          child: const Text('Take back'),
        ),
      ]);
    }
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        if (o.agreed) ...[Icon(Icons.check_circle_rounded, size: 17, color: widget.color), const SizedBox(width: 5)],
        Flexible(child: Text(o.agreed ? 'Accepted' : o.status == 'cancelled' ? 'No longer open' : 'Not accepted', style: small)),
      ]),
    );
  }
}

/// Stays on top of the chat once a price is agreed.
class AgreedStrip extends ConsumerWidget {
  const AgreedStrip(this.conv, {super.key});
  final Conversation conv;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final o = (ref.watch(offersProvider(conv.id)).value ?? const <Offer>[]).where((o) => o.agreed && o.listingId == conv.listingId).lastOrNull;
    if (o == null) return const SizedBox.shrink();
    return Container(
      width: double.infinity,
      color: context.plaza.verifiedSoft,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      child: Row(children: [
        Icon(Icons.handshake_outlined, size: 20, color: context.plaza.verified),
        const SizedBox(width: 10),
        Expanded(child: Text('Price agreed: ${naira(o.amount)}', style: context.text.titleSmall?.copyWith(color: context.plaza.verified))),
      ]),
    );
  }
}

/// Shows only when the other person shared their number.
class CallButton extends ConsumerWidget {
  const CallButton({super.key, required this.chat, required this.name});
  final String chat, name;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final raw = ref.watch(chatNumbersProvider(chat)).value?.theirs, n = intlNumber(raw);
    if (raw == null) return const SizedBox.shrink();
    return IconButton(
      tooltip: 'Call or WhatsApp',
      icon: const Icon(Icons.phone_outlined),
      onPressed: () => showModalBottomSheet<void>(
        context: context,
        showDragHandle: true,
        builder: (c) => SafeArea(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text('$name’s number', style: c.text.bodyMedium?.copyWith(color: c.plaza.muted)),
            Text(raw, style: c.text.headlineSmall),
            const SizedBox(height: 8),
            if (n != null) ...[
              ListTile(leading: const Icon(Icons.phone_outlined), title: const Text('Call'), onTap: () {
                Navigator.pop(c);
                callNumber(context, n);
              }),
              ListTile(leading: const Icon(Icons.chat_outlined), title: const Text('WhatsApp'), onTap: () {
                Navigator.pop(c);
                openWhatsApp(context, n, 'Hello, we were chatting on Plaza.');
              }),
            ],
            ListTile(
              leading: const Icon(Icons.copy_rounded),
              title: const Text('Copy'),
              onTap: () {
                Clipboard.setData(ClipboardData(text: raw));
                Navigator.pop(c);
              },
            ),
            const SizedBox(height: 8),
          ]),
        ),
      ),
    );
  }
}
