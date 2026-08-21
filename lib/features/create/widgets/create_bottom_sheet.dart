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
    final isDark = theme.brightness == Brightness.dark;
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
            
            // Role Badge
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: (canListHousing ? Colors.green : plaza.accent).withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    canListHousing ? Icons.apartment_rounded : Icons.school_rounded,
                    size: 14,
                    color: canListHousing ? Colors.green : plaza.accent,
                  ),
                  const SizedBox(width: 5),
                  Text(
                    canListHousing ? 'LANDLORD & AGENT PORTAL' : 'STUDENT CREATOR HUB',
                    style: TextStyle(
                      color: canListHousing ? Colors.green : plaza.accent,
                      fontSize: 10,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 0.5,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            
            Text(
              canListHousing ? 'Property Management & Listings' : 'What would you like to list?',
              style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: AppSpacing.lg),
            
            if (canListHousing) ...[
              _buildCompactTile(
                context,
                title: 'Hostel / Lodge Listing',
                description: 'Publish a new self-contain, single room, or flat.',
                icon: Icons.home_work_rounded,
                color: Colors.green,
                onTap: () {
                  context.pop();
                  context.push('/create-listing');
                },
              ),
              const SizedBox(height: AppSpacing.md),
              _buildCompactTile(
                context,
                title: 'Marketplace Item',
                description: 'Sell furnishings, appliances, fans, or mattresses.',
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
                title: 'Property & Campus Service',
                description: 'Offer maintenance, plumbing, electrical, or cleaning.',
                icon: Icons.handyman_rounded,
                color: Colors.teal,
                onTap: () {
                  context.pop();
                  context.push('/create-service');
                },
              ),
            ] else ...[
              _buildCompactTile(
                context,
                title: 'Marketplace Item',
                description: 'Sell phones, electronics, textbooks, or room gear.',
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
                title: 'Upload Course Material',
                description: 'Publish past questions, handouts, or revision notes.',
                icon: Icons.school_rounded,
                color: Colors.blue,
                onTap: () {
                  context.pop();
                  context.push('/upload-material');
                },
              ),
              const SizedBox(height: AppSpacing.md),
              _buildCompactTile(
                context,
                title: 'Host a Campus Event',
                description: 'Publish departmental dinners, tutorials, or parties.',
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
                title: 'Offer a Student Service',
                description: 'List haircut, braiding, laptop repair, or graphics.',
                icon: Icons.work_rounded,
                color: Colors.deepOrange,
                onTap: () {
                  context.pop();
                  context.push('/create-service');
                },
              ),
              const SizedBox(height: AppSpacing.md),
              InkWell(
                onTap: () {
                  context.pop();
                  context.push('/profile-settings');
                },
                borderRadius: BorderRadius.circular(12),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  decoration: BoxDecoration(
                    color: isDark ? Colors.white.withValues(alpha: 0.04) : Colors.black.withValues(alpha: 0.03),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: isDark ? Colors.white10 : Colors.black12),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.info_outline_rounded, size: 16, color: Colors.blue),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Are you a Landlord or Property Agent? Switch role in Profile Settings to list hostels.',
                          style: TextStyle(fontSize: 11, color: plaza.textSecondary),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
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
