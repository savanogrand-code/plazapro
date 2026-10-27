import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:plaza/core/theme/app_theme.dart';
import 'package:plaza/core/providers/campus_provider.dart';
import 'package:plaza/shared/widgets/campus_switcher_sheet.dart';
import 'package:plaza/shared/widgets/plaza_empty_state.dart';
import 'package:plaza/shared/widgets/plaza_skeleton.dart';
import 'package:plaza/shared/widgets/plaza_error_view.dart';
import '../models/event_model.dart';
import '../providers/event_provider.dart';
import '../widgets/event_card.dart';

class EventsScreen extends ConsumerStatefulWidget {
  const EventsScreen({super.key});

  @override
  ConsumerState<EventsScreen> createState() => _EventsScreenState();
}

class _EventsScreenState extends ConsumerState<EventsScreen> {
  final TextEditingController _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final plaza = context.plaza;
    final isDark = theme.brightness == Brightness.dark;

    final activeCampus = ref.watch(activeCampusProvider);
    final selectedCategory = ref.watch(eventCategoryFilterProvider);
    final selectedDate = ref.watch(eventDateFilterProvider);
    final eventsAsync = ref.watch(eventsFeedProvider);
    final userTicketsAsync = ref.watch(userTicketsProvider);

    final ticketsCount = userTicketsAsync.value?.length ?? 0;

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
              'Campus Events',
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
            icon: const Icon(Icons.campaign_outlined),
            tooltip: 'My Hosted Events',
            onPressed: () {
              HapticFeedback.lightImpact();
              context.push('/my-hosted-events');
            },
          ),
          IconButton(
            icon: const Icon(Icons.add_circle_outline_rounded),
            tooltip: 'Host an Event',
            onPressed: () {
              HapticFeedback.lightImpact();
              context.push('/create-event');
            },
          ),
          // My Tickets Icon Button with Counter Badge
          Stack(
            alignment: Alignment.center,
            children: [
              IconButton(
                icon: const Icon(Icons.confirmation_number_outlined),
                tooltip: 'My Tickets Wallet',
                onPressed: () {
                  HapticFeedback.lightImpact();
                  context.push('/my-tickets');
                },
              ),
              if (ticketsCount > 0)
                Positioned(
                  top: 8,
                  right: 8,
                  child: Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: plaza.accent,
                      shape: BoxShape.circle,
                    ),
                    constraints: const BoxConstraints(minWidth: 16, minHeight: 16),
                    child: Text(
                      '$ticketsCount',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 10,
                        fontWeight: FontWeight.w900,
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () async => ref.refresh(eventsFeedProvider),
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
                          ref.read(eventSearchQueryProvider.notifier).state = val.trim();
                        },
                        decoration: InputDecoration(
                          hintText: 'Search dinners, hackathons, concerts...',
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
                          ref.read(eventSearchQueryProvider.notifier).state = '';
                        },
                        child: Icon(Icons.close_rounded, size: 18, color: plaza.textSecondary),
                      ),
                  ],
                ),
              ),
            ),

            // Category Chips (6 Pillars)
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              child: Row(
                children: [
                  _buildCategoryChip(
                    label: 'All Events',
                    isSelected: selectedCategory == null,
                    onTap: () {
                      HapticFeedback.selectionClick();
                      ref.read(eventCategoryFilterProvider.notifier).state = null;
                    },
                    isDark: isDark,
                  ),
                  const SizedBox(width: 8),
                  ...EventCategory.values.where((c) => c != EventCategory.other).map((cat) {
                    final isSel = selectedCategory == cat;
                    return Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: _buildCategoryChip(
                        label: cat.displayName,
                        isSelected: isSel,
                        onTap: () {
                          HapticFeedback.selectionClick();
                          ref.read(eventCategoryFilterProvider.notifier).state =
                              isSel ? null : cat;
                        },
                        isDark: isDark,
                      ),
                    );
                  }),
                ],
              ),
            ),
            const SizedBox(height: 8),

            // Date Filters Row (All, This Week, Upcoming)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: [
                  _buildDateTab('All Upcoming', 'all', selectedDate, isDark),
                  const SizedBox(width: 8),
                  _buildDateTab('This Week ⚡', 'this_week', selectedDate, isDark),
                ],
              ),
            ),
            const SizedBox(height: 8),

            // Events List
            Expanded(
              child: eventsAsync.when(
                data: (events) {
                  if (events.isEmpty) {
                    final isFiltered = selectedCategory != null || selectedDate != 'all' || _searchController.text.isNotEmpty;
                    return ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      children: [
                        SizedBox(
                          height: MediaQuery.of(context).size.height * 0.52,
                          child: PlazaEmptyState(
                            title: isFiltered ? 'No matching events found' : 'No upcoming campus events yet',
                            subtitle: isFiltered
                                ? 'No events matched your current filters. Try resetting or be the first to host one!'
                                : 'Be the first to host a faculty dinner, departmental tutorial, summit, or party on Plaza for ${activeCampus.shortName}!',
                            icon: Icons.confirmation_number_outlined,
                            actionLabel: 'Host the First Event',
                            actionIcon: Icons.add_rounded,
                            onAction: () {
                              HapticFeedback.lightImpact();
                              context.push('/create-event');
                            },
                            secondaryActionLabel: isFiltered ? 'Clear Filters' : null,
                            onSecondaryAction: isFiltered
                                ? () {
                                    HapticFeedback.selectionClick();
                                    _searchController.clear();
                                    ref.read(eventSearchQueryProvider.notifier).state = '';
                                    ref.read(eventCategoryFilterProvider.notifier).state = null;
                                    ref.read(eventDateFilterProvider.notifier).state = 'all';
                                  }
                                : null,
                          ),
                        ),
                      ],
                    );
                  }

                  final screenWidth = MediaQuery.of(context).size.width;
                  if (screenWidth > 700) {
                    return GridView.builder(
                      physics: const BouncingScrollPhysics(),
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 90),
                      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 2,
                        crossAxisSpacing: 16,
                        mainAxisSpacing: 16,
                        childAspectRatio: 0.95,
                      ),
                      itemCount: events.length,
                      itemBuilder: (context, index) {
                        return EventCard(event: events[index]);
                      },
                    );
                  }

                  return ListView.builder(
                    physics: const BouncingScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 90),
                    itemCount: events.length,
                    itemBuilder: (context, index) {
                      return EventCard(event: events[index]);
                    },
                  );
                },
                loading: () => ListView.builder(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 90),
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: 4,
                  itemBuilder: (_, _) => const PlazaEventSkeletonCard(),
                ),
                error: (err, _) => PlazaErrorView(
                  message: 'Could not load campus events: $err',
                  onRetry: () => ref.refresh(eventsFeedProvider),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCategoryChip({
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

  Widget _buildDateTab(String label, String value, String current, bool isDark) {
    final isSelected = current == value;
    return GestureDetector(
      onTap: () {
        HapticFeedback.selectionClick();
        ref.read(eventDateFilterProvider.notifier).state = value;
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: isSelected
              ? (isDark ? Colors.white24 : Colors.black12)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
          ),
        ),
      ),
    );
  }
}
