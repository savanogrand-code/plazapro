import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:plaza/core/theme/app_theme.dart';
import 'package:plaza/core/theme/app_spacing.dart';

class SplashScreen extends ConsumerWidget {
  const SplashScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final plaza = context.plaza;
    final theme = Theme.of(context);

    return Scaffold(
      backgroundColor: plaza.bg,
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.apartment_rounded, size: 80, color: plaza.accent),
            const SizedBox(height: AppSpacing.lg),
            Text(
              'Plaza',
              style: theme.textTheme.displayMedium?.copyWith(
                color: plaza.accent,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: AppSpacing.xxxl),
            CircularProgressIndicator(color: plaza.accent),
          ],
        ),
      ),
    );
  }
}
