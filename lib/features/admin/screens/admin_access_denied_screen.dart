import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../core/theme/campus_colors.dart';
import '../../../core/theme/campus_typography.dart';
import '../../../core/theme/campus_spacing.dart';
import '../../../shared/widgets/campus_button.dart';
import '../../../shared/widgets/campus_card.dart';
import '../../auth/providers/auth_provider.dart';

class AdminAccessDeniedScreen extends ConsumerWidget {
  const AdminAccessDeniedScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final user = ref.watch(authUserProvider).value;
    final profile = ref.watch(userProfileProvider).value;

    return Scaffold(
      backgroundColor: isDark ? CampusColors.backgroundDark : CampusColors.background,
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: CampusCard(
              padding: const EdgeInsets.all(32),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 64,
                    height: 64,
                    decoration: BoxDecoration(
                      color: CampusColors.error.withAlpha(25),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.shield_outlined,
                      size: 32,
                      color: CampusColors.error,
                    ),
                  ),
                  const SizedBox(height: 20),
                  Text(
                    'Restricted Access',
                    style: GoogleFonts.instrumentSerif(
                      fontSize: 32,
                      fontWeight: FontWeight.w700,
                      color: isDark ? CampusColors.textPrimaryDark : CampusColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Plaza Staff & Landlord Command Center',
                    style: CampusTextStyles.labelMD(color: CampusColors.amber),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    user == null
                        ? 'Please sign in with a verified campus administrator, staff, or moderator credential to access this dashboard.'
                        : 'Your account (${profile?.fullName ?? user.email}) is registered as "${profile?.role ?? "student"}", which is not authorized to access administrative controls.',
                    textAlign: TextAlign.center,
                    style: CampusTextStyles.bodyMD(
                      color: isDark ? CampusColors.textSecondaryDark : CampusColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 28),
                  if (user == null)
                    CampusButton(
                      label: 'Sign In to Admin Console',
                      onTap: () => context.go('/signin'),
                    )
                  else ...[
                    CampusButton(
                      label: 'Sign Out & Use Different Account',
                      onTap: () async {
                        HapticFeedback.lightImpact();
                        await ref.read(authControllerProvider.notifier).signOut();
                        if (context.mounted) context.go('/signin');
                      },
                    ),
                    const SizedBox(height: 12),
                    CampusButton.ghost(
                      label: 'Return to Student App',
                      onTap: () {
                        // Open student app URL
                        context.go('/');
                      },
                    ),
                  ],
                  const SizedBox(height: 24),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                    decoration: BoxDecoration(
                      color: isDark ? Colors.white.withAlpha(8) : Colors.black.withAlpha(6),
                      borderRadius: BorderRadius.circular(CampusRadius.sm),
                    ),
                    child: Text(
                      'BT-LINKS CYBER VENTURES · System Operator (BN: 8626419)',
                      style: CampusTextStyles.labelSM(
                        color: isDark ? CampusColors.textTertiaryDark : CampusColors.textTertiary,
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
