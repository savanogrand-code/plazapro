import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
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
    final theme = Theme.of(context);
    final plaza = context.plaza;
    final profile = ref.watch(userProfileProvider).value;
    
    // Only landlords or 'both' can list housing
    final canListHousing = profile?.role == 'landlord' || profile?.role == 'both';

    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: plaza.surfaceColor,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Handle bar
            Container(
              width: 40,
              height: 4,
              margin: const EdgeInsets.only(bottom: AppSpacing.lg),
              decoration: BoxDecoration(
                color: plaza.textSecondary.withValues(alpha: 0.3),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            
            Text(
              'What would you like to list?',
              style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: AppSpacing.xl),
            
            if (canListHousing) ...[
              _buildCompactTile(
                context,
                title: 'Hostel / Housing',
                description: 'List a room, self-contain, or flat for rent.',
                icon: Icons.home_work_rounded,
                color: theme.colorScheme.primary,
                onTap: () {
                  context.pop();
                  context.push('/create-listing');
                },
              ),
              const SizedBox(height: AppSpacing.md),
            ],
            
            _buildCompactTile(
              context,
              title: 'Marketplace Item',
              description: 'Sell phones, electronics, furniture, or textbooks.',
              icon: Icons.storefront_rounded,
              color: plaza.accent,
              onTap: () {
                context.pop();
                context.push('/create-marketplace-listing');
              },
            ),
            const SizedBox(height: AppSpacing.md),

            _buildCompactTile(
              context,
              title: 'Find a Roommate',
              description: 'Post accommodation share or room hunt request.',
              icon: Icons.people_alt_rounded,
              color: Colors.teal,
              onTap: () {
                context.pop();
                context.push('/create-roommate');
              },
            ),
            const SizedBox(height: AppSpacing.md),

            _buildCompactTile(
              context,
              title: 'Host an Event',
              description: 'Publish faculty dinners, tutorials, or parties.',
              icon: Icons.celebration_rounded,
              color: Colors.purple,
              onTap: () {
                context.pop();
                context.push('/create-event');
              },
            ),
            const SizedBox(height: AppSpacing.md),

            _buildCompactTile(
              context,
              title: 'Offer a Campus Service',
              description: 'List haircut, braiding, laptop repair, or photography.',
              icon: Icons.work_rounded,
              color: Colors.deepOrange,
              onTap: () {
                context.pop();
                context.push('/create-service');
              },
            ),
            const SizedBox(height: AppSpacing.md),

            _buildCompactTile(
              context,
              title: 'Upload Course Material',
              description: 'Publish past questions, handouts, or revision summaries.',
              icon: Icons.school_rounded,
              color: Colors.blue,
              onTap: () {
                context.pop();
                context.push('/upload-material');
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCompactTile(
    BuildContext context, {
    required String title,
    required String description,
    required IconData icon,
    required Color color,
    required VoidCallback onTap,
  }) {
    final theme = Theme.of(context);
    final plaza = context.plaza;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.md),
        decoration: BoxDecoration(
          border: Border.all(color: plaza.borderColor),
          borderRadius: BorderRadius.circular(16),
          color: plaza.bg,
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.12),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, color: color),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    description,
                    style: theme.textTheme.bodySmall?.copyWith(color: plaza.textSecondary),
                  ),
                ],
              ),
            ),
            Icon(Icons.chevron_right_rounded, color: plaza.textSecondary),
          ],
        ),
      ),
    );
  }
}
