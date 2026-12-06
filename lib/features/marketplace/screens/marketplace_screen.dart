import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/theme/campus_colors.dart';
import '../../../core/theme/campus_typography.dart';
import '../../../shared/widgets/campus_button.dart';
import '../../../shared/widgets/guest_prompt_sheet.dart';
import '../../auth/providers/auth_provider.dart';
import 'marketplace_feed.dart';

class MarketplaceScreen extends ConsumerWidget {
  const MarketplaceScreen({super.key});

  void _onSellPressed(BuildContext context, WidgetRef ref) {
    HapticFeedback.lightImpact();
    final user = ref.read(authUserProvider).value;
    if (user == null) {
      GuestPromptSheet.show(
        context,
        actionTitle: 'Sign in to Sell on Plaza',
        message: 'Create a free student account in 1 tap to post items at 0% commission.',
      );
      return;
    }
    final profile = ref.read(userProfileProvider).value;
    if (profile?.verificationStatus != 'verified') {
      showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: const Text('Verification Required'),
          content: const Text(
            'To keep campus trading safe, only verified members can publish listings. Please complete your identity verification to start selling.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            CampusButton(
              label: 'Verify Now',
              expand: false,
              onTap: () {
                Navigator.pop(ctx);
                context.push('/verification');
              },
            ),
          ],
        ),
      );
      return;
    }
    context.push('/create-marketplace-listing');
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = isDark ? CampusColors.backgroundDark : CampusColors.background;

    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
        backgroundColor: bg,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: Icon(
            Icons.arrow_back_ios_new_rounded,
            size: 18,
            color: isDark ? CampusColors.textPrimaryDark : CampusColors.textPrimary,
          ),
          onPressed: () {
            if (context.canPop()) {
              context.pop();
            } else {
              context.go('/home');
            }
          },
        ),
        title: Text(
          'Campus Marketplace',
          style: CampusTextStyles.headingLG(
            color: isDark ? CampusColors.textPrimaryDark : CampusColors.textPrimary,
          ),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 14),
            child: CampusButton(
              label: 'Sell Item',
              icon: const Icon(Icons.add_rounded, size: 16, color: CampusColors.onAmber),
              expand: false,
              onTap: () => _onSellPressed(context, ref),
            ),
          ),
        ],
      ),
      body: const MarketplaceFeed(),
    );
  }
}
