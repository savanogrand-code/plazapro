import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:plaza/core/theme/app_theme.dart';
import 'package:plaza/features/auth/providers/auth_provider.dart';
import 'marketplace_feed.dart';

class MarketplaceScreen extends ConsumerWidget {
  const MarketplaceScreen({super.key});

  void _onSellPressed(BuildContext context, WidgetRef ref) {
    HapticFeedback.lightImpact();
    final profile = ref.read(userProfileProvider).value;
    if (profile?.verificationStatus != 'verified') {
      showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Verification Required'),
          content: const Text(
            'To keep campus trading safe, only verified members can publish listings. Please complete your identity verification to start selling.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () {
                Navigator.pop(ctx);
                context.push('/verification');
              },
              child: const Text('Verify Now'),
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
    final plaza = context.plaza;
    return Scaffold(
      backgroundColor: plaza.bg,
      appBar: AppBar(
        backgroundColor: plaza.bg,
        surfaceTintColor: Colors.transparent,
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
          'Campus Marketplace',
          style: TextStyle(fontWeight: FontWeight.w900, fontSize: 18),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 8),
            child: ElevatedButton.icon(
              onPressed: () => _onSellPressed(context, ref),
              style: ElevatedButton.styleFrom(
                backgroundColor: plaza.accent,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20),
                ),
                elevation: 0,
              ),
              icon: const Icon(Icons.add_rounded, size: 18),
              label: const Text(
                'Sell Item',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
              ),
            ),
          ),
        ],
      ),
      body: const MarketplaceFeed(),
    );
  }
}
