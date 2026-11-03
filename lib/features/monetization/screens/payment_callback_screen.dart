import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../core/services/paystack_service.dart';
import '../../../core/theme/campus_colors.dart';
import '../../../core/theme/campus_typography.dart';
import '../../../core/theme/campus_spacing.dart';
import '../../../shared/widgets/campus_card.dart';

class PaymentCallbackScreen extends ConsumerStatefulWidget {
  final String? reference;

  const PaymentCallbackScreen({
    super.key,
    this.reference,
  });

  @override
  ConsumerState<PaymentCallbackScreen> createState() => _PaymentCallbackScreenState();
}

class _PaymentCallbackScreenState extends ConsumerState<PaymentCallbackScreen> {
  bool _isLoading = true;
  bool _isSuccess = false;
  String? _errorMessage;
  String? _purpose;
  Map<String, dynamic>? _ticket;
  Map<String, dynamic>? _listing;

  @override
  void initState() {
    super.initState();
    _verifyTransaction();
  }

  Future<void> _verifyTransaction() async {
    final refCode = widget.reference;
    if (refCode == null || refCode.isEmpty) {
      setState(() {
        _isLoading = false;
        _isSuccess = false;
        _errorMessage = 'No transaction reference found in callback.';
      });
      return;
    }

    try {
      final paystackService = ref.read(paystackServiceProvider);
      final result = await paystackService.verifyPayment(refCode);

      if (!mounted) return;

      if (result.isSuccess && result.status == 'success') {
        HapticFeedback.heavyImpact();
        setState(() {
          _isLoading = false;
          _isSuccess = true;
          _ticket = result.ticket;
          _listing = result.listing;
        });
      } else {
        HapticFeedback.mediumImpact();
        setState(() {
          _isLoading = false;
          _isSuccess = false;
          _errorMessage = result.message ?? 'Payment verification was not successful.';
        });
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _isSuccess = false;
        _errorMessage = e.toString();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = isDark ? CampusColors.backgroundDark : CampusColors.background;
    final surface = isDark ? CampusColors.surfaceDark : CampusColors.surface;
    final textPrimary = isDark ? CampusColors.textPrimaryDark : CampusColors.textPrimary;
    final textSecondary = isDark ? CampusColors.textSecondaryDark : CampusColors.textSecondary;
    final border = isDark ? CampusColors.borderDark : CampusColors.border;

    return Scaffold(
      backgroundColor: bg,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: CampusCard(
                padding: const EdgeInsets.all(28),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (_isLoading) ...[
                      const SizedBox(height: 16),
                      const SizedBox(
                        width: 56,
                        height: 56,
                        child: CircularProgressIndicator(
                          strokeWidth: 3.5,
                          valueColor: AlwaysStoppedAnimation<Color>(CampusColors.amber),
                        ),
                      ),
                      const SizedBox(height: 24),
                      Text(
                        'Verifying Payment',
                        style: GoogleFonts.instrumentSerif(
                          fontSize: 26,
                          fontWeight: FontWeight.w700,
                          color: textPrimary,
                        ),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 10),
                      Text(
                        'Checking with Paystack secure servers...\nPlease keep this window open.',
                        style: CampusTextStyles.bodyMD(color: textSecondary),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 16),
                    ] else if (_isSuccess) ...[
                      Container(
                        width: 72,
                        height: 72,
                        decoration: BoxDecoration(
                          color: CampusColors.success.withAlpha(isDark ? 40 : 25),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.check_circle_rounded,
                          color: CampusColors.success,
                          size: 44,
                        ),
                      ),
                      const SizedBox(height: 20),
                      Text(
                        'Payment Successful!',
                        style: GoogleFonts.instrumentSerif(
                          fontSize: 28,
                          fontWeight: FontWeight.w700,
                          color: textPrimary,
                        ),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Your transaction has been confirmed and activated.',
                        style: CampusTextStyles.bodyMD(color: textSecondary),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 20),
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: isDark ? const Color(0xFF1F1D1A) : const Color(0xFFF7F5F0),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: border),
                        ),
                        child: Column(
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text('Reference', style: CampusTextStyles.bodySM(color: textSecondary)),
                                Text(
                                  widget.reference ?? 'N/A',
                                  style: CampusTextStyles.caption(color: textPrimary),
                                ),
                              ],
                            ),
                            const Divider(height: 16),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text('Status', style: CampusTextStyles.bodySM(color: textSecondary)),
                                const Row(
                                  children: [
                                    Icon(Icons.verified_rounded, size: 14, color: CampusColors.success),
                                    SizedBox(width: 4),
                                    Text(
                                      'Completed',
                                      style: TextStyle(
                                        color: CampusColors.success,
                                        fontWeight: FontWeight.bold,
                                        fontSize: 12,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 28),
                      if (_ticket != null)
                        ElevatedButton.icon(
                          onPressed: () => context.go('/my-tickets'),
                          icon: const Icon(Icons.confirmation_number_rounded),
                          label: const Text('View My Tickets'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: CampusColors.amber,
                            foregroundColor: Colors.black,
                            minimumSize: const Size.fromHeight(48),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                          ),
                        )
                      else if (_listing != null)
                        ElevatedButton.icon(
                          onPressed: () => context.go('/my-listings'),
                          icon: const Icon(Icons.star_rounded),
                          label: const Text('View Boosted Listing'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: CampusColors.amber,
                            foregroundColor: Colors.black,
                            minimumSize: const Size.fromHeight(48),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                          ),
                        )
                      else
                        ElevatedButton.icon(
                          onPressed: () => context.go('/home'),
                          icon: const Icon(Icons.home_rounded),
                          label: const Text('Continue to Plaza Home'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: CampusColors.amber,
                            foregroundColor: Colors.black,
                            minimumSize: const Size.fromHeight(48),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                          ),
                        ),
                      const SizedBox(height: 10),
                      TextButton(
                        onPressed: () => context.go('/home'),
                        child: Text('Return to Home', style: TextStyle(color: textSecondary)),
                      ),
                    ] else ...[
                      Container(
                        width: 72,
                        height: 72,
                        decoration: BoxDecoration(
                          color: CampusColors.error.withAlpha(isDark ? 40 : 25),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.error_outline_rounded,
                          color: CampusColors.error,
                          size: 44,
                        ),
                      ),
                      const SizedBox(height: 20),
                      Text(
                        'Payment Failed or Cancelled',
                        style: GoogleFonts.instrumentSerif(
                          fontSize: 26,
                          fontWeight: FontWeight.w700,
                          color: textPrimary,
                        ),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 10),
                      Text(
                        _errorMessage ?? 'The payment could not be completed. No funds were debited.',
                        style: CampusTextStyles.bodyMD(color: textSecondary),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 28),
                      ElevatedButton.icon(
                        onPressed: () => context.go('/home'),
                        icon: const Icon(Icons.arrow_back_rounded),
                        label: const Text('Return to Plaza Home'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: surface,
                          foregroundColor: textPrimary,
                          minimumSize: const Size.fromHeight(48),
                          side: BorderSide(color: border),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
