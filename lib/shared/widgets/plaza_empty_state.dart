import 'package:flutter/material.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_theme.dart';

class PlazaEmptyState extends StatelessWidget {
  final String title;
  final String subtitle;
  final IconData icon;

  const PlazaEmptyState({super.key, required this.title, required this.subtitle, required this.icon});

  @override
  Widget build(BuildContext context) {
    final plaza = context.plaza;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.xxl),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 64, color: plaza.textSecondary.withValues(alpha: 0.3)),
            const SizedBox(height: AppSpacing.lg),
            Text(title, style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18, color: (Theme.of(context).brightness == Brightness.dark ? Colors.white : Colors.black87))),
            const SizedBox(height: AppSpacing.sm),
            Text(subtitle, textAlign: TextAlign.center, style: TextStyle(color: plaza.textSecondary, fontSize: 14)),
          ],
        ),
      ),
    );
  }
}
