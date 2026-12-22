import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import '../../core/data/models/models.dart';
import '../../core/data/models/review.dart';
import '../../core/providers.dart';
import '../../core/theme/theme.dart';
import '../../core/theme/tokens.dart';
import '../../core/widgets/ui.dart';

typedef PersonReviews = ({List<Review> all, Map<String, Profile> people});

final personReviewsProvider = FutureProvider.autoDispose.family<PersonReviews, String>((ref, id) async {
  final repo = ref.watch(repoProvider);
  final all = await repo.dealReviewsOf(id);
  return (all: all, people: await repo.profiles(all.map((r) => r.reviewerId)));
});

/// "★ 4.3 · 3 reviews", under the person's name.
class RatingLine extends ConsumerWidget {
  const RatingLine(this.id, {super.key});
  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final all = ref.watch(personReviewsProvider(id)).value?.all;
    if (all == null) return const SizedBox.shrink();
    final average = averageRating(all);
    if (average == null) return Text('No reviews yet', style: context.text.bodyMedium?.copyWith(color: context.plaza.muted));
    return Semantics(
      label: 'Rated $average out of 5, from ${reviewCount(all.length)}',
      excludeSemantics: true,
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(Icons.star_rounded, size: 20, color: context.colors.primary),
        const SizedBox(width: 4),
        Text(average, style: context.text.titleMedium),
        Text(' · ${reviewCount(all.length)}', style: context.text.bodyMedium?.copyWith(color: context.plaza.muted)),
      ]),
    );
  }
}

/// What people they traded with said. Hidden until there's a review.
class ReviewsSection extends ConsumerStatefulWidget {
  const ReviewsSection(this.id, {super.key});
  final String id;

  @override
  ConsumerState<ReviewsSection> createState() => _ReviewsSectionState();
}

class _ReviewsSectionState extends ConsumerState<ReviewsSection> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final found = ref.watch(personReviewsProvider(widget.id));
    if (found.hasError && !found.isLoading) {
      return Column(children: [
        const SectionHeader('Reviews'),
        TextButton(onPressed: () => ref.invalidate(personReviewsProvider(widget.id)), child: const Text("Couldn't load reviews. Try again")),
      ]);
    }
    final data = found.value;
    if (data == null || data.all.isEmpty) return const SizedBox.shrink();
    final shown = _open ? data.all : data.all.take(3).toList();
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const SectionHeader('Reviews'),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
        child: Text('From people who completed a deal with them on Plaza.', style: context.text.bodySmall),
      ),
      for (final r in shown) _ReviewTile(r, data.people[r.reviewerId]),
      if (data.all.length > shown.length)
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: TextButton(onPressed: () => setState(() => _open = true), child: Text('See all ${reviewCount(data.all.length)}')),
        ),
    ]);
  }
}

class _ReviewTile extends StatelessWidget {
  const _ReviewTile(this.r, this.by);
  final Review r;
  final Profile? by;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          InkWell(
            borderRadius: PRadius.all(PRadius.sm),
            onTap: by == null ? null : () => context.push('/people/${by!.id}'),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(children: [
                Avatar(url: by?.avatarUrl, initials: by?.initials ?? '·', size: 40),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(by?.displayName ?? 'Plaza user', style: context.text.titleMedium, overflow: TextOverflow.ellipsis),
                    Text(DateFormat('d MMM yyyy').format(r.createdAt), style: context.text.bodySmall),
                  ]),
                ),
                Semantics(
                  label: '${r.rating} out of 5 stars',
                  child: Row(children: [
                    for (var i = 1; i <= 5; i++)
                      Icon(i <= r.rating ? Icons.star_rounded : Icons.star_outline_rounded, size: 18, color: i <= r.rating ? context.colors.primary : context.plaza.muted),
                  ]),
                ),
              ]),
            ),
          ),
          if (r.comment.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(r.comment, style: context.text.bodyLarge, maxLines: 12, overflow: TextOverflow.ellipsis),
          ],
          if (r.tags.isNotEmpty) ...[
            const SizedBox(height: 8),
            Wrap(spacing: 6, runSpacing: 6, children: [for (final t in r.tags) Tag(t)]),
          ],
        ]),
      );
}
