import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:plaza/core/theme/campus_colors.dart';
import 'package:plaza/core/theme/campus_spacing.dart';
import 'package:plaza/core/theme/campus_typography.dart';
import 'package:plaza/core/theme/campus_shadows.dart';
import 'package:plaza/features/auth/providers/auth_provider.dart';
import 'package:plaza/shared/widgets/campus_button.dart';
import 'package:plaza/shared/widgets/guest_prompt_sheet.dart';
import '../repositories/event_repository.dart';
import '../providers/event_provider.dart';

class ClaimTicketScreen extends ConsumerStatefulWidget {
  final String? ticketCode;
  final String? claimToken;

  const ClaimTicketScreen({
    super.key,
    this.ticketCode,
    this.claimToken,
  });

  @override
  ConsumerState<ClaimTicketScreen> createState() => _ClaimTicketScreenState();
}

class _ClaimTicketScreenState extends ConsumerState<ClaimTicketScreen> {
  bool _isClaiming = false;
  String? _errorMessage;
  String? _successMessage;

  Future<void> _handleClaim() async {
    final user = ref.read(authUserProvider).value;
    if (user == null) {
      GuestPromptSheet.show(
        context,
        actionTitle: 'Sign in to Claim Ticket',
        message: 'Please sign in or create an account to transfer this event pass into your digital wallet.',
      );
      return;
    }

    final token = widget.claimToken?.trim() ?? '';
    if (token.isEmpty) {
      setState(() => _errorMessage = 'Missing claim security token in link.');
      return;
    }

    setState(() {
      _isClaiming = true;
      _errorMessage = null;
    });
    HapticFeedback.mediumImpact();

    final profile = ref.read(userProfileProvider).value;
    final userName = profile?.fullName ?? 'Campus Student';

    final result = await ref.read(eventRepositoryProvider).claimTicket(
          claimToken: token,
          recipientUserId: user.id,
          recipientUserName: userName,
        );

    if (!mounted) return;
    setState(() => _isClaiming = false);

    if (result['success'] == true) {
      HapticFeedback.heavyImpact();
      ref.invalidate(userTicketsProvider);
      setState(() {
        _successMessage = result['message'] as String? ?? 'Pass claimed successfully!';
      });
    } else {
      HapticFeedback.vibrate();
      setState(() {
        _errorMessage = result['message'] as String? ?? 'Could not claim ticket.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textPrimary = isDark ? CampusColors.textPrimaryDark : CampusColors.textPrimary;
    final textSecondary = isDark ? CampusColors.textSecondaryDark : CampusColors.textSecondary;
    final cardBg = isDark ? CampusColors.surfaceDark : CampusColors.surface;
    final borderColor = isDark ? CampusColors.borderDark : CampusColors.border;

    return Scaffold(
      backgroundColor: isDark ? CampusColors.backgroundDark : CampusColors.background,
      appBar: AppBar(
        title: Text('Claim Event Pass', style: CampusTextStyles.headingMD(color: textPrimary)),
        elevation: 0,
        backgroundColor: Colors.transparent,
        leading: IconButton(
          icon: const Icon(Icons.close_rounded),
          onPressed: () => context.canPop() ? context.pop() : context.go('/events'),
        ),
      ),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(CampusSpacing.xl),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: Container(
              padding: const EdgeInsets.all(CampusSpacing.xl),
              decoration: BoxDecoration(
                color: cardBg,
                borderRadius: BorderRadius.circular(CampusRadius.xl),
                border: Border.all(color: borderColor),
                boxShadow: isDark ? CampusShadows.none : CampusShadows.cardLight,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: const EdgeInsets.all(CampusSpacing.lg),
                    decoration: BoxDecoration(
                      color: CampusColors.amber.withValues(alpha: 0.15),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.confirmation_number_rounded,
                      size: 48,
                      color: CampusColors.amber,
                    ),
                  ),
                  const SizedBox(height: CampusSpacing.lg),
                  Text(
                    'Campus Event Ticket',
                    style: CampusTextStyles.headingLG(color: textPrimary),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: CampusSpacing.xs),
                  Text(
                    'A course mate or friend shared an official event pass with you on Plaza.',
                    style: CampusTextStyles.bodyMD(color: textSecondary),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: CampusSpacing.lg),
                  if (widget.ticketCode != null && widget.ticketCode!.isNotEmpty)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: CampusSpacing.lg, vertical: CampusSpacing.md),
                      decoration: BoxDecoration(
                        color: isDark ? Colors.black38 : CampusColors.surfaceVariant,
                        borderRadius: BorderRadius.circular(CampusRadius.md),
                        border: Border.all(color: borderColor),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(Icons.vpn_key_rounded, size: 18, color: CampusColors.amber),
                          const SizedBox(width: CampusSpacing.sm),
                          Text(
                            widget.ticketCode!,
                            style: const TextStyle(
                              fontFamily: 'monospace',
                              fontWeight: FontWeight.w900,
                              fontSize: 16,
                              letterSpacing: 1.5,
                              color: CampusColors.amber,
                            ),
                          ),
                        ],
                      ),
                    ),
                  const SizedBox(height: CampusSpacing.xl),

                  if (_errorMessage != null)
                    Container(
                      margin: const EdgeInsets.only(bottom: CampusSpacing.lg),
                      padding: const EdgeInsets.all(CampusSpacing.md),
                      decoration: BoxDecoration(
                        color: CampusColors.error.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(CampusRadius.md),
                        border: Border.all(color: CampusColors.error.withValues(alpha: 0.3)),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.error_outline_rounded, color: CampusColors.error),
                          const SizedBox(width: CampusSpacing.sm),
                          Expanded(
                            child: Text(
                              _errorMessage!,
                              style: CampusTextStyles.bodySM(color: CampusColors.error),
                            ),
                          ),
                        ],
                      ),
                    ),

                  if (_successMessage != null) ...[
                    Container(
                      margin: const EdgeInsets.only(bottom: CampusSpacing.lg),
                      padding: const EdgeInsets.all(CampusSpacing.md),
                      decoration: BoxDecoration(
                        color: CampusColors.success.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(CampusRadius.md),
                        border: Border.all(color: CampusColors.success.withValues(alpha: 0.3)),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.check_circle_rounded, color: CampusColors.success),
                          const SizedBox(width: CampusSpacing.sm),
                          Expanded(
                            child: Text(
                              _successMessage!,
                              style: CampusTextStyles.bodyMD(color: CampusColors.success),
                            ),
                          ),
                        ],
                      ),
                    ),
                    CampusButton(
                      label: 'Open Ticket Wallet 🎟️',
                      onTap: () => context.go('/my-tickets'),
                    ),
                  ] else ...[
                    CampusButton(
                      label: 'Claim Pass to My Wallet',
                      isLoading: _isClaiming,
                      onTap: _handleClaim,
                    ),
                    const SizedBox(height: CampusSpacing.md),
                    TextButton(
                      onPressed: () => context.go('/events'),
                      child: Text(
                        'Browse Other Events',
                        style: CampusTextStyles.labelMD(color: textSecondary),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
