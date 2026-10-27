import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:plaza/core/theme/app_theme.dart';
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
    final theme = Theme.of(context);
    final plaza = context.plaza;
    final isDark = theme.brightness == Brightness.dark;

    final filter = ref.watch(serviceFilterProvider);
    final servicesAsync = ref.watch(servicesFeedProvider);

    return Scaffold(
      backgroundColor: plaza.bg,
      appBar: AppBar(
        backgroundColor: plaza.bg,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
          onPressed: () {
            if (context.canPop()) {
              context.pop();
            } else {
              context.go('/home');
            }
          },
        ),
        title: const Text(
          'Campus Services & Freelancers',
          style: TextStyle(fontWeight: FontWeight.w900, fontSize: 18),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.add_business_rounded),
            tooltip: 'List My Skill',
            onPressed: () {
              HapticFeedback.lightImpact();
              context.push('/create-service');
            },
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () async => ref.refresh(servicesFeedProvider),
        child: Column(
          children: [
            // Search Input
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                decoration: BoxDecoration(
                  color: isDark ? Colors.white.withValues(alpha: 0.05) : Colors.black.withValues(alpha: 0.04),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.06),
                  ),
                ),
                child: TextField(
                  controller: _searchController,
                  decoration: InputDecoration(
                    hintText: 'Search barbers, braids, laptop repair, photos...',
                    hintStyle: TextStyle(fontSize: 13, color: plaza.textSecondary),
                    prefixIcon: const Icon(Icons.search_rounded, size: 20),
                    border: InputBorder.none,
                    contentPadding: const EdgeInsets.symmetric(vertical: 12),
                    suffixIcon: _searchController.text.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.clear_rounded, size: 18),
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

            // Category Filter Pills
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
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
                  const SizedBox(width: 8),
                  ...ServiceCategory.values.map((cat) {
                    final isSel = filter.category == cat;
                    return Padding(
                      padding: const EdgeInsets.only(right: 8),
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
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              child: Row(
                children: [
                  _buildDeliveryTab('All Types', 'all', filter.deliveryType == 'all', ref, filter, isDark),
                  const SizedBox(width: 6),
                  _buildDeliveryTab('Hostel Visits', 'hostel_visit', filter.deliveryType == 'hostel_visit', ref, filter, isDark),
                  const SizedBox(width: 6),
                  _buildDeliveryTab('Walk-In', 'walk_in', filter.deliveryType == 'walk_in', ref, filter, isDark),
                  const SizedBox(width: 6),
                  _buildDeliveryTab('Remote', 'remote', filter.deliveryType == 'remote', ref, filter, isDark),
                ],
              ),
            ),
            const SizedBox(height: 6),
            const Divider(height: 1),

            // Services Feed List
            Expanded(
              child: servicesAsync.when(
                data: (services) {
                  if (services.isEmpty) {
                    return Center(
                      child: Padding(
                        padding: const EdgeInsets.all(32),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.work_outline_rounded, size: 64, color: plaza.textSecondary),
                            const SizedBox(height: 16),
                            const Text(
                              'No student services found',
                              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'Try selecting another skill category or adjusting your search filters.',
                              textAlign: TextAlign.center,
                              style: TextStyle(color: plaza.textSecondary, fontSize: 14),
                            ),
                          ],
                        ),
                      ),
                    );
                  }

                  final screenWidth = MediaQuery.of(context).size.width;
                  if (screenWidth > 700) {
                    return GridView.builder(
                      physics: const BouncingScrollPhysics(),
                      padding: const EdgeInsets.fromLTRB(16, 16, 16, 80),
                      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 2,
                        crossAxisSpacing: 16,
                        mainAxisSpacing: 16,
                        childAspectRatio: 0.95,
                      ),
                      itemCount: services.length,
                      itemBuilder: (context, idx) {
                        return ServiceCard(service: services[idx]);
                      },
                    );
                  }

                  return ListView.builder(
                    physics: const BouncingScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 80),
                    itemCount: services.length,
                    itemBuilder: (context, idx) {
                      return ServiceCard(service: services[idx]);
                    },
                  );
                },
                loading: () => const Center(child: CircularProgressIndicator()),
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
    final plaza = context.plaza;
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: isSelected
              ? plaza.accent
              : (isDark ? Colors.white.withValues(alpha: 0.05) : Colors.black.withValues(alpha: 0.04)),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isSelected
                ? plaza.accent
                : (isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.06)),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 14,
              color: isSelected ? Colors.white : (isDark ? Colors.white70 : Colors.black87),
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: isSelected ? FontWeight.w900 : FontWeight.w600,
                color: isSelected ? Colors.white : (isDark ? Colors.white70 : Colors.black87),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDeliveryTab(
    String label,
    String type,
    bool isSelected,
    WidgetRef ref,
    ServiceFilterState filter,
    bool isDark,
  ) {
    final plaza = context.plaza;
    return Expanded(
      child: GestureDetector(
        onTap: () {
          HapticFeedback.selectionClick();
          ref.read(serviceFilterProvider.notifier).state = filter.copyWith(deliveryType: type);
        },
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 6),
          decoration: BoxDecoration(
            color: isSelected
                ? plaza.accent.withValues(alpha: 0.15)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: isSelected ? plaza.accent : Colors.transparent,
            ),
          ),
          child: Center(
            child: Text(
              label,
              style: TextStyle(
                fontSize: 10,
                fontWeight: isSelected ? FontWeight.w900 : FontWeight.w600,
                color: isSelected ? plaza.accent : (isDark ? Colors.white60 : Colors.black54),
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ),
      ),
    );
  }
}
