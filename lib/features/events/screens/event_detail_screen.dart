import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import 'package:plaza/core/providers/campus_provider.dart';
import 'package:plaza/core/theme/campus_colors.dart';
import 'package:plaza/core/theme/campus_spacing.dart';
import 'package:plaza/core/theme/campus_typography.dart';
import 'package:plaza/core/theme/campus_shadows.dart';
import 'package:plaza/features/auth/providers/auth_provider.dart';
import 'package:plaza/shared/widgets/campus_button.dart';
import 'package:plaza/shared/widgets/universal_share_sheet.dart';
import 'package:plaza/shared/widgets/paystack_checkout_sheet.dart';
import 'package:plaza/shared/widgets/guest_prompt_sheet.dart';
import 'package:plaza/shared/widgets/plaza_image.dart';
import 'package:plaza/shared/widgets/plaza_avatar.dart';
import '../../../core/constants/app_constants.dart';
import '../models/event_model.dart';
import '../providers/event_provider.dart';
import '../repositories/event_repository.dart';
import '../widgets/ticket_pass_card.dart';

class EventDetailScreen extends ConsumerStatefulWidget {
  final CampusEvent event;

  const EventDetailScreen({super.key, required this.event});

  @override
  ConsumerState<EventDetailScreen> createState() => _EventDetailScreenState();
}

class _EventDetailScreenState extends ConsumerState<EventDetailScreen> {
  String _selectedTier = 'free_rsvp';
  int _quantity = 1;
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

    int singlePrice = 0;
    if (_selectedTier == 'regular') singlePrice = widget.event.regularPrice;
    if (_selectedTier == 'vip') singlePrice = widget.event.vipPrice;

    final totalPrice = singlePrice * _quantity;

    // Route paid tickets through Paystack Checkout
    if (totalPrice > 0) {
      final verifyResult = await PaystackCheckoutSheet.show(
        context,
        amount: totalPrice,
        purpose: 'event_ticket',
        title: 'Ticket: ${widget.event.title}',
        subtitle: '$_quantity x ${_selectedTier.toUpperCase()} Pass${_quantity > 1 ? "es" : ""} • ${widget.event.venue}',
        metadata: {
          'event_id': widget.event.id,
          'ticket_type': _selectedTier,
          'quantity': _quantity,
        },
      );

      if (!mounted) return;
      setState(() => _isBooking = false);

      if (verifyResult != null && verifyResult.isSuccess && mounted) {
        ref.invalidate(userTicketsProvider);
        List<EventTicket> tickets = [];
        if (verifyResult.ticket != null) {
          try {
            tickets.add(EventTicket.fromJson(verifyResult.ticket!));
          } catch (_) {}
        }
        if (tickets.isEmpty) {
          final userId = ref.read(authUserProvider).value?.id;
          if (userId != null) {
            final userTickets = await ref.read(eventRepositoryProvider).getUserTickets(userId);
            tickets = userTickets
                .where((t) => t.eventId == widget.event.id)
                .take(_quantity)
                .toList();
          }
        }

        if (tickets.isNotEmpty && mounted) {
          HapticFeedback.heavyImpact();
          _showTicketIssuedDialog(context, tickets);
        }
      }
      return;
    }

    // Free RSVP passes do not require payment
    final tickets = await ref.read(bookTicketControllerProvider.notifier).bookMultipleTickets(
          event: widget.event,
          ticketType: _selectedTier,
          pricePaid: 0,
          quantity: 1,
        );

    if (!mounted) return;
    setState(() => _isBooking = false);

    if (tickets.isNotEmpty && mounted) {
      HapticFeedback.heavyImpact();
      _showTicketIssuedDialog(context, tickets);
    }
  }

  void _showTicketIssuedDialog(BuildContext context, List<EventTicket> tickets) {
    final count = tickets.length;
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(CampusRadius.xl)),
        title: Row(
          children: [
            const Icon(Icons.check_circle_rounded, color: CampusColors.success, size: 28),
            const SizedBox(width: CampusSpacing.sm),
            Expanded(
              child: Text(
                count > 1 ? '$count Tickets Confirmed! 🎉' : 'Ticket Confirmed! 🎉',
                style: CampusTextStyles.headingMD(),
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              count > 1
                  ? 'Your $count passes for ${widget.event.title} are ready in your Plaza digital wallet. You can share extra passes with friends directly via WhatsApp!'
                  : 'Your pass for ${widget.event.title} is now in your Plaza ticket wallet.',
              style: CampusTextStyles.bodyMD(),
            ),
            const SizedBox(height: CampusSpacing.lg),
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 280),
              child: SingleChildScrollView(
                child: TicketPassCard(ticket: tickets.first),
              ),
            ),
            const SizedBox(height: CampusSpacing.lg),
            SizedBox(
              width: double.infinity,
              child: CampusButton(
                label: count > 1 ? 'View & Share Passes ($count)' : 'View in My Tickets',
                onTap: () {
                  Navigator.pop(ctx);
                  context.push('/my-tickets');
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final currencyFormatter = NumberFormat.currency(symbol: '₦', decimalDigits: 0);

    final dateStr = DateFormat('EEEE, MMMM d, yyyy').format(widget.event.eventDate);
    final days = _timeLeft.inDays;
    final hours = _timeLeft.inHours % 24;

    final bgColor = isDark ? CampusColors.backgroundDark : CampusColors.background;
    final cardBg = isDark ? CampusColors.surfaceDark : CampusColors.surface;
    final borderColor = isDark ? CampusColors.borderDark : CampusColors.border;
    final textPrimary = isDark ? CampusColors.textPrimaryDark : CampusColors.textPrimary;
    final textSecondary = isDark ? CampusColors.textSecondaryDark : CampusColors.textSecondary;

    return Scaffold(
      backgroundColor: bgColor,
      body: CustomScrollView(
        slivers: [
          // ── App Bar with Large Banner Image ──
          SliverAppBar(
            expandedHeight: 280,
            pinned: true,
            backgroundColor: isDark ? CampusColors.surfaceDark : CampusColors.surface,
            leading: Padding(
              padding: const EdgeInsets.all(CampusSpacing.sm),
              child: CircleAvatar(
                backgroundColor: Colors.black.withValues(alpha: 0.6),
                child: IconButton(
                  icon: const Icon(Icons.arrow_back_ios_new_rounded, color: Colors.white, size: 18),
                  onPressed: () => context.canPop() ? context.pop() : context.go('/events'),
                ),
              ),
            ),
            actions: [
              Padding(
                padding: const EdgeInsets.all(CampusSpacing.sm),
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
                        categoryColor: CampusColors.amber,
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
                  PlazaImage(
                    imageUrl: widget.event.bannerUrl,
                    width: double.infinity,
                    height: double.infinity,
                    memCacheWidth: 1000,
                    category: PlazaImageCategory.event,
                    fallbackLabel: widget.event.title,
                  ),
                  DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Colors.black.withValues(alpha: 0.2),
                          Colors.black.withValues(alpha: 0.8),
                        ],
                      ),
                    ),
                  ),
                  Positioned(
                    bottom: CampusSpacing.xl,
                    left: CampusSpacing.xl,
                    right: CampusSpacing.xl,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: CampusSpacing.md,
                            vertical: CampusSpacing.xs + 2,
                          ),
                          decoration: BoxDecoration(
                            color: CampusColors.amber,
                            borderRadius: BorderRadius.circular(CampusRadius.full),
                          ),
                          child: Text(
                            widget.event.category.displayName,
                            style: CampusTextStyles.labelSM(color: Colors.white),
                          ),
                        ),
                        const SizedBox(height: CampusSpacing.sm),
                        Text(
                          widget.event.title,
                          style: CampusTextStyles.displayMD(color: Colors.white),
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
              padding: const EdgeInsets.all(CampusSpacing.lg),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Countdown Clock
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: CampusSpacing.lg,
                      vertical: CampusSpacing.md,
                    ),
                    decoration: BoxDecoration(
                      color: cardBg,
                      borderRadius: BorderRadius.circular(CampusRadius.lg),
                      border: Border.all(color: borderColor),
                      boxShadow: isDark ? CampusShadows.none : CampusShadows.cardLight,
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.timer_outlined, color: CampusColors.amber, size: 22),
                        const SizedBox(width: CampusSpacing.md),
                        Text(
                          _timeLeft == Duration.zero
                              ? 'Event is live or completed!'
                              : 'Starts in $days Days, $hours Hours',
                          style: CampusTextStyles.bodyMD(color: textPrimary),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: CampusSpacing.lg),

                  // Organizer Card
                  Container(
                    padding: const EdgeInsets.all(CampusSpacing.md),
                    decoration: BoxDecoration(
                      color: cardBg,
                      borderRadius: BorderRadius.circular(CampusRadius.lg),
                      border: Border.all(color: borderColor),
                      boxShadow: isDark ? CampusShadows.none : CampusShadows.cardLight,
                    ),
                    child: Row(
                      children: [
                        PlazaAvatar(
                          avatarUrl: widget.event.organizerAvatar,
                          name: widget.event.organizerName,
                          radius: 20,
                        ),
                        const SizedBox(width: CampusSpacing.md),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Text(
                                    widget.event.organizerName,
                                    style: CampusTextStyles.headingSM(color: textPrimary),
                                  ),
                                  const SizedBox(width: CampusSpacing.xs),
                                  const Icon(Icons.verified_rounded, size: 14, color: CampusColors.amber),
                                ],
                              ),
                              Text(
                                'Verified Campus Organizer',
                                style: CampusTextStyles.bodySM(color: textSecondary),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: CampusSpacing.lg),

                  // Date & Venue Details
                  Container(
                    padding: const EdgeInsets.all(CampusSpacing.lg),
                    decoration: BoxDecoration(
                      color: cardBg,
                      borderRadius: BorderRadius.circular(CampusRadius.lg),
                      border: Border.all(color: borderColor),
                      boxShadow: isDark ? CampusShadows.none : CampusShadows.cardLight,
                    ),
                    child: Column(
                      children: [
                        Row(
                          children: [
                            const Icon(Icons.calendar_today_rounded, size: 20, color: CampusColors.amber),
                            const SizedBox(width: CampusSpacing.md),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    dateStr,
                                    style: CampusTextStyles.bodyMD(color: textPrimary),
                                  ),
                                  Text(
                                    widget.event.timeString ?? '4:00 PM',
                                    style: CampusTextStyles.bodySM(color: textSecondary),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        Divider(
                          height: CampusSpacing.xxl,
                          color: isDark ? CampusColors.dividerDark : CampusColors.divider,
                        ),
                        Row(
                          children: [
                            const Icon(Icons.location_on_rounded, size: 20, color: CampusColors.amber),
                            const SizedBox(width: CampusSpacing.md),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    widget.event.venue,
                                    style: CampusTextStyles.bodyMD(color: textPrimary),
                                  ),
                                  Consumer(
                                    builder: (context, ref, _) {
                                      final activeCampus = ref.watch(activeCampusProvider);
                                      return Text(
                                        '${activeCampus.shortName} Campus',
                                        style: CampusTextStyles.bodySM(color: textSecondary),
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
                  const SizedBox(height: CampusSpacing.xl),

                  // Description
                  Text(
                    'About Event',
                    style: CampusTextStyles.headingMD(color: textPrimary),
                  ),
                  const SizedBox(height: CampusSpacing.sm),
                  Text(
                    widget.event.description,
                    style: CampusTextStyles.bodyMD(color: textSecondary),
                  ),
                  const SizedBox(height: CampusSpacing.xl),

                  // Ticket Tier Selector
                  Text(
                    'Select Ticket Tier',
                    style: CampusTextStyles.headingMD(color: textPrimary),
                  ),
                  const SizedBox(height: CampusSpacing.sm),
                  if (widget.event.isFree) ...[
                    _buildTierOption(
                      title: 'Free RSVP Pass',
                      price: 'FREE',
                      val: 'free_rsvp',
                      isDark: isDark,
                    ),
                  ] else ...[
                    if (widget.event.regularPrice > 0)
                      _buildTierOption(
                        title: 'Regular Pass',
                        price: currencyFormatter.format(widget.event.regularPrice),
                        val: 'regular',
                        isDark: isDark,
                      ),
                    if (widget.event.vipPrice > 0) ...[
                      const SizedBox(height: CampusSpacing.sm),
                      _buildTierOption(
                        title: 'VIP Pass & Dinner Table',
                        price: currencyFormatter.format(widget.event.vipPrice),
                        val: 'vip',
                        isDark: isDark,
                      ),
                    ],
                    const SizedBox(height: CampusSpacing.md),
                    // Quantity Stepper
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: CampusSpacing.md, vertical: CampusSpacing.sm),
                      decoration: BoxDecoration(
                        color: cardBg,
                        borderRadius: BorderRadius.circular(CampusRadius.lg),
                        border: Border.all(color: borderColor),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Ticket Quantity',
                                style: CampusTextStyles.headingSM(color: textPrimary),
                              ),
                              Text(
                                'Buy for yourself & course mates',
                                style: CampusTextStyles.bodySM(color: textSecondary),
                              ),
                            ],
                          ),
                          Row(
                            children: [
                              IconButton(
                                icon: const Icon(Icons.remove_circle_outline_rounded),
                                onPressed: _quantity > 1 ? () => setState(() => _quantity--) : null,
                                color: CampusColors.amber,
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: CampusSpacing.md, vertical: 4),
                                decoration: BoxDecoration(
                                  color: CampusColors.amber.withValues(alpha: 0.15),
                                  borderRadius: BorderRadius.circular(CampusRadius.sm),
                                ),
                                child: Text(
                                  '$_quantity',
                                  style: CampusTextStyles.headingSM(color: CampusColors.amber),
                                ),
                              ),
                              IconButton(
                                icon: const Icon(Icons.add_circle_outline_rounded),
                                onPressed: _quantity < 5 ? () => setState(() => _quantity++) : null,
                                color: CampusColors.amber,
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: CampusSpacing.xxl),

                  // Book Button
                  Builder(
                    builder: (context) {
                      final singlePrice = _selectedTier == 'regular'
                          ? widget.event.regularPrice
                          : (_selectedTier == 'vip' ? widget.event.vipPrice : 0);
                      final calculatedTotal = singlePrice * _quantity;
                      final buttonLabel = widget.event.isFree
                          ? 'RSVP for Free'
                          : 'Get $_quantity E-Ticket${_quantity > 1 ? "s" : ""} • ${currencyFormatter.format(calculatedTotal)}';

                      return CampusButton(
                        label: buttonLabel,
                        isLoading: _isBooking,
                        onTap: _handleBookTicket,
                      );
                    },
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
  }) {
    final isSelected = _selectedTier == val;
    final cardBg = isDark ? CampusColors.surfaceDark : CampusColors.surface;
    final borderColor = isSelected
        ? CampusColors.amber
        : (isDark ? CampusColors.borderDark : CampusColors.border);

    return GestureDetector(
      onTap: () {
        HapticFeedback.selectionClick();
        setState(() => _selectedTier = val);
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.all(CampusSpacing.lg),
        decoration: BoxDecoration(
          color: isSelected
              ? (isDark ? CampusColors.surfaceHighlightDark : CampusColors.surfaceHighlight)
              : cardBg,
          borderRadius: BorderRadius.circular(CampusRadius.lg),
          border: Border.all(
            color: borderColor,
            width: isSelected ? 2 : 1,
          ),
          boxShadow: isDark ? CampusShadows.none : CampusShadows.cardLight,
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              children: [
                Icon(
                  isSelected ? Icons.radio_button_checked : Icons.radio_button_off,
                  color: isSelected ? CampusColors.amber : CampusColors.textDisabled,
                  size: 20,
                ),
                const SizedBox(width: CampusSpacing.md),
                Text(
                  title,
                  style: CampusTextStyles.headingSM(
                    color: isDark ? CampusColors.textPrimaryDark : CampusColors.textPrimary,
                  ),
                ),
              ],
            ),
            Text(
              price,
              style: CampusTextStyles.price(
                color: isSelected ? CampusColors.amber : (isDark ? CampusColors.textPrimaryDark : CampusColors.textPrimary),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
