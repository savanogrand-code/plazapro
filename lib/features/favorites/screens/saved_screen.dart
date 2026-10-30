import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:plaza/core/theme/campus_colors.dart';
import 'package:plaza/core/theme/campus_shadows.dart';
import 'package:plaza/core/theme/campus_spacing.dart';
import 'package:plaza/core/theme/campus_typography.dart';
import 'package:plaza/core/utils/currency_helper.dart';
import 'package:plaza/features/auth/providers/auth_provider.dart';
import 'package:plaza/shared/widgets/campus_empty_state.dart';
import 'package:plaza/shared/widgets/campus_skeleton.dart';
import 'package:plaza/shared/widgets/plaza_image.dart';
import '../providers/favorites_provider.dart';
import '../widgets/save_to_collection_sheet.dart';
import '../../events/providers/event_provider.dart';
import '../../events/widgets/ticket_pass_card.dart';
import '../../academics/providers/academic_provider.dart';
import '../../academics/widgets/academic_material_card.dart';
import '../../roommates/providers/roommate_provider.dart';
import '../../roommates/widgets/roommate_card.dart';
import '../../roommates/models/roommate_model.dart';

final savedListingsBatchProvider = FutureProvider.autoDispose<Map<String, Map<String, dynamic>>>((ref) async {
  final favorites = ref.watch(userFavoritesProvider).value ?? [];
  final housingIds = favorites.where((f) => f.listingType == 'housing').map((f) => f.listingId).toSet().toList();
  final marketplaceIds = favorites.where((f) => f.listingType == 'marketplace').map((f) => f.listingId).toSet().toList();

  final supabase = Supabase.instance.client;
  final results = <String, Map<String, dynamic>>{};

  await Future.wait([
    if (housingIds.isNotEmpty)
      supabase
          .from('listings')
          .select('id, title, rent_amount, rent_period, address, photos')
          .inFilter('id', housingIds)
          .then((rows) {
        for (final res in rows) {
          final photos = res['photos'] as List<dynamic>?;
          results['housing_${res['id']}'] = {
            'id': res['id'],
            'title': res['title'] as String? ?? 'Housing Listing',
            'price': res['rent_amount'] as int? ?? 0,
            'unit': res['rent_period'] == 'yearly' ? 'yr' : 'mo',
            'location': res['address'] as String? ?? 'Campus Area',
            'photo': (photos != null && photos.isNotEmpty) ? photos.first : null,
            'type': 'housing',
          };
        }
      }).catchError((_) {}),
    if (marketplaceIds.isNotEmpty)
      supabase
          .from('marketplace_listings')
          .select('id, title, price, condition, location_text, photos')
          .inFilter('id', marketplaceIds)
          .then((rows) {
        for (final res in rows) {
          final photos = res['photos'] as List<dynamic>?;
          results['marketplace_${res['id']}'] = {
            'id': res['id'],
            'title': res['title'] as String? ?? 'Marketplace Item',
            'price': res['price'] as int? ?? 0,
            'condition': res['condition'] as String? ?? 'used',
            'location': res['location_text'] as String? ?? 'Campus Meetup',
            'photo': (photos != null && photos.isNotEmpty) ? photos.first : null,
            'type': 'marketplace',
          };
        }
      }).catchError((_) {}),
  ]);

  return results;
});

final favoriteDetailProvider = FutureProvider.family<Map<String, dynamic>, FavoriteListing>((ref, fav) async {
  final batch = await ref.watch(savedListingsBatchProvider.future);
  return batch['${fav.listingType}_${fav.listingId}'] ?? {};
});

class SavedScreen extends ConsumerStatefulWidget {
  const SavedScreen({super.key});

  @override
  ConsumerState<SavedScreen> createState() => _SavedScreenState();
}

class _SavedScreenState extends ConsumerState<SavedScreen> {
  int _selectedCategoryIndex = 0;
  String _savedFilter = 'All'; // All, housing, marketplace
  String _searchQuery = '';

  final List<Map<String, dynamic>> _vaultCategories = [
    {'label': 'Saved Items', 'icon': Icons.bookmark_rounded, 'color': CampusColors.amber},
    {'label': 'Event Passes', 'icon': Icons.confirmation_number_rounded, 'color': const Color(0xFFEC4899)},
    {'label': 'Inspections', 'icon': Icons.calendar_month_rounded, 'color': const Color(0xFF6366F1)},
    {'label': 'Study Vault', 'icon': Icons.menu_book_rounded, 'color': CampusColors.success},
    {'label': 'Roomie Matches', 'icon': Icons.people_alt_rounded, 'color': const Color(0xFF14B8A6)},
  ];

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final user = ref.watch(authUserProvider).value;

    final bgColor = isDark ? CampusColors.backgroundDark : CampusColors.background;
    final textPrimary = isDark ? CampusColors.textPrimaryDark : CampusColors.textPrimary;
    final textSecondary = isDark ? CampusColors.textSecondaryDark : CampusColors.textSecondary;
    final borderColor = isDark ? CampusColors.borderDark : CampusColors.border;

    if (user == null) {
      return Scaffold(
        backgroundColor: bgColor,
        appBar: AppBar(
          title: Text('Campus Vault', style: CampusTextStyles.displayMD(color: textPrimary)),
          backgroundColor: bgColor,
          elevation: 0,
        ),
        body: Center(
          child: CampusEmptyState(
            icon: Icons.lock_outline_rounded,
            title: 'Sign in to access your Vault',
            body: 'Saved hostels, market deals, event tickets, and study materials are safely stored in your personal campus vault.',
            ctaLabel: 'Sign In',
            onCta: () => context.push('/signin'),
          ),
        ),
      );
    }

    final favoritesAsync = ref.watch(userFavoritesProvider);
    final ticketsAsync = ref.watch(userTicketsProvider);
    final bookmarkedHandouts = ref.watch(savedAcademicMaterialsProvider);
    final savedCount = favoritesAsync.value?.length ?? 0;
    final ticketsCount = ticketsAsync.value?.length ?? 0;
    final handoutsCount = bookmarkedHandouts.length;

    return Scaffold(
      backgroundColor: bgColor,
      appBar: AppBar(
        backgroundColor: bgColor,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        title: Text(
          'Campus Vault',
          style: CampusTextStyles.displayMD(color: textPrimary),
        ),
        actions: [
          IconButton(
            icon: Icon(Icons.share_outlined, size: 20, color: textPrimary),
            tooltip: 'Share Profile',
            onPressed: () {
              HapticFeedback.lightImpact();
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Vault activity link copied to clipboard!')),
              );
            },
          ),
          const SizedBox(width: CampusSpacing.xs),
        ],
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ── 1. Top Quick Stats Banner ──
          Padding(
            padding: const EdgeInsets.fromLTRB(CampusSpacing.lg, CampusSpacing.xs, CampusSpacing.lg, CampusSpacing.md),
            child: Container(
              padding: const EdgeInsets.all(CampusSpacing.md),
              decoration: BoxDecoration(
                color: isDark ? CampusColors.surfaceDark : CampusColors.surface,
                borderRadius: BorderRadius.circular(CampusRadius.xl),
                border: Border.all(color: borderColor),
                boxShadow: isDark ? CampusShadows.none : CampusShadows.cardLight,
              ),
              child: Row(
                children: [
                  _buildStatItem('Saved', '$savedCount', Icons.bookmark_rounded, CampusColors.amber, textPrimary, textSecondary),
                  _buildStatDivider(borderColor),
                  _buildStatItem('Tickets', '$ticketsCount', Icons.confirmation_number_rounded, const Color(0xFFEC4899), textPrimary, textSecondary),
                  _buildStatDivider(borderColor),
                  _buildStatItem('Inspections', '0 Active', Icons.calendar_month_rounded, const Color(0xFF6366F1), textPrimary, textSecondary),
                  _buildStatDivider(borderColor),
                  _buildStatItem('Handouts', '$handoutsCount Saved', Icons.menu_book_rounded, CampusColors.success, textPrimary, textSecondary),
                ],
              ),
            ),
          ),

          // ── 2. Horizontal Category Selector ──
          SizedBox(
            height: 42,
            child: ListView.builder(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: CampusSpacing.lg),
              itemCount: _vaultCategories.length,
              itemBuilder: (context, index) {
                final cat = _vaultCategories[index];
                final isSelected = _selectedCategoryIndex == index;
                final color = cat['color'] as Color;

                return Padding(
                  padding: const EdgeInsets.only(right: CampusSpacing.sm),
                  child: FilterChip(
                    selected: isSelected,
                    avatar: Icon(cat['icon'] as IconData, size: 16, color: isSelected ? Colors.white : color),
                    label: Text(cat['label'] as String),
                    labelStyle: CampusTextStyles.labelMD(
                      color: isSelected ? Colors.white : textSecondary,
                    ),
                    selectedColor: CampusColors.amber,
                    backgroundColor: isDark ? CampusColors.surfaceDark : CampusColors.surface,
                    side: BorderSide(color: isSelected ? CampusColors.amber : borderColor),
                    showCheckmark: false,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(CampusRadius.full)),
                    onSelected: (_) {
                      HapticFeedback.selectionClick();
                      setState(() => _selectedCategoryIndex = index);
                    },
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: CampusSpacing.sm),

          // ── 3. Dynamic Section Body ──
          Expanded(
            child: RefreshIndicator(
              color: CampusColors.amber,
              onRefresh: () async {
                ref.invalidate(userFavoritesProvider);
                ref.invalidate(userTicketsProvider);
                ref.invalidate(academicMaterialsFeedProvider);
              },
              child: IndexedStack(
                index: _selectedCategoryIndex,
                children: [
                  _buildSavedItemsSection(context, ref, favoritesAsync, isDark, borderColor, textPrimary, textSecondary),
                  _buildTicketsSection(context, ref, ticketsAsync, isDark),
                  _buildInspectionsSection(context, isDark),
                  _buildStudyVaultSection(context, ref, isDark),
                  _buildRoommatesSection(context, ref, isDark),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatItem(String label, String value, IconData icon, Color color, Color textPrimary, Color textSecondary) {
    return Expanded(
      child: Column(
        children: [
          Icon(icon, color: color, size: 18),
          const SizedBox(height: 4),
          Text(value, style: CampusTextStyles.labelMD(color: textPrimary)),
          Text(label, style: CampusTextStyles.meta(color: textSecondary)),
        ],
      ),
    );
  }

  Widget _buildStatDivider(Color borderColor) {
    return Container(
      height: 28,
      width: 1,
      color: borderColor,
    );
  }

  // ── Segment 0: Saved Items (Housing & Marketplace) ──
  Widget _buildSavedItemsSection(
    BuildContext context,
    WidgetRef ref,
    AsyncValue<List<FavoriteListing>> favoritesAsync,
    bool isDark,
    Color borderColor,
    Color textPrimary,
    Color textSecondary,
  ) {
    return favoritesAsync.when(
      data: (items) {
        final filtered = items.where((f) {
          if (_savedFilter != 'All' && f.listingType != _savedFilter) return false;
          return true;
        }).toList();

        if (filtered.isEmpty) {
          return _buildEmptyState(
            icon: Icons.bookmark_outline_rounded,
            title: 'No saved items yet',
            subtitle: 'Tap the heart icon on any campus room or marketplace item to save it here.',
            buttonLabel: 'Explore Marketplace',
            onTap: () => context.push('/marketplace'),
          );
        }

        return Column(
          children: [
            // Search Saved Items
            Padding(
              padding: const EdgeInsets.fromLTRB(CampusSpacing.lg, CampusSpacing.xs, CampusSpacing.lg, CampusSpacing.sm),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: CampusSpacing.md, vertical: CampusSpacing.xs + 2),
                decoration: BoxDecoration(
                  color: isDark ? CampusColors.surfaceDark : CampusColors.surface,
                  borderRadius: BorderRadius.circular(CampusRadius.lg),
                  border: Border.all(color: borderColor),
                ),
                child: Row(
                  children: [
                    Icon(Icons.search_rounded, size: 18, color: textSecondary),
                    const SizedBox(width: CampusSpacing.sm),
                    Expanded(
                      child: TextField(
                        onChanged: (val) => setState(() => _searchQuery = val.trim().toLowerCase()),
                        style: CampusTextStyles.bodyMD(color: textPrimary),
                        decoration: InputDecoration(
                          hintText: 'Search saved items...',
                          hintStyle: CampusTextStyles.bodyMD(color: textSecondary),
                          border: InputBorder.none,
                          isDense: true,
                          contentPadding: EdgeInsets.zero,
                        ),
                      ),
                    ),
                    if (_searchQuery.isNotEmpty)
                      GestureDetector(
                        onTap: () => setState(() => _searchQuery = ''),
                        child: Icon(Icons.close_rounded, size: 16, color: textSecondary),
                      ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: CampusSpacing.lg, vertical: 2),
              child: Row(
                children: [
                  _buildSubChip('All (${items.length})', 'All', isDark, borderColor, textSecondary),
                  const SizedBox(width: CampusSpacing.sm),
                  _buildSubChip('Hostels', 'housing', isDark, borderColor, textSecondary),
                  const SizedBox(width: CampusSpacing.sm),
                  _buildSubChip('Market Items', 'marketplace', isDark, borderColor, textSecondary),
                ],
              ),
            ),
            const SizedBox(height: CampusSpacing.xs),
            Expanded(
              child: GridView.builder(
                padding: const EdgeInsets.fromLTRB(CampusSpacing.lg, CampusSpacing.sm, CampusSpacing.lg, 100),
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2,
                  crossAxisSpacing: CampusSpacing.md,
                  mainAxisSpacing: CampusSpacing.md,
                  childAspectRatio: 0.72,
                ),
                itemCount: filtered.length,
                itemBuilder: (context, index) {
                  return _SavedCardTile(
                    fav: filtered[index],
                    searchQuery: _searchQuery,
                  );
                },
              ),
            ),
          ],
        );
      },
      loading: () => GridView.builder(
        padding: const EdgeInsets.fromLTRB(CampusSpacing.lg, CampusSpacing.sm, CampusSpacing.lg, 100),
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 2,
          crossAxisSpacing: CampusSpacing.md,
          mainAxisSpacing: CampusSpacing.md,
          childAspectRatio: 0.72,
        ),
        itemCount: 4,
        itemBuilder: (_, _) => const CampusSkeleton(height: 180, borderRadius: CampusRadius.lg),
      ),
      error: (e, _) => Center(child: Text('Error: $e')),
    );
  }

  Widget _buildSubChip(String label, String value, bool isDark, Color borderColor, Color textSecondary) {
    final isSelected = _savedFilter == value;

    return GestureDetector(
      onTap: () {
        HapticFeedback.selectionClick();
        setState(() => _savedFilter = value);
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.symmetric(horizontal: CampusSpacing.md, vertical: CampusSpacing.xs),
        decoration: BoxDecoration(
          color: isSelected
              ? CampusColors.amber
              : (isDark ? CampusColors.surfaceDark : CampusColors.surface),
          borderRadius: BorderRadius.circular(CampusRadius.full),
          border: Border.all(color: isSelected ? CampusColors.amber : borderColor),
        ),
        child: Text(
          label,
          style: CampusTextStyles.labelSM(
            color: isSelected ? Colors.white : textSecondary,
          ),
        ),
      ),
    );
  }

  // ── Segment 1: Event Tickets ──
  Widget _buildTicketsSection(BuildContext context, WidgetRef ref, AsyncValue<List<dynamic>> ticketsAsync, bool isDark) {
    return ticketsAsync.when(
      data: (tickets) {
        if (tickets.isEmpty) {
          return _buildEmptyState(
            icon: Icons.confirmation_number_outlined,
            title: 'No event passes in vault',
            subtitle: 'RSVP or grab tickets for campus parties, tech summits, and concerts to view digital passes here.',
            buttonLabel: 'Browse Campus Events',
            onTap: () => context.push('/events'),
          );
        }
        return ListView.builder(
          padding: const EdgeInsets.fromLTRB(CampusSpacing.lg, CampusSpacing.sm, CampusSpacing.lg, 100),
          itemCount: tickets.length,
          itemBuilder: (context, index) => TicketPassCard(ticket: tickets[index]),
        );
      },
      loading: () => ListView.builder(
        padding: const EdgeInsets.fromLTRB(CampusSpacing.lg, CampusSpacing.sm, CampusSpacing.lg, 100),
        itemCount: 3,
        itemBuilder: (_, _) => const Padding(
          padding: EdgeInsets.only(bottom: CampusSpacing.lg),
          child: CampusSkeleton(height: 160, borderRadius: CampusRadius.xl),
        ),
      ),
      error: (e, _) => Center(child: Text('Error: $e')),
    );
  }

  // ── Segment 2: Lodge Inspections ──
  Widget _buildInspectionsSection(BuildContext context, bool isDark) {
    return _buildEmptyState(
      icon: Icons.calendar_month_rounded,
      title: 'No upcoming lodge inspections',
      subtitle: 'When you schedule an in-person physical lodge inspection with an agent or caretaker, it will appear here.',
      buttonLabel: 'Explore Hostels & Lodges',
      onTap: () => context.push('/housing'),
    );
  }

  // ── Segment 3: Study Vault (Academics & Handouts) ──
  Widget _buildStudyVaultSection(BuildContext context, WidgetRef ref, bool isDark) {
    final bookmarkedIds = ref.watch(savedAcademicMaterialsProvider);
    final materialsAsync = ref.watch(academicMaterialsFeedProvider);

    return materialsAsync.when(
      data: (materials) {
        final savedMaterials = materials.where((m) => bookmarkedIds.contains(m.id)).toList();
        if (savedMaterials.isEmpty) {
          return _buildEmptyState(
            icon: Icons.menu_book_rounded,
            title: 'No study materials saved',
            subtitle: 'Bookmark course handouts, summaries, and past questions to read offline anytime.',
            buttonLabel: 'Explore Study Materials',
            onTap: () => context.push('/academics'),
          );
        }
        return ListView.builder(
          padding: const EdgeInsets.fromLTRB(CampusSpacing.lg, CampusSpacing.sm, CampusSpacing.lg, 100),
          itemCount: savedMaterials.length,
          itemBuilder: (context, index) => AcademicMaterialCard(material: savedMaterials[index]),
        );
      },
      loading: () => ListView.builder(
        padding: const EdgeInsets.fromLTRB(CampusSpacing.lg, CampusSpacing.sm, CampusSpacing.lg, 100),
        itemCount: 4,
        itemBuilder: (_, _) => const Padding(
          padding: EdgeInsets.only(bottom: CampusSpacing.md),
          child: CampusSkeleton(height: 100, borderRadius: CampusRadius.lg),
        ),
      ),
      error: (e, _) => Center(child: Text('Error: $e')),
    );
  }

  // ── Segment 4: Roommates ──
  Widget _buildRoommatesSection(BuildContext context, WidgetRef ref, bool isDark) {
    final favorites = ref.watch(userFavoritesProvider).value ?? [];
    final roommateFavIds = favorites
        .where((f) => f.listingType == 'roommate')
        .map((f) => f.listingId)
        .toSet();
    final roomiesAsync = ref.watch(roommateFeedProvider);

    return roomiesAsync.when(
      data: (roomies) {
        final savedRoomies = roommateFavIds.isNotEmpty
            ? roomies.where((r) => roommateFavIds.contains(r.id)).toList()
            : <RoommateRequest>[];
        if (savedRoomies.isEmpty) {
          return _buildEmptyState(
            icon: Icons.people_alt_rounded,
            title: 'No roommate matches saved',
            subtitle: 'Find compatible students to split hostel rent and share living spaces.',
            buttonLabel: 'Find Roommates',
            onTap: () => context.push('/roommates'),
          );
        }
        return ListView.builder(
          padding: const EdgeInsets.fromLTRB(CampusSpacing.lg, CampusSpacing.sm, CampusSpacing.lg, 100),
          itemCount: savedRoomies.length,
          itemBuilder: (context, index) => RoommateCard(request: savedRoomies[index]),
        );
      },
      loading: () => ListView.builder(
        padding: const EdgeInsets.fromLTRB(CampusSpacing.lg, CampusSpacing.sm, CampusSpacing.lg, 100),
        itemCount: 3,
        itemBuilder: (_, _) => const Padding(
          padding: EdgeInsets.only(bottom: CampusSpacing.lg),
          child: CampusSkeleton(height: 180, borderRadius: CampusRadius.xl),
        ),
      ),
      error: (e, _) => Center(child: Text('Error: $e')),
    );
  }

  Widget _buildEmptyState({
    required IconData icon,
    required String title,
    required String subtitle,
    required String buttonLabel,
    required VoidCallback onTap,
  }) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(CampusSpacing.xl),
        child: CampusEmptyState(
          icon: icon,
          title: title,
          body: subtitle,
          ctaLabel: buttonLabel,
          onCta: () {
            HapticFeedback.lightImpact();
            onTap();
          },
        ),
      ),
    );
  }
}

class _SavedCardTile extends ConsumerWidget {
  final FavoriteListing fav;
  final String searchQuery;

  const _SavedCardTile({
    required this.fav,
    this.searchQuery = '',
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final detailAsync = ref.watch(favoriteDetailProvider(fav));

    final cardBg = isDark ? CampusColors.surfaceDark : CampusColors.surface;
    final borderColor = isDark ? CampusColors.borderDark : CampusColors.border;
    final textPrimary = isDark ? CampusColors.textPrimaryDark : CampusColors.textPrimary;

    return detailAsync.when(
      data: (data) {
        if (data.isEmpty) return const SizedBox.shrink();

        final title = data['title'] as String;
        final price = data['price'] as int;
        final photo = data['photo'] as String?;
        final type = data['type'] as String;
        final id = data['id'] as String;

        if (searchQuery.isNotEmpty && !title.toLowerCase().contains(searchQuery)) {
          return const SizedBox.shrink();
        }

        return InkWell(
          onTap: () {
            if (type == 'housing') {
              context.push('/listing/$id');
            } else {
              context.push('/marketplace/$id');
            }
          },
          onLongPress: () {
            HapticFeedback.mediumImpact();
            showModalBottomSheet(
              context: context,
              backgroundColor: cardBg,
              shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(CampusRadius.xl))),
              builder: (ctx) => SafeArea(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    ListTile(
                      leading: const Icon(Icons.folder_open_rounded, color: CampusColors.amber),
                      title: Text('Move to Collection', style: CampusTextStyles.headingSM(color: textPrimary)),
                      onTap: () {
                        Navigator.pop(ctx);
                        SaveToCollectionSheet.show(context, fav.listingId, fav.listingType);
                      },
                    ),
                    ListTile(
                      leading: const Icon(Icons.delete_outline_rounded, color: CampusColors.error),
                      title: Text('Remove from Saved', style: CampusTextStyles.headingSM(color: CampusColors.error)),
                      onTap: () {
                        Navigator.pop(ctx);
                        ref.read(toggleFavoriteControllerProvider.notifier).toggleSimple(fav.listingId, fav.listingType);
                      },
                    ),
                  ],
                ),
              ),
            );
          },
          borderRadius: BorderRadius.circular(CampusRadius.xl),
          child: Container(
            decoration: BoxDecoration(
              color: cardBg,
              borderRadius: BorderRadius.circular(CampusRadius.xl),
              border: Border.all(color: borderColor),
              boxShadow: isDark ? CampusShadows.none : CampusShadows.cardLight,
            ),
            clipBehavior: Clip.antiAlias,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      PlazaImage(
                        imageUrl: photo,
                        width: double.infinity,
                        height: double.infinity,
                        category: type == 'housing'
                            ? PlazaImageCategory.housing
                            : PlazaImageCategory.marketplace,
                        fallbackLabel: title,
                      ),
                      Positioned(
                        top: 6,
                        right: 6,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            GestureDetector(
                              onTap: () {
                                HapticFeedback.lightImpact();
                                SaveToCollectionSheet.show(context, fav.listingId, fav.listingType);
                              },
                              child: Container(
                                padding: const EdgeInsets.all(4),
                                margin: const EdgeInsets.only(right: 4),
                                decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.5), shape: BoxShape.circle),
                                child: const Icon(Icons.folder_open_rounded, color: Colors.white, size: 14),
                              ),
                            ),
                            GestureDetector(
                              onTap: () {
                                HapticFeedback.lightImpact();
                                ref.read(toggleFavoriteControllerProvider.notifier).toggleSimple(fav.listingId, fav.listingType);
                              },
                              child: Container(
                                padding: const EdgeInsets.all(4),
                                decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.5), shape: BoxShape.circle),
                                child: const Icon(Icons.favorite_rounded, color: CampusColors.error, size: 14),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(CampusSpacing.sm + 2),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: CampusTextStyles.labelMD(color: textPrimary),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        PlazaCurrency.format(price),
                        style: CampusTextStyles.price(color: CampusColors.amber),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
      loading: () => Container(
        decoration: BoxDecoration(
          color: isDark ? CampusColors.surfaceDark : CampusColors.surface,
          borderRadius: BorderRadius.circular(CampusRadius.lg),
        ),
      ),
      error: (_, _) => const SizedBox.shrink(),
    );
  }
}
