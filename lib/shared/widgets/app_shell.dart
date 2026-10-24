import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_theme.dart';
import '../../features/auth/providers/auth_provider.dart';
import '../../features/chat/providers/chat_provider.dart';
import '../../features/create/widgets/create_bottom_sheet.dart';
import '../../features/marketplace/providers/marketplace_provider.dart';

/// Modern AppShell with a floating frosted glass bottom navigation bar.
class AppShell extends ConsumerWidget {
  const AppShell({super.key, required this.navigationShell});

  final StatefulNavigationShell navigationShell;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final plaza = context.plaza;
    final isDark = theme.brightness == Brightness.dark;

    return Stack(
      children: [
        Scaffold(
          backgroundColor: plaza.bg,
          body: navigationShell,
          extendBody: true,
          bottomNavigationBar: _buildFloatingBottomBar(context, ref, isDark),
        ),

        // Draft Saved Floating Bubble
        if (ref.watch(draftBubbleProvider))
          Positioned(
            right: 16,
            top: 100,
            child: GestureDetector(
              onTap: () {
                ref.read(draftBubbleProvider.notifier).state = false;
                final profile = ref.read(userProfileProvider).value;
                if (profile?.role == 'student') {
                  context.push('/create-marketplace-listing');
                } else {
                  CreateBottomSheet.show(context);
                }
              },
              child: Material(
                color: Colors.transparent,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                  decoration: BoxDecoration(
                    color: plaza.accent,
                    borderRadius: BorderRadius.circular(30),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.3),
                        blurRadius: 10,
                        offset: const Offset(0, 4),
                      ),
                    ],
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.28),
                    ),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.edit_document, color: Colors.white, size: 18),
                      SizedBox(width: 8),
                      Text(
                        'Draft Saved',
                        style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildFloatingBottomBar(
    BuildContext context,
    WidgetRef ref,
    bool isDark,
  ) {
    final plaza = context.plaza;

    return Padding(
      padding: EdgeInsets.fromLTRB(
        16,
        0,
        16,
        MediaQuery.of(context).padding.bottom > 0
            ? MediaQuery.of(context).padding.bottom
            : 16,
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 580),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(24),
            child: _buildBlur(
              child: Container(
                height: 70,
            padding: const EdgeInsets.symmetric(horizontal: 8),
            decoration: BoxDecoration(
              color: (isDark ? Colors.black : Colors.white).withValues(
                alpha: 0.85,
              ),
              borderRadius: BorderRadius.circular(24),
              border: Border.all(
                color: (isDark ? Colors.white : Colors.black).withValues(
                  alpha: 0.1,
                ),
                width: 1.5,
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: isDark ? 0.4 : 0.08),
                  blurRadius: 20,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _buildNavItem(
                  context,
                  0,
                  Icons.home_outlined,
                  Icons.home_rounded,
                  'Home',
                  isDark,
                ),

                _buildNavItem(
                  context,
                  1,
                  Icons.grid_view_outlined,
                  Icons.grid_view_rounded,
                  'Explore',
                  isDark,
                ),

                // Center Post Button
                GestureDetector(
                  onTap: () {
                    HapticFeedback.mediumImpact();
                    CreateBottomSheet.show(context);
                  },
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 42,
                        height: 42,
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: [plaza.accent, const Color(0xFFD9822B)],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          ),
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.35),
                            width: 1.5,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: plaza.accent.withValues(alpha: 0.45),
                              blurRadius: 10,
                              offset: const Offset(0, 3),
                            ),
                          ],
                        ),
                        child: const Icon(
                          Icons.add_rounded,
                          color: Colors.white,
                          size: 26,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        'Post',
                        style: TextStyle(
                          color: isDark ? Colors.white70 : Colors.black87,
                          fontWeight: FontWeight.w600,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ),

                // Chats Tab with dynamic unread badge
                Consumer(
                  builder: (context, ref, child) {
                    final unreadCount =
                        ref.watch(unreadMessagesCountProvider).value ?? 0;
                    return _buildNavItem(
                      context,
                      2,
                      Icons.chat_bubble_outline_rounded,
                      Icons.chat_bubble_rounded,
                      'Chats',
                      isDark,
                      badgeCount: unreadCount,
                    );
                  },
                ),

                _buildNavItem(
                  context,
                  3,
                  Icons.person_outline_rounded,
                  Icons.person_rounded,
                  'Profile',
                  isDark,
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  ),
);
}

  Widget _buildBlur({required Widget child}) {
    if (kIsWeb) return child;
    return BackdropFilter(
      filter: ImageFilter.blur(sigmaX: 25, sigmaY: 25),
      child: child,
    );
  }

  Widget _buildNavItem(
    BuildContext context,
    int index,
    IconData icon,
    IconData activeIcon,
    String label,
    bool isDark, {
    int badgeCount = 0,
  }) {
    final isSelected = navigationShell.currentIndex == index;
    final activeColor = context.plaza.accent;
    final inactiveColor = isDark ? Colors.white60 : Colors.black54;

    Widget iconWidget = Icon(
      isSelected ? activeIcon : icon,
      color: isSelected ? activeColor : inactiveColor,
      size: isSelected ? 25 : 23,
    );

    if (badgeCount > 0) {
      iconWidget = Badge(
        label: Text(badgeCount > 99 ? '99+' : badgeCount.toString()),
        backgroundColor: Colors.redAccent,
        textColor: Colors.white,
        child: iconWidget,
      );
    }

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {
        HapticFeedback.selectionClick();
        navigationShell.goBranch(
          index,
          initialLocation: index == navigationShell.currentIndex,
        );
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: isSelected
              ? (activeColor.withValues(alpha: isDark ? 0.16 : 0.10))
              : Colors.transparent,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AnimatedScale(
              scale: isSelected ? 1.08 : 1.0,
              duration: const Duration(milliseconds: 200),
              curve: Curves.easeOutBack,
              child: iconWidget,
            ),
            const SizedBox(height: 3),
            Text(
              label,
              style: TextStyle(
                color: isSelected ? activeColor : inactiveColor,
                fontWeight: isSelected ? FontWeight.w800 : FontWeight.w500,
                fontSize: 11,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
