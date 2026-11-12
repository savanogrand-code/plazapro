import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:plaza/core/theme/app_theme.dart';
import 'package:plaza/core/providers/campus_provider.dart';
import 'package:plaza/shared/widgets/campus_switcher_sheet.dart';
import '../../../shared/widgets/plaza_empty_state.dart';
import '../../../shared/widgets/plaza_skeleton.dart';
import '../providers/roommate_provider.dart';
import '../widgets/roommate_card.dart';
import '../widgets/roommate_lifestyle_quiz_sheet.dart';
import '../widgets/roommate_handshakes_sheet.dart';

class RoommatesScreen extends ConsumerStatefulWidget {
  const RoommatesScreen({super.key});

  @override
  ConsumerState<RoommatesScreen> createState() => _RoommatesScreenState();
}

class _RoommatesScreenState extends ConsumerState<RoommatesScreen> {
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

    final activeCampus = ref.watch(activeCampusProvider);
    final filter = ref.watch(roommateFilterProvider);
    final feedAsync = ref.watch(roommateFeedProvider);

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
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Campus Roommates',
              style: TextStyle(fontWeight: FontWeight.w900, fontSize: 17),
            ),
            InkWell(
              onTap: () {
                HapticFeedback.lightImpact();
                CampusSwitcherSheet.show(context);
              },
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.location_on_rounded, size: 12, color: plaza.accent),
                  const SizedBox(width: 3),
                  Text(
                    activeCampus.name,
                    style: TextStyle(
                      fontSize: 11,
                      color: plaza.accent,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  Icon(Icons.keyboard_arrow_down_rounded, size: 14, color: plaza.accent),
                ],
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.handshake_rounded),
            tooltip: 'Roommate Handshakes',
            onPressed: () {
              HapticFeedback.lightImpact();
              RoommateHandshakesSheet.show(context);
            },
          ),
          IconButton(
            icon: const Icon(Icons.assignment_ind_outlined),
            tooltip: 'My Roommate Posts',
            onPressed: () {
              HapticFeedback.lightImpact();
              context.push('/my-roommates');
            },
          ),
          IconButton(
            icon: const Icon(Icons.tune_rounded),
            tooltip: 'Filters',
            onPressed: () => _showFilterSheet(context),
          ),
          IconButton(
            icon: const Icon(Icons.person_add_alt_1_rounded),
            tooltip: 'Post Request',
            onPressed: () {
              HapticFeedback.lightImpact();
              context.push('/create-roommate');
            },
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () async => ref.refresh(roommateFeedProvider),
        child: Column(
          children: [
            // Search Bar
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
                child: Row(
                  children: [
                    Icon(Icons.search_rounded, size: 20, color: plaza.textSecondary),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: _searchController,
                        onChanged: (val) {
                          _debounce?.cancel();
                          _debounce = Timer(const Duration(milliseconds: 300), () {
                            ref.read(roommateFilterProvider.notifier).state =
                                filter.copyWith(searchQuery: val.trim());
                          });
                        },
                        decoration: InputDecoration(
                          hintText: 'Search location near ${activeCampus.shortName}...',
                          hintStyle: TextStyle(
                            fontSize: 13,
                            color: plaza.textSecondary.withValues(alpha: 0.8),
                          ),
                          border: InputBorder.none,
                          isDense: true,
                          contentPadding: const EdgeInsets.symmetric(vertical: 12),
                        ),
                      ),
                    ),
                    if (_searchController.text.isNotEmpty)
                      GestureDetector(
                        onTap: () {
                          _searchController.clear();
                          ref.read(roommateFilterProvider.notifier).state =
                              filter.copyWith(searchQuery: '');
                        },
                        child: Icon(Icons.close_rounded, size: 18, color: plaza.textSecondary),
                      ),
                  ],
                ),
              ),
            ),

            // Tab Filters (All, Have Room, Need Room)
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              child: Row(
                children: [
                  _buildTabChip(
                    label: 'All Requests',
                    isSelected: filter.hasRoom == null,
                    onTap: () {
                      HapticFeedback.selectionClick();
                      ref.read(roommateFilterProvider.notifier).state =
                          filter.copyWith(clearHasRoom: true);
                    },
                    isDark: isDark,
                  ),
                  const SizedBox(width: 8),
                  _buildTabChip(
                    label: 'Has Room (Split Rent)',
                    isSelected: filter.hasRoom == true,
                    onTap: () {
                      HapticFeedback.selectionClick();
                      ref.read(roommateFilterProvider.notifier).state =
                          filter.copyWith(hasRoom: true);
                    },
                    isDark: isDark,
                  ),
                  const SizedBox(width: 8),
                  _buildTabChip(
                    label: 'Needs Room (Find Together)',
                    isSelected: filter.hasRoom == false,
                    onTap: () {
                      HapticFeedback.selectionClick();
                      ref.read(roommateFilterProvider.notifier).state =
                          filter.copyWith(hasRoom: false);
                    },
                    isDark: isDark,
                  ),
                  const SizedBox(width: 8),
                  Container(
                    height: 20,
                    width: 1,
                    color: isDark ? Colors.white12 : Colors.black12,
                    margin: const EdgeInsets.symmetric(horizontal: 4),
                  ),
                  // Gender Quick Chips
                  _buildTabChip(
                    label: 'Male Only',
                    isSelected: filter.gender == 'Male',
                    onTap: () {
                      HapticFeedback.selectionClick();
                      ref.read(roommateFilterProvider.notifier).state =
                          filter.copyWith(gender: filter.gender == 'Male' ? 'All' : 'Male');
                    },
                    isDark: isDark,
                  ),
                  const SizedBox(width: 8),
                  _buildTabChip(
                    label: 'Female Only',
                    isSelected: filter.gender == 'Female',
                    onTap: () {
                      HapticFeedback.selectionClick();
                      ref.read(roommateFilterProvider.notifier).state =
                          filter.copyWith(gender: filter.gender == 'Female' ? 'All' : 'Female');
                    },
                    isDark: isDark,
                  ),
                  const SizedBox(width: 8),
                  // Budget Quick Chip
                  _buildTabChip(
                    label: filter.maxBudget != null ? '≤ ₦${filter.maxBudget! ~/ 1000}k' : 'Budget',
                    isSelected: filter.maxBudget != null,
                    onTap: () => _showFilterSheet(context),
                    isDark: isDark,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),

            // Lifestyle Compatibility Quiz Banner
            Container(
              margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    Colors.amber.shade700.withValues(alpha: 0.18),
                    Colors.amber.shade500.withValues(alpha: 0.08),
                  ],
                ),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: Colors.amber.withValues(alpha: 0.3)),
              ),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: Colors.amber.withValues(alpha: 0.2),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.auto_awesome_rounded, color: Colors.amber, size: 20),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: const [
                        Text(
                          'Take 6-Step Lifestyle Quiz ✨',
                          style: TextStyle(fontWeight: FontWeight.w900, fontSize: 13),
                        ),
                        SizedBox(height: 2),
                        Text(
                          'Unlocks live % match scores with campus roommates',
                          style: TextStyle(fontSize: 11, color: Colors.grey),
                        ),
                      ],
                    ),
                  ),
                  ElevatedButton(
                    onPressed: () {
                      HapticFeedback.lightImpact();
                      RoommateLifestyleQuizSheet.show(context);
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.amber.shade700,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                    child: const Text('Start 🎯', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 6),

            // Feed Content
            Expanded(
              child: feedAsync.when(
                data: (requests) {
                  final hasActiveFilters = filter.hasRoom != null ||
                      filter.gender != 'All' ||
                      filter.level != 'All' ||
                      filter.maxBudget != null ||
                      filter.searchQuery.isNotEmpty;

                  if (requests.isEmpty) {
                    return PlazaEmptyState(
                      icon: Icons.people_outline_rounded,
                      title: hasActiveFilters
                          ? 'No Matching Roommate Requests'
                          : 'No Roommate Requests Yet',
                      subtitle: hasActiveFilters
                          ? 'No students found matching your current filter preferences near ${activeCampus.shortName}. Try clearing filters or posting a request.'
                          : 'Be the first student to publish a roommate match or split lodge rent near ${activeCampus.name}.',
                      actionLabel: 'Post Roomie Request',
                      onAction: () => context.push('/create-roommate'),
                      secondaryActionLabel: hasActiveFilters ? 'Reset Filters' : null,
                      onSecondaryAction: hasActiveFilters
                          ? () {
                              _searchController.clear();
                              ref.read(roommateFilterProvider.notifier).state =
                                  const RoommateFilterState();
                            }
                          : null,
                    );
                  }

                  final screenWidth = MediaQuery.of(context).size.width;
                  if (screenWidth > 700) {
                    return GridView.builder(
                      physics: const BouncingScrollPhysics(),
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 90),
                      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 2,
                        crossAxisSpacing: 16,
                        mainAxisSpacing: 16,
                        childAspectRatio: screenWidth > 900 ? 0.92 : 0.85,
                      ),
                      itemCount: requests.length,
                      itemBuilder: (context, index) {
                        return RoommateCard(request: requests[index]);
                      },
                    );
                  }

                  return ListView.builder(
                    physics: const BouncingScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 90),
                    itemCount: requests.length,
                    itemBuilder: (context, index) {
                      return RoommateCard(request: requests[index]);
                    },
                  );
                },
                loading: () => ListView.builder(
                  physics: const NeverScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 90),
                  itemCount: 4,
                  itemBuilder: (_, _) => const PlazaRoommateSkeletonCard(),
                ),
                error: (err, _) => Center(
                  child: Text('Error loading roommate requests: $err'),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTabChip({
    required String label,
    required bool isSelected,
    required VoidCallback onTap,
    required bool isDark,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: isSelected
              ? (isDark ? Colors.white : Colors.black)
              : (isDark ? Colors.white.withValues(alpha: 0.06) : Colors.black.withValues(alpha: 0.04)),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isSelected
                ? Colors.transparent
                : (isDark ? Colors.white12 : Colors.black.withValues(alpha: 0.08)),
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: isSelected
                ? (isDark ? Colors.black : Colors.white)
                : (isDark ? Colors.white70 : Colors.black87),
            fontWeight: isSelected ? FontWeight.w900 : FontWeight.w600,
            fontSize: 12,
          ),
        ),
      ),
    );
  }

  void _showFilterSheet(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        final currentFilter = ref.read(roommateFilterProvider);
        String selectedGender = currentFilter.gender;
        String selectedLevel = currentFilter.level;
        String selectedTimeline = currentFilter.moveInTimeline;
        int? selectedBudget = currentFilter.maxBudget;

        return StatefulBuilder(
          builder: (context, setSheetState) => Padding(
            padding: EdgeInsets.fromLTRB(24, 20, 24, MediaQuery.of(context).viewInsets.bottom + 24),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(color: Colors.grey.shade400, borderRadius: BorderRadius.circular(2)),
                    ),
                  ),
                  const SizedBox(height: 16),
                  const Text('Filter Roommates', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
                  const SizedBox(height: 16),
                  
                  // Gender Preference
                  const Text('Gender Preference', style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    children: ['All', 'Male', 'Female'].map((g) {
                      final isSel = selectedGender == g;
                      return ChoiceChip(
                        label: Text(g),
                        selected: isSel,
                        onSelected: (val) {
                          if (val) setSheetState(() => selectedGender = g);
                        },
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 16),

                  // Academic Level
                  const Text('Student Level', style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: ['All', '100 Level', '200 Level', '300 Level', '400 Level', '500 Level'].map((lvl) {
                      final isSel = selectedLevel == lvl;
                      return ChoiceChip(
                        label: Text(lvl),
                        selected: isSel,
                        onSelected: (val) {
                          if (val) setSheetState(() => selectedLevel = lvl);
                        },
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 16),

                  // Move-In Timeline
                  const Text('Move-In Timeline', style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: ['All', 'Immediate', 'Within 1 Month', 'Next Semester', 'Flexible'].map((time) {
                      final isSel = selectedTimeline == time;
                      return ChoiceChip(
                        label: Text(time),
                        selected: isSel,
                        onSelected: (val) {
                          if (val) setSheetState(() => selectedTimeline = time);
                        },
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 16),

                  // Max Budget
                  const Text('Maximum Budget / Share', style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      ChoiceChip(
                        label: const Text('Any Budget'),
                        selected: selectedBudget == null,
                        onSelected: (val) {
                          if (val) setSheetState(() => selectedBudget = null);
                        },
                      ),
                      ...[50000, 80000, 120000, 180000].map((amt) {
                        final isSel = selectedBudget == amt;
                        return ChoiceChip(
                          label: Text('≤ ₦${amt ~/ 1000}k'),
                          selected: isSel,
                          onSelected: (val) {
                            if (val) setSheetState(() => selectedBudget = amt);
                          },
                        );
                      }),
                    ],
                  ),
                  const SizedBox(height: 24),

                  // Apply button
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: () {
                        ref.read(roommateFilterProvider.notifier).state = currentFilter.copyWith(
                          gender: selectedGender,
                          level: selectedLevel,
                          moveInTimeline: selectedTimeline,
                          maxBudget: selectedBudget,
                          clearMaxBudget: selectedBudget == null,
                        );
                        Navigator.pop(ctx);
                      },
                      style: ElevatedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                      ),
                      child: const Text('Apply Filters', style: TextStyle(fontWeight: FontWeight.bold)),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
