import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import '../../core/theme/campus_colors.dart';
import '../../core/theme/campus_shadows.dart';
import '../../features/create/widgets/create_bottom_sheet.dart';

/// Plaza main app shell — 4-tab bottom navigation + central amber Create FAB
class AppShell extends StatelessWidget {
  const AppShell({super.key, required this.navigationShell});

  final StatefulNavigationShell navigationShell;

  static const List<_TabItem> _tabs = [
    _TabItem(icon: Icons.home_outlined, activeIcon: Icons.home, label: 'Home', index: 0),
    _TabItem(icon: Icons.explore_outlined, activeIcon: Icons.explore, label: 'Explore', index: 1),
    _TabItem(icon: Icons.chat_bubble_outline, activeIcon: Icons.chat_bubble, label: 'Chat', index: 2),
    _TabItem(icon: Icons.person_outline, activeIcon: Icons.person, label: 'Profile', index: 3),
  ];

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final Color navBg = isDark ? CampusColors.surfaceDark : CampusColors.surface;
    final Color borderColor = isDark ? CampusColors.borderDark : CampusColors.border;
    final Color selectedColor = isDark ? CampusColors.amberLight : CampusColors.amber;
    final Color unselectedColor =
        isDark ? CampusColors.textTertiaryDark : CampusColors.textTertiary;

    return Scaffold(
      body: navigationShell,
      extendBody: true,
      floatingActionButton: _CreateFAB(),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerDocked,
      bottomNavigationBar: _BottomNav(
        tabs: _tabs,
        currentIndex: _adjustedIndex(navigationShell.currentIndex),
        isDark: isDark,
        navBg: navBg,
        borderColor: borderColor,
        selectedColor: selectedColor,
        unselectedColor: unselectedColor,
        onTap: (index) => _onTabTap(context, index),
      ),
    );
  }

  /// Adjusts index to skip the center Create slot (index 2)
  int _adjustedIndex(int shellIndex) {
    if (shellIndex >= 2) return shellIndex + 1;
    return shellIndex;
  }

  void _onTabTap(BuildContext context, int displayIndex) {
    if (displayIndex == 2) {
      // Centre Create FAB tap — handled by FAB itself
      return;
    }
    final int shellIndex = displayIndex > 2 ? displayIndex - 1 : displayIndex;
    HapticFeedback.selectionClick();
    navigationShell.goBranch(
      shellIndex,
      initialLocation: shellIndex == navigationShell.currentIndex,
    );
  }
}

class _BottomNav extends StatelessWidget {
  const _BottomNav({
    required this.tabs,
    required this.currentIndex,
    required this.isDark,
    required this.navBg,
    required this.borderColor,
    required this.selectedColor,
    required this.unselectedColor,
    required this.onTap,
  });

  final List<_TabItem> tabs;
  final int currentIndex;
  final bool isDark;
  final Color navBg;
  final Color borderColor;
  final Color selectedColor;
  final Color unselectedColor;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: navBg,
        border: Border(top: BorderSide(color: borderColor, width: 1)),
        boxShadow: isDark ? [] : CampusShadows.bottomNav,
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 60,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              // Left 2 tabs
              ..._buildTabItems(0, 2),
              // Center spacer for FAB
              const SizedBox(width: 72),
              // Right 2 tabs
              ..._buildTabItems(3, 5),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _buildTabItems(int start, int end) {
    final List<_TabItem> items = tabs.where((t) {
      // Map display slots: left = 0,1; right = 3,4
      final slot = t.index < 2 ? t.index : t.index + 1;
      return slot >= start && slot < end;
    }).toList();

    return items.map((tab) {
      final int displayIndex = tab.index < 2 ? tab.index : tab.index + 1;
      final bool isSelected = currentIndex == displayIndex;
      return Expanded(
        child: _TabButton(
          tab: tab,
          isSelected: isSelected,
          selectedColor: selectedColor,
          unselectedColor: unselectedColor,
          onTap: () => onTap(displayIndex),
        ),
      );
    }).toList();
  }
}

class _TabButton extends StatelessWidget {
  const _TabButton({
    required this.tab,
    required this.isSelected,
    required this.selectedColor,
    required this.unselectedColor,
    required this.onTap,
  });

  final _TabItem tab;
  final bool isSelected;
  final Color selectedColor;
  final Color unselectedColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final Color color = isSelected ? selectedColor : unselectedColor;
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 200),
            child: Icon(
              isSelected ? tab.activeIcon : tab.icon,
              key: ValueKey(isSelected),
              color: color,
              size: 24,
            ),
          ),
          const SizedBox(height: 2),
          AnimatedDefaultTextStyle(
            duration: const Duration(milliseconds: 200),
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
              color: color,
            ),
            child: Text(tab.label),
          ),
        ],
      ),
    );
  }
}

class _CreateFAB extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final Color fabColor = isDark ? CampusColors.amberLight : CampusColors.amber;
    final Color iconColor = isDark ? const Color(0xFF1A1512) : Colors.white;

    return GestureDetector(
      onTap: () {
        HapticFeedback.mediumImpact();
        CreateBottomSheet.show(context);
      },
      child: Container(
        width: 56,
        height: 56,
        decoration: BoxDecoration(
          color: fabColor,
          shape: BoxShape.circle,
          boxShadow: [
            BoxShadow(
              color: fabColor.withAlpha(100),
              blurRadius: 16,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Icon(Icons.add, color: iconColor, size: 28),
      ),
    );
  }
}

class _TabItem {
  const _TabItem({
    required this.icon,
    required this.activeIcon,
    required this.label,
    required this.index,
  });

  final IconData icon;
  final IconData activeIcon;
  final String label;
  final int index;
}
