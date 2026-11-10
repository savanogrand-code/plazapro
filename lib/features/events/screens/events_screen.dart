import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:plaza/core/theme/campus_colors.dart';
import 'package:plaza/core/theme/campus_spacing.dart';
import 'package:plaza/core/theme/campus_typography.dart';
import 'package:plaza/core/providers/campus_provider.dart';
import 'package:plaza/shared/widgets/campus_switcher_sheet.dart';
import 'package:plaza/shared/widgets/campus_empty_state.dart';
import 'package:plaza/shared/widgets/campus_skeleton.dart';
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
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final activeCampus = ref.watch(activeCampusProvider);
    final selectedCategory = ref.watch(eventCategoryFilterProvider);
    final selectedDate = ref.watch(eventDateFilterProvider);
    final eventsAsync = ref.watch(eventsFeedProvider);
    final userTicketsAsync = ref.watch(userTicketsProvider);

    final ticketsCount = userTicketsAsync.value?.length ?? 0;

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
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Campus Events',
              style: CampusTextStyles.displayMD(color: textPrimary),
            ),
            InkWell(
              onTap: () {
                HapticFeedback.lightImpact();
                CampusSwitcherSheet.show(context);
              },
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.location_on_rounded, size: 12, color: CampusColors.amber),
                  const SizedBox(width: 3),
                  Text(
                    activeCampus.name,
                    style: CampusTextStyles.labelSM(color: CampusColors.amber),
                  ),
                  const Icon(Icons.keyboard_arrow_down_rounded, size: 14, color: CampusColors.amber),
                ],
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: Icon(Icons.campaign_outlined, color: textPrimary),
            tooltip: 'My Hosted Events',
            onPressed: () {
              HapticFeedback.lightImpact();
              context.push('/my-hosted-events');
            },
          ),
          IconButton(
            icon: Icon(Icons.add_circle_outline_rounded, color: textPrimary),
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
                icon: Icon(Icons.confirmation_number_outlined, color: textPrimary),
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
                    decoration: const BoxDecoration(
                      color: CampusColors.amber,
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
          const SizedBox(width: CampusSpacing.xs),
        ],
      ),
      body: RefreshIndicator(
        color: CampusColors.amber,
        onRefresh: () async => ref.refresh(eventsFeedProvider),
        child: Column(
          children: [
            // Search Bar
            Padding(
              padding: const EdgeInsets.fromLTRB(CampusSpacing.lg, CampusSpacing.xs, CampusSpacing.lg, CampusSpacing.sm),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: CampusSpacing.md),
                decoration: BoxDecoration(
                  color: isDark ? CampusColors.surfaceDark : CampusColors.surface,
                  borderRadius: BorderRadius.circular(CampusRadius.lg),
                  border: Border.all(color: borderColor),
                ),
                child: Row(
                  children: [
                    Icon(Icons.search_rounded, size: 20, color: textSecondary),
                    const SizedBox(width: CampusSpacing.sm),
                    Expanded(
                      child: TextField(
                        controller: _searchController,
                        onChanged: (val) {
                          ref.read(eventSearchQueryProvider.notifier).state = val.trim();
                        },
                        style: CampusTextStyles.bodyMD(color: textPrimary),
                        decoration: InputDecoration(
                          hintText: 'Search dinners, hackathons, concerts...',
                          hintStyle: CampusTextStyles.bodyMD(color: textSecondary),
                          border: InputBorder.none,
                          isDense: true,
                          contentPadding: const EdgeInsets.symmetric(vertical: CampusSpacing.md),
                        ),
                      ),
                    ),
                    if (_searchController.text.isNotEmpty)
                      GestureDetector(
                        onTap: () {
                          _searchController.clear();
                          ref.read(eventSearchQueryProvider.notifier).state = '';
                        },
                        child: Icon(Icons.close_rounded, size: 18, color: textSecondary),
                      ),
                  ],
                ),
              ),
            ),

            // Category Chips (6 Pillars)
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: CampusSpacing.lg, vertical: CampusSpacing.xs),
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
                  const SizedBox(width: CampusSpacing.sm),
                  ...EventCategory.values.where((c) => c != EventCategory.other).map((cat) {
                    final isSel = selectedCategory == cat;
                    return Padding(
                      padding: const EdgeInsets.only(right: CampusSpacing.sm),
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
            const SizedBox(height: CampusSpacing.xs),

            // Date Filters Row (All, This Week, Upcoming)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: CampusSpacing.lg),
              child: Row(
                children: [
                  _buildDateTab('All Upcoming', 'all', selectedDate, isDark),
                  const SizedBox(width: CampusSpacing.sm),
                  _buildDateTab('This Week ⚡', 'this_week', selectedDate, isDark),
                ],
              ),
            ),
            const SizedBox(height: CampusSpacing.sm),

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
                          child: CampusEmptyState(
                            title: isFiltered ? 'No matching events found' : 'No upcoming campus events yet',
                            body: isFiltered
                                ? 'No events matched your current filters. Try resetting or be the first to host one!'
                                : 'Be the first to host a faculty dinner, departmental tutorial, summit, or party on Plaza for ${activeCampus.shortName}!',
                            icon: Icons.confirmation_number_outlined,
                            ctaLabel: 'Host the First Event',
                            onCta: () {
                              HapticFeedback.lightImpact();
                              context.push('/create-event');
                            },
                          ),
                        ),
                      ],
                    );
                  }

                  final screenWidth = MediaQuery.of(context).size.width;
                  if (screenWidth > 700) {
                    return GridView.builder(
                      physics: const BouncingScrollPhysics(),
                      padding: const EdgeInsets.fromLTRB(CampusSpacing.lg, CampusSpacing.xs, CampusSpacing.lg, 90),
                      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 2,
                        crossAxisSpacing: CampusSpacing.lg,
                        mainAxisSpacing: CampusSpacing.lg,
                        childAspectRatio: screenWidth > 900 ? 0.92 : 0.82,
                      ),
                      itemCount: events.length,
                      itemBuilder: (context, index) {
                        return EventCard(event: events[index]);
                      },
                    );
                  }

                  return ListView.builder(
                    physics: const BouncingScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(CampusSpacing.lg, CampusSpacing.xs, CampusSpacing.lg, 90),
                    itemCount: events.length,
                    itemBuilder: (context, index) {
                      return EventCard(event: events[index]);
                    },
                  );
                },
                loading: () => ListView.builder(
                  padding: const EdgeInsets.fromLTRB(CampusSpacing.lg, CampusSpacing.xs, CampusSpacing.lg, 90),
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: 4,
                  itemBuilder: (_, _) => const Padding(
                    padding: EdgeInsets.only(bottom: CampusSpacing.lg),
                    child: CampusSkeleton(
                      height: 250,
                      borderRadius: CampusRadius.xl,
                    ),
                  ),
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
        child: Text(
          label,
          style: CampusTextStyles.labelMD(
            color: isSelected
                ? Colors.white
                : (isDark ? CampusColors.textPrimaryDark : CampusColors.textPrimary),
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
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.symmetric(horizontal: CampusSpacing.md, vertical: CampusSpacing.xs + 2),
        decoration: BoxDecoration(
          color: isSelected
              ? (isDark ? CampusColors.surfaceVariantDark : CampusColors.surfaceVariant)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(CampusRadius.md),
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
