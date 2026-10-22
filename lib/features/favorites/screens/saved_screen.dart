import 'package:flutter/material.dart';
import '../../../core/utils/cloudinary_url_helper.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:plaza/core/theme/app_theme.dart';
import 'package:plaza/core/providers/campus_provider.dart';
import 'package:plaza/features/auth/providers/auth_provider.dart';
import '../providers/favorites_provider.dart';
import '../widgets/save_to_collection_sheet.dart';
import '../../events/providers/event_provider.dart';
import '../../events/widgets/ticket_pass_card.dart';
import '../../academics/providers/academic_provider.dart';
import '../../academics/widgets/academic_material_card.dart';
import '../../roommates/providers/roommate_provider.dart';
import '../../roommates/widgets/roommate_card.dart';

final favoriteDetailProvider = FutureProvider.family<Map<String, dynamic>, FavoriteListing>((ref, fav) async {
  final supabase = Supabase.instance.client;
  if (fav.listingType == 'housing') {
    final res = await supabase.from('listings').select('id, title, rent_amount, rent_period, address, photos').eq('id', fav.listingId).maybeSingle();
    if (res == null) return {};
    final photos = res['photos'] as List<dynamic>?;
    return {
      'id': res['id'],
      'title': res['title'] as String? ?? 'Housing Listing',
      'price': res['rent_amount'] as int? ?? 0,
      'unit': res['rent_period'] == 'yearly' ? 'yr' : 'mo',
      'location': res['address'] as String? ?? 'Campus Area',
      'photo': (photos != null && photos.isNotEmpty) ? photos.first : null,
      'type': 'housing',
    };
  } else {
    final res = await supabase.from('marketplace_listings').select('id, title, price, condition, location_text, photos').eq('id', fav.listingId).maybeSingle();
    if (res == null) return {};
    final photos = res['photos'] as List<dynamic>?;
    return {
      'id': res['id'],
      'title': res['title'] as String? ?? 'Marketplace Item',
      'price': res['price'] as int? ?? 0,
      'condition': res['condition'] as String? ?? 'used',
      'location': res['location_text'] as String? ?? 'Campus Meetup',
      'photo': (photos != null && photos.isNotEmpty) ? photos.first : null,
      'type': 'marketplace',
    };
  }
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
    {'label': 'Saved Items', 'icon': Icons.bookmark_rounded, 'color': Colors.blue},
    {'label': 'Event Passes', 'icon': Icons.confirmation_number_rounded, 'color': Colors.pink},
    {'label': 'Inspections', 'icon': Icons.calendar_month_rounded, 'color': Colors.indigo},
    {'label': 'Study Vault', 'icon': Icons.menu_book_rounded, 'color': Colors.teal},
    {'label': 'Roomie Matches', 'icon': Icons.people_alt_rounded, 'color': Colors.green},
  ];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final plaza = context.plaza;
    final isDark = theme.brightness == Brightness.dark;
    final user = ref.watch(authUserProvider).value;

    if (user == null) {
      return Scaffold(
        backgroundColor: plaza.bg,
        appBar: AppBar(title: const Text('Campus Vault')),
        body: const Center(child: Text('Please sign in to access your personal vault.')),
      );
    }

    final favoritesAsync = ref.watch(userFavoritesProvider);
    final ticketsAsync = ref.watch(userTicketsProvider);
    final savedCount = favoritesAsync.value?.length ?? 0;
    final ticketsCount = ticketsAsync.value?.length ?? 0;

    return Scaffold(
      backgroundColor: plaza.bg,
      appBar: AppBar(
        backgroundColor: plaza.bg,
        elevation: 0,
        title: const Text(
          'Campus Vault',
          style: TextStyle(fontWeight: FontWeight.w900, fontSize: 18),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.share_outlined, size: 20),
            tooltip: 'Share Profile',
            onPressed: () {
              HapticFeedback.lightImpact();
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Vault activity link copied to clipboard!')),
              );
            },
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ── 1. Top Quick Stats Banner ──
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
            child: Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: isDark ? Colors.white.withValues(alpha: 0.04) : Colors.white,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.06)),
              ),
              child: Row(
                children: [
                  _buildStatItem('Saved', '$savedCount', Icons.bookmark_rounded, Colors.blue),
                  _buildStatDivider(isDark),
                  _buildStatItem('Tickets', '$ticketsCount', Icons.confirmation_number_rounded, Colors.pink),
                  _buildStatDivider(isDark),
                  _buildStatItem('Inspections', '1 Active', Icons.calendar_month_rounded, Colors.indigo),
                  _buildStatDivider(isDark),
                  _buildStatItem('Handouts', '5 PDFs', Icons.menu_book_rounded, Colors.teal),
                ],
              ),
            ),
          ),

          // ── 2. Horizontal Category Selector ──
          SizedBox(
            height: 42,
            child: ListView.builder(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              itemCount: _vaultCategories.length,
              itemBuilder: (context, index) {
                final cat = _vaultCategories[index];
                final isSelected = _selectedCategoryIndex == index;
                final color = cat['color'] as Color;

                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: FilterChip(
                    selected: isSelected,
                    avatar: Icon(cat['icon'] as IconData, size: 16, color: isSelected ? Colors.white : color),
                    label: Text(cat['label'] as String),
                    labelStyle: TextStyle(
                      fontSize: 12,
                      fontWeight: isSelected ? FontWeight.bold : FontWeight.w600,
                      color: isSelected ? Colors.white : plaza.textSecondary,
                    ),
                    selectedColor: plaza.accent,
                    showCheckmark: false,
                    onSelected: (_) {
                      HapticFeedback.selectionClick();
                      setState(() => _selectedCategoryIndex = index);
                    },
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 10),

          // ── 3. Dynamic Section Body ──
          Expanded(
            child: IndexedStack(
              index: _selectedCategoryIndex,
              children: [
                _buildSavedItemsSection(context, ref, favoritesAsync, isDark),
                _buildTicketsSection(context, ref, ticketsAsync, isDark),
                _buildInspectionsSection(context, isDark),
                _buildStudyVaultSection(context, ref, isDark),
                _buildRoommatesSection(context, ref, isDark),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatItem(String label, String value, IconData icon, Color color) {
    return Expanded(
      child: Column(
        children: [
          Icon(icon, color: color, size: 18),
          const SizedBox(height: 4),
          Text(value, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 13)),
          Text(label, style: TextStyle(color: context.plaza.textSecondary, fontSize: 10, fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }

  Widget _buildStatDivider(bool isDark) {
    return Container(
      height: 28,
      width: 1,
      color: isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.08),
    );
  }

  // ── Segment 0: Saved Items (Housing & Marketplace) ──
  Widget _buildSavedItemsSection(BuildContext context, WidgetRef ref, AsyncValue<List<FavoriteListing>> favoritesAsync, bool isDark) {
    final plaza = context.plaza;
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
            // Search Saved Items (Screen 40 Spec)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: isDark ? Colors.white.withValues(alpha: 0.05) : Colors.black.withValues(alpha: 0.03),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: plaza.borderColor),
                ),
                child: Row(
                  children: [
                    Icon(Icons.search_rounded, size: 18, color: plaza.textSecondary),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        onChanged: (val) => setState(() => _searchQuery = val.trim().toLowerCase()),
                        style: const TextStyle(fontSize: 13),
                        decoration: InputDecoration(
                          hintText: 'Search saved items...',
                          hintStyle: TextStyle(color: plaza.textSecondary, fontSize: 13),
                          border: InputBorder.none,
                          isDense: true,
                          contentPadding: EdgeInsets.zero,
                        ),
                      ),
                    ),
                    if (_searchQuery.isNotEmpty)
                      GestureDetector(
                        onTap: () => setState(() => _searchQuery = ''),
                        child: Icon(Icons.close_rounded, size: 16, color: plaza.textSecondary),
                      ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
              child: Row(
                children: [
                  _buildSubChip('All (${items.length})', 'All', isDark),
                  const SizedBox(width: 8),
                  _buildSubChip('Hostels', 'housing', isDark),
                  const SizedBox(width: 8),
                  _buildSubChip('Market Items', 'marketplace', isDark),
                ],
              ),
            ),
            const SizedBox(height: 6),
            Expanded(
              child: GridView.builder(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2,
                  crossAxisSpacing: 12,
                  mainAxisSpacing: 12,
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
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => Center(child: Text('Error: $e')),
    );
  }

  Widget _buildSubChip(String label, String value, bool isDark) {
    final isSelected = _savedFilter == value;
    final plaza = context.plaza;

    return GestureDetector(
      onTap: () {
        HapticFeedback.selectionClick();
        setState(() => _savedFilter = value);
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: isSelected ? plaza.accent : (isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.04)),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11,
            fontWeight: isSelected ? FontWeight.bold : FontWeight.w600,
            color: isSelected ? Colors.white : plaza.textSecondary,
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
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
          itemCount: tickets.length,
          itemBuilder: (context, index) => TicketPassCard(ticket: tickets[index]),
        );
      },
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => Center(child: Text('Error: $e')),
    );
  }

  // ── Segment 2: Lodge Inspections ──
  Widget _buildInspectionsSection(BuildContext context, bool isDark) {
    final plaza = context.plaza;
    final activeCampus = ref.watch(activeCampusProvider);

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
      children: [
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: isDark ? Colors.white.withValues(alpha: 0.04) : Colors.white,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: Colors.indigo.withValues(alpha: 0.3)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(color: Colors.indigo, borderRadius: BorderRadius.circular(8)),
                    child: const Text('UPCOMING INSPECTION', style: TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold)),
                  ),
                  const Spacer(),
                  const Icon(Icons.verified_rounded, color: Colors.blue, size: 16),
                  const SizedBox(width: 4),
                  const Text('Verified Caretaker', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.blue)),
                ],
              ),
              const SizedBox(height: 12),
              const Text('Precious Villa Self-Contain Room 4', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
              const SizedBox(height: 4),
              Text('Main Gate Road, ${activeCampus.shortName} Campus Vicinity', style: TextStyle(color: plaza.textSecondary, fontSize: 12)),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.indigo.withValues(alpha: isDark ? 0.15 : 0.08),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Row(
                  children: [
                    Icon(Icons.schedule_rounded, color: Colors.indigo, size: 18),
                    SizedBox(width: 8),
                    Text('Tomorrow, 4:00 PM', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13, color: Colors.indigo)),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => context.push('/chat'),
                      icon: const Icon(Icons.chat_bubble_outline_rounded, size: 16),
                      label: const Text('Contact Host'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: () => context.push('/housing'),
                      icon: const Icon(Icons.map_rounded, size: 16),
                      label: const Text('View Lodge'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  // ── Segment 3: Study Vault (Academics & Handouts) ──
  Widget _buildStudyVaultSection(BuildContext context, WidgetRef ref, bool isDark) {
    final materialsAsync = ref.watch(academicMaterialsFeedProvider);

    return materialsAsync.when(
      data: (materials) {
        if (materials.isEmpty) {
          return _buildEmptyState(
            icon: Icons.menu_book_rounded,
            title: 'No study materials saved',
            subtitle: 'Download course handouts and past questions to read offline anytime.',
            buttonLabel: 'Explore Study Materials',
            onTap: () => context.push('/academics'),
          );
        }
        return ListView.builder(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
          itemCount: materials.length > 5 ? 5 : materials.length,
          itemBuilder: (context, index) => AcademicMaterialCard(material: materials[index]),
        );
      },
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => Center(child: Text('Error: $e')),
    );
  }

  // ── Segment 4: Roommates ──
  Widget _buildRoommatesSection(BuildContext context, WidgetRef ref, bool isDark) {
    final roomiesAsync = ref.watch(roommateFeedProvider);

    return roomiesAsync.when(
      data: (roomies) {
        if (roomies.isEmpty) {
          return _buildEmptyState(
            icon: Icons.people_alt_rounded,
            title: 'No roommate matches saved',
            subtitle: 'Find compatible students to split hostel rent and share living spaces.',
            buttonLabel: 'Find Roommates',
            onTap: () => context.push('/roommates'),
          );
        }
        return ListView.builder(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
          itemCount: roomies.length,
          itemBuilder: (context, index) => RoommateCard(request: roomies[index]),
        );
      },
      loading: () => const Center(child: CircularProgressIndicator()),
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
    final plaza = context.plaza;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(22),
              decoration: BoxDecoration(
                color: isDark ? Colors.white.withValues(alpha: 0.05) : Colors.black.withValues(alpha: 0.03),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, size: 52, color: plaza.textSecondary),
            ),
            const SizedBox(height: 18),
            Text(title, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 18)),
            const SizedBox(height: 8),
            Text(
              subtitle,
              textAlign: TextAlign.center,
              style: TextStyle(color: plaza.textSecondary, fontSize: 13, height: 1.4),
            ),
            const SizedBox(height: 22),
            ElevatedButton.icon(
              onPressed: () {
                HapticFeedback.lightImpact();
                onTap();
              },
              icon: const Icon(Icons.arrow_forward_rounded, size: 18),
              label: Text(buttonLabel, style: const TextStyle(fontWeight: FontWeight.bold)),
              style: ElevatedButton.styleFrom(
                backgroundColor: plaza.accent,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              ),
            ),
          ],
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
    final plaza = context.plaza;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final detailAsync = ref.watch(favoriteDetailProvider(fav));
    final currencyFormatter = NumberFormat.currency(symbol: '₦', decimalDigits: 0);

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
              backgroundColor: plaza.surfaceColor,
              shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
              builder: (ctx) => SafeArea(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    ListTile(
                      leading: const Icon(Icons.folder_open_rounded),
                      title: const Text('Move to Collection', style: TextStyle(fontWeight: FontWeight.bold)),
                      onTap: () {
                        Navigator.pop(ctx);
                        SaveToCollectionSheet.show(context, fav.listingId, fav.listingType);
                      },
                    ),
                    ListTile(
                      leading: const Icon(Icons.delete_outline_rounded, color: Colors.redAccent),
                      title: const Text('Remove from Saved', style: TextStyle(color: Colors.redAccent, fontWeight: FontWeight.bold)),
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
          borderRadius: BorderRadius.circular(16),
          child: Container(
            decoration: BoxDecoration(
              color: isDark ? Colors.white.withValues(alpha: 0.04) : Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.06)),
            ),
            clipBehavior: Clip.antiAlias,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      if (photo != null)
                        CachedNetworkImage(
                          imageUrl: CloudinaryUrl.thumbnail(photo),
                          memCacheWidth: 400,
                          fit: BoxFit.cover,
                          placeholder: (context, url) => Container(
                            color: Colors.grey.shade200,
                            child: const Center(child: CircularProgressIndicator(strokeWidth: 2)),
                          ),
                          errorWidget: (context, url, error) => Container(
                            color: Colors.grey.shade300,
                            child: const Center(child: Icon(Icons.broken_image_rounded, color: Colors.grey)),
                          ),
                        )
                      else
                        Container(
                          color: plaza.accent.withValues(alpha: 0.08),
                          child: Icon(
                            type == 'housing' ? Icons.apartment_rounded : Icons.shopping_bag_outlined,
                            color: plaza.accent,
                          ),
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
                                child: const Icon(Icons.favorite_rounded, color: Colors.redAccent, size: 14),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                      const SizedBox(height: 2),
                      Text(currencyFormatter.format(price), style: TextStyle(color: plaza.accent, fontWeight: FontWeight.w900, fontSize: 12)),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
      loading: () => Container(
        decoration: BoxDecoration(color: isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.04), borderRadius: BorderRadius.circular(16)),
      ),
      error: (_, _) => const SizedBox.shrink(),
    );
  }
}
