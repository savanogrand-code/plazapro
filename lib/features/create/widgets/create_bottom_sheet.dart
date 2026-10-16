import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/app_spacing.dart';
import '../../auth/providers/auth_provider.dart';

class CreateBottomSheet extends ConsumerWidget {
  const CreateBottomSheet({super.key});

  static Future<void> show(BuildContext context) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => const CreateBottomSheet(),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final plaza = context.plaza;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final profile = ref.watch(userProfileProvider).value;

    final isLandlord = profile?.role == 'landlord' || profile?.role == 'both';
    final isGuest = profile?.role == 'guest';

    return Container(
      padding: const EdgeInsets.fromLTRB(AppSpacing.lg, 12, AppSpacing.lg, AppSpacing.xl),
      decoration: BoxDecoration(
        color: plaza.bg,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Drag handle
            Center(
              child: Container(
                width: 44,
                height: 4,
                decoration: BoxDecoration(
                  color: plaza.textSecondary.withValues(alpha: 0.25),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 16),

            // Header: Title & Close Button
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  child: Text(
                    'What do you want to post?',
                    style: GoogleFonts.instrumentSerif(
                      fontSize: 28,
                      fontWeight: FontWeight.w400,
                      color: isDark ? Colors.white : const Color(0xFF1C1917),
                    ),
                  ),
                ),
                GestureDetector(
                  onTap: () => Navigator.of(context).pop(),
                  child: Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: plaza.surfaceColor,
                      shape: BoxShape.circle,
                      border: Border.all(color: plaza.borderColor),
                    ),
                    child: Icon(
                      Icons.close_rounded,
                      size: 20,
                      color: plaza.textSecondary,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),

            // 2x2 Grid of Post Options (Verdant Design)
            GridView.count(
              crossAxisCount: 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              crossAxisSpacing: 12,
              mainAxisSpacing: 12,
              childAspectRatio: 1.15,
              children: [
                // 1. List a home
                _buildGridCard(
                  context,
                  title: 'List a home',
                  subtitle: isLandlord
                      ? 'Find the right person for your space.'
                      : 'Landlord & Host verified portal',
                  icon: Icons.home_outlined,
                  iconBg: const Color(0xFFFBF4E8),
                  iconColor: plaza.accent,
                  onTap: () {
                    context.pop();
                    if (isLandlord) {
                      context.push('/create-listing');
                    } else {
                      _showLandlordOnlyPrompt(context);
                    }
                  },
                ),

                // 2. Sell an item
                _buildGridCard(
                  context,
                  title: 'Sell an item',
                  subtitle: 'List items and reach interested buyers.',
                  icon: Icons.shopping_bag_outlined,
                  iconBg: const Color(0xFFFBF4E8),
                  iconColor: plaza.accent,
                  onTap: () {
                    context.pop();
                    context.push('/create-marketplace-listing');
                  },
                ),

                // 3. Find roommate / Study notes (role adaptive)
                _buildGridCard(
                  context,
                  title: isGuest ? 'Campus Connect' : 'Find a roommate',
                  subtitle: isGuest
                      ? 'Explore student verified market'
                      : 'Match with compatible verified students.',
                  icon: isGuest ? Icons.storefront_outlined : Icons.people_outline_rounded,
                  iconBg: const Color(0xFFFBF4E8),
                  iconColor: plaza.accent,
                  onTap: () {
                    context.pop();
                    if (!isGuest) {
                      context.push('/create-roommate');
                    }
                  },
                ),

                // 4. Create an event
                _buildGridCard(
                  context,
                  title: 'Create an event',
                  subtitle: 'Bring people together around what matters.',
                  icon: Icons.calendar_today_outlined,
                  iconBg: const Color(0xFFFBF4E8),
                  iconColor: plaza.accent,
                  onTap: () {
                    context.pop();
                    context.push('/create-event');
                  },
                ),
              ],
            ),

            const SizedBox(height: 24),

            // Footer: Shield with "Your campus, your marketplace"
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Expanded(
                  child: Divider(
                    color: plaza.borderColor.withValues(alpha: 0.6),
                    thickness: 1,
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.shield_outlined,
                        size: 15,
                        color: plaza.accent,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        'Your campus, your marketplace',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                          color: plaza.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: Divider(
                    color: plaza.borderColor.withValues(alpha: 0.6),
                    thickness: 1,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
          ],
        ),
      ),
    );
  }

  Widget _buildGridCard(
    BuildContext context, {
    required String title,
    required String subtitle,
    required IconData icon,
    required Color iconBg,
    required Color iconColor,
    required VoidCallback onTap,
  }) {
    final plaza = context.plaza;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: plaza.surfaceColor,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: plaza.borderColor,
            width: 1,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: isDark ? 0.2 : 0.03),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.center,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: isDark ? plaza.accent.withValues(alpha: 0.15) : iconBg,
                shape: BoxShape.circle,
              ),
              child: Icon(
                icon,
                color: iconColor,
                size: 24,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              title,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: isDark ? Colors.white : const Color(0xFF1C1917),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              subtitle,
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 10.5,
                height: 1.3,
                color: plaza.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showLandlordOnlyPrompt(BuildContext context) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Landlords Only'),
        content: const Text(
          'Listing housing accommodations is restricted to verified Landlords and Property Managers on Plaza. You can update your role in Profile Settings.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.of(ctx).pop();
              context.push('/profile-settings');
            },
            child: const Text('Go to Settings'),
          ),
        ],
      ),
    );
  }
}
