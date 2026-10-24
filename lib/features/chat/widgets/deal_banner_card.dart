import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:plaza/core/theme/app_theme.dart';
import 'package:plaza/core/utils/currency_helper.dart';
import '../models/offer_model.dart';
import '../repositories/deal_repository.dart';
import '../providers/deal_provider.dart';
import 'review_dialog.dart';

class DealBannerCard extends ConsumerStatefulWidget {
  final DealOffer offer;
  final String currentUserId;
  final String otherUserName;
  final String? listingTitle;

  const DealBannerCard({
    super.key,
    required this.offer,
    required this.currentUserId,
    required this.otherUserName,
    this.listingTitle,
  });

  @override
  ConsumerState<DealBannerCard> createState() => _DealBannerCardState();
}

class _DealBannerCardState extends ConsumerState<DealBannerCard> {
  bool _isLoading = false;

  bool get isSeller => widget.currentUserId == widget.offer.sellerId;
  bool get isBuyer => widget.currentUserId == widget.offer.buyerId;

  Future<void> _handleAccept() async {
    if (_isLoading) return;
    HapticFeedback.mediumImpact();
    setState(() => _isLoading = true);
    try {
      await ref.read(dealRepositoryProvider).acceptOffer(widget.offer.id);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red));
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _handleDecline() async {
    if (_isLoading) return;
    HapticFeedback.lightImpact();
    setState(() => _isLoading = true);
    try {
      await ref.read(dealRepositoryProvider).declineOffer(widget.offer.id);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red));
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _showCounterDialog() async {
    if (_isLoading) return;
    final controller = TextEditingController(text: widget.offer.amount.toInt().toString());
    final result = await showDialog<double>(
      context: context,
      builder: (context) {
        return AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: const Text('Counter Offer', style: TextStyle(fontWeight: FontWeight.bold)),
          content: TextField(
            controller: controller,
            keyboardType: TextInputType.number,
            autofocus: true,
            decoration: InputDecoration(
              labelText: 'Your Counter Price',
              prefixText: '₦ ',
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
            ElevatedButton(
              onPressed: () {
                final val = double.tryParse(controller.text.trim());
                if (val != null && val > 0) {
                  Navigator.pop(context, val);
                }
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: context.plaza.accent,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
              child: const Text('Send Counter'),
            ),
          ],
        );
      },
    );

    if (result != null) {
      setState(() => _isLoading = true);
      try {
        await ref.read(dealRepositoryProvider).counterOffer(widget.offer.id, result);
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red));
        }
      } finally {
        if (mounted) setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _handleSellerConfirm() async {
    if (_isLoading) return;
    final pinController = TextEditingController();
    String? errorMessage;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: const Row(
            children: [
              Icon(Icons.shield_rounded, color: Colors.green, size: 24),
              SizedBox(width: 8),
              Expanded(
                child: Text('Confirm Sale & Handover', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 17)),
              ),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Ask buyer for their 4-digit Safe Handover PIN shown in their Plaza chat to finalize this deal for ${PlazaCurrency.format(widget.offer.effectiveAmount)}:',
                style: const TextStyle(fontSize: 13, height: 1.3),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: pinController,
                keyboardType: TextInputType.number,
                maxLength: 4,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w900, letterSpacing: 8),
                decoration: InputDecoration(
                  hintText: '••••',
                  counterText: '',
                  errorText: errorMessage,
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                  contentPadding: const EdgeInsets.symmetric(vertical: 10),
                ),
              ),
              const SizedBox(height: 10),
              const Text(
                'This verifies you are meeting at an official campus safe spot and prevents disputes.',
                style: TextStyle(fontSize: 11, color: Colors.grey),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () {
                final entered = pinController.text.trim();
                final expected = widget.offer.verifiedHandoverCode;
                if (entered != expected) {
                  setDialogState(() {
                    errorMessage = 'Incorrect PIN. Ask buyer to check app.';
                  });
                  HapticFeedback.heavyImpact();
                  return;
                }
                Navigator.pop(context, true);
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.green,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              child: const Text('Verify & Complete Sale', style: TextStyle(fontWeight: FontWeight.bold)),
            ),
          ],
        ),
      ),
    );

    if (confirmed == true) {
      setState(() => _isLoading = true);
      try {
        await ref.read(dealRepositoryProvider).sellerConfirmSale(
          offerId: widget.offer.id,
          listingId: widget.offer.listingId,
          listingType: widget.offer.listingType,
          buyerId: widget.offer.buyerId,
          finalPrice: widget.offer.effectiveAmount,
        );
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red));
        }
      } finally {
        if (mounted) setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _handleBuyerConfirm() async {
    if (_isLoading) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Confirm Item Received?'),
        content: const Text(
          'Have you met up with the seller and verified the item in person?',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.green, foregroundColor: Colors.white),
            child: const Text('Yes, Received!'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      setState(() => _isLoading = true);
      try {
        await ref.read(dealRepositoryProvider).buyerConfirmReceipt(
          offerId: widget.offer.id,
          listingId: widget.offer.listingId,
          listingType: widget.offer.listingType,
        );
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red));
        }
      } finally {
        if (mounted) setState(() => _isLoading = false);
      }
    }
  }

  void _openReview() {
    final otherId = isSeller ? widget.offer.buyerId : widget.offer.sellerId;
    ReviewDialog.show(
      context,
      dealId: widget.offer.id,
      listingId: widget.offer.listingId,
      listingType: widget.offer.listingType,
      reviewerId: widget.currentUserId,
      revieweeId: otherId,
      revieweeName: widget.otherUserName,
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final plaza = context.plaza;

    final offer = widget.offer;
    final hasReviewedAsync = ref.watch(hasReviewedDealProvider((dealId: offer.id, userId: widget.currentUserId)));
    final hasReviewed = hasReviewedAsync.value ?? false;

    Color badgeBg;
    Color badgeText;
    String statusTitle;
    String statusSubtitle;
    IconData statusIcon;

    if (offer.isPending) {
      badgeBg = Colors.amber.withValues(alpha: 0.15);
      badgeText = Colors.amber.shade800;
      statusTitle = isSeller ? 'Offer Received' : 'Offer Sent';
      statusSubtitle = isSeller ? 'Buyer is waiting for your response' : 'Waiting for seller to accept or counter';
      statusIcon = Icons.hourglass_top_rounded;
    } else if (offer.isCountered) {
      badgeBg = Colors.blue.withValues(alpha: 0.15);
      badgeText = Colors.blue.shade700;
      statusTitle = 'Counter-Offer: ${PlazaCurrency.format(offer.counterAmount ?? 0)}';
      statusSubtitle = isSeller ? 'Waiting for buyer to accept counter' : 'Seller sent a counter price';
      statusIcon = Icons.swap_horiz_rounded;
    } else if (offer.isAccepted) {
      badgeBg = Colors.green.withValues(alpha: 0.15);
      badgeText = Colors.green.shade700;
      statusTitle = 'Offer Accepted 🎉';
      statusSubtitle = 'Agreed on ${PlazaCurrency.format(offer.effectiveAmount)}. Propose a meetup to handover.';
      statusIcon = Icons.check_circle_rounded;
    } else if (offer.isSellerConfirmed) {
      badgeBg = Colors.teal.withValues(alpha: 0.15);
      badgeText = Colors.teal.shade700;
      statusTitle = 'Seller Confirmed Handover 🤝';
      statusSubtitle = isBuyer ? 'Please confirm that you received the item' : 'Waiting for buyer receipt confirmation';
      statusIcon = Icons.handshake_rounded;
    } else if (offer.isBuyerConfirmed) {
      badgeBg = Colors.teal.withValues(alpha: 0.15);
      badgeText = Colors.teal.shade700;
      statusTitle = 'Buyer Confirmed Receipt ✅';
      statusSubtitle = isSeller ? 'Please finalize sale confirmation' : 'Waiting for seller confirmation';
      statusIcon = Icons.verified_rounded;
    } else if (offer.isCompleted) {
      badgeBg = Colors.purple.withValues(alpha: 0.15);
      badgeText = Colors.purple.shade700;
      statusTitle = 'Deal Completed! 🏆';
      statusSubtitle = 'Sale finalized and marked sold on Plaza.';
      statusIcon = Icons.stars_rounded;
    } else {
      badgeBg = Colors.red.withValues(alpha: 0.15);
      badgeText = Colors.red.shade700;
      statusTitle = 'Offer Declined';
      statusSubtitle = 'This offer was not accepted.';
      statusIcon = Icons.cancel_rounded;
    }

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isDark ? Colors.white.withValues(alpha: 0.06) : Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.08),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Status Header
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(color: badgeBg, shape: BoxShape.circle),
                child: Icon(statusIcon, size: 18, color: badgeText),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      statusTitle,
                      style: TextStyle(
                        fontWeight: FontWeight.w900,
                        fontSize: 14,
                        color: isDark ? Colors.white : Colors.black87,
                      ),
                    ),
                    Text(
                      statusSubtitle,
                      style: TextStyle(fontSize: 11, color: plaza.textSecondary),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              Text(
                PlazaCurrency.format(offer.effectiveAmount),
                style: TextStyle(
                  fontWeight: FontWeight.w900,
                  fontSize: 16,
                  color: plaza.accent,
                ),
              ),
            ],
          ),

          // ── Safe Meetup Handover Code Box (For Buyer) ──
          if ((offer.isAccepted || offer.isSellerConfirmed) && isBuyer) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: plaza.accent.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: plaza.accent.withValues(alpha: 0.3)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.security_rounded, size: 16, color: plaza.accent),
                      const SizedBox(width: 6),
                      Text(
                        'Campus Safe-Trade PIN',
                        style: TextStyle(
                          fontWeight: FontWeight.w900,
                          fontSize: 12,
                          color: plaza.accent,
                        ),
                      ),
                      const Spacer(),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: plaza.accent,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          offer.verifiedHandoverCode,
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w900,
                            fontSize: 15,
                            letterSpacing: 2,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Meet the seller at a FULAFIA Safe-Trade Zone. Only give this 4-digit PIN to the seller AFTER physically inspecting the item!',
                    style: TextStyle(
                      fontSize: 11,
                      color: plaza.textSecondary,
                      height: 1.3,
                    ),
                  ),
                ],
              ),
            ),
          ],

          // Action Buttons
          if (_isLoading) ...[
            const Padding(
              padding: EdgeInsets.only(top: 12),
              child: Center(child: SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))),
            ),
          ] else ...[
            // 1. Pending Actions
            if (offer.isPending && isSeller) ...[
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: ElevatedButton(
                      onPressed: _handleAccept,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.green,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                      child: const Text('Accept', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton(
                      onPressed: _showCounterDialog,
                      style: OutlinedButton.styleFrom(
                        foregroundColor: plaza.accent,
                        side: BorderSide(color: plaza.accent),
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                      child: const Text('Counter', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton(
                    onPressed: _handleDecline,
                    icon: const Icon(Icons.close_rounded, color: Colors.redAccent),
                    tooltip: 'Decline',
                  ),
                ],
              ),
            ],

            // 2. Countered Actions for Buyer
            if (offer.isCountered && isBuyer) ...[
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: ElevatedButton(
                      onPressed: _handleAccept,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.green,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                      child: const Text('Accept Counter', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton(
                      onPressed: _handleDecline,
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.redAccent,
                        side: const BorderSide(color: Colors.redAccent),
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                      child: const Text('Decline'),
                    ),
                  ),
                ],
              ),
            ],

            // 3. Accepted: Seller "Confirm Sale / Handover"
            if (offer.isAccepted && isSeller) ...[
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: _handleSellerConfirm,
                  icon: const Icon(Icons.check_circle_outline_rounded, size: 18),
                  label: const Text('Confirm Handover (Mark as Sold)', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.green.shade700,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                ),
              ),
            ],

            // 4. Seller Confirmed: Buyer "Confirm Received Item"
            if (offer.isSellerConfirmed && isBuyer) ...[
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: _handleBuyerConfirm,
                  icon: const Icon(Icons.verified_rounded, size: 18),
                  label: const Text('Confirm Item Received ✅', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: plaza.accent,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                ),
              ),
            ],

            // 5. Completed: Rate Experience Button
            if (offer.isCompleted) ...[
              const SizedBox(height: 10),
              if (!hasReviewed) ...[
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: _openReview,
                    icon: const Icon(Icons.star_rounded, color: Colors.amber, size: 18),
                    label: Text('Rate $widget.otherUserName', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: plaza.accent,
                      side: BorderSide(color: plaza.accent),
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                  ),
                ),
              ] else ...[
                Row(
                  children: [
                    const Icon(Icons.check_circle_rounded, color: Colors.green, size: 14),
                    const SizedBox(width: 4),
                    Text('You reviewed this deal', style: TextStyle(color: plaza.textSecondary, fontSize: 11)),
                  ],
                ),
              ],
            ],
          ],
        ],
      ),
    );
  }
}
