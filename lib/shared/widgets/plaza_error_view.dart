import 'package:flutter/material.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_theme.dart';

class PlazaErrorView extends StatelessWidget {
  final String message;
  final VoidCallback? onRetry;

  const PlazaErrorView({super.key, required this.message, this.onRetry});

  @override
  Widget build(BuildContext context) {
    final plaza = context.plaza;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.wifi_off_rounded, size: 48, color: plaza.textSecondary.withValues(alpha: 0.5)),
            const SizedBox(height: AppSpacing.lg),
            Text('Oops, something went wrong', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18, color: (Theme.of(context).brightness == Brightness.dark ? Colors.white : Colors.black87))),
            const SizedBox(height: AppSpacing.sm),
            Text(message, textAlign: TextAlign.center, style: TextStyle(color: plaza.textSecondary, fontSize: 14)),
            if (onRetry != null) ...[
              const SizedBox(height: AppSpacing.xl),
              ElevatedButton.icon(
                onPressed: onRetry,
                icon: const Icon(Icons.refresh_rounded),
                label: const Text('Try Again'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: plaza.accent,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
              ),
            ]
          ],
        ),
      ),
    );
  }
}
