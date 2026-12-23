import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:cached_network_image/cached_network_image.dart';

import 'package:plaza/core/theme/campus_colors.dart';
import 'package:plaza/core/theme/campus_typography.dart';
import 'package:plaza/core/theme/campus_spacing.dart';
import 'package:plaza/core/utils/cloudinary_url_helper.dart';
import 'package:plaza/shared/widgets/campus_card.dart';
import 'package:plaza/shared/widgets/campus_empty_state.dart';
import '../providers/admin_food_provider.dart';
import '../../food/models/food_model.dart';

class AdminFoodScreen extends ConsumerStatefulWidget {
  const AdminFoodScreen({super.key});

  @override
  ConsumerState<AdminFoodScreen> createState() => _AdminFoodScreenState();
}

class _AdminFoodScreenState extends ConsumerState<AdminFoodScreen> {
  String _searchQuery = '';
  bool? _openFilter; // null = all, true = open only, false = closed only

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final chefsAsync = ref.watch(adminChefsListProvider);

    final bg = isDark ? CampusColors.backgroundDark : CampusColors.background;
    final textPrimary = isDark ? CampusColors.textPrimaryDark : CampusColors.textPrimary;
    final textSecondary = isDark ? CampusColors.textSecondaryDark : CampusColors.textSecondary;
    final border = isDark ? CampusColors.borderDark : CampusColors.border;

    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
        title: Text(
          'Campus Kitchens Manager',
          style: GoogleFonts.instrumentSerif(
            fontSize: 22,
            fontWeight: FontWeight.w700,
            color: textPrimary,
          ),
        ),
        backgroundColor: bg,
        elevation: 0,
        scrolledUnderElevation: 0,
        leading: IconButton(
          icon: Icon(Icons.arrow_back_ios_new_rounded, size: 18, color: textPrimary),
          onPressed: () {
            if (Navigator.canPop(context)) {
              Navigator.pop(context);
            } else {
              context.go('/dashboard');
            }
          },
        ),
        actions: [
          IconButton(
            icon: Icon(Icons.refresh_rounded, color: textPrimary),
            tooltip: 'Refresh Kitchens',
            onPressed: () {
              HapticFeedback.lightImpact();
              ref.invalidate(adminChefsListProvider);
            },
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1100),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Search & Filter header
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TextField(
                      decoration: InputDecoration(
                        hintText: 'Search kitchen name, specialty (e.g. Shawarma, Jollof), or lodge...',
                        hintStyle: CampusTextStyles.bodyMD(color: textSecondary),
                        prefixIcon: Icon(Icons.search_rounded, color: textSecondary, size: 20),
                        suffixIcon: _searchQuery.isNotEmpty
                            ? IconButton(
                                icon: Icon(Icons.clear_rounded, size: 18, color: textSecondary),
                                onPressed: () => setState(() => _searchQuery = ''),
                              )
                            : null,
                        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                        filled: true,
                        fillColor: isDark ? CampusColors.surfaceDark : CampusColors.surface,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(CampusRadius.md),
                          borderSide: BorderSide(color: border),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(CampusRadius.md),
                          borderSide: BorderSide(color: border),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(CampusRadius.md),
                          borderSide: const BorderSide(color: CampusColors.amber, width: 1.5),
                        ),
                      ),
                      onChanged: (val) => setState(() => _searchQuery = val.trim()),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        _buildFilterChip('All Kitchens', _openFilter == null, () {
                          setState(() => _openFilter = null);
                        }, isDark),
                        const SizedBox(width: 8),
                        _buildFilterChip('Open Now', _openFilter == true, () {
                          setState(() => _openFilter = _openFilter == true ? null : true);
                        }, isDark),
                        const SizedBox(width: 8),
                        _buildFilterChip('Closed', _openFilter == false, () {
                          setState(() => _openFilter = _openFilter == false ? null : false);
                        }, isDark),
                      ],
                    ),
                  ],
                ),
              ),

              // Kitchens list
              Expanded(
                child: chefsAsync.when(
                  data: (chefs) {
                    final filtered = chefs.where((c) {
                      if (_openFilter != null && c.isOpenNow != _openFilter) return false;
                      if (_searchQuery.isNotEmpty) {
                        final q = _searchQuery.toLowerCase();
                        final matchesName = c.name.toLowerCase().contains(q);
                        final matchesSpecialty = c.specialty.toLowerCase().contains(q);
                        final matchesLodge = c.lodgeName.toLowerCase().contains(q);
                        if (!matchesName && !matchesSpecialty && !matchesLodge) return false;
                      }
                      return true;
                    }).toList();

                    if (filtered.isEmpty) {
                      return CampusEmptyState(
                        icon: Icons.restaurant_rounded,
                        title: _searchQuery.isEmpty ? 'No Campus Kitchens' : 'No Matching Kitchens',
                        body: _searchQuery.isEmpty
                            ? 'No registered campus food vendors or student chefs found.'
                            : 'No kitchens matched "$_searchQuery". Try searching a different meal or vendor name.',
                      );
                    }

                    return ListView.builder(
                      padding: const EdgeInsets.all(16),
                      itemCount: filtered.length,
                      itemBuilder: (context, index) {
                        final chef = filtered[index];
                        return _buildKitchenCard(chef, isDark, textPrimary, textSecondary, border);
                      },
                    );
                  },
                  loading: () => const Center(
                    child: CircularProgressIndicator(color: CampusColors.amber, strokeWidth: 2),
                  ),
                  error: (e, _) => Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text(
                        'Failed to load kitchens: $e',
                        style: CampusTextStyles.bodyMD(color: CampusColors.error),
                        textAlign: TextAlign.center,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildFilterChip(String label, bool isSelected, VoidCallback onTap, bool isDark) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(CampusRadius.full),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        decoration: BoxDecoration(
          color: isSelected
              ? CampusColors.amber
              : (isDark ? CampusColors.surfaceDark : CampusColors.surface),
          borderRadius: BorderRadius.circular(CampusRadius.full),
          border: Border.all(
            color: isSelected
                ? CampusColors.amber
                : (isDark ? CampusColors.borderDark : CampusColors.border),
          ),
        ),
        child: Text(
          label,
          style: CampusTextStyles.labelSM(
            color: isSelected
                ? CampusColors.onAmber
                : (isDark ? CampusColors.textPrimaryDark : CampusColors.textPrimary),
          ).copyWith(fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500),
        ),
      ),
    );
  }

  Widget _buildKitchenCard(
    KitchenChef chef,
    bool isDark,
    Color textPrimary,
    Color textSecondary,
    Color border,
  ) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: CampusCard(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            CircleAvatar(
              radius: 26,
              backgroundColor: isDark ? Colors.white10 : Colors.black12,
              backgroundImage: CachedNetworkImageProvider(CloudinaryUrl.avatar(chef.avatarUrl)),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          chef.name,
                          style: CampusTextStyles.headingSM(color: textPrimary),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                        decoration: BoxDecoration(
                          color: (chef.isOpenNow ? CampusColors.success : CampusColors.error).withAlpha(20),
                          borderRadius: BorderRadius.circular(CampusRadius.sm),
                        ),
                        child: Text(
                          switch (chef.status) {
                            'active' => chef.isOpenNow ? 'OPEN' : 'CLOSED',
                            'pending_approval' => 'WAITING',
                            'rejected' => 'REJECTED',
                            _ => 'TAKEN DOWN',
                          },
                          style: TextStyle(
                            color: chef.isOpenNow ? CampusColors.success : CampusColors.error,
                            fontSize: 10,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 3),
                  Text(
                    '${chef.specialty} • ${chef.lodgeName}',
                    style: CampusTextStyles.bodySM(color: textSecondary),
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      const Icon(Icons.star_rounded, size: 14, color: CampusColors.amber),
                      const SizedBox(width: 2),
                      Text(
                        '${chef.rating.toStringAsFixed(1)} (${chef.reviewsCount})',
                        style: CampusTextStyles.labelSM(color: CampusColors.amber).copyWith(fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(width: 8),
                      Text('•', style: TextStyle(color: textSecondary)),
                      const SizedBox(width: 8),
                      Text(
                        'Delivery: ₦${chef.deliveryFee} (${chef.deliveryTime})',
                        style: CampusTextStyles.labelSM(color: textSecondary),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            IconButton(
              icon: Icon(Icons.restaurant_menu_rounded, size: 20, color: textPrimary),
              tooltip: 'Inspect Menu',
              onPressed: () => context.push('/kitchen/${chef.id}', extra: chef),
            ),
            IconButton(
              icon: Icon(
                chef.isOpenNow ? Icons.store_rounded : Icons.storefront_outlined,
                color: chef.isOpenNow ? CampusColors.success : Colors.orange,
                size: 20,
              ),
              tooltip: chef.isOpenNow ? 'Force Close Kitchen' : 'Open Kitchen',
              onPressed: () async {
                HapticFeedback.lightImpact();
                await ref.read(adminFoodControllerProvider.notifier).toggleKitchenStatus(chef.id, chef.isOpenNow);
              },
            ),
            IconButton(
              icon: const Icon(Icons.delete_outline_rounded, color: CampusColors.error, size: 20),
              tooltip: 'Delete Kitchen',
              onPressed: () => _confirmDelete(chef),
            ),
          ],
        ),
      ),
    );
  }

  void _confirmDelete(KitchenChef chef) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Delete Campus Kitchen?', style: GoogleFonts.instrumentSerif(fontSize: 22, fontWeight: FontWeight.bold)),
        content: Text('Are you sure you want to delete "${chef.name}"? All associated food menu items will also be removed.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: CampusColors.error,
              foregroundColor: Colors.white,
            ),
            onPressed: () async {
              Navigator.pop(ctx);
              HapticFeedback.lightImpact();
              final success = await ref
                  .read(adminFoodControllerProvider.notifier)
                  .deleteChef(chef.id);
              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                  backgroundColor: success ? CampusColors.success : CampusColors.error,
                  content: Text(
                    success ? 'Kitchen deleted successfully.' : 'Failed to delete kitchen.',
                  ),
                ));
              }
            },
            child: const Text('Delete Kitchen'),
          ),
        ],
      ),
    );
  }
}
