import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:plaza/core/theme/app_theme.dart';
import 'package:plaza/features/auth/providers/auth_provider.dart';
import '../models/event_model.dart';
import '../providers/event_provider.dart';

class ManageEventScreen extends ConsumerStatefulWidget {
  final CampusEvent event;

  const ManageEventScreen({super.key, required this.event});

  @override
  ConsumerState<ManageEventScreen> createState() => _ManageEventScreenState();
}

class _ManageEventScreenState extends ConsumerState<ManageEventScreen> {
  final TextEditingController _codeController = TextEditingController();
  final TextEditingController _guestSearchController = TextEditingController();
  String _searchQuery = '';
  bool _isChecking = false;

  @override
  void dispose() {
    _codeController.dispose();
    _guestSearchController.dispose();
    super.dispose();
  }

  Future<void> _handleCodeValidation(String code) async {
    if (code.trim().isEmpty) return;

    setState(() => _isChecking = true);
    HapticFeedback.mediumImpact();

    final result = await ref
        .read(checkInTicketControllerProvider.notifier)
        .checkInAtomic(ticketCode: code, eventId: widget.event.id, gateLabel: 'Organizer Desk');

    if (!mounted) return;
    setState(() => _isChecking = false);

    if (mounted) {
      if (result.status == 'admitted') {
        _codeController.clear();
        HapticFeedback.heavyImpact();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: Colors.green.shade800,
            content: Row(
              children: [
                const Icon(Icons.check_circle_rounded, color: Colors.white),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Admitted: ${result.attendeeName ?? "Attendee"} (${result.ticketType?.toUpperCase() ?? "PASS"})',
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ),
            behavior: SnackBarBehavior.floating,
          ),
        );
      } else if (result.status == 'already_used') {
        HapticFeedback.vibrate();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: Colors.orange.shade900,
            content: Row(
              children: [
                const Icon(Icons.warning_amber_rounded, color: Colors.white),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    result.message,
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ),
            behavior: SnackBarBehavior.floating,
            duration: const Duration(seconds: 4),
          ),
        );
      } else {
        HapticFeedback.vibrate();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: Colors.red.shade800,
            content: Row(
              children: [
                const Icon(Icons.error_outline_rounded, color: Colors.white),
                const SizedBox(width: 10),
                Expanded(child: Text(result.message)),
              ],
            ),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  void _showGatekeeperPinSheet(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => _GatekeeperPinsSheet(event: widget.event),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final plaza = context.plaza;
    final isDark = theme.brightness == Brightness.dark;

    final attendeesAsync = ref.watch(eventAttendeesProvider(widget.event.id));

    return Scaffold(
      backgroundColor: plaza.bg,
      appBar: AppBar(
        backgroundColor: plaza.bg,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
          onPressed: () => context.canPop() ? context.pop() : context.go('/events'),
        ),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              widget.event.title,
              style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16),
            ),
            const Text(
              'Organizer Door Control & Scanner',
              style: TextStyle(fontSize: 11, color: Colors.grey, fontWeight: FontWeight.bold),
            ),
          ],
        ),
        actions: [
          PopupMenuButton<String>(
            icon: const Icon(Icons.more_vert_rounded),
            onSelected: (val) async {
              if (val == 'end_event') {
                HapticFeedback.mediumImpact();
                await ref
                    .read(updateEventStatusControllerProvider.notifier)
                    .updateStatus(widget.event.id, 'ended');
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Event marked as Ended! 🏁')),
                  );
                }
              }
            },
            itemBuilder: (context) => [
              const PopupMenuItem(
                value: 'end_event',
                child: Row(
                  children: [
                    Icon(Icons.flag_rounded, size: 18, color: Colors.orange),
                    SizedBox(width: 8),
                    Text('Mark Event as Ended'),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // ── Quick Scanner & Volunteer Door PIN Bar ──
          Row(
            children: [
              Expanded(
                flex: 3,
                child: ElevatedButton.icon(
                  onPressed: () {
                    HapticFeedback.mediumImpact();
                    context.push('/gatekeeper-scanner', extra: widget.event);
                  },
                  icon: const Icon(Icons.qr_code_scanner_rounded, size: 20),
                  label: const Text('Launch Scanner 📷', style: TextStyle(fontWeight: FontWeight.w900)),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF059669),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                flex: 2,
                child: OutlinedButton.icon(
                  onPressed: () => _showGatekeeperPinSheet(context),
                  icon: const Icon(Icons.vpn_key_rounded, size: 18),
                  label: const Text('Door PINs 🔑', style: TextStyle(fontWeight: FontWeight.bold)),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: plaza.accent,
                    side: BorderSide(color: plaza.accent.withValues(alpha: 0.5)),
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),

          // ── Door Ticket Check-In Box ──
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: isDark ? Colors.white.withValues(alpha: 0.05) : Colors.white,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: plaza.accent.withValues(alpha: 0.4),
                width: 1.5,
              ),
              boxShadow: [
                BoxShadow(
                  color: plaza.accent.withValues(alpha: 0.06),
                  blurRadius: 16,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: plaza.accent.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(Icons.qr_code_scanner_rounded, color: plaza.accent, size: 20),
                    ),
                    const SizedBox(width: 10),
                    const Text(
                      'Door Ticket Code Validator',
                      style: TextStyle(fontWeight: FontWeight.w900, fontSize: 15),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _codeController,
                        textCapitalization: TextCapitalization.characters,
                        decoration: InputDecoration(
                          hintText: 'e.g. PLZ-EVT-8821',
                          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                          filled: true,
                          fillColor: isDark ? Colors.white.withValues(alpha: 0.05) : Colors.black.withValues(alpha: 0.04),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: BorderSide.none,
                          ),
                        ),
                        onSubmitted: (val) => _handleCodeValidation(val),
                      ),
                    ),
                    const SizedBox(width: 10),
                    ElevatedButton(
                      onPressed: _isChecking
                          ? null
                          : () => _handleCodeValidation(_codeController.text),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: plaza.accent,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: _isChecking
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                            )
                          : const Text('Verify ✅', style: TextStyle(fontWeight: FontWeight.w900)),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),

          // ── Guestlist Section Header & Search ──
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Attendee Guestlist',
                style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16),
              ),
              attendeesAsync.when(
                data: (list) => Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: Colors.blue.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    '${list.where((t) => t.status == 'used').length}/${list.length} Checked In',
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w900,
                      color: Colors.blue,
                    ),
                  ),
                ),
                loading: () => const SizedBox.shrink(),
                error: (_, _) => const SizedBox.shrink(),
              ),
            ],
          ),
          const SizedBox(height: 10),

          // Attendee Search Input
          TextField(
            controller: _guestSearchController,
            decoration: InputDecoration(
              hintText: 'Search attendee name or ticket code...',
              prefixIcon: const Icon(Icons.search_rounded, size: 20),
              contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              filled: true,
              fillColor: isDark ? Colors.white.withValues(alpha: 0.04) : Colors.black.withValues(alpha: 0.03),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide.none,
              ),
            ),
            onChanged: (val) => setState(() => _searchQuery = val.toLowerCase()),
          ),
          const SizedBox(height: 14),

          // Guestlist Items
          attendeesAsync.when(
            data: (attendees) {
              final filtered = attendees.where((t) {
                if (_searchQuery.isEmpty) return true;
                return t.userName.toLowerCase().contains(_searchQuery) ||
                    t.ticketCode.toLowerCase().contains(_searchQuery);
              }).toList();

              if (filtered.isEmpty) {
                return Center(
                  child: Padding(
                    padding: const EdgeInsets.all(32),
                    child: Text(
                      'No attendees match your search',
                      style: TextStyle(color: plaza.textSecondary),
                    ),
                  ),
                );
              }

              return ListView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: filtered.length,
                itemBuilder: (context, idx) {
                  final ticket = filtered[idx];
                  final isCheckedIn = ticket.status == 'used';

                  return Container(
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: isDark ? Colors.white.withValues(alpha: 0.04) : Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: isCheckedIn
                            ? Colors.green.withValues(alpha: 0.3)
                            : (isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.06)),
                      ),
                    ),
                    child: Row(
                      children: [
                        CircleAvatar(
                          radius: 20,
                          backgroundColor: plaza.accent.withValues(alpha: 0.15),
                          child: Text(
                            ticket.userName.isNotEmpty
                                ? ticket.userName.substring(0, 1).toUpperCase()
                                : 'S',
                            style: TextStyle(
                              color: plaza.accent,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                ticket.userName,
                                style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 14),
                              ),
                              const SizedBox(height: 2),
                              Row(
                                children: [
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                    decoration: BoxDecoration(
                                      color: isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.05),
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: Text(
                                      ticket.ticketType.toUpperCase().replaceAll('_', ' '),
                                      style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    ticket.ticketCode,
                                    style: TextStyle(
                                      fontFamily: 'monospace',
                                      fontSize: 11,
                                      fontWeight: FontWeight.w800,
                                      color: plaza.textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        // Check In Button
                        ElevatedButton(
                          onPressed: isCheckedIn
                              ? null
                              : () => _handleCodeValidation(ticket.ticketCode),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: isCheckedIn ? Colors.grey.shade800 : Colors.green,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                            minimumSize: Size.zero,
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                          ),
                          child: Text(
                            isCheckedIn ? 'Admitted ✅' : 'Admit 🚪',
                            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w900),
                          ),
                        ),
                      ],
                    ),
                  );
                },
              );
            },
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (err, _) => Center(child: Text('Error: $err')),
          ),
        ],
      ),
    );
  }
}

class _GatekeeperPinsSheet extends ConsumerStatefulWidget {
  final CampusEvent event;

  const _GatekeeperPinsSheet({required this.event});

  @override
  ConsumerState<_GatekeeperPinsSheet> createState() => _GatekeeperPinsSheetState();
}

class _GatekeeperPinsSheetState extends ConsumerState<_GatekeeperPinsSheet> {
  final TextEditingController _gateLabelController = TextEditingController(text: 'Main Gate');
  List<Map<String, dynamic>> _pins = [];
  bool _isLoading = true;
  bool _isCreating = false;

  @override
  void initState() {
    super.initState();
    _loadPins();
  }

  @override
  void dispose() {
    _gateLabelController.dispose();
    super.dispose();
  }

  Future<void> _loadPins() async {
    try {
      // Query active pins for this event
      final res = await Supabase.instance.client
          .from('event_gatekeeper_pins')
          .select()
          .eq('event_id', widget.event.id)
          .order('created_at', ascending: false);

      if (mounted) {
        setState(() {
          _pins = List<Map<String, dynamic>>.from(res as List);
          _isLoading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _generatePin() async {
    final gateLabel = _gateLabelController.text.trim();
    if (gateLabel.isEmpty) return;

    setState(() => _isCreating = true);
    HapticFeedback.mediumImpact();

    final pinCode = '${100000 + (DateTime.now().millisecondsSinceEpoch % 900000)}';
    try {
      final user = ref.read(authUserProvider).value;
      await Supabase.instance.client.from('event_gatekeeper_pins').insert({
        'event_id': widget.event.id,
        'pin_code': pinCode,
        'gate_label': gateLabel,
        'created_by': user?.id,
        'is_active': true,
      });

      await _loadPins();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not create PIN: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _isCreating = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF0F172A) : Colors.white,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Gatekeeper Door PINs 🔑',
                style: TextStyle(fontWeight: FontWeight.w900, fontSize: 18),
              ),
              IconButton(
                icon: const Icon(Icons.close_rounded),
                onPressed: () => Navigator.pop(context),
              ),
            ],
          ),
          const SizedBox(height: 6),
          const Text(
            'Share 6-digit door PINs with volunteers & gate marshals to let them scan tickets without needing full organizer access.',
            style: TextStyle(color: Colors.grey, fontSize: 13, height: 1.3),
          ),
          const SizedBox(height: 18),

          // ── Create PIN Row ──
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _gateLabelController,
                  decoration: InputDecoration(
                    labelText: 'Gate / Door Label',
                    hintText: 'e.g. Gate 1, VIP Door',
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              ElevatedButton.icon(
                onPressed: _isCreating ? null : _generatePin,
                icon: const Icon(Icons.add_rounded, size: 18),
                label: const Text('New PIN'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.amber.shade700,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),

          // ── Active PINs List ──
          if (_isLoading)
            const Center(child: Padding(padding: EdgeInsets.all(20), child: CircularProgressIndicator()))
          else if (_pins.isEmpty)
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: isDark ? Colors.white.withValues(alpha: 0.04) : Colors.black.withValues(alpha: 0.03),
                borderRadius: BorderRadius.circular(14),
              ),
              child: const Center(
                child: Text('No active door PINs yet. Generate one above!'),
              ),
            )
          else
            ..._pins.map((pin) {
              final code = pin['pin_code'] as String? ?? '000000';
              final label = pin['gate_label'] as String? ?? 'Gate';

              return Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                decoration: BoxDecoration(
                  color: isDark ? Colors.white.withValues(alpha: 0.06) : Colors.black.withValues(alpha: 0.04),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: Colors.amber.withValues(alpha: 0.3)),
                ),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: Colors.amber.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(Icons.vpn_key_rounded, size: 20, color: Colors.amber),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            label,
                            style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 14),
                          ),
                          Text(
                            'PIN: $code',
                            style: const TextStyle(
                              fontFamily: 'monospace',
                              fontWeight: FontWeight.bold,
                              fontSize: 16,
                              color: Colors.amber,
                              letterSpacing: 2,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.copy_rounded, size: 18),
                      tooltip: 'Copy PIN invite link',
                      onPressed: () {
                        final invite = '🔑 Door Volunteer Access for "${widget.event.title}"\n'
                            'Gate: $label\n'
                            'PIN: $code\n'
                            'Open Scanner: https://app.plazapro.shop/gatekeeper-scanner?eventId=${widget.event.id}&gate=${Uri.encodeComponent(label)}';
                        Clipboard.setData(ClipboardData(text: invite));
                        HapticFeedback.lightImpact();
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Copied Volunteer PIN invite message!')),
                        );
                      },
                    ),
                  ],
                ),
              );
            }),
          const SizedBox(height: 16),
        ],
      ),
    );
  }
}
