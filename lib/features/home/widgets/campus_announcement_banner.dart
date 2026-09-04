import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import 'package:plaza/core/theme/app_theme.dart';
import 'package:plaza/core/theme/app_spacing.dart';
import 'package:plaza/core/theme/app_colors.dart';
import '../../admin/providers/announcement_provider.dart';
import '../../admin/models/campus_announcement.dart';

/// A sleek, ultra-compact 38px ticker pill for campus broadcasts.
/// Saves over 75% vertical screen space on the Home Screen while
/// keeping important campus notices prominent, rotatable, and interactive.
class CampusAnnouncementBanner extends ConsumerStatefulWidget {
  const CampusAnnouncementBanner({super.key});

  @override
  ConsumerState<CampusAnnouncementBanner> createState() => _CampusAnnouncementBannerState();
}

class _CampusAnnouncementBannerState extends ConsumerState<CampusAnnouncementBanner> {
  final PageController _pageController = PageController();
  Timer? _autoScrollTimer;
  int _currentPage = 0;
  final Set<String> _dismissedIds = {};

  @override
  void dispose() {
    _autoScrollTimer?.cancel();
    _pageController.dispose();
    super.dispose();
  }

  void _startAutoScroll(int count) {
    _autoScrollTimer?.cancel();
    if (count <= 1) return;
    _autoScrollTimer = Timer.periodic(const Duration(seconds: 5), (_) {
      if (!mounted || !_pageController.hasClients) return;
      final nextPage = (_currentPage + 1) % count;
      _pageController.animateToPage(
        nextPage,
        duration: const Duration(milliseconds: 400),
        curve: Curves.easeInOutCubic,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final plaza = context.plaza;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final allAnnouncements = ref.watch(activeAnnouncementsProvider);

    final visible = allAnnouncements.where((a) => !_dismissedIds.contains(a.id)).toList();
    if (visible.isEmpty) return const SizedBox.shrink();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && visible.isNotEmpty) {
        _startAutoScroll(visible.length);
      }
    });

    final currentItem = visible[_currentPage.clamp(0, visible.length - 1)];
    final priorityColor = currentItem.priority.color;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: 4),
      child: Container(
        height: 38,
        decoration: BoxDecoration(
          color: priorityColor.withValues(alpha: isDark ? 0.14 : 0.08),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: priorityColor.withValues(alpha: isDark ? 0.35 : 0.25),
            width: 1,
          ),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () {
            HapticFeedback.lightImpact();
            _showDetailModal(context, currentItem, visible, isDark, plaza);
          },
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: Row(
              children: [
                // Priority Tag Pill
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2.5),
                  decoration: BoxDecoration(
                    color: priorityColor,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(currentItem.priority.icon, size: 11, color: Colors.white),
                      const SizedBox(width: 3),
                      Text(
                        currentItem.priority.displayName.split(' ')[0].toUpperCase(),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 9,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 0.4,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),

                // Vertical Rolling Broadcast Title
                Expanded(
                  child: SizedBox(
                    height: 28,
                    child: PageView.builder(
                      controller: _pageController,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: visible.length,
                      onPageChanged: (index) {
                        setState(() => _currentPage = index);
                        ref.read(announcementsProvider.notifier).incrementImpressions(visible[index].id);
                      },
                      itemBuilder: (context, index) {
                        final item = visible[index];
                        return Align(
                          alignment: Alignment.centerLeft,
                          child: Text(
                            item.title,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: isDark ? Colors.white : Colors.black87,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        );
                      },
                    ),
                  ),
                ),

                // Multi-item Counter Chip
                if (visible.length > 1) ...[
                  const SizedBox(width: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                    decoration: BoxDecoration(
                      color: isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.05),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Text(
                      '${_currentPage + 1}/${visible.length}',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        color: plaza.textSecondary,
                      ),
                    ),
                  ),
                ],

                const SizedBox(width: 4),
                // Tap chevron
                Icon(
                  Icons.arrow_forward_ios_rounded,
                  size: 10,
                  color: priorityColor.withValues(alpha: 0.8),
                ),

                const SizedBox(width: 6),
                // Quick Dismiss 'X'
                InkWell(
                  onTap: () {
                    HapticFeedback.lightImpact();
                    setState(() {
                      _dismissedIds.add(currentItem.id);
                      if (_currentPage >= visible.length - 1 && _currentPage > 0) {
                        _currentPage--;
                      }
                    });
                  },
                  borderRadius: BorderRadius.circular(10),
                  child: Padding(
                    padding: const EdgeInsets.all(3),
                    child: Icon(
                      Icons.close_rounded,
                      size: 14,
                      color: plaza.textSecondary,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _showDetailModal(
    BuildContext context,
    CampusAnnouncement initialItem,
    List<CampusAnnouncement> allNotices,
    bool isDark,
    PlazaThemeExtension plaza,
  ) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        var selectedItem = initialItem;

        return StatefulBuilder(
          builder: (modalContext, setModalState) {
            final pColor = selectedItem.priority.color;
            final formattedDate = DateFormat('MMM d, yyyy · h:mm a').format(selectedItem.createdAt);

            return Container(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
              decoration: BoxDecoration(
                color: isDark ? AppColors.darkSurface : Colors.white,
                borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.3),
                    blurRadius: 20,
                  ),
                ],
              ),
              child: SafeArea(
                top: false,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Drag Handle
                    Center(
                      child: Container(
                        width: 36,
                        height: 4,
                        decoration: BoxDecoration(
                          color: isDark ? Colors.white24 : Colors.black12,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Priority Badge & Department
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                          decoration: BoxDecoration(
                            color: pColor.withValues(alpha: isDark ? 0.2 : 0.12),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: pColor.withValues(alpha: 0.3)),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(selectedItem.priority.icon, size: 14, color: pColor),
                              const SizedBox(width: 5),
                              Text(
                                selectedItem.priority.displayName.toUpperCase(),
                                style: TextStyle(
                                  color: pColor,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w900,
                                  letterSpacing: 0.5,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        if (selectedItem.isPinned)
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
                            decoration: BoxDecoration(
                              color: Colors.amber.withValues(alpha: 0.15),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Row(
                              children: const [
                                Icon(Icons.push_pin_rounded, size: 12, color: Colors.amber),
                                SizedBox(width: 3),
                                Text(
                                  'PINNED',
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w900,
                                    color: Colors.amber,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        const Spacer(),
                        Text(
                          selectedItem.category,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: plaza.textSecondary,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),

                    // Title
                    Text(
                      selectedItem.title,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w900,
                        letterSpacing: -0.3,
                        height: 1.3,
                      ),
                    ),
                    const SizedBox(height: 6),

                    // Timestamp
                    Text(
                      formattedDate,
                      style: TextStyle(
                        fontSize: 11,
                        color: plaza.textSecondary,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 14),
                    const Divider(height: 1),
                    const SizedBox(height: 14),

                    // Message Body
                    Text(
                      selectedItem.message,
                      style: TextStyle(
                        fontSize: 14,
                        height: 1.5,
                        color: isDark ? Colors.white70 : Colors.black87,
                      ),
                    ),
                    const SizedBox(height: 20),

                    // Primary Action Button (if any)
                    if (selectedItem.actionUrl != null && selectedItem.actionLabel != null) ...[
                      SizedBox(
                        width: double.infinity,
                        height: 46,
                        child: ElevatedButton.icon(
                          onPressed: () {
                            Navigator.pop(ctx);
                            context.push(selectedItem.actionUrl!);
                          },
                          icon: const Icon(Icons.open_in_new_rounded, size: 16),
                          label: Text(
                            selectedItem.actionLabel!,
                            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: pColor,
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                    ],

                    // Other active broadcasts selector
                    if (allNotices.length > 1) ...[
                      const SizedBox(height: 8),
                      Text(
                        'ALL CAMPUS NOTICES (${allNotices.length})',
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w900,
                          color: plaza.textSecondary,
                          letterSpacing: 1.2,
                        ),
                      ),
                      const SizedBox(height: 8),
                      SizedBox(
                        height: 34,
                        child: ListView.separated(
                          scrollDirection: Axis.horizontal,
                          itemCount: allNotices.length,
                          separatorBuilder: (context, index) => const SizedBox(width: 8),
                          itemBuilder: (context, idx) {
                            final notice = allNotices[idx];
                            final isCur = notice.id == selectedItem.id;
                            return ChoiceChip(
                              label: Text(
                                notice.title,
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: isCur ? FontWeight.w800 : FontWeight.w500,
                                ),
                              ),
                              selected: isCur,
                              onSelected: (_) {
                                setModalState(() {
                                  selectedItem = notice;
                                });
                              },
                              selectedColor: notice.priority.color.withValues(alpha: 0.2),
                              backgroundColor: isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.04),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(8),
                              ),
                              showCheckmark: false,
                            );
                          },
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }
}
