import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import '../../core/config/env.dart';
import '../../core/providers.dart';
import '../../core/theme/theme.dart';
import '../../core/theme/tokens.dart';
import '../../core/utils/format.dart';
import '../../core/widgets/ui.dart';
import 'checkout_sheet.dart';
import '../../core/motion/plaza_line.dart';

/// The parts of Plaza whose posts can be boosted, and where they are kept.
const boostTables = {
  'market': 'marketplace_listings',
  'housing': 'listings',
  'roommates': 'roommate_requests',
  'events': 'campus_events',
  'services': 'campus_services',
  'food': 'kitchen_chefs',
};

typedef BoostTier = ({int days, int price});
typedef BoostOffer = ({List<BoostTier> tiers, DateTime? until});

/// An event that is over soon doesn't need a long boost: keep the shortest one that reaches the day, and everything below it.
List<BoostTier> usefulTiers(List<BoostTier> all, DateTime? eventDate, DateTime? until, DateTime now) {
  if (eventDate == null) return all;
  final from = until != null && until.isAfter(now) ? until : now;
  final hours = eventDate.difference(from).inHours;
  if (hours <= 0) return const [];
  final enough = all.indexWhere((t) => t.days * 24 >= hours);
  return enough < 0 ? all : all.sublist(0, enough + 1);
}

final _offerProvider = FutureProvider.autoDispose.family<BoostOffer, ({String section, String id})>((ref, post) async {
  final db = ref.watch(supabaseProvider);
  final p = await db.from(boostTables[post.section]!).select('campus_id,featured_until${post.section == 'events' ? ',event_date' : ''}').eq('id', post.id).single();
  final r = await db.from('prices').select('boosts').eq('campus_id', p['campus_id'] as Object).maybeSingle();
  DateTime? at(String k) => p[k] == null ? null : DateTime.parse('${p[k]}');
  final now = DateTime.now(), until = at('featured_until');
  final tiers = [for (final b in r?['boosts'] as List? ?? const []) (days: (b['days'] as num).toInt(), price: (b['price'] as num).toInt())]..sort((a, b) => a.days.compareTo(b.days));
  return (tiers: usefulTiers(tiers, at('event_date'), until, now), until: until != null && until.isAfter(now) ? until : null);
});

/// "Boost" on a post that is yours and live. Not in the lite web app, which takes no payments.
class BoostButton extends StatelessWidget {
  const BoostButton({super.key, required this.section, required this.id, required this.title, required this.boosted, required this.onBoosted, this.filled = false});
  final String section, id, title;
  final bool boosted, filled;
  final VoidCallback onBoosted;

  static bool get available => !Env.lite;

  @override
  Widget build(BuildContext context) {
    Future<void> go() async {
      final say = ScaffoldMessenger.of(context);
      if (!await showBoostSheet(context, section: section, id: id, title: title)) return;
      say.showSnackBar(const SnackBar(content: Text("Your boost is on. It's at the top now.")));
      onBoosted();
    }

    const icon = Icon(Icons.bolt_rounded, size: 20);
    final label = Text(boosted ? 'Extend boost' : 'Boost');
    return filled ? FilledButton.icon(onPressed: go, icon: icon, label: label) : OutlinedButton.icon(onPressed: go, icon: icon, label: label);
  }
}

/// Pick how long, then pay. True once the payment is confirmed.
Future<bool> showBoostSheet(BuildContext context, {required String section, required String id, required String title}) async {
  final pick = await showModalBottomSheet<BoostTier>(context: context, isScrollControlled: true, builder: (_) => _BoostSheet(section, id));
  if (pick == null || !context.mounted) return false;
  final r = await showCheckout(
    context,
    title: 'Boost · ${pick.days} ${pick.days == 1 ? 'day' : 'days'}',
    subtitle: title,
    amount: pick.price,
    purpose: 'listing_bump',
    metadata: {'section': section, 'listing_id': id, 'bump_days': pick.days},
  );
  return r?.ok ?? false;
}

class _BoostSheet extends ConsumerStatefulWidget {
  const _BoostSheet(this.section, this.id);
  final String section, id;
  @override
  ConsumerState<_BoostSheet> createState() => _BoostSheetState();
}

class _BoostSheetState extends ConsumerState<_BoostSheet> {
  BoostTier? _picked;

  static const _where = {
    'market': 'Your item goes on the stage at the top of Home, and shows first in the market.',
    'housing': 'Your lodge goes on the stage at the top of Home, and shows first in Housing.',
    'roommates': 'Your post goes on the stage at the top of Home, and shows first in Roommates.',
    'events': 'Your event goes on the stage at the top of Home, and shows first in Events.',
    'services': 'Your service goes on the stage at the top of Home, and shows first in Services.',
    'food': 'Your kitchen goes on the stage at the top of Home, and shows first in Food.',
  };

  Widget _tier(BuildContext context, BoostTier t, bool on) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Semantics(
          inMutuallyExclusiveGroup: true,
          selected: on,
          button: true,
          child: InkWell(
            borderRadius: PRadius.all(PRadius.md),
            onTap: () => setState(() => _picked = t),
            child: AnimatedContainer(
              duration: PMotion.fast,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: on ? context.plaza.accentSoft : context.colors.surface,
                borderRadius: PRadius.all(PRadius.md),
                border: Border.all(color: on ? context.colors.primary : context.plaza.line, width: on ? 1.6 : 1),
              ),
              child: Row(children: [
                Icon(on ? Icons.radio_button_checked_rounded : Icons.radio_button_off_rounded, color: on ? context.colors.primary : context.plaza.muted),
                const SizedBox(width: 12),
                Expanded(child: Text('${t.days} ${t.days == 1 ? 'day' : 'days'}', style: context.text.titleMedium)),
                Text(naira(t.price), style: context.text.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
              ]),
            ),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final key = (section: widget.section, id: widget.id);
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: ref.watch(_offerProvider(key)).when(
              loading: () => const Padding(padding: EdgeInsets.all(40), child: PlazaLoader()),
              error: (_, _) => ErrorState(onRetry: () => ref.invalidate(_offerProvider(key))),
              data: (o) {
                final sel = _picked ?? (o.tiers.isEmpty ? null : o.tiers[o.tiers.length ~/ 2]);
                return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(o.until == null ? 'Go to the top' : 'Stay at the top', style: context.text.headlineSmall),
                  const SizedBox(height: 4),
                  Text(
                    o.until == null
                        ? '${_where[widget.section]} People see that it is featured.'
                        : 'Your boost runs until ${DateFormat('EEE d MMM, HH:mm').format(o.until!.toLocal())}. More days are added after that.',
                    style: context.text.bodyMedium?.copyWith(color: context.plaza.muted),
                  ),
                  const SizedBox(height: 16),
                  if (sel == null)
                    Text(o.until == null ? "Boosts aren't on sale here right now." : 'It already lasts long enough.', style: context.text.bodyLarge)
                  else ...[
                    for (final t in o.tiers) _tier(context, t, t == sel),
                    const SizedBox(height: 6),
                    SizedBox(width: double.infinity, child: FilledButton(onPressed: () => Navigator.pop(context, sel), child: Text('Continue with ${naira(sel.price)}'))),
                    const SizedBox(height: 10),
                    Text('Boosted posts take turns at the front of Home. In its own section the newest boost shows first. A boost stays with this post, also if you take it down.', style: context.text.bodySmall),
                  ],
                ]);
              },
            ),
      ),
    );
  }
}
