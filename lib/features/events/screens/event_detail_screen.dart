import 'dart:async';
import 'package:flutter/material.dart';
import '../../../core/utils/cloudinary_url_helper.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import 'package:plaza/core/providers/campus_provider.dart';
import 'package:plaza/core/theme/app_theme.dart';
import 'package:plaza/core/theme/app_spacing.dart';
import 'package:plaza/features/auth/providers/auth_provider.dart';
import 'package:plaza/shared/widgets/universal_share_sheet.dart';
import 'package:plaza/shared/widgets/paystack_checkout_sheet.dart';
import 'package:plaza/shared/widgets/guest_prompt_sheet.dart';
import '../../../core/constants/app_constants.dart';
import '../models/event_model.dart';
import '../providers/event_provider.dart';
import '../widgets/ticket_pass_card.dart';

class EventDetailScreen extends ConsumerStatefulWidget {
  final CampusEvent event;

  const EventDetailScreen({super.key, required this.event});

  @override
  ConsumerState<EventDetailScreen> createState() => _EventDetailScreenState();
}

class _EventDetailScreenState extends ConsumerState<EventDetailScreen> {
  String _selectedTier = 'free_rsvp';
  bool _isBooking = false;
  late Timer _timer;
  Duration _timeLeft = Duration.zero;

  @override
  void initState() {
    super.initState();
    _selectedTier = widget.event.isFree ? 'free_rsvp' : 'regular';
    _calculateTimeLeft();
    _timer = Timer.periodic(const Duration(minutes: 1), (_) => _calculateTimeLeft());
  }

  void _calculateTimeLeft() {
    final diff = widget.event.eventDate.difference(DateTime.now());
    if (mounted) {
      setState(() => _timeLeft = diff.isNegative ? Duration.zero : diff);
    }
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  Future<void> _handleBookTicket() async {
    final user = ref.read(authUserProvider).value;
    if (user == null) {
      GuestPromptSheet.show(
        context,
        actionTitle: 'Sign in to Reserve Tickets',
        message: 'Sign in or create an account to get your digital event QR pass delivered to your wallet.',
      );
      return;
    }

    if (_isBooking) return;
    setState(() => _isBooking = true);
    HapticFeedback.mediumImpact();

    int price = 0;
    if (_selectedTier == 'regular') price = widget.event.regularPrice;
    if (_selectedTier == 'vip') price = widget.event.vipPrice;

    // Route paid tickets through Paystack Checkout
    if (price > 0) {
      final verifyResult = await PaystackCheckoutSheet.show(
        context,
        amount: price,
        purpose: 'event_ticket',
        title: 'Ticket: ${widget.event.title}',
        subtitle: '${_selectedTier.toUpperCase()} Pass • ${widget.event.venue}',
        metadata: {
          'event_id': widget.event.id,
          'ticket_type': _selectedTier,
        },
      );

      setState(() => _isBooking = false);

      if (verifyResult != null && verifyResult.isSuccess && mounted) {
        ref.invalidate(userTicketsProvider);
        EventTicket? ticket;
        if (verifyResult.ticket != null) {
          ticket = EventTicket.fromJson(verifyResult.ticket!);
        } else {
          ticket = await ref.read(bookTicketControllerProvider.notifier).bookTicket(
                event: widget.event,
                ticketType: _selectedTier,
                pricePaid: price,
              );
        }
        if (ticket != null && mounted) {
          HapticFeedback.heavyImpact();
          _showTicketIssuedDialog(context, ticket);
        }
      }
      return;
    }

    // Free RSVP passes do not require payment
    final ticket = await ref.read(bookTicketControllerProvider.notifier).bookTicket(
          event: widget.event,
          ticketType: _selectedTier,
          pricePaid: price,
        );

    setState(() => _isBooking = false);

    if (ticket != null && mounted) {
      HapticFeedback.heavyImpact();
      _showTicketIssuedDialog(context, ticket);
    }
  }

  void _showTicketIssuedDialog(BuildContext context, EventTicket ticket) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: const Row(
          children: [
            Icon(Icons.check_circle_rounded, color: Colors.green, size: 28),
            SizedBox(width: 8),
            Text('Ticket Confirmed! 🎉', style: TextStyle(fontWeight: FontWeight.w900)),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Your pass for ${widget.event.title} is now in your Plaza ticket wallet.'),
            const SizedBox(height: 16),
            TicketPassCard(ticket: ticket),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: () {
                  Navigator.pop(ctx);
                  context.push('/my-tickets');
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: Theme.of(context).colorScheme.primary,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  padding: const EdgeInsets.symmetric(vertical: 14),
                ),
                child: const Text('View in My Tickets', style: TextStyle(fontWeight: FontWeight.bold)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final plaza = context.plaza;
    final isDark = theme.brightness == Brightness.dark;
    final currencyFormatter = NumberFormat.currency(symbol: '₦', decimalDigits: 0);

    final dateStr = DateFormat('EEEE, MMMM d, yyyy').format(widget.event.eventDate);
    final days = _timeLeft.inDays;
    final hours = _timeLeft.inHours % 24;

    return Scaffold(
      backgroundColor: plaza.bg,
      body: CustomScrollView(
        slivers: [
          // ── App Bar with Large Banner Image ──
          SliverAppBar(
            expandedHeight: 280,
            pinned: true,
            leading: Padding(
              padding: const EdgeInsets.all(8.0),
              child: CircleAvatar(
                backgroundColor: Colors.black.withValues(alpha: 0.6),
                child: IconButton(
                  icon: const Icon(Icons.arrow_back_ios_new_rounded, color: Colors.white, size: 18),
                  onPressed: () => context.pop(),
                ),
              ),
            ),
            actions: [
              Padding(
                padding: const EdgeInsets.all(8.0),
                child: CircleAvatar(
                  backgroundColor: Colors.black.withValues(alpha: 0.6),
                  child: IconButton(
                    icon: const Icon(Icons.share_rounded, color: Colors.white, size: 18),
                    tooltip: 'Share Event',
                    onPressed: () {
                      UniversalShareSheet.show(
                        context,
                        title: widget.event.title,
                        subtitle: '${DateFormat("EEE, MMM d").format(widget.event.eventDate)} • ${widget.event.venue}',
                        categoryLabel: 'Campus Event',
                        categoryColor: Colors.purple,
                        imageUrl: widget.event.bannerUrl,
                        deepLink: '${AppConstants.webAppUrl}/events/${widget.event.id}',
                        shareText: 'Join me at "${widget.event.title}" on ${DateFormat("MMM d").format(widget.event.eventDate)} at ${widget.event.venue}! Details & Tickets on Plaza: ${AppConstants.webAppUrl}/events/${widget.event.id}',
                      );
                    },
                  ),
                ),
              ),
            ],
            flexibleSpace: FlexibleSpaceBar(
              background: Stack(
                fit: StackFit.expand,
                children: [
                  CachedNetworkImage(
  imageUrl: CloudinaryUrl.detail(widget.event.bannerUrl),
  memCacheWidth: 800, fit: BoxFit.cover,
  placeholder: (context, url) => Container(
    color: Colors.grey.shade200,
    child: const Center(child: CircularProgressIndicator(strokeWidth: 2)),
  ),
  errorWidget: (context, url, error) => Container(
    color: Colors.grey.shade300,
    child: const Center(child: Icon(Icons.broken_image_rounded, color: Colors.grey)),
  ),
),
                  DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Colors.black.withValues(alpha: 0.3),
                          Colors.black.withValues(alpha: 0.8),
                        ],
                      ),
                    ),
                  ),
                  Positioned(
                    bottom: 20,
                    left: 20,
                    right: 20,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                          decoration: BoxDecoration(
                            color: plaza.accent,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            widget.event.category.displayName,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 11,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          widget.event.title,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 22,
                            fontWeight: FontWeight.w900,
                            height: 1.2,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),

          // ── Body Content ──
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Countdown Clock
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  decoration: BoxDecoration(
                    color: isDark ? Colors.white.withValues(alpha: 0.05) : Colors.black.withValues(alpha: 0.04),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.06),
                    ),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.timer_outlined, color: Colors.orange, size: 22),
                      const SizedBox(width: 10),
                      Text(
                        _timeLeft == Duration.zero
                            ? 'Event is live or completed!'
                            : 'Starts in $days Days, $hours Hours',
                        style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.xl),

                // Organizer Card
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: isDark ? Colors.white.withValues(alpha: 0.04) : Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.06),
                    ),
                  ),
                  child: Row(
                    children: [
                      CircleAvatar(
                        radius: 20,
                        backgroundColor: plaza.accent.withValues(alpha: 0.15),
                        backgroundImage: widget.event.organizerAvatar != null
                            ? CachedNetworkImageProvider(CloudinaryUrl.avatar(widget.event.organizerAvatar!))
                            : null,
                        child: widget.event.organizerAvatar == null
                            ? Text(
                                widget.event.organizerName.isNotEmpty
                                    ? widget.event.organizerName.substring(0, 1)
                                    : 'O',
                                style: TextStyle(
                                  color: plaza.accent,
                                  fontWeight: FontWeight.bold,
                                ),
                              )
                            : null,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Text(
                                  widget.event.organizerName,
                                  style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
                                ),
                                const SizedBox(width: 4),
                                const Icon(Icons.verified_rounded, size: 14, color: Colors.blue),
                              ],
                            ),
                            const Text(
                              'Verified Campus Organizer',
                              style: TextStyle(fontSize: 11, color: Colors.grey),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.xl),

                // Date & Venue Details
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: isDark ? Colors.white.withValues(alpha: 0.04) : Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.06),
                    ),
                  ),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          const Icon(Icons.calendar_today_rounded, size: 20, color: Colors.blue),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(dateStr, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14)),
                                Text(widget.event.timeString ?? '4:00 PM', style: const TextStyle(fontSize: 12, color: Colors.grey)),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const Divider(height: 24),
                      Row(
                        children: [
                          const Icon(Icons.location_on_rounded, size: 20, color: Colors.red),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(widget.event.venue, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14)),
                                Consumer(
                                  builder: (context, ref, _) {
                                    final activeCampus = ref.watch(activeCampusProvider);
                                    return Text(
                                      '${activeCampus.shortName} Campus',
                                      style: const TextStyle(fontSize: 12, color: Colors.grey),
                                    );
                                  },
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.xl),

                // Description
                const Text(
                  'About Event',
                  style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16),
                ),
                const SizedBox(height: 8),
                Text(
                  widget.event.description,
                  style: theme.textTheme.bodyMedium?.copyWith(height: 1.4, fontSize: 14),
                ),
                const SizedBox(height: AppSpacing.xl),

                // Ticket Tier Selector
                const Text(
                  'Select Ticket Tier',
                  style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16),
                ),
                const SizedBox(height: 8),
                if (widget.event.isFree) ...[
                  _buildTierOption(
                    title: 'Free RSVP Pass',
                    price: 'FREE',
                    val: 'free_rsvp',
                    isDark: isDark,
                    plaza: plaza,
                  ),
                ] else ...[
                  if (widget.event.regularPrice > 0)
                    _buildTierOption(
                      title: 'Regular Pass',
                      price: currencyFormatter.format(widget.event.regularPrice),
                      val: 'regular',
                      isDark: isDark,
                      plaza: plaza,
                    ),
                  if (widget.event.vipPrice > 0) ...[
                    const SizedBox(height: 8),
                    _buildTierOption(
                      title: 'VIP Pass & Dinner Table',
                      price: currencyFormatter.format(widget.event.vipPrice),
                      val: 'vip',
                      isDark: isDark,
                      plaza: plaza,
                    ),
                  ],
                ],
                const SizedBox(height: AppSpacing.xxl),

                // Book Button
                _isBooking
                    ? const Center(child: CircularProgressIndicator())
                    : SizedBox(
                        width: double.infinity,
                        child: ElevatedButton(
                          onPressed: _handleBookTicket,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: plaza.accent,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 16),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                            ),
                          ),
                          child: Text(
                            widget.event.isFree ? 'RSVP for Free' : 'Get E-Ticket',
                            style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16),
                          ),
                        ),
                      ),
                const SizedBox(height: 40),
              ],
            ),
          ),
        ),
      ],
    ),
  );
}

  Widget _buildTierOption({
    required String title,
    required String price,
    required String val,
    required bool isDark,
    required dynamic plaza,
  }) {
    final isSelected = _selectedTier == val;
    return GestureDetector(
      onTap: () {
        HapticFeedback.selectionClick();
        setState(() => _selectedTier = val);
      },
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: isSelected
              ? (isDark ? plaza.accent.withValues(alpha: 0.2) : plaza.accent.withValues(alpha: 0.1))
              : (isDark ? Colors.white.withValues(alpha: 0.04) : Colors.white),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isSelected ? plaza.accent : (isDark ? Colors.white10 : Colors.black12),
            width: isSelected ? 2 : 1,
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              children: [
                Icon(
                  isSelected ? Icons.radio_button_checked : Icons.radio_button_off,
                  color: isSelected ? plaza.accent : Colors.grey,
                  size: 20,
                ),
                const SizedBox(width: 10),
                Text(title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14)),
              ],
            ),
            Text(price, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 14)),
          ],
        ),
      ),
    );
  }
}
