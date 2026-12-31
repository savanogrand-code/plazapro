import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException;
import '../../core/motion/motion.dart';
import '../../core/providers.dart';
import '../../core/tapped.dart';
import '../../core/theme/theme.dart';
import '../../core/theme/tokens.dart';
import '../../core/utils/format.dart';
import '../../core/widgets/post_filter.dart';
import '../../core/widgets/sign_in_prompt.dart';
import '../../core/widgets/ui.dart';
import '../create/post_style.dart';
import '../home/home_cards.dart' show PostStrip;
import 'wanted_data.dart';

void openWanted(BuildContext context, Wanted w) => openPost(context, '/wanted/${w.id}', w.id, w);

/// A small poster: what someone needs, what they'll pay, and who they are.
class WantedCard extends StatelessWidget {
  const WantedCard(this.w, {super.key, this.width});
  final Wanted w;
  final double? width;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: width,
        child: Semantics(
          button: true,
          child: Press(
            child: Material(
              color: PostKind.wanted.pop,
              borderRadius: PRadius.all(18),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: () => openWanted(context, w),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(w.what, maxLines: 2, overflow: TextOverflow.ellipsis, style: signFont(20)),
                    const Spacer(),
                    const SizedBox(height: 10),
                    Text(w.price, maxLines: 1, overflow: TextOverflow.ellipsis, style: context.text.titleMedium?.copyWith(color: PostKind.wanted.deep)),
                    const SizedBox(height: 8),
                    Row(children: [
                      Avatar(url: w.photo, initials: w.name.isEmpty ? '·' : w.name[0].toUpperCase(), size: 24),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text([w.name.split(' ').first, if (w.area.isNotEmpty) w.area else timeAgo(w.createdAt)].join(' · '),
                            maxLines: 1, overflow: TextOverflow.ellipsis, style: context.text.bodySmall?.copyWith(color: PColors.ink)),
                      ),
                    ]),
                  ]),
                ),
              ),
            ),
          ),
        ),
      );
}

double wantedCardHeight(BuildContext context) => 74 + 92 * MediaQuery.textScalerOf(context).scale(14) / 14;

/// On Home: what people nearby are looking for, or a way to be the first to ask.
class WantedRail extends ConsumerWidget {
  const WantedRail({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final all = ref.watch(wantedFeedProvider(allWanted)).value?.items;
    if (all == null) return const SizedBox.shrink();
    void ask() => ref.read(currentUserIdProvider) == null ? showSignInPrompt(context, 'Sign in to ask for something') : context.push('/wanted/new');
    final strip = PostStrip(kind: PostKind.wanted, title: 'Can’t find it? Ask.', sub: 'Say what you need, and people who have it will chat you.', action: 'Ask', onTap: ask);
    if (all.isEmpty) return strip;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      SectionHeader('People are looking for', action: 'See all', onAction: () => context.push('/wanted')),
      SizedBox(
        height: wantedCardHeight(context),
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          padding: PSpace.page,
          itemCount: all.length.clamp(0, 10),
          separatorBuilder: (_, _) => const SizedBox(width: 12),
          itemBuilder: (_, i) => Enter(id: 'wanted:${all[i].id}', index: i, child: WantedCard(all[i], width: 212)),
        ),
      ),
      Transform.translate(offset: const Offset(0, -14), child: strip),
    ]);
  }
}

/// Saves or drops the alert for [s], and says what happened.
Future<void> toggleAlert(BuildContext context, WidgetRef ref, Search s, SavedSearch? saved) async {
  if (ref.read(currentUserIdProvider) == null) return showSignInPrompt(context, 'Sign in to get alerts');
  final say = ScaffoldMessenger.of(context);
  final router = GoRouter.of(context);
  void tell(String text) => say
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text), action: SnackBarAction(label: 'Your alerts', onPressed: () => router.push('/wanted/mine'))));
  try {
    final all = ref.read(savedSearchesProvider.notifier);
    if (saved == null) {
      await all.add(s);
      tell('Done. We’ll tell you when one is posted.');
    } else {
      await all.remove(saved.id);
      tell('Alert removed');
    }
  } catch (e) {
    tell(e is PostgrestException && (e.hint ?? '').startsWith('search_') ? e.message : 'That didn’t work. Check your connection and try again.');
  }
}

/// Under the search box: be told about new ones, and who else is looking for this.
class SearchTools extends ConsumerWidget {
  const SearchTools(this.s, {super.key});
  final Search s;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!ref.watch(wantedReadyProvider)) return const SizedBox.shrink();
    final words = '${s.words} ${s.filter.area}'.trim();
    final feed = ref.watch(wantedFeedProvider((section: s.section, words: words))).value;
    final n = feed?.items.length ?? 0;
    if (!s.isOne && n == 0) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
      child: Wrap(spacing: 8, runSpacing: 8, children: [
        if (s.isOne) AlertPill(s),
        if (n > 0)
          Pill(
            icon: Icons.campaign_outlined,
            label: '$n${feed!.more ? '+' : ''} ${n == 1 ? 'person wants' : 'people want'} ${words.isEmpty ? 'something' : 'this'}',
            selected: false,
            onTap: () => context.push(Uri(path: '/wanted', queryParameters: {'section': s.section, if (words.isNotEmpty) 'q': words}).toString()),
          ),
      ]),
    );
  }
}

class AlertPill extends ConsumerStatefulWidget {
  const AlertPill(this.s, {super.key});
  final Search s;
  @override
  ConsumerState<AlertPill> createState() => _AlertPillState();
}

class _AlertPillState extends ConsumerState<AlertPill> {
  bool _busy = false;

  @override
  Widget build(BuildContext context) {
    final saved = ref.watch(savedSearchesProvider).value?.where((x) => x.same(widget.s) && x.campus == ref.read(repoProvider).campusId).firstOrNull;
    return Pop(
      value: saved != null,
      child: Pill(
        icon: saved != null ? Icons.notifications_active_rounded : Icons.notification_add_outlined,
        label: saved != null ? 'We’ll tell you' : 'Tell me when one is posted',
        selected: saved != null,
        onTap: () async {
          if (_busy) return;
          _busy = true;
          await toggleAlert(context, ref, widget.s, saved);
          _busy = false;
        },
      ),
    );
  }
}

/// Nothing found, but not a dead end: ask for it, or be told.
class NothingMatches extends ConsumerWidget {
  const NothingMatches(this.s, {super.key, required this.title, required this.message, required this.icon, required this.onClear});
  final Search s;
  final String title, message;
  final IconData icon;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final clear = s.filter.count > 0;
    if (!ref.watch(wantedReadyProvider) || !s.isOne) return EmptyState(icon: icon, title: title, message: message, action: clear ? 'Clear filters' : null, onAction: onClear);
    void ask() => ref.read(currentUserIdProvider) == null
        ? showSignInPrompt(context, 'Sign in to ask for it')
        : context.push(askPath(section: s.section, what: s.words, area: s.filter.area, max: s.filter.max));
    return Column(mainAxisAlignment: MainAxisAlignment.center, mainAxisSize: MainAxisSize.min, children: [
      EmptyState(icon: icon, title: title, message: 'Ask for it, and people who have it will chat you.', action: 'Ask for it', onAction: ask),
      if (clear) TextButton(onPressed: onClear, child: const Text('Clear filters')),
      const SizedBox(height: 90),
    ]);
  }
}
