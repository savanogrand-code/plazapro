import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/data/models/models.dart';
import '../../core/providers.dart';
import '../../core/theme/theme.dart';
import '../../core/widgets/listing_card.dart';
import '../../core/widgets/ui.dart';

class SavedScreen extends ConsumerStatefulWidget {
  const SavedScreen({super.key});
  @override
  ConsumerState<SavedScreen> createState() => _SavedScreenState();
}

class _SavedScreenState extends ConsumerState<SavedScreen> {
  ListingKind? _kind;

  @override
  Widget build(BuildContext context) {
    final saved = ref.watch(savedListingsProvider);
    // Hide items un-saved during this visit without waiting for a refetch.
    final keys = ref.watch(favoritesProvider).value;
    return Scaffold(
      appBar: PlazaBar(title: Text('Saved', style: context.text.headlineMedium)),
      body: CustomScrollView(slivers: [
        SliverToBoxAdapter(
          child: PillRow(
            options: const {null: 'All', 'housing': 'Housing', 'marketplace': 'Marketplace'},
            selected: _kind?.name,
            onSelect: (v) => setState(() => _kind = v == null ? null : ListingKind.values.byName(v)),
          ),
        ),
        ...saved.when(
          loading: () => [const ListingGrid(items: [], loading: true)],
          error: (_, _) => [SliverFillRemaining(child: ErrorState(onRetry: () => ref.invalidate(savedListingsProvider)))],
          data: (all) {
            final list = all
                .where((l) => _kind == null || l.kind == _kind)
                .where((l) => keys == null || keys.contains('${l.kind.name}:${l.id}'))
                .toList();
            return list.isEmpty
                ? [
                    SliverFillRemaining(
                      hasScrollBody: false,
                      child: EmptyState(
                        icon: Icons.favorite_border_rounded,
                        title: 'Nothing saved yet',
                        message: 'Tap the heart on any lodge or item to keep it here.',
                        action: 'Explore listings',
                        onAction: () => context.go('/housing'),
                      ),
                    ),
                  ]
                : [ListingGrid(items: list)];
          },
        ),
      ]),
    );
  }
}
