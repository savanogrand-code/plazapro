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
    final isGuest = profile?.role == 'guest' || profile == null;

    return Container(
      padding: const EdgeInsets.fromLTRB(AppSpacing.lg, 12, AppSpacing.lg, AppSpacing.xl),
      decoration: BoxDecoration(
        color: plaza.surfaceColor,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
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
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'What would you like to post?',
                        style: GoogleFonts.dmSerifDisplay(
                          fontSize: 22,
                          fontWeight: FontWeight.w400,
                          color: isDark ? Colors.white : const Color(0xFF1C1917),
                        ),
                      ),
                      Text(
                        'Select a category to publish to your campus community',
                        style: TextStyle(
                          fontSize: 12,
                          color: plaza.textSecondary,
                        ),
                      ),
                    ],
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

            // 5 Creation Tiles (Screen 37 Specification)
            GridView.count(
              crossAxisCount: 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              crossAxisSpacing: 12,
              mainAxisSpacing: 12,
              childAspectRatio: 1.02,
              children: [
                // 1. List Housing
                _buildGridCard(
                  context,
                  title: 'List Housing',
                  subtitle: isLandlord
                      ? 'Find student tenants for your space'
                      : 'Landlord & Host verified portal',
                  icon: Icons.home_outlined,
                  iconBg: const Color(0xFFFBF4E8),
                  iconColor: const Color(0xFFE89005),
                  onTap: () {
                    context.pop();
                    if (isGuest) {
                      _showGuestPrompt(context);
                    } else if (isLandlord) {
                      context.push('/create-listing');
                    } else {
                      _showLandlordOnlyPrompt(context);
                    }
                  },
                ),

                // 2. Sell an Item
                _buildGridCard(
                  context,
                  title: 'Sell an Item',
                  subtitle: 'List textbooks, electronics, and goods',
                  icon: Icons.shopping_bag_outlined,
                  iconBg: const Color(0xFFE8F5E9),
                  iconColor: const Color(0xFF2E7D32),
                  onTap: () {
                    context.pop();
                    if (isGuest) {
                      _showGuestPrompt(context);
                    } else {
                      context.push('/create-marketplace-listing');
                    }
                  },
                ),

                // 3. Upload Study Notes
                _buildGridCard(
                  context,
                  title: 'Upload Study Pack',
                  subtitle: 'Share past questions & handouts',
                  icon: Icons.menu_book_outlined,
                  iconBg: const Color(0xFFE3F2FD),
                  iconColor: const Color(0xFF1565C0),
                  onTap: () {
                    context.pop();
                    if (isGuest) {
                      _showGuestPrompt(context);
                    } else {
                      context.push('/upload-academic-material');
                    }
                  },
                ),

                // 4. Find Roommate
                _buildGridCard(
                  context,
                  title: 'Find a Roommate',
                  subtitle: 'Match with compatible verified students',
                  icon: Icons.people_outline_rounded,
                  iconBg: const Color(0xFFF3E5F5),
                  iconColor: const Color(0xFF6A1B9A),
                  onTap: () {
                    context.pop();
                    if (isGuest) {
                      _showGuestPrompt(context);
                    } else {
                      context.push('/create-roommate');
                    }
                  },
                ),
              ],
            ),
            const SizedBox(height: 12),

            // 5. Full Width Tile: Create an Event
            _buildFullWidthCard(
              context,
              title: 'Create a Campus Event',
              subtitle: 'Organize departmental dinners, academic symposiums, or shows',
              icon: Icons.confirmation_number_outlined,
              iconBg: const Color(0xFFFCE4EC),
              iconColor: const Color(0xFFD81B60),
              onTap: () {
                context.pop();
                if (isGuest) {
                  _showGuestPrompt(context);
                } else {
                  context.push('/create-event');
                }
              },
            ),
            const SizedBox(height: 10),

            // 6. Full Width Tile: Offer a Campus Service
            _buildFullWidthCard(
              context,
              title: 'Offer a Campus Service',
              subtitle: 'List your student business, laundry, tech repair, tailoring, or tutoring',
              icon: Icons.handyman_outlined,
              iconBg: const Color(0xFFE0F2F1),
              iconColor: const Color(0xFF00695C),
              onTap: () {
                context.pop();
                if (isGuest) {
                  _showGuestPrompt(context);
                } else {
                  context.push('/create-service');
                }
              },
            ),

            const SizedBox(height: 20),

            // Footer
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
                    children: [
                      Icon(Icons.shield_outlined, size: 14, color: plaza.accent),
                      const SizedBox(width: 4),
                      Text(
                        'Verified Campus Network',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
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
          ],
        ),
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

    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF1E1E2C) : Colors.white,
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
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: isDark ? iconColor.withValues(alpha: 0.15) : iconBg,
                shape: BoxShape.circle,
              ),
              child: Icon(
                icon,
                color: iconColor,
                size: 22,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              title,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: isDark ? Colors.white : const Color(0xFF1C1917),
              ),
            ),
            const SizedBox(height: 3),
            Text(
              subtitle,
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 10,
                height: 1.2,
                color: plaza.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFullWidthCard(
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

    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF1E1E2C) : Colors.white,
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
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: isDark ? iconColor.withValues(alpha: 0.15) : iconBg,
                shape: BoxShape.circle,
              ),
              child: Icon(
                icon,
                color: iconColor,
                size: 22,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: isDark ? Colors.white : const Color(0xFF1C1917),
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: TextStyle(
                      fontSize: 11,
                      color: plaza.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            Icon(Icons.arrow_forward_ios_rounded, size: 14, color: plaza.textSecondary),
          ],
        ),
      ),
    );
  }

  void _showLandlordOnlyPrompt(BuildContext context) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Host & Landlord Portal 🏠'),
        content: const Text(
          'Listing full student lodges is reserved for verified Landlords and Caretakers. As a student, you can post a Bedspace/Roommate request under "Find a Roommate", or apply for Host verification in Settings.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(ctx);
              context.push('/create-roommate');
            },
            child: const Text('Find Roommate'),
          ),
        ],
      ),
    );
  }

  void _showGuestPrompt(BuildContext context) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Account Required 🎓'),
        content: const Text(
          'Please sign in or create a student account to publish listings, study materials, or roommate requests on Plaza.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(ctx);
              context.push('/signin');
            },
            child: const Text('Sign In'),
          ),
        ],
      ),
    );
  }
}
