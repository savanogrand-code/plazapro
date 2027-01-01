import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException;
import '../../core/data/models/models.dart' show ListingKind;
import '../../core/motion/motion.dart';
import '../../core/motion/moves.dart';
import '../../core/motion/plaza_line.dart';
import '../../core/providers.dart';
import '../../core/theme/theme.dart';
import '../../core/theme/tokens.dart';
import '../../core/utils/format.dart';
import '../../core/widgets/ui.dart';
import '../create/create_listing_screen.dart' show refreshListing;
import '../create/post_signs.dart';
import '../create/post_style.dart';
import 'takeover_data.dart';

/// The person leaving sees how far it is. The host who was asked says yes or no.
class TakeoverPage extends ConsumerStatefulWidget {
  const TakeoverPage({super.key, required this.id});
  final String id;
  @override
  ConsumerState<TakeoverPage> createState() => _TakeoverPageState();
}

class _TakeoverPageState extends ConsumerState<TakeoverPage> {
  bool _busy = false;
  String get id => widget.id;

  Future<void> _do(String fn, Map<String, dynamic> args, String done) async {
    final say = ScaffoldMessenger.of(context);
    setState(() => _busy = true);
    try {
      await ref.read(supabaseProvider).rpc(fn, params: {'p_id': id, ...args});
      ref.invalidate(takeoverProvider(id));
      refreshListing(ref, ListingKind.housing, id);
      say.showSnackBar(SnackBar(content: Text(done)));
    } catch (e) {
      ref.invalidate(takeoverProvider(id));
      say.showSnackBar(SnackBar(content: Text(e is PostgrestException && (e.hint ?? '').isNotEmpty ? e.message : 'That didn’t work. Check your connection and try again.')));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _answer(Takeover t, bool yes) async {
    final who = t.name.split(' ').first;
    final sure = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(yes ? 'Agree to this?' : 'Say no?'),
        content: Text(yes ? 'People will see the room, and someone else can stay until ${fullDay(t.until)}. You can still meet them first.' : '$who will be told, and the room won’t go up.'),
        actions: [TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Go back')), FilledButton(onPressed: () => Navigator.pop(c, true), child: Text(yes ? 'I agree' : 'Say no'))],
      ),
    );
    if (sure == true && mounted) await _do('answer_takeover', {'p_yes': yes}, yes ? 'You agreed. We’ve told $who.' : 'You said no. We’ve told $who.');
  }

  @override
  Widget build(BuildContext context) => ref.watch(takeoverProvider(id)).when(
        loading: () => Scaffold(appBar: PlazaBar(), body: const PlazaLoader()),
        error: (_, _) => Scaffold(appBar: PlazaBar(), body: ErrorState(onRetry: () => ref.invalidate(takeoverProvider(id)))),
        data: (t) => t == null
            ? Scaffold(appBar: PlazaBar(), body: const EmptyState(icon: Icons.key_off_rounded, title: 'Nothing to see here', message: 'Only the person leaving and their landlord can open this page.'))
            : _page(context, t),
      );

  Widget _page(BuildContext context, Takeover t) {
    final waiting = t.state == 'waiting', who = t.name.split(' ').first;
    final Widget? bar = _busy
        ? const FilledButton(onPressed: null, child: Text('One moment…'))
        : t.mine
        ? switch (t.state) {
            'waiting' || 'checking' => OutlinedButton(onPressed: () => _do('set_takeover', {'p_up': false}, 'Cancelled. Nobody will see it.'), child: const Text('Cancel this')),
            'live' => FilledButton(onPressed: () => context.push('/housing/$id'), child: const Text('See your room')),
            _ => null,
          }
        : waiting
        ? Row(children: [
            Expanded(child: OutlinedButton(onPressed: () => _answer(t, false), child: const Text('No'))),
            const SizedBox(width: 12),
            Expanded(child: FilledButton(onPressed: () => _answer(t, true), child: const Text('I agree'))),
          ])
        : null;
    final (head, sub) = t.mine
        ? switch (t.state) {
            'waiting' when t.asksHost => ('We asked your landlord', '${t.landlord ?? 'They'} got a message on Plaza. We’ll tell you what they say.'),
            'waiting' => ('We’re calling your landlord', 'Our team calls ${t.landlord ?? 'them'} to ask. We’ll tell you what they say.'),
            'checking' => ('Your landlord agreed', 'Our team looks at it next. It won’t be long.'),
            'refused' => ('Your landlord said no', 'Talk to them first. You can ask again when you’ve agreed.'),
            'live' => ('Your room is up', 'People can see it and chat you.'),
            'down' => ('It isn’t going up', 'Our team couldn’t put this up. Contact support if you think that’s wrong.'),
            _ => ('This is closed', 'Nobody can see the room.'),
          }
        : switch (t.state) {
            'waiting' => ('Do you agree to this?', '$who is leaving early and wants someone else to take over their room. It only goes up if you say yes.'),
            'refused' => ('You said no', 'The room isn’t on Plaza.'),
            'live' || 'checking' => ('You agreed', 'Someone else can stay until ${fullDay(t.until)}.'),
            _ => ('This is closed', '$who doesn’t need an answer any more.'),
          };
    return Theme(
      data: postTheme(Theme.of(context), PostKind.place),
      child: Builder(
        builder: (context) => Scaffold(
          appBar: PlazaBar(backgroundColor: PostKind.place.pop, foregroundColor: PColors.ink),
          bottomNavigationBar: bar == null ? null : SafeArea(child: Center(heightFactor: 1, child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 640), child: Padding(padding: const EdgeInsets.fromLTRB(20, 8, 20, 12), child: SizedBox(width: double.infinity, child: bar))))),
          body: PlazaRefresh(
            onRefresh: () => ref.refresh(takeoverProvider(id).future),
            child: ListView(padding: const EdgeInsets.only(bottom: 32), children: [
              ColoredBox(
                color: PostKind.place.pop,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 4, 20, 26),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 420),
                      child: SizedBox(
                        width: double.infinity,
                        child: FittedBox(
                          child: Padding(
                            padding: const EdgeInsets.all(6),
                            child: Swing(
                              degrees: 3,
                              child: ToLetBoard(says: 'TAKE OVER', photo: t.photo == null ? null : NetImage(t.photo), title: t.title, price: naira(t.price).replaceFirst('₦', ''), period: 'for ${stayLength(t.from, t.until)}', place: t.address),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 640),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 22, 20, 0),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      Semantics(header: true, child: Text(head, style: context.text.headlineMedium)),
                      const SizedBox(height: 6),
                      Text(sub, style: context.text.bodyLarge),
                      const SizedBox(height: 20),
                      if (t.mine && const {'waiting', 'checking', 'live'}.contains(t.state)) _Steps(t),
                      if (!t.mine)
                        Card(
                          clipBehavior: Clip.antiAlias,
                          child: ListTile(
                            onTap: () => context.push('/people/${t.ownerId}'),
                            leading: Avatar(url: t.avatar, initials: t.name.isEmpty ? '·' : t.name[0].toUpperCase()),
                            title: Text(t.name),
                            subtitle: const Text('Is leaving the room'),
                            trailing: const Icon(Icons.chevron_right_rounded),
                          ),
                        ),
                      const SizedBox(height: 16),
                      Card(
                        child: Column(children: [
                          for (final (icon, label, value) in [
                            (Icons.meeting_room_outlined, 'Room', t.title),
                            (Icons.place_outlined, 'Where', t.address),
                            (Icons.login_rounded, 'Move in', t.from == null ? 'Now' : 'From ${fullDay(t.from!)}'),
                            (Icons.event_busy_outlined, 'Rent is paid until', fullDay(t.until)),
                            (Icons.payments_outlined, 'They ask for', '${naira(t.price)} for ${stayLength(t.from, t.until)}'),
                          ])
                            ListTile(leading: Icon(icon, color: context.plaza.accentText), title: Text(label, style: context.text.bodySmall), subtitle: Text(value, style: context.text.titleMedium)),
                        ]),
                      ),
                      if (t.about.isNotEmpty) ...[const SizedBox(height: 16), Text(t.about, style: context.text.bodyLarge)],
                    ]),
                  ),
                ),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

/// Asked, agreed, up.
class _Steps extends StatelessWidget {
  const _Steps(this.t);
  final Takeover t;

  @override
  Widget build(BuildContext context) {
    final at = switch (t.state) { 'waiting' => 1, 'checking' => 2, _ => 3 };
    return Column(children: [
      for (final (i, s) in const ['You sent it', 'Your landlord agrees', 'It’s on Plaza'].indexed)
        Enter(
          index: i,
          child: Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Row(children: [
              Icon(i < at ? Icons.check_circle_rounded : i == at ? Icons.hourglass_top_rounded : Icons.circle_outlined, color: i <= at ? context.plaza.accentText : context.plaza.muted),
              const SizedBox(width: 12),
              Expanded(child: Text(s, style: i <= at ? context.text.titleMedium : context.text.bodyLarge?.copyWith(color: context.plaza.muted))),
            ]),
          ),
        ),
    ]);
  }
}
