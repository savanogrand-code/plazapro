import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:plaza/features/sections/sections.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:plaza/core/theme/campus_colors.dart';
import 'package:plaza/core/theme/campus_spacing.dart';
import 'package:plaza/core/theme/campus_typography.dart';
import 'package:plaza/shared/widgets/campus_empty_state.dart';
import 'package:plaza/shared/widgets/campus_skeleton.dart';
import '../models/service_model.dart';
import '../providers/service_provider.dart';
import '../widgets/service_card.dart';

class ServicesScreen extends ConsumerStatefulWidget {
  const ServicesScreen({super.key});

  @override
  ConsumerState<ServicesScreen> createState() => _ServicesScreenState();
}

class _ServicesScreenState extends ConsumerState<ServicesScreen> {
  final TextEditingController _searchController = TextEditingController();
  Timer? _debounce;

  @override
  void dispose() {
    _debounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final filter = ref.watch(serviceFilterProvider);
    final servicesAsync = ref.watch(servicesFeedProvider);

    final bgColor = isDark ? CampusColors.backgroundDark : CampusColors.background;
    final textPrimary = isDark ? CampusColors.textPrimaryDark : CampusColors.textPrimary;
    final textSecondary = isDark ? CampusColors.textSecondaryDark : CampusColors.textSecondary;
    final borderColor = isDark ? CampusColors.borderDark : CampusColors.border;

    return Scaffold(
      backgroundColor: bgColor,
      appBar: AppBar(
        backgroundColor: bgColor,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: Icon(Icons.arrow_back_ios_new_rounded, size: 18, color: textPrimary),
          onPressed: () {
            if (context.canPop()) {
              context.pop();
            } else {
              context.go('/home');
            }
          },
        ),
        title: Text(
          'Campus Services & Skills',
          style: CampusTextStyles.displayMD(color: textPrimary),
        ),
        actions: [
          IconButton(
            icon: Icon(Icons.add_business_rounded, color: textPrimary),
            tooltip: 'List My Skill',
            onPressed: () {
              HapticFeedback.lightImpact();
              context.push('/create-service');
            },
          ),
          const SizedBox(width: CampusSpacing.xs),
        ],
      ),
      body: RefreshIndicator(
        color: CampusColors.amber,
        onRefresh: () async => ref.refresh(servicesFeedProvider),
        child: Column(
          children: [
            // Search Input
            Padding(
              padding: const EdgeInsets.fromLTRB(CampusSpacing.lg, CampusSpacing.xs, CampusSpacing.lg, CampusSpacing.sm),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: CampusSpacing.md),
                decoration: BoxDecoration(
                  color: isDark ? CampusColors.surfaceDark : CampusColors.surface,
                  borderRadius: BorderRadius.circular(CampusRadius.lg),
                  border: Border.all(color: borderColor),
                ),
                child: TextField(
                  controller: _searchController,
                  style: CampusTextStyles.bodyMD(color: textPrimary),
                  decoration: InputDecoration(
                    hintText: 'Search barbers, braids, laptop repair, photos...',
                    hintStyle: CampusTextStyles.bodyMD(color: textSecondary),
                    prefixIcon: Icon(Icons.search_rounded, size: 20, color: textSecondary),
                    border: InputBorder.none,
                    contentPadding: const EdgeInsets.symmetric(vertical: CampusSpacing.md),
                    suffixIcon: _searchController.text.isNotEmpty
                        ? IconButton(
                            icon: Icon(Icons.clear_rounded, size: 18, color: textSecondary),
                            onPressed: () {
                              _searchController.clear();
                              ref.read(serviceFilterProvider.notifier).state =
                                  filter.copyWith(searchQuery: '');
                            },
                          )
                        : null,
                  ),
                  onChanged: (val) {
                    _debounce?.cancel();
                    _debounce = Timer(const Duration(milliseconds: 300), () {
                      ref.read(serviceFilterProvider.notifier).state =
                          filter.copyWith(searchQuery: val);
                    });
                  },
                ),
              ),
            ),

            UnpaidPosts('services', onPaid: () => ref.invalidate(servicesFeedProvider)),

            // Category Filter Pills
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: CampusSpacing.lg, vertical: CampusSpacing.xs),
              child: Row(
                children: [
                  _buildCategoryChip(
                    label: 'All Skills',
                    icon: Icons.auto_awesome_rounded,
                    isSelected: filter.category == null,
                    onTap: () {
                      HapticFeedback.selectionClick();
                      ref.read(serviceFilterProvider.notifier).state =
                          filter.copyWith(clearCategory: true);
                    },
                    isDark: isDark,
                  ),
                  const SizedBox(width: CampusSpacing.sm),
                  ...ServiceCategory.values.map((cat) {
                    final isSel = filter.category == cat;
                    return Padding(
                      padding: const EdgeInsets.only(right: CampusSpacing.sm),
                      child: _buildCategoryChip(
                        label: cat.displayName,
                        icon: cat.icon,
                        isSelected: isSel,
                        onTap: () {
                          HapticFeedback.selectionClick();
                          ref.read(serviceFilterProvider.notifier).state =
                              isSel ? filter.copyWith(clearCategory: true) : filter.copyWith(category: cat);
                        },
                        isDark: isDark,
                      ),
                    );
                  }),
                ],
              ),
            ),

            // Delivery Type Filter Tabs
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: CampusSpacing.lg, vertical: CampusSpacing.xs),
              child: Row(
                children: [
                  _buildDeliveryTab('All Types', 'all', filter.deliveryType == 'all', ref, filter, isDark),
                  const SizedBox(width: CampusSpacing.xs),
                  _buildDeliveryTab('Hostel Visits', 'hostel_visit', filter.deliveryType == 'hostel_visit', ref, filter, isDark),
                  const SizedBox(width: CampusSpacing.xs),
                  _buildDeliveryTab('Walk-In', 'walk_in', filter.deliveryType == 'walk_in', ref, filter, isDark),
                  const SizedBox(width: CampusSpacing.xs),
                  _buildDeliveryTab('Remote', 'remote', filter.deliveryType == 'remote', ref, filter, isDark),
                ],
              ),
            ),
            const SizedBox(height: CampusSpacing.xs),
            Divider(
              height: 1,
              color: isDark ? CampusColors.dividerDark : CampusColors.divider,
            ),

            // Services Feed List
            Expanded(
              child: servicesAsync.when(
                data: (services) {
                  if (services.isEmpty) {
                    return Center(
                      child: Padding(
                        padding: const EdgeInsets.all(CampusSpacing.xxl),
                        child: CampusEmptyState(
                          icon: Icons.work_outline_rounded,
                          title: 'No student services found',
                          body: 'Try selecting another skill category or adjusting your search filters.',
                        ),
                      ),
                    );
                  }

                  final screenWidth = MediaQuery.of(context).size.width;
                  if (screenWidth > 700) {
                    return GridView.builder(
                      physics: const BouncingScrollPhysics(),
                      padding: const EdgeInsets.fromLTRB(CampusSpacing.lg, CampusSpacing.lg, CampusSpacing.lg, 80),
                      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 2,
                        crossAxisSpacing: CampusSpacing.lg,
                        mainAxisSpacing: CampusSpacing.lg,
                        childAspectRatio: screenWidth > 900 ? 0.95 : 0.85,
                      ),
                      itemCount: services.length,
                      itemBuilder: (context, idx) {
                        return ServiceCard(service: services[idx]);
                      },
                    );
                  }

                  return ListView.builder(
                    physics: const BouncingScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(CampusSpacing.lg, CampusSpacing.lg, CampusSpacing.lg, 80),
                    itemCount: services.length,
                    itemBuilder: (context, idx) {
                      return ServiceCard(service: services[idx]);
                    },
                  );
                },
                loading: () => ListView.builder(
                  padding: const EdgeInsets.fromLTRB(CampusSpacing.lg, CampusSpacing.lg, CampusSpacing.lg, 80),
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: 4,
                  itemBuilder: (_, _) => const Padding(
                    padding: EdgeInsets.only(bottom: CampusSpacing.lg),
                    child: CampusSkeleton(height: 240, borderRadius: CampusRadius.xl),
                  ),
                ),
                error: (err, _) => Center(child: Text('Error: $err')),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCategoryChip({
    required String label,
    required IconData icon,
    required bool isSelected,
    required VoidCallback onTap,
    required bool isDark,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.symmetric(horizontal: CampusSpacing.md, vertical: CampusSpacing.sm - 1),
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
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 14,
              color: isSelected
                  ? Colors.white
                  : (isDark ? CampusColors.textPrimaryDark : CampusColors.textPrimary),
            ),
            const SizedBox(width: 4),
            Text(
              label,
              style: CampusTextStyles.labelMD(
                color: isSelected
                    ? Colors.white
                    : (isDark ? CampusColors.textPrimaryDark : CampusColors.textPrimary),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDeliveryTab(
    String label,
    String value,
    bool isSelected,
    WidgetRef ref,
    ServiceFilterState filter,
    bool isDark,
  ) {
    return GestureDetector(
      onTap: () {
        HapticFeedback.selectionClick();
        ref.read(serviceFilterProvider.notifier).state = filter.copyWith(deliveryType: value);
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.symmetric(horizontal: CampusSpacing.sm + 2, vertical: CampusSpacing.xs),
        decoration: BoxDecoration(
          color: isSelected
              ? (isDark ? CampusColors.surfaceVariantDark : CampusColors.surfaceVariant)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(CampusRadius.sm),
          border: isSelected
              ? Border.all(color: CampusColors.amber.withValues(alpha: 0.3))
              : null,
        ),
        child: Text(
          label,
          style: CampusTextStyles.labelMD(
            color: isSelected
                ? CampusColors.amber
                : (isDark ? CampusColors.textSecondaryDark : CampusColors.textSecondary),
          ),
        ),
      ),
    );
  }
}
