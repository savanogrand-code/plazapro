import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:plaza/core/theme/app_theme.dart';
import 'package:plaza/core/theme/app_spacing.dart';
import '../../admin/providers/announcement_provider.dart';
import '../../admin/models/campus_announcement.dart';

class CampusAnnouncementBanner extends ConsumerStatefulWidget {
  const CampusAnnouncementBanner({super.key});

  @override
  ConsumerState<CampusAnnouncementBanner> createState() => _CampusAnnouncementBannerState();
}

class _CampusAnnouncementBannerState extends ConsumerState<CampusAnnouncementBanner> {
  final PageController _pageController = PageController();
  Timer? _autoScrollTimer;
  int _currentPage = 0;
  bool _isDismissed = false;

  @override
  void dispose() {
    _autoScrollTimer?.cancel();
    _pageController.dispose();
    super.dispose();
  }

  void _startAutoScroll(int pageCount) {
    _autoScrollTimer?.cancel();
    if (pageCount <= 1) return;
    _autoScrollTimer = Timer.periodic(const Duration(seconds: 5), (_) {
      if (!mounted || !_pageController.hasClients) return;
      final nextPage = (_currentPage + 1) % pageCount;
      _pageController.animateToPage(
        nextPage,
        duration: const Duration(milliseconds: 500),
        curve: Curves.easeInOutCubic,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_isDismissed) return const SizedBox.shrink();

    final plaza = context.plaza;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final announcements = ref.watch(activeAnnouncementsProvider);

    if (announcements.isEmpty) return const SizedBox.shrink();

    // Record impressions for visible announcements
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && announcements.isNotEmpty) {
        _startAutoScroll(announcements.length);
      }
    });

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          height: 140,
          child: PageView.builder(
            controller: _pageController,
            itemCount: announcements.length,
            onPageChanged: (index) {
              setState(() => _currentPage = index);
              // Increment impression count
              ref.read(announcementsProvider.notifier).incrementImpressions(announcements[index].id);
            },
            itemBuilder: (context, index) {
              return _AnnouncementCard(
                item: announcements[index],
                isDark: isDark,
                plaza: plaza,
                onDismiss: () => setState(() => _isDismissed = true),
              );
            },
          ),
        ),
        if (announcements.length > 1)
          Padding(
            padding: const EdgeInsets.only(top: 6, bottom: 4),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: List.generate(
                announcements.length,
                (index) => AnimatedContainer(
                  duration: const Duration(milliseconds: 300),
                  margin: const EdgeInsets.symmetric(horizontal: 3),
                  width: _currentPage == index ? 20 : 6,
                  height: 6,
                  decoration: BoxDecoration(
                    color: _currentPage == index
                        ? announcements[index].priority.color
                        : (isDark ? Colors.white24 : Colors.black12),
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _AnnouncementCard extends StatelessWidget {
  final CampusAnnouncement item;
  final bool isDark;
  final PlazaThemeExtension plaza;
  final VoidCallback onDismiss;

  const _AnnouncementCard({
    required this.item,
    required this.isDark,
    required this.plaza,
    required this.onDismiss,
  });

  @override
  Widget build(BuildContext context) {
    final priorityColor = item.priority.color;

    return Container(
      margin: const EdgeInsets.fromLTRB(AppSpacing.lg, 4, AppSpacing.lg, 0),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: priorityColor.withValues(alpha: isDark ? 0.15 : 0.08),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: priorityColor.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: priorityColor,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(item.priority.icon, size: 12, color: Colors.white),
                    const SizedBox(width: 4),
                    Text(
                      item.priority.displayName.toUpperCase(),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 10,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 0.5,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              if (item.isPinned)
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: Icon(Icons.push_pin_rounded, size: 14, color: Colors.amber.shade700),
                ),
              Flexible(
                child: Text(
                  item.category,
                  style: TextStyle(
                    color: plaza.textSecondary,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const Spacer(),
              InkWell(
                onTap: () {
                  HapticFeedback.lightImpact();
                  onDismiss();
                },
                child: Padding(
                  padding: const EdgeInsets.all(2),
                  child: Icon(Icons.close_rounded, size: 16, color: plaza.textSecondary),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            item.title,
            style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 14),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 3),
          Text(
            item.message,
            style: TextStyle(color: plaza.textSecondary, fontSize: 12, height: 1.3),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
          if (item.actionUrl != null && item.actionLabel != null) ...[
            const Spacer(),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: () => context.push(item.actionUrl!),
                icon: Text(
                  item.actionLabel!,
                  style: TextStyle(
                    color: priorityColor,
                    fontWeight: FontWeight.w800,
                    fontSize: 12,
                  ),
                ),
                label: Icon(Icons.arrow_forward_rounded, size: 14, color: priorityColor),
                style: TextButton.styleFrom(
                  padding: EdgeInsets.zero,
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
