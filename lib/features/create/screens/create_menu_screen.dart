import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/campus_colors.dart';
import '../../../core/theme/campus_typography.dart';
import '../../../core/theme/campus_spacing.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/widgets/campus_card.dart';

class CreateMenuScreen extends StatelessWidget {
  const CreateMenuScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final plaza = context.plaza;
    final isDark = theme.brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: plaza.bg,
      appBar: AppBar(
        backgroundColor: plaza.bg,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
          onPressed: () {
            if (context.canPop()) {
              context.pop();
            } else {
              context.go('/home');
            }
          },
        ),
        title: Text(
          'Create & Publish',
          style: CampusTextStyles.headingLG(
            color: isDark ? CampusColors.textPrimaryDark : CampusColors.textPrimary,
          ),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 40),
        children: [
          Text(
            'Select what you would like to share with campus:',
            style: CampusTextStyles.bodyMD(
              color: isDark ? CampusColors.textSecondaryDark : CampusColors.textSecondary,
            ),
          ),
          const SizedBox(height: 16),

          ...[
            _buildCreationTile(
              context,
              title: 'Hostel / Housing Listing',
              subtitle: 'For verified hosts: a room, self-contain or flat.',
              icon: Icons.home_work_rounded,
              color: Colors.green,
              isDark: isDark,
              onTap: () => context.push('/create-listing'),
            ),
            const SizedBox(height: 12),
          ],

          _buildCreationTile(
            context,
            title: 'Marketplace Item',
            subtitle: 'Sell phones, electronics, gadgets, furniture, or textbooks.',
            icon: Icons.storefront_rounded,
            color: CampusColors.amber,
            isDark: isDark,
            onTap: () => context.push('/create-marketplace-listing'),
          ),
          const SizedBox(height: 12),

          ...[
            _buildCreationTile(
              context,
              title: 'Find a Roommate',
              subtitle: 'Post an accommodation share or find a partner to hunt rooms.',
              icon: Icons.people_alt_rounded,
              color: Colors.teal,
              isDark: isDark,
              onTap: () => context.push('/create-roommate'),
            ),
            const SizedBox(height: 12),

            _buildCreationTile(
              context,
              title: 'Host an Event',
              subtitle: 'Publish faculty dinners, tutorials, bootcamps, or campus events.',
              icon: Icons.celebration_rounded,
              color: Colors.purple,
              isDark: isDark,
              onTap: () => context.push('/create-event'),
            ),
            const SizedBox(height: 12),

            _buildCreationTile(
              context,
              title: 'Offer a Service',
              subtitle: 'Hair, repairs, tailoring, tutoring and more.',
              icon: Icons.handyman_outlined,
              color: Colors.blueGrey,
              isDark: isDark,
              onTap: () => context.push('/create-service'),
            ),
            const SizedBox(height: 12),

            _buildCreationTile(
              context,
              title: 'Sell Food',
              subtitle: 'Register your kitchen and set your menu.',
              icon: Icons.restaurant_rounded,
              color: Colors.red,
              isDark: isDark,
              onTap: () => context.push('/my-kitchen'),
            ),
            const SizedBox(height: 12),

            _buildCreationTile(
              context,
              title: 'Upload Course Material',
              subtitle: 'Contribute verified past exam questions and lecture handouts.',
              icon: Icons.school_rounded,
              color: Colors.indigo,
              isDark: isDark,
              onTap: () => context.push('/upload-material'),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildCreationTile(
    BuildContext context, {
    required String title,
    required String subtitle,
    required IconData icon,
    required Color color,
    required bool isDark,
    required VoidCallback onTap,
  }) {
    return CampusCard(
      onTap: () {
        HapticFeedback.lightImpact();
        onTap();
      },
      padding: const EdgeInsets.all(16),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: color.withAlpha(25),
              borderRadius: BorderRadius.circular(CampusRadius.md),
            ),
            child: Icon(icon, size: 24, color: color),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: CampusTextStyles.headingMD(
                    color: isDark ? CampusColors.textPrimaryDark : CampusColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  subtitle,
                  style: CampusTextStyles.bodySM(
                    color: isDark ? CampusColors.textSecondaryDark : CampusColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Icon(
            Icons.chevron_right_rounded,
            size: 20,
            color: isDark ? CampusColors.textTertiaryDark : CampusColors.textTertiary,
          ),
        ],
      ),
    );
  }
}
