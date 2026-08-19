import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_theme.dart';
import '../../auth/providers/auth_provider.dart';

class CreateMenuScreen extends ConsumerWidget {
  const CreateMenuScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final plaza = context.plaza;
    final isDark = theme.brightness == Brightness.dark;
    final profile = ref.watch(userProfileProvider).value;

    final canListHousing = profile?.role == 'landlord' || profile?.role == 'both';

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
        title: const Text(
          'Create & Publish',
          style: TextStyle(fontWeight: FontWeight.w900, fontSize: 18),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
        children: [
          Text(
            'Select what you would like to share with campus:',
            style: TextStyle(color: plaza.textSecondary, fontSize: 14, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 16),

          if (canListHousing) ...[
            _buildCreationTile(
              context,
              title: 'Hostel / Housing Listing',
              subtitle: 'List a room, self-contain, or flat for student rent.',
              icon: Icons.home_work_rounded,
              color: Colors.blue,
              isDark: isDark,
              onTap: () => context.push('/create-listing'),
            ),
            const SizedBox(height: 12),
          ],

          _buildCreationTile(
            context,
            title: 'Marketplace Item',
            subtitle: 'Sell phones, electronics, gadgets, furniture, or laptops.',
            icon: Icons.storefront_rounded,
            color: plaza.accent,
            isDark: isDark,
            onTap: () => context.push('/create-marketplace-listing'),
          ),
          const SizedBox(height: 12),

          _buildCreationTile(
            context,
            title: 'Find a Roommate',
            subtitle: 'Post an accommodation share or find a study partner to hunt rooms.',
            icon: Icons.people_alt_rounded,
            color: Colors.teal,
            isDark: isDark,
            onTap: () => context.push('/create-roommate'),
          ),
          const SizedBox(height: 12),

          _buildCreationTile(
            context,
            title: 'Host an Event',
            subtitle: 'Publish faculty dinners, tutorials, bootcamps, or campus parties.',
            icon: Icons.celebration_rounded,
            color: Colors.purple,
            isDark: isDark,
            onTap: () => context.push('/create-event'),
          ),
          const SizedBox(height: 12),

          _buildCreationTile(
            context,
            title: 'Offer a Campus Service',
            subtitle: 'List your haircut, braiding, phone repair, photography, or coaching services.',
            icon: Icons.work_rounded,
            color: Colors.deepOrange,
            isDark: isDark,
            onTap: () => context.push('/create-service'),
          ),
          const SizedBox(height: 12),

          _buildCreationTile(
            context,
            title: 'Upload Course Material',
            subtitle: 'Contribute verified past exam questions, lecture handouts, and summaries.',
            icon: Icons.school_rounded,
            color: Colors.indigo,
            isDark: isDark,
            onTap: () => context.push('/upload-material'),
          ),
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
    return Container(
      decoration: BoxDecoration(
        color: isDark ? Colors.white.withValues(alpha: 0.04) : Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.06),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: () {
            HapticFeedback.lightImpact();
            onTap();
          },
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Icon(icon, size: 28, color: color),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        subtitle,
                        style: const TextStyle(fontSize: 12, color: Colors.grey, height: 1.3),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                const Icon(Icons.arrow_forward_ios_rounded, size: 16, color: Colors.grey),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
