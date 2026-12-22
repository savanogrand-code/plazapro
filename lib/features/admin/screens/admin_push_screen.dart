import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:plaza/core/theme/campus_colors.dart';
import 'package:plaza/core/theme/campus_typography.dart';
import 'package:plaza/core/theme/campus_spacing.dart';
import 'package:plaza/core/services/resend_service.dart';
import 'package:plaza/core/services/push_notification_service.dart';
import 'package:plaza/shared/widgets/campus_card.dart';
import '../providers/admin_audit_provider.dart';
import '../providers/admin_campus_provider.dart';

class AdminPushScreen extends ConsumerStatefulWidget {
  const AdminPushScreen({super.key});

  @override
  ConsumerState<AdminPushScreen> createState() => _AdminPushScreenState();
}

class _AdminPushScreenState extends ConsumerState<AdminPushScreen> {
  final _titleController = TextEditingController();
  final _bodyController = TextEditingController();
  final _routeController = TextEditingController();

  String _selectedSegment = 'all'; // 'all', 'students', 'landlords', 'verified'
  bool _sendEmailAlso = true;

  @override
  void dispose() {
    _titleController.dispose();
    _bodyController.dispose();
    _routeController.dispose();
    super.dispose();
  }

  Future<void> _sendPush() async {
    final title = _titleController.text.trim();
    final body = _bodyController.text.trim();
    final route = _routeController.text.trim();

    if (title.isEmpty || body.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please provide both notification title and message body.'),
          backgroundColor: CampusColors.error,
        ),
      );
      return;
    }

    // Push can't be aimed at one campus yet, so with a campus chosen only the
    // email goes out. Sending the push would reach every campus.
    final campus = ref.read(adminCampusProvider);
    if (campus != null && !_sendEmailAlso) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Push goes to every campus. Turn on email to reach one campus, or choose All campuses.'),
          backgroundColor: CampusColors.error,
        ),
      );
      return;
    }
    final audience = '${_getSegmentName(_selectedSegment)}, ${adminCampusLabel(ref, campus)}';

    HapticFeedback.mediumImpact();

    // Log to admin audit trail
    ref.read(adminAuditLogProvider.notifier).recordAction(
          adminName: 'Chief Admin',
          action: campus != null ? 'Sent Campus Email Broadcast' : _sendEmailAlso ? 'Sent Push & Resend Email Broadcast' : 'Sent Targeted Push Notification',
          target: 'Audience: $audience ("$title")',
          category: 'Broadcast',
        );

    // Dispatch FCM & in-app push notification broadcast
    if (campus == null) {
      ref.read(pushNotificationServiceProvider).sendBroadcastNotification(
          title: title,
          body: body,
          segment: _selectedSegment,
          type: 'system',
          data: route.isNotEmpty ? {'route': route} : null,
        );
    }

    // If Resend email broadcast is enabled — query audience segment
    var emailFailed = false;
    if (_sendEmailAlso) {
      try {
        final client = Supabase.instance.client;
        var query = client.rpc<List<Map<String, dynamic>>>('admin_profiles').not('email', 'is', null).inCampus(campus);
        if (_selectedSegment == 'students') {
          query = query.or('role.eq.student,role.eq.user');
        } else if (_selectedSegment == 'landlords') {
          query = query.or('role.eq.landlord,role.eq.vendor,role.eq.agent');
        } else if (_selectedSegment == 'verified') {
          query = query.eq('is_verified', true);
        }

        final users = await query;
        final recipients = <Map<String, String>>[];
        for (final u in users) {
          final email = u['email']?.toString().trim();
          final name = u['full_name']?.toString() ?? 'Campus Member';
          if (email != null && email.isNotEmpty) {
            recipients.add({'email': email, 'name': name});
          }
        }
        final result = await ResendService.sendBroadcastBatch(
          recipients: recipients,
          title: title,
          message: body,
          category: _getSegmentName(_selectedSegment),
          actionUrl: route.isNotEmpty ? route : null,
        );
        emailFailed = !result.isSuccess;
      } catch (e) {
        debugPrint('Email broadcast error: $e');
        emailFailed = true;
      }
    }

    if (!mounted) return;
    if (emailFailed) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(campus == null ? 'Push sent, but the email failed. Some people may not have received it.' : "The email failed. Some people may not have received it."),
          backgroundColor: CampusColors.error,
        ),
      );
      return;
    }

    _titleController.clear();
    _bodyController.clear();
    _routeController.clear();

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(campus != null
            ? 'Email queued for $audience.'
            : _sendEmailAlso
                ? 'Push and email queued for $audience.'
                : 'Push sent to $audience.'),
        backgroundColor: CampusColors.success,
      ),
    );
  }

  String _getSegmentName(String seg) {
    switch (seg) {
      case 'students':
        return 'Students Only';
      case 'landlords':
        return 'Landlords & Agents';
      case 'verified':
        return 'Verified Students Only';
      default:
        return 'All Campus Users';
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = isDark ? CampusColors.backgroundDark : CampusColors.background;
    final textPrimary = isDark ? CampusColors.textPrimaryDark : CampusColors.textPrimary;
    final textSecondary = isDark ? CampusColors.textSecondaryDark : CampusColors.textSecondary;
    final border = isDark ? CampusColors.borderDark : CampusColors.border;

    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
        title: Text(
          'Push Notification Dispatcher',
          style: GoogleFonts.instrumentSerif(
            fontSize: 22,
            fontWeight: FontWeight.w700,
            color: textPrimary,
          ),
        ),
        backgroundColor: bg,
        elevation: 0,
        scrolledUnderElevation: 0,
        leading: IconButton(
          icon: Icon(Icons.arrow_back_ios_new_rounded, size: 18, color: textPrimary),
          onPressed: () => context.canPop() ? context.pop() : context.go('/dashboard'),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.symmetric(
          horizontal: CampusSpacing.pagePadding,
          vertical: CampusSpacing.lg,
        ),
        children: [
          // Info banner
          CampusCard(
            accentTop: true,
            padding: const EdgeInsets.all(CampusSpacing.lg),
            child: Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: CampusColors.amber.withAlpha(isDark ? 40 : 25),
                    borderRadius: BorderRadius.circular(CampusRadius.md),
                  ),
                  child: const Icon(Icons.notifications_active_rounded, color: CampusColors.amber, size: 20),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Text(
                    ref.watch(adminCampusProvider) == null
                        ? 'Going to: every campus.'
                        : 'Going to: ${adminCampusLabel(ref, ref.watch(adminCampusProvider))} only, by email. Push can only be sent to every campus.',
                    style: CampusTextStyles.bodySM(color: textSecondary),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: CampusSpacing.xxl),

          // ── Target Segment Picker ──
          Text(
            '1. Target Audience Segment',
            style: CampusTextStyles.headingSM(color: textPrimary),
          ),
          const SizedBox(height: CampusSpacing.sm),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _buildSegmentChip('all', 'All Campus Users'),
              _buildSegmentChip('students', 'Students Only'),
              _buildSegmentChip('landlords', 'Landlords Only'),
              _buildSegmentChip('verified', 'Verified Students Only'),
            ],
          ),
          const SizedBox(height: CampusSpacing.xl),

          // ── Notification Title ──
          Text(
            '2. Notification Title',
            style: CampusTextStyles.headingSM(color: textPrimary),
          ),
          const SizedBox(height: CampusSpacing.sm),
          TextField(
            controller: _titleController,
            style: CampusTextStyles.bodyMD(color: textPrimary),
            decoration: InputDecoration(
              hintText: 'e.g., Flash Deal Alert or Exam Past Questions Ready',
              hintStyle: CampusTextStyles.bodySM(color: textSecondary),
              filled: true,
              fillColor: isDark ? CampusColors.surfaceVariantDark : CampusColors.surfaceVariant,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(CampusRadius.md),
                borderSide: BorderSide(color: border),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(CampusRadius.md),
                borderSide: BorderSide(color: border),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(CampusRadius.md),
                borderSide: const BorderSide(color: CampusColors.amber, width: 1.5),
              ),
            ),
          ),
          const SizedBox(height: CampusSpacing.xl),

          // ── Notification Body ──
          Text(
            '3. Message Body',
            style: CampusTextStyles.headingSM(color: textPrimary),
          ),
          const SizedBox(height: CampusSpacing.sm),
          TextField(
            controller: _bodyController,
            maxLines: 3,
            style: CampusTextStyles.bodyMD(color: textPrimary),
            decoration: InputDecoration(
              hintText: 'Write the brief notification text that appears on student lock screens...',
              hintStyle: CampusTextStyles.bodySM(color: textSecondary),
              filled: true,
              fillColor: isDark ? CampusColors.surfaceVariantDark : CampusColors.surfaceVariant,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(CampusRadius.md),
                borderSide: BorderSide(color: border),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(CampusRadius.md),
                borderSide: BorderSide(color: border),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(CampusRadius.md),
                borderSide: const BorderSide(color: CampusColors.amber, width: 1.5),
              ),
            ),
          ),
          const SizedBox(height: CampusSpacing.xl),

          // ── Deep link route ──
          Text(
            '4. In-App Route Link (Optional)',
            style: CampusTextStyles.headingSM(color: textPrimary),
          ),
          const SizedBox(height: CampusSpacing.sm),
          TextField(
            controller: _routeController,
            style: CampusTextStyles.bodyMD(color: textPrimary),
            decoration: InputDecoration(
              hintText: 'e.g., /academics or /food or /housing or /marketplace',
              hintStyle: CampusTextStyles.bodySM(color: textSecondary),
              filled: true,
              fillColor: isDark ? CampusColors.surfaceVariantDark : CampusColors.surfaceVariant,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(CampusRadius.md),
                borderSide: BorderSide(color: border),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(CampusRadius.md),
                borderSide: BorderSide(color: border),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(CampusRadius.md),
                borderSide: const BorderSide(color: CampusColors.amber, width: 1.5),
              ),
            ),
          ),
          const SizedBox(height: CampusSpacing.xl),

          // ── Resend Email Broadcast Option ──
          CampusCard(
            padding: const EdgeInsets.symmetric(horizontal: CampusSpacing.md, vertical: CampusSpacing.sm),
            child: SwitchListTile(
              value: _sendEmailAlso,
              onChanged: (val) {
                HapticFeedback.selectionClick();
                setState(() => _sendEmailAlso = val);
              },
              title: Text(
                'Also Send via Resend Email',
                style: CampusTextStyles.headingSM(color: textPrimary),
              ),
              subtitle: Text(
                'Dispatches an editorial branded Plaza HTML email directly to student inboxes',
                style: CampusTextStyles.bodySM(color: textSecondary),
              ),
              activeThumbColor: CampusColors.amber,
              contentPadding: EdgeInsets.zero,
            ),
          ),
          const SizedBox(height: CampusSpacing.xxl),

          // Submit button
          ElevatedButton.icon(
            onPressed: _sendPush,
            icon: const Icon(Icons.send_rounded, size: 18),
            label: Text(
              _sendEmailAlso ? 'Dispatch Push & Email Broadcast' : 'Dispatch Push Notification',
              style: CampusTextStyles.buttonLG(color: Colors.white),
            ),
            style: ElevatedButton.styleFrom(
              backgroundColor: CampusColors.amber,
              foregroundColor: Colors.white,
              elevation: 0,
              padding: const EdgeInsets.symmetric(vertical: 16),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(CampusRadius.md)),
            ),
          ),
          const SizedBox(height: 48),
        ],
      ),
    );
  }

  Widget _buildSegmentChip(String seg, String label) {
    final isSelected = _selectedSegment == seg;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textPrimary = isDark ? CampusColors.textPrimaryDark : CampusColors.textPrimary;
    final textSecondary = isDark ? CampusColors.textSecondaryDark : CampusColors.textSecondary;
    final border = isDark ? CampusColors.borderDark : CampusColors.border;

    return InkWell(
      onTap: () {
        HapticFeedback.selectionClick();
        setState(() => _selectedSegment = seg);
      },
      borderRadius: BorderRadius.circular(CampusRadius.full),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: isSelected
              ? CampusColors.amber
              : (isDark ? CampusColors.surfaceDark : CampusColors.surface),
          borderRadius: BorderRadius.circular(CampusRadius.full),
          border: Border.all(color: isSelected ? CampusColors.amber : border),
        ),
        child: Text(
          label,
          style: CampusTextStyles.labelMD(
            color: isSelected ? Colors.white : (isDark ? textPrimary : textSecondary),
          ),
        ),
      ),
    );
  }
}
