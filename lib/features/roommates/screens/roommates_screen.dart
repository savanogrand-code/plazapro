import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:plaza/core/theme/app_theme.dart';
import '../providers/roommate_provider.dart';
import '../widgets/roommate_card.dart';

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
        title: const Text(
          'Campus Roommates',
          style: TextStyle(fontWeight: FontWeight.w900, fontSize: 18),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.person_add_alt_1_rounded),
            tooltip: 'Post Roomie Request',
            onPressed: () {
              HapticFeedback.lightImpact();
              context.push('/create-roommate');
            },
          ),
          IconButton(
            icon: const Icon(Icons.tune_rounded),
            onPressed: () => _showFilterSheet(context),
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
                          hintText: 'Search location (e.g. Campus Gate, Mararaba)...',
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
                ],
              ),
            ),
            const SizedBox(height: 8),

            // Feed Content
            Expanded(
              child: feedAsync.when(
                data: (requests) {
                  if (requests.isEmpty) {
                    return Center(
                      child: Padding(
                        padding: const EdgeInsets.all(32),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.people_outline_rounded, size: 64, color: plaza.textSecondary),
                            const SizedBox(height: 16),
                            const Text(
                              'No roommate requests found',
                              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'Be the first to post a request or adjust your filters.',
                              textAlign: TextAlign.center,
                              style: TextStyle(color: plaza.textSecondary, fontSize: 14),
                            ),
                            const SizedBox(height: 20),
                            ElevatedButton.icon(
                              onPressed: () => context.push('/create-roommate'),
                              icon: const Icon(Icons.add_rounded),
                              label: const Text('Post Roomie Request'),
                            ),
                          ],
                        ),
                      ),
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
                loading: () => const Center(child: CircularProgressIndicator()),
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
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        final currentFilter = ref.read(roommateFilterProvider);
        String selectedGender = currentFilter.gender;

        return StatefulBuilder(
          builder: (context, setSheetState) => Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Filter Roommates',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
                const SizedBox(height: 16),
                const Text('Gender Preference',
                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
                Row(
                  children: ['All', 'Male', 'Female'].map((g) {
                    final isSel = selectedGender == g;
                    return Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: Text(g),
                        selected: isSel,
                        onSelected: (val) {
                          if (val) setSheetState(() => selectedGender = g);
                        },
                      ),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 24),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: () {
                      ref.read(roommateFilterProvider.notifier).state =
                          currentFilter.copyWith(gender: selectedGender);
                      Navigator.pop(ctx);
                    },
                    child: const Text('Apply Filter'),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
