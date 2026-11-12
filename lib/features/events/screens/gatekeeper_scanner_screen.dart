import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:plaza/core/theme/campus_colors.dart';
import 'package:plaza/core/theme/campus_spacing.dart';
import 'package:plaza/features/auth/providers/auth_provider.dart';
import 'package:plaza/shared/widgets/campus_button.dart';
import '../models/event_model.dart';
import '../repositories/event_repository.dart';
import '../providers/event_provider.dart';

class GatekeeperScannerScreen extends ConsumerStatefulWidget {
  final CampusEvent? event;
  final String? eventId;
  final String? gateLabel;

  const GatekeeperScannerScreen({
    super.key,
    this.event,
    this.eventId,
    this.gateLabel,
  });

  @override
  ConsumerState<GatekeeperScannerScreen> createState() => _GatekeeperScannerScreenState();
}

class _GatekeeperScannerScreenState extends ConsumerState<GatekeeperScannerScreen>
    with SingleTickerProviderStateMixin {
  final TextEditingController _manualCodeController = TextEditingController();
  final TextEditingController _pinController = TextEditingController();

  late AnimationController _laserController;
  late Animation<double> _laserAnimation;

  bool _isTorchOn = false;
  bool _isProcessing = false;
  bool _isUnlocked = false;

  String _currentEventId = '';
  String _currentEventTitle = 'Campus Event';
  String _currentGateLabel = 'Main Gate';

  TicketCheckInResult? _lastScanResult;
  Timer? _dismissResultTimer;
  RealtimeChannel? _realtimeSubscription;

  int _checkedInCount = 0;
  int _totalTicketsCount = 0;

  @override
  void initState() {
    super.initState();
    _laserController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1800),
    )..repeat(reverse: true);

    _laserAnimation = CurvedAnimation(
      parent: _laserController,
      curve: Curves.easeInOut,
    );

    if (widget.event != null) {
      _currentEventId = widget.event!.id;
      _currentEventTitle = widget.event!.title;
      _currentGateLabel = widget.gateLabel ?? 'Organizer Door';
      _isUnlocked = true;
      _initLiveSync();
    } else if (widget.eventId != null && widget.eventId!.isNotEmpty) {
      _currentEventId = widget.eventId!;
      _currentGateLabel = widget.gateLabel ?? 'Main Gate';
      // If no event object provided, check if PIN unlock is required
      _isUnlocked = false;
    }
  }

  void _initLiveSync() {
    if (_currentEventId.isEmpty) return;

    // Load initial attendees count
    ref.read(eventAttendeesProvider(_currentEventId).future).then((attendees) {
      if (mounted) {
        setState(() {
          _totalTicketsCount = attendees.length;
          _checkedInCount = attendees.where((t) => t.status == 'used').length;
        });
      }
    });

    // Subscribe to Realtime Supabase channel
    final client = Supabase.instance.client;
    _realtimeSubscription = client
        .channel('event_checkins_$_currentEventId')
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'event_tickets',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'event_id',
            value: _currentEventId,
          ),
          callback: (payload) {
            ref.invalidate(eventAttendeesProvider(_currentEventId));
            ref.read(eventAttendeesProvider(_currentEventId).future).then((attendees) {
              if (mounted) {
                setState(() {
                  _totalTicketsCount = attendees.length;
                  _checkedInCount = attendees.where((t) => t.status == 'used').length;
                });
              }
            });
          },
        )
        .subscribe();
  }

  @override
  void dispose() {
    _laserController.dispose();
    _dismissResultTimer?.cancel();
    _manualCodeController.dispose();
    _pinController.dispose();
    _realtimeSubscription?.unsubscribe();
    super.dispose();
  }

  Future<void> _processTicketCode(String rawCode) async {
    final code = rawCode.trim().toUpperCase();
    if (code.isEmpty || _isProcessing) return;

    setState(() {
      _isProcessing = true;
      _lastScanResult = null;
    });

    HapticFeedback.mediumImpact();

    final repo = ref.read(eventRepositoryProvider);
    final user = ref.read(authUserProvider).value;

    final result = await repo.checkInTicketAtomic(
      ticketCode: code,
      eventId: _currentEventId,
      gateLabel: _currentGateLabel,
      scannerId: user?.id,
    );

    if (!mounted) return;

    setState(() {
      _isProcessing = false;
      _lastScanResult = result;
      _manualCodeController.clear();
    });

    // Provide sensory feedback
    if (result.status == 'admitted') {
      HapticFeedback.heavyImpact();
    } else {
      HapticFeedback.vibrate();
    }

    _dismissResultTimer?.cancel();
    _dismissResultTimer = Timer(const Duration(seconds: 4), () {
      if (mounted) {
        setState(() => _lastScanResult = null);
      }
    });
  }

  Future<void> _verifyDoorPin() async {
    final pin = _pinController.text.trim();
    if (pin.length < 6) return;

    setState(() => _isProcessing = true);
    HapticFeedback.lightImpact();

    final repo = ref.read(eventRepositoryProvider);
    final verifyRes = await repo.verifyGatekeeperPin(
      eventId: _currentEventId,
      pin: pin,
    );

    if (!mounted) return;
    setState(() => _isProcessing = false);

    if (verifyRes['valid'] == true) {
      HapticFeedback.heavyImpact();
      setState(() {
        _isUnlocked = true;
        _currentGateLabel = verifyRes['gate_label'] as String? ?? 'Main Gate';
        _currentEventTitle = verifyRes['event_title'] as String? ?? 'Campus Event';
      });
      _initLiveSync();
    } else {
      HapticFeedback.vibrate();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: CampusColors.error,
          content: Text(verifyRes['message'] as String? ?? 'Invalid Gatekeeper PIN'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!_isUnlocked) {
      return _buildPinUnlockScaffold();
    }

    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        children: [
          // ── Viewfinder Camera Emulation Background ──
          Positioned.fill(
            child: Container(
              color: const Color(0xFF0F172A),
              child: CustomPaint(
                painter: _GridBackgroundPainter(),
              ),
            ),
          ),

          // ── Scanning HUD Reticle with Laser ──
          Center(
            child: SizedBox(
              width: 280,
              height: 280,
              child: Stack(
                children: [
                  // Corner brackets
                  CustomPaint(
                    size: const Size(280, 280),
                    painter: _ReticleCornerPainter(
                      color: _isProcessing ? CampusColors.amber : CampusColors.success,
                    ),
                  ),

                  // Animated Sweep Laser
                  AnimatedBuilder(
                    animation: _laserAnimation,
                    builder: (context, _) {
                      return Positioned(
                        top: 10 + (_laserAnimation.value * 250),
                        left: 10,
                        right: 10,
                        child: Container(
                          height: 3,
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              colors: [
                                Colors.transparent,
                                _isProcessing ? CampusColors.amber : CampusColors.success,
                                Colors.transparent,
                              ],
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: (_isProcessing ? CampusColors.amber : CampusColors.success)
                                    .withValues(alpha: 0.8),
                                blurRadius: 10,
                                spreadRadius: 2,
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),

                  if (_isProcessing)
                    const Center(
                      child: CircularProgressIndicator(color: CampusColors.amber),
                    ),
                ],
              ),
            ),
          ),

          // ── Top Header Bar ──
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: CampusSpacing.md, vertical: CampusSpacing.sm),
              child: Row(
                children: [
                  IconButton(
                    icon: const Icon(Icons.arrow_back_ios_new_rounded, color: Colors.white, size: 20),
                    onPressed: () => context.pop(),
                  ),
                  const SizedBox(width: CampusSpacing.xs),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          _currentEventTitle,
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w900,
                            fontSize: 16,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        Row(
                          children: [
                            Container(
                              width: 6,
                              height: 6,
                              decoration: BoxDecoration(
                                color: CampusColors.success,
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 6),
                            Text(
                              '$_currentGateLabel • $_checkedInCount/$_totalTicketsCount In',
                              style: const TextStyle(color: Colors.white70, fontSize: 12),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: Icon(
                      _isTorchOn ? Icons.flash_on_rounded : Icons.flash_off_rounded,
                      color: _isTorchOn ? CampusColors.amber : Colors.white,
                    ),
                    onPressed: () => setState(() => _isTorchOn = !_isTorchOn),
                  ),
                ],
              ),
            ),
          ),

          // ── Result Overlay Banner (if scanned) ──
          if (_lastScanResult != null)
            Positioned(
              top: 100,
              left: 20,
              right: 20,
              child: _buildResultCard(_lastScanResult!),
            ),

          // ── Bottom Manual Input & Code Entry Bar ──
          Positioned(
            bottom: 0,
            left: 0,
            right: 0,
            child: SafeArea(
              child: Container(
                padding: const EdgeInsets.all(CampusSpacing.lg),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.bottomCenter,
                    end: Alignment.topCenter,
                    colors: [
                      Colors.black.withValues(alpha: 0.95),
                      Colors.transparent,
                    ],
                  ),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text(
                      'Aim reticle at student QR pass or enter ticket code',
                      style: TextStyle(color: Colors.white70, fontSize: 12),
                    ),
                    const SizedBox(height: CampusSpacing.md),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _manualCodeController,
                            textCapitalization: TextCapitalization.characters,
                            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                            decoration: InputDecoration(
                              hintText: 'e.g. PLZ-EVT-9042',
                              hintStyle: const TextStyle(color: Colors.white38),
                              filled: true,
                              fillColor: Colors.white.withValues(alpha: 0.12),
                              contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(14),
                                borderSide: BorderSide.none,
                              ),
                            ),
                            onSubmitted: _processTicketCode,
                          ),
                        ),
                        const SizedBox(width: CampusSpacing.sm),
                        ElevatedButton(
                          onPressed: () => _processTicketCode(_manualCodeController.text),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: CampusColors.success,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                          ),
                          child: const Text('Check In', style: TextStyle(fontWeight: FontWeight.w900)),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildResultCard(TicketCheckInResult result) {
    final isAdmitted = result.status == 'admitted';
    final isAlreadyUsed = result.status == 'already_used';

    Color bgColor = CampusColors.error;
    IconData iconData = Icons.cancel_rounded;
    String headline = 'INVALID PASS';

    if (isAdmitted) {
      bgColor = CampusColors.success;
      iconData = Icons.check_circle_rounded;
      headline = 'ADMITTED ✅';
    } else if (isAlreadyUsed) {
      bgColor = const Color(0xFFD97706);
      iconData = Icons.warning_amber_rounded;
      headline = 'ALREADY CHECKED IN ⚠️';
    }

    return Container(
      padding: const EdgeInsets.all(CampusSpacing.lg),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(CampusRadius.xl),
        boxShadow: [
          BoxShadow(
            color: bgColor.withValues(alpha: 0.4),
            blurRadius: 24,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Icon(iconData, color: Colors.white, size: 28),
              const SizedBox(width: CampusSpacing.sm),
              Expanded(
                child: Text(
                  headline,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w900,
                    fontSize: 18,
                    letterSpacing: 0.5,
                  ),
                ),
              ),
              IconButton(
                icon: const Icon(Icons.close_rounded, color: Colors.white70, size: 20),
                onPressed: () => setState(() => _lastScanResult = null),
              ),
            ],
          ),
          const SizedBox(height: CampusSpacing.xs),
          Text(
            result.message,
            style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w600),
          ),
          if (result.attendeeName != null && result.attendeeName!.isNotEmpty) ...[
            const SizedBox(height: CampusSpacing.sm),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.2),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                'Attendee: ${result.attendeeName} • ${(result.ticketType ?? "PASS").toUpperCase()}',
                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildPinUnlockScaffold() {
    return Scaffold(
      backgroundColor: const Color(0xFF0F172A),
      appBar: AppBar(
        title: const Text('Gatekeeper Scanner Login', style: TextStyle(color: Colors.white)),
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.close_rounded, color: Colors.white),
          onPressed: () => context.pop(),
        ),
      ),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(CampusSpacing.xl),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 400),
            child: Container(
              padding: const EdgeInsets.all(CampusSpacing.xl),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.06),
                borderRadius: BorderRadius.circular(CampusRadius.xl),
                border: Border.all(color: Colors.white12),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.vpn_key_rounded, size: 48, color: CampusColors.amber),
                  const SizedBox(height: CampusSpacing.md),
                  const Text(
                    'Enter 6-Digit Gate PIN',
                    style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w900),
                  ),
                  const SizedBox(height: CampusSpacing.xs),
                  const Text(
                    'Provided by the event organizer for door volunteers and gate marshals.',
                    style: TextStyle(color: Colors.white70, fontSize: 13),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: CampusSpacing.xl),
                  TextField(
                    controller: _pinController,
                    keyboardType: TextInputType.number,
                    maxLength: 6,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 24,
                      letterSpacing: 8,
                      fontWeight: FontWeight.w900,
                    ),
                    decoration: InputDecoration(
                      hintText: '••••••',
                      hintStyle: const TextStyle(color: Colors.white38),
                      counterText: '',
                      filled: true,
                      fillColor: Colors.white.withValues(alpha: 0.08),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16),
                        borderSide: BorderSide.none,
                      ),
                    ),
                    onSubmitted: (_) => _verifyDoorPin(),
                  ),
                  const SizedBox(height: CampusSpacing.xl),
                  CampusButton(
                    label: 'Unlock Door Scanner',
                    isLoading: _isProcessing,
                    onTap: _verifyDoorPin,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _GridBackgroundPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.white.withValues(alpha: 0.03)
      ..strokeWidth = 1;

    const step = 40.0;
    for (double x = 0; x < size.width; x += step) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);
    }
    for (double y = 0; y < size.height; y += step) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _ReticleCornerPainter extends CustomPainter {
  final Color color;

  _ReticleCornerPainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 3.5
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    const len = 28.0;

    // Top-Left
    canvas.drawLine(const Offset(0, len), const Offset(0, 0), paint);
    canvas.drawLine(const Offset(0, 0), const Offset(len, 0), paint);

    // Top-Right
    canvas.drawLine(Offset(size.width - len, 0), Offset(size.width, 0), paint);
    canvas.drawLine(Offset(size.width, 0), const Offset(size.width, len), paint);

    // Bottom-Left
    canvas.drawLine(Offset(0, size.height - len), Offset(0, size.height), paint);
    canvas.drawLine(Offset(0, size.height), Offset(len, size.height), paint);

    // Bottom-Right
    canvas.drawLine(Offset(size.width - len, size.height), Offset(size.width, size.height), paint);
    canvas.drawLine(Offset(size.width, size.height - len), Offset(size.width, size.height), paint);
  }

  @override
  bool shouldRepaint(covariant _ReticleCornerPainter oldDelegate) => oldDelegate.color != color;
}
