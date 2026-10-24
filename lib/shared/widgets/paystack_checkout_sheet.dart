import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/models/payment_model.dart';
import '../../core/services/paystack_service.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/currency_helper.dart';
import '../../features/auth/providers/auth_provider.dart';
import 'plaza_button.dart';

/// Plaza Design System — Unified Paystack Checkout Bottom Sheet
/// Zero-trust client-side payment sheet invoking Supabase Edge Functions.
class PaystackCheckoutSheet extends ConsumerStatefulWidget {
  final int amount; // in Naira
  final String purpose; // 'event_ticket', 'listing_bump', etc.
  final String title;
  final String? subtitle;
  final Map<String, dynamic>? metadata;
  final String? email;

  const PaystackCheckoutSheet({
    super.key,
    required this.amount,
    required this.purpose,
    required this.title,
    this.subtitle,
    this.metadata,
    this.email,
  });

  /// Displays the Paystack Checkout Sheet and returns PaystackVerifyResult if successful
  static Future<PaystackVerifyResult?> show(
    BuildContext context, {
    required int amount,
    required String purpose,
    required String title,
    String? subtitle,
    Map<String, dynamic>? metadata,
    String? email,
  }) {
    return showModalBottomSheet<PaystackVerifyResult>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => PaystackCheckoutSheet(
        amount: amount,
        purpose: purpose,
        title: title,
        subtitle: subtitle,
        metadata: metadata,
        email: email,
      ),
    );
  }

  @override
  ConsumerState<PaystackCheckoutSheet> createState() => _PaystackCheckoutSheetState();
}

class _PaystackCheckoutSheetState extends ConsumerState<PaystackCheckoutSheet> {
  bool _isInitializing = false;
  bool _isVerifying = false;
  String? _authorizationUrl;
  String? _reference;
  String? _errorMessage;
  Timer? _pollingTimer;

  @override
  void dispose() {
    _pollingTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final plaza = context.plaza;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final formattedAmount = PlazaCurrency.format(widget.amount);

    return Container(
      padding: EdgeInsets.only(
        top: 16,
        left: 20,
        right: 20,
        bottom: MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      decoration: BoxDecoration(
        color: plaza.surfaceColor,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.4 : 0.15),
            blurRadius: 20,
            offset: const Offset(0, -4),
          ),
        ],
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
                  height: 5,
                  decoration: BoxDecoration(
                    color: plaza.textSecondary.withValues(alpha: 0.25),
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.md),

              // Header: Title & Close
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: AppColors.success.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Icon(Icons.lock_outline_rounded, color: AppColors.success, size: 20),
                      ),
                      const SizedBox(width: 10),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Paystack Checkout',
                            style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16),
                          ),
                          Text(
                            'Bank-grade 256-bit SSL encrypted',
                            style: TextStyle(color: plaza.textSecondary, fontSize: 11),
                          ),
                        ],
                      ),
                    ],
                  ),
                  IconButton(
                    icon: const Icon(Icons.close_rounded, size: 22),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.lg),

              // Item Details Card
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: isDark ? Colors.white.withValues(alpha: 0.04) : Colors.black.withValues(alpha: 0.03),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: isDark ? Colors.white10 : Colors.black12,
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.title,
                      style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
                    ),
                    if (widget.subtitle != null) ...[
                      const SizedBox(height: 4),
                      Text(
                        widget.subtitle!,
                        style: TextStyle(color: plaza.textSecondary, fontSize: 13),
                      ),
                    ],
                    const Divider(height: 24),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('Subtotal', style: TextStyle(color: plaza.textSecondary, fontSize: 14)),
                        Text(formattedAmount, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('Gateway Processing Fee', style: TextStyle(color: plaza.textSecondary, fontSize: 13)),
                        const Text('₦0 (Free)', style: TextStyle(color: AppColors.success, fontWeight: FontWeight.bold, fontSize: 13)),
                      ],
                    ),
                    const Divider(height: 20),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Total Payable',
                          style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16),
                        ),
                        Text(
                          formattedAmount,
                          style: TextStyle(
                            color: plaza.accent,
                            fontWeight: FontWeight.w900,
                            fontSize: 20,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.md),

              // Supported Channels info
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  _buildPaymentBadge(Icons.credit_card_rounded, 'Cards'),
                  _buildPaymentBadge(Icons.account_balance_rounded, 'Bank Transfer'),
                  _buildPaymentBadge(Icons.dialpad_rounded, 'USSD'),
                  _buildPaymentBadge(Icons.qr_code_2_rounded, 'QR Code'),
                ],
              ),
              const SizedBox(height: AppSpacing.lg),

              // Error banner if any
              if (_errorMessage != null) ...[
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppColors.error.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppColors.error.withValues(alpha: 0.3)),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.error_outline_rounded, color: AppColors.error, size: 20),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          _errorMessage!,
                          style: const TextStyle(color: AppColors.error, fontSize: 13),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
              ],

              // Actions
              if (_reference == null) ...[
                PlazaButton(
                  label: _isInitializing ? 'Connecting to Paystack...' : 'Pay $formattedAmount with Paystack',
                  icon: Icons.payment_rounded,
                  loading: _isInitializing,
                  onPressed: _isInitializing ? null : _handleInitiatePayment,
                ),
              ] else ...[
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AppColors.success.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: AppColors.success.withValues(alpha: 0.3)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Icon(Icons.check_circle_outline_rounded, color: AppColors.success, size: 20),
                          const SizedBox(width: 8),
                          const Expanded(
                            child: Text(
                              'Payment Session Ready',
                              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'If mobile Safari or Chrome blocked the popup, tap the button below to open Paystack directly.',
                        style: TextStyle(color: plaza.textSecondary, fontSize: 12),
                      ),
                      if (_reference != null) ...[
                        const SizedBox(height: 4),
                        Text(
                          'Ref: $_reference',
                          style: TextStyle(color: plaza.textSecondary.withValues(alpha: 0.8), fontSize: 11, fontFamily: 'monospace'),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                PlazaButton(
                  label: 'Open Secure Paystack Page ↗',
                  icon: Icons.open_in_new_rounded,
                  onPressed: _launchPaymentUrl,
                ),
                const SizedBox(height: 10),
                PlazaButton(
                  label: _isVerifying ? 'Confirming with Paystack...' : 'I Have Completed Payment',
                  variant: PlazaButtonVariant.secondary,
                  icon: Icons.verified_user_rounded,
                  loading: _isVerifying,
                  onPressed: _isVerifying ? null : _handleVerifyPayment,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPaymentBadge(IconData icon, String label) {
    final plaza = context.plaza;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: plaza.surfaceAltColor,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: plaza.textSecondary),
          const SizedBox(width: 5),
          Text(
            label,
            style: TextStyle(color: plaza.textSecondary, fontSize: 11, fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }

  Future<void> _handleInitiatePayment() async {
    setState(() {
      _isInitializing = true;
      _errorMessage = null;
    });

    try {
      final paystackService = ref.read(paystackServiceProvider);
      final currentUser = ref.read(authUserProvider).value;
      final userEmail = widget.email ?? currentUser?.email ?? 'student@plaza.app';

      final mergedMetadata = {
        ...?widget.metadata,
        'user_id': currentUser?.id,
        'purpose': widget.purpose,
      };

      final initResult = await paystackService.initializePayment(
        amount: widget.amount,
        purpose: widget.purpose,
        email: userEmail,
        metadata: mergedMetadata,
      );

      if (!mounted) return;

      if (initResult.isSuccess && initResult.reference != null) {
        setState(() {
          _isInitializing = false;
          _reference = initResult.reference;
          _authorizationUrl = initResult.authorizationUrl;
        });

        _startAutoPolling();
        await _launchPaymentUrl();
      } else {
        setState(() {
          _isInitializing = false;
          _errorMessage = initResult.message ?? 'Unable to connect to Paystack payment gateway.';
        });
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isInitializing = false;
        _errorMessage = e.toString();
      });
    }
  }

  void _startAutoPolling() {
    _pollingTimer?.cancel();
    _pollingTimer = Timer.periodic(const Duration(seconds: 4), (timer) async {
      if (!mounted || _reference == null || _isVerifying) return;
      try {
        final paystackService = ref.read(paystackServiceProvider);
        final verifyResult = await paystackService.verifyPayment(_reference!);
        if (!mounted) return;
        if (verifyResult.isSuccess && verifyResult.status == 'success') {
          timer.cancel();
          HapticFeedback.heavyImpact();
          Navigator.of(context).pop(verifyResult);
        }
      } catch (_) {
        // Continue periodic polling until user completes or dismisses
      }
    });
  }

  Future<void> _launchPaymentUrl() async {
    if (_authorizationUrl == null || _authorizationUrl!.isEmpty) return;
    try {
      final uri = Uri.parse(_authorizationUrl!);
      await launchUrl(
        uri,
        mode: kIsWeb ? LaunchMode.platformDefault : LaunchMode.externalApplication,
        webOnlyWindowName: kIsWeb ? '_blank' : null,
      );
    } catch (e) {
      debugPrint('Error launching Paystack URL: $e');
    }
  }

  Future<void> _handleVerifyPayment() async {
    if (_reference == null) return;

    setState(() {
      _isVerifying = true;
      _errorMessage = null;
    });

    try {
      final paystackService = ref.read(paystackServiceProvider);
      final verifyResult = await paystackService.verifyPayment(_reference!);

      if (!mounted) return;

      if (verifyResult.isSuccess && verifyResult.status == 'success') {
        _pollingTimer?.cancel();
        HapticFeedback.heavyImpact();
        Navigator.of(context).pop(verifyResult);
      } else {
        setState(() {
          _isVerifying = false;
          _errorMessage = verifyResult.message ?? 'Payment has not been confirmed yet. Please wait a moment and try again.';
        });
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isVerifying = false;
        _errorMessage = e.toString();
      });
    }
  }
}
