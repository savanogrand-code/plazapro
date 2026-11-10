import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/app_spacing.dart';
import '../../features/auth/providers/auth_provider.dart';

class ReportBottomSheet extends ConsumerStatefulWidget {
  final String targetId;
  final String targetType; // 'user', 'listing', 'message'
  final String? reportedUserId; // Used if we want to offer the "Block User" option. For 'user' it's the same as targetId.

  const ReportBottomSheet({
    super.key,
    required this.targetId,
    required this.targetType,
    this.reportedUserId,
  });

  static Future<void> show(
    BuildContext context, {
    required String targetId,
    required String targetType,
    String? reportedUserId,
  }) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => ReportBottomSheet(
        targetId: targetId,
        targetType: targetType,
        reportedUserId: reportedUserId,
      ),
    );
  }

  @override
  ConsumerState<ReportBottomSheet> createState() => _ReportBottomSheetState();
}

class _ReportBottomSheetState extends ConsumerState<ReportBottomSheet> {
  String? _selectedReason;
  final _descriptionController = TextEditingController();
  bool _blockUser = false;
  bool _isSubmitting = false;

  final List<String> _reasons = [
    'Scam/Fraud',
    'Spam',
    'Offensive Content',
    'Harassment',
    'Misleading Info',
    'Other',
  ];

  @override
  void dispose() {
    _descriptionController.dispose();
    super.dispose();
  }

  Future<void> _submitReport() async {
    if (_selectedReason == null) return;
    
    final currentUser = ref.read(authUserProvider).value;
    if (currentUser == null) return;

    setState(() => _isSubmitting = true);

    try {
      final client = Supabase.instance.client;

      // 1. Submit Report
      try {
        await client.from('reports').insert({
          'reporter_id': currentUser.id,
          'target_id': widget.targetId,
          'target_type': widget.targetType,
          'reason': _selectedReason,
          'description': _descriptionController.text.trim(),
        });
      } on PostgrestException catch (e) {
        if (e.code == '23505' || e.message.toLowerCase().contains('duplicate key') || e.message.toLowerCase().contains('already exists')) {
          // Unique violation
          if (mounted) {
            Navigator.pop(context);
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('You have already reported this. Thank you!')),
            );
          }
          return;
        }
        rethrow;
      }

      // 2. Block User if selected
      if (_blockUser && widget.reportedUserId != null) {
        if (widget.reportedUserId != currentUser.id) {
          await client.from('blocked_users').upsert({
            'blocker_id': currentUser.id,
            'blocked_id': widget.reportedUserId,
          }, onConflict: 'blocker_id, blocked_id');
        }
      }

      if (mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Report submitted successfully. Thank you for keeping Plaza safe.')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error submitting report: $e')),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final plaza = context.plaza;

    return SafeArea(
      child: Container(
        decoration: BoxDecoration(
          color: plaza.surfaceColor,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        ),
        padding: EdgeInsets.only(
          bottom: MediaQuery.of(context).viewInsets.bottom + AppSpacing.xl,
          left: AppSpacing.lg,
          right: AppSpacing.lg,
          top: AppSpacing.lg,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Report ${widget.targetType.capitalize()}',
                style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
              ),
              IconButton(
                icon: const Icon(Icons.close),
                onPressed: () => Navigator.pop(context),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            'Please select a reason for reporting:',
            style: theme.textTheme.bodyMedium?.copyWith(color: plaza.textSecondary),
          ),
          const SizedBox(height: AppSpacing.md),
          Wrap(
            spacing: 8.0,
            runSpacing: 8.0,
            children: _reasons.map((reason) {
              final isSelected = _selectedReason == reason;
              return ChoiceChip(
                label: Text(reason),
                selected: isSelected,
                selectedColor: Colors.redAccent.withValues(alpha: 0.2),
                labelStyle: TextStyle(
                  color: isSelected ? Colors.redAccent : theme.colorScheme.onSurface,
                  fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                ),
                onSelected: (selected) {
                  setState(() {
                    _selectedReason = selected ? reason : null;
                  });
                },
              );
            }).toList(),
          ),
          const SizedBox(height: AppSpacing.lg),
          TextField(
            controller: _descriptionController,
            maxLines: 3,
            decoration: InputDecoration(
              hintText: 'Additional details (optional)',
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              filled: true,
              fillColor: theme.colorScheme.surface,
            ),
          ),
          if (widget.reportedUserId != null) ...[
            const SizedBox(height: AppSpacing.md),
            CheckboxListTile(
              title: const Text('Block this user'),
              subtitle: const Text('You will no longer see their listings or messages.'),
              value: _blockUser,
              onChanged: (val) {
                setState(() {
                  _blockUser = val ?? false;
                });
              },
              activeColor: Colors.redAccent,
              contentPadding: EdgeInsets.zero,
              controlAffinity: ListTileControlAffinity.leading,
            ),
          ],
          const SizedBox(height: AppSpacing.xl),
          ElevatedButton(
            onPressed: _isSubmitting || _selectedReason == null ? null : _submitReport,
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.redAccent,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 16),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            child: _isSubmitting
                ? const SizedBox(
                    height: 20,
                    width: 20,
                    child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                  )
                : const Text('Submit Report', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    ),
  ),
);
  }
}

extension StringExtension on String {
  String capitalize() {
    if (isEmpty) return this;
    return "${this[0].toUpperCase()}${substring(1)}";
  }
}
