import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:plaza/core/theme/app_theme.dart';
import 'package:plaza/core/theme/app_spacing.dart';
import '../providers/admin_audit_provider.dart';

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

  @override
  void dispose() {
    _titleController.dispose();
    _bodyController.dispose();
    _routeController.dispose();
    super.dispose();
  }

  void _sendPush() {
    final title = _titleController.text.trim();
    final body = _bodyController.text.trim();

    if (title.isEmpty || body.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please provide both notification title and message.')),
      );
      return;
    }

    HapticFeedback.mediumImpact();

    // Log to admin audit trail
    ref.read(adminAuditLogProvider.notifier).recordAction(
          adminName: 'Chief Admin',
          action: 'Sent Targeted Push Notification',
          target: 'Audience: ${_getSegmentName(_selectedSegment)} ("$title")',
          category: 'Broadcast',
        );

    _titleController.clear();
    _bodyController.clear();
    _routeController.clear();

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Push notification queued for ${_getSegmentName(_selectedSegment)}!'),
        backgroundColor: Colors.green,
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
    final plaza = context.plaza;

    return Scaffold(
      backgroundColor: plaza.bg,
      appBar: AppBar(
        title: const Text('Push Notification Dispatcher', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 18)),
        backgroundColor: plaza.bg,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.lg),
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.blue.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: Colors.blue.withValues(alpha: 0.3)),
            ),
            child: Row(
              children: [
                const Icon(Icons.notifications_active_rounded, color: Colors.blue, size: 28),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'Push notifications trigger instant device banner alerts via Firebase Cloud Messaging (FCM) on student phones.',
                    style: TextStyle(color: plaza.textSecondary, fontSize: 12, height: 1.3),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),

          // ── Target Segment Picker ──
          const Text('1. Target Audience Segment', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            children: [
              _buildSegmentChip('all', 'All Campus Users'),
              _buildSegmentChip('students', 'Students Only'),
              _buildSegmentChip('landlords', 'Landlords Only'),
              _buildSegmentChip('verified', 'Verified Only'),
            ],
          ),
          const SizedBox(height: 20),

          // ── Notification Title ──
          const Text('2. Notification Title', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
          const SizedBox(height: 8),
          TextField(
            controller: _titleController,
            decoration: const InputDecoration(
              hintText: 'e.g. Flash Deal Alert or Exam Past Questions Ready',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 16),

          // ── Notification Body ──
          const Text('3. Message Body', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
          const SizedBox(height: 8),
          TextField(
            controller: _bodyController,
            maxLines: 3,
            decoration: const InputDecoration(
              hintText: 'Write the brief notification text that appears on student lock screens...',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 16),

          // ── Deep link route ──
          const Text('4. Action Route URL (Optional)', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
          const SizedBox(height: 8),
          TextField(
            controller: _routeController,
            decoration: const InputDecoration(
              hintText: 'e.g. /academics or /food or /housing',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 28),

          // Submit button
          ElevatedButton.icon(
            onPressed: _sendPush,
            icon: const Icon(Icons.send_rounded, size: 20),
            label: const Text('Dispatch Push Notification', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
            style: ElevatedButton.styleFrom(
              backgroundColor: plaza.accent,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSegmentChip(String seg, String label) {
    final isSelected = _selectedSegment == seg;
    final plaza = context.plaza;

    return ChoiceChip(
      selected: isSelected,
      label: Text(label),
      labelStyle: TextStyle(
        fontSize: 12,
        fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
        color: isSelected ? Colors.white : plaza.textSecondary,
      ),
      selectedColor: plaza.accent,
      onSelected: (_) {
        HapticFeedback.selectionClick();
        setState(() => _selectedSegment = seg);
      },
    );
  }
}
