import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:plaza/core/theme/app_theme.dart';
import 'package:plaza/core/theme/app_colors.dart';
import '../models/event_model.dart';

import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:plaza/core/theme/app_theme.dart';
import 'package:plaza/core/theme/app_colors.dart';
import 'package:plaza/core/constants/app_constants.dart';
import '../models/event_model.dart';

class TicketPassCard extends StatefulWidget {
  final EventTicket ticket;
  final VoidCallback? onShare;

  const TicketPassCard({super.key, required this.ticket, this.onShare});

  @override
  State<TicketPassCard> createState() => _TicketPassCardState();
}

class _TicketPassCardState extends State<TicketPassCard> with SingleTickerProviderStateMixin {
  late AnimationController _pulseController;
  late Animation<double> _pulseAnimation;
  Timer? _clockTimer;
  String _liveTime = '';

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2400),
    )..repeat(reverse: true);

    _pulseAnimation = CurvedAnimation(
      parent: _pulseController,
      curve: Curves.easeInOut,
    );

    _updateLiveTime();
    _clockTimer = Timer.periodic(const Duration(seconds: 1), (_) => _updateLiveTime());
  }

  void _updateLiveTime() {
    final now = DateTime.now().toUtc();
    if (mounted) {
      setState(() {
        _liveTime = DateFormat('HH:mm:ss').format(now);
      });
    }
  }

  @override
  void dispose() {
    _pulseController.dispose();
    _clockTimer?.cancel();
    super.dispose();
  }

  Future<void> _shareOnWhatsApp() async {
    HapticFeedback.lightImpact();
    final ticket = widget.ticket;
    final dateStr = DateFormat('EEE, MMM d, yyyy').format(ticket.eventDate);
    final claimUrl = '${AppConstants.webAppUrl}/claim-ticket?code=${ticket.ticketCode}&token=${ticket.claimToken ?? ""}';

    final text = '🎟️ *CAMPUS EVENT PASS - PLAZA*\n\n'
        'Hey! Here is your official e-ticket pass for *${ticket.eventTitle}*.\n\n'
        '📅 *Date:* $dateStr\n'
        '⏰ *Time:* ${ticket.timeString ?? "4:00 PM"}\n'
        '📍 *Venue:* ${ticket.venue}\n'
        '🏷️ *Pass Tier:* ${ticket.ticketType.toUpperCase().replaceAll("_", " ")}\n'
        '🔑 *Ticket Code:* `${ticket.ticketCode}`\n\n'
        '📲 *Claim or View Online Pass:*\n$claimUrl\n\n'
        'Show this code or open the link above for instant gate admission. Powered by Plaza.';

    final uri = Uri.parse('https://wa.me/?text=${Uri.encodeComponent(text)}');
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final plaza = context.plaza;
    final isDark = theme.brightness == Brightness.dark;
    final currencyFormatter = NumberFormat.currency(symbol: '₦', decimalDigits: 0);

    final ticket = widget.ticket;
    final dateStr = DateFormat('EEE, MMM d, yyyy').format(ticket.eventDate);
    final isValid = ticket.status == 'valid';

    return Container(
      margin: const EdgeInsets.only(bottom: 20),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkSurface : Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: isDark ? Colors.white12 : Colors.black.withValues(alpha: 0.08),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.08),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        children: [
          // ── Dynamic Anti-Screenshot Live Security Ribbon ──
          if (isValid)
            AnimatedBuilder(
              animation: _pulseAnimation,
              builder: (context, _) {
                final pulse = _pulseAnimation.value;
                return Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        Color.lerp(const Color(0xFFD97706), const Color(0xFFF59E0B), pulse)!,
                        Color.lerp(const Color(0xFFF59E0B), const Color(0xFFFCD34D), pulse)!,
                        Color.lerp(const Color(0xFFD97706), const Color(0xFFB45309), pulse)!,
                      ],
                    ),
                    borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Container(
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.8 + (0.2 * pulse)),
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        'PLAZA LIVE PASS • UTC $_liveTime • ANTI-SCREENSHOT',
                        style: const TextStyle(
                          color: Color(0xFF1C1917),
                          fontSize: 10,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 0.8,
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),

          // ── Top Ticket Header ──
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: plaza.accent.withValues(alpha: 0.12),
              borderRadius: isValid
                  ? BorderRadius.zero
                  : const BorderRadius.vertical(top: Radius.circular(24)),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(
                              color: plaza.accent,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              ticket.ticketType.toUpperCase().replaceAll('_', ' '),
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 10,
                                fontWeight: FontWeight.w900,
                                letterSpacing: 0.5,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(
                              color: isValid
                                  ? Colors.green.withValues(alpha: 0.15)
                                  : Colors.orange.withValues(alpha: 0.15),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              isValid ? 'VALID PASS' : 'CHECKED IN',
                              style: TextStyle(
                                color: isValid ? Colors.green : Colors.orange,
                                fontSize: 10,
                                fontWeight: FontWeight.w900,
                                letterSpacing: 0.4,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        ticket.eventTitle,
                        style: const TextStyle(
                          fontWeight: FontWeight.w900,
                          fontSize: 18,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: isValid
                        ? Colors.green.withValues(alpha: 0.15)
                        : Colors.orange.withValues(alpha: 0.15),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    isValid ? Icons.confirmation_number_rounded : Icons.check_circle_rounded,
                    color: isValid ? Colors.green : Colors.orange,
                    size: 28,
                  ),
                ),
              ],
            ),
          ),

          // ── Event Details ──
          Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              children: [
                _buildRow(
                  label1: 'DATE & TIME',
                  val1: '$dateStr\n${ticket.timeString ?? "4:00 PM"}',
                  label2: 'ATTENDEE',
                  val2: ticket.userName,
                ),
                const SizedBox(height: 16),
                _buildRow(
                  label1: 'VENUE',
                  val1: ticket.venue,
                  label2: 'PRICE',
                  val2: ticket.pricePaid == 0
                      ? 'FREE RSVP'
                      : currencyFormatter.format(ticket.pricePaid),
                ),
              ],
            ),
          ),

          // ── Perforated Tear Line with Cutout Notches ──
          Row(
            children: [
              Container(
                width: 16,
                height: 32,
                decoration: BoxDecoration(
                  color: plaza.bg,
                  borderRadius: const BorderRadius.horizontal(right: Radius.circular(16)),
                ),
              ),
              Expanded(
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final count = (constraints.constrainWidth() / 10).floor();
                    return Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: List.generate(
                        count,
                        (_) => SizedBox(
                          width: 5,
                          height: 1.5,
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              color: isDark ? Colors.white24 : Colors.black26,
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
              Container(
                width: 16,
                height: 32,
                decoration: BoxDecoration(
                  color: plaza.bg,
                  borderRadius: const BorderRadius.horizontal(left: Radius.circular(16)),
                ),
              ),
            ],
          ),

          // ── QR Ticket Code Verification Section ──
          Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              children: [
                // Real Scannable QR Code
                ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: Container(
                    color: Colors.white,
                    padding: const EdgeInsets.all(12),
                    child: QrImageView(
                      data: ticket.ticketCode,
                      version: QrVersions.auto,
                      size: 140.0,
                      backgroundColor: Colors.white,
                      eyeStyle: const QrEyeStyle(
                        eyeShape: QrEyeShape.square,
                        color: Color(0xFF1C1917),
                      ),
                      dataModuleStyle: const QrDataModuleStyle(
                        dataModuleShape: QrDataModuleShape.square,
                        color: Color(0xFF1C1917),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                GestureDetector(
                  onTap: () {
                    Clipboard.setData(ClipboardData(text: ticket.ticketCode));
                    HapticFeedback.lightImpact();
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text('Copied Ticket Code: ${ticket.ticketCode}'),
                        behavior: SnackBarBehavior.floating,
                        duration: const Duration(seconds: 2),
                      ),
                    );
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                    decoration: BoxDecoration(
                      color: plaza.accent.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: plaza.accent.withValues(alpha: 0.3)),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          ticket.ticketCode,
                          style: TextStyle(
                            fontFamily: 'monospace',
                            fontWeight: FontWeight.w900,
                            fontSize: 16,
                            letterSpacing: 2,
                            color: plaza.accent,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Icon(Icons.copy_rounded, size: 14, color: plaza.accent),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                // WhatsApp Share Action Button
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: _shareOnWhatsApp,
                    icon: const Icon(Icons.share_rounded, size: 18, color: AppColors.whatsapp),
                    label: const Text(
                      'Share Pass via WhatsApp',
                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                    ),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.whatsapp,
                      side: const BorderSide(color: AppColors.whatsapp, width: 1.2),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      padding: const EdgeInsets.symmetric(vertical: 10),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Present this QR ticket pass to the door gatekeeper at venue check-in',
                  style: TextStyle(fontSize: 11, color: Colors.grey),
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRow({
    required String label1,
    required String val1,
    required String label2,
    required String val2,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label1,
                style: const TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w900,
                  color: Colors.grey,
                  letterSpacing: 0.5,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                val1,
                style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13, height: 1.2),
              ),
            ],
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label2,
                style: const TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w900,
                  color: Colors.grey,
                  letterSpacing: 0.5,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                val2,
                style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13, height: 1.2),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
