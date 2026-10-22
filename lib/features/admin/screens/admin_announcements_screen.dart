import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import 'package:plaza/core/theme/app_theme.dart';
import 'package:plaza/core/theme/app_spacing.dart';
import 'package:plaza/core/theme/app_colors.dart';
import 'package:plaza/core/providers/campus_provider.dart';
import '../models/campus_announcement.dart';
import '../providers/announcement_provider.dart';

class AdminAnnouncementsScreen extends ConsumerStatefulWidget {
  const AdminAnnouncementsScreen({super.key});

  @override
  ConsumerState<AdminAnnouncementsScreen> createState() => _AdminAnnouncementsScreenState();
}

class _AdminAnnouncementsScreenState extends ConsumerState<AdminAnnouncementsScreen> {
  final _titleController = TextEditingController();
  final _messageController = TextEditingController();
  final _actionUrlController = TextEditingController();
  final _actionLabelController = TextEditingController();

  AnnouncementPriority _priority = AnnouncementPriority.info;
  String _category = 'General';
  DateTime? _scheduledStart;
  DateTime? _scheduledEnd;
  String? _targetAudience;

  final _categories = ['General', 'Academics', 'Safety', 'Events', 'Maintenance'];
  final _audiences = [
    {'label': 'All Students', 'value': null},
    {'label': 'Students Only', 'value': 'student'},
    {'label': 'Hostel Owners', 'value': 'hostel_owner'},
    {'label': 'Service Providers', 'value': 'service_provider'},
  ];

  @override
  void dispose() {
    _titleController.dispose();
    _messageController.dispose();
    _actionUrlController.dispose();
    _actionLabelController.dispose();
    super.dispose();
  }

  Future<DateTime?> _pickDate(BuildContext ctx, DateTime? initial) async {
    return showDatePicker(
      context: ctx,
      initialDate: initial ?? DateTime.now(),
      firstDate: DateTime.now().subtract(const Duration(days: 1)),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
  }

  void _showCreateDialog() {
    // Reset form state
    _scheduledStart = null;
    _scheduledEnd = null;
    _targetAudience = null;
    _priority = AnnouncementPriority.info;
    _category = 'General';

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => StatefulBuilder(
        builder: (context, setModalState) {
          final plaza = context.plaza;
          final isDark = Theme.of(context).brightness == Brightness.dark;

          return Container(
            padding: EdgeInsets.only(
              bottom: MediaQuery.of(context).viewInsets.bottom,
            ),
            decoration: BoxDecoration(
              color: isDark ? AppColors.darkSurface : Colors.white,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
            ),
            child: SafeArea(
              top: false,
              child: ListView(
                shrinkWrap: true,
                padding: const EdgeInsets.all(20),
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      margin: const EdgeInsets.only(bottom: 16),
                      decoration: BoxDecoration(
                        color: Colors.grey.withValues(alpha: 0.3),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const Text(
                    'Compose Campus Broadcast',
                    style: TextStyle(fontWeight: FontWeight.w900, fontSize: 18),
                  ),
                  const SizedBox(height: 16),

                  // Title
                  TextField(
                    controller: _titleController,
                    decoration: const InputDecoration(
                      labelText: 'Announcement Title',
                      hintText: 'e.g. Science Faculty Exam Timetable Out',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),

                  // Message
                  TextField(
                    controller: _messageController,
                    maxLines: 3,
                    decoration: const InputDecoration(
                      labelText: 'Broadcast Message',
                      hintText: 'Provide details for students across campus...',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 14),

                  // Priority & Category Row
                  Row(
                    children: [
                      Expanded(
                        child: DropdownButtonFormField<AnnouncementPriority>(
                          initialValue: _priority,
                          decoration: const InputDecoration(
                            labelText: 'Priority Level',
                            border: OutlineInputBorder(),
                          ),
                          items: AnnouncementPriority.values
                              .map((p) => DropdownMenuItem(
                                    value: p,
                                    child: Text(p.displayName),
                                  ))
                              .toList(),
                          onChanged: (val) {
                            if (val != null) {
                              setModalState(() => _priority = val);
                              setState(() => _priority = val);
                            }
                          },
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          initialValue: _category,
                          decoration: const InputDecoration(
                            labelText: 'Category',
                            border: OutlineInputBorder(),
                          ),
                          items: _categories
                              .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                              .toList(),
                          onChanged: (val) {
                            if (val != null) {
                              setModalState(() => _category = val);
                              setState(() => _category = val);
                            }
                          },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),

                  // Target Audience
                  DropdownButtonFormField<String?>(
                    initialValue: _targetAudience,
                    decoration: const InputDecoration(
                      labelText: 'Target Audience',
                      border: OutlineInputBorder(),
                      prefixIcon: Icon(Icons.people_outline_rounded),
                    ),
                    items: _audiences
                        .map((a) => DropdownMenuItem<String?>(
                              value: a['value'],
                              child: Text(a['label']!),
                            ))
                        .toList(),
                    onChanged: (val) {
                      setModalState(() => _targetAudience = val);
                      setState(() => _targetAudience = val);
                    },
                  ),
                  const SizedBox(height: 14),

                  // Schedule Dates Row
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () async {
                            final picked = await _pickDate(context, _scheduledStart);
                            if (picked != null) {
                              setModalState(() => _scheduledStart = picked);
                              setState(() => _scheduledStart = picked);
                            }
                          },
                          icon: const Icon(Icons.schedule_rounded, size: 16),
                          label: Text(
                            _scheduledStart != null
                                ? 'Start: ${DateFormat.MMMd().format(_scheduledStart!)}'
                                : 'Start Date',
                            style: const TextStyle(fontSize: 12),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () async {
                            final picked = await _pickDate(context, _scheduledEnd);
                            if (picked != null) {
                              setModalState(() => _scheduledEnd = picked);
                              setState(() => _scheduledEnd = picked);
                            }
                          },
                          icon: const Icon(Icons.event_rounded, size: 16),
                          label: Text(
                            _scheduledEnd != null
                                ? 'End: ${DateFormat.MMMd().format(_scheduledEnd!)}'
                                : 'End Date',
                            style: const TextStyle(fontSize: 12),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),

                  // Action Link (Optional)
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _actionLabelController,
                          decoration: const InputDecoration(
                            labelText: 'Button Label (Optional)',
                            hintText: 'e.g. View Timetable',
                            border: OutlineInputBorder(),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: TextField(
                          controller: _actionUrlController,
                          decoration: const InputDecoration(
                            labelText: 'Route URL',
                            hintText: 'e.g. /academics',
                            border: OutlineInputBorder(),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),

                  ElevatedButton.icon(
                    onPressed: () {
                      final title = _titleController.text.trim();
                      final msg = _messageController.text.trim();
                      if (title.isEmpty || msg.isEmpty) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Please enter title and message')),
                        );
                        return;
                      }

                      ref.read(announcementsProvider.notifier).addAnnouncement(
                            title: title,
                            message: msg,
                            priority: _priority,
                            category: _category,
                            actionUrl: _actionUrlController.text.trim().isNotEmpty
                                ? _actionUrlController.text.trim()
                                : null,
                            actionLabel: _actionLabelController.text.trim().isNotEmpty
                                ? _actionLabelController.text.trim()
                                : null,
                            scheduledStart: _scheduledStart,
                            scheduledEnd: _scheduledEnd,
                            targetAudience: _targetAudience,
                            campusId: ref.read(activeCampusProvider).id,
                          );

                      _titleController.clear();
                      _messageController.clear();
                      _actionUrlController.clear();
                      _actionLabelController.clear();

                      Navigator.pop(context);
                      HapticFeedback.mediumImpact();
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Broadcast announcement published!')),
                      );
                    },
                    icon: const Icon(Icons.campaign_rounded, size: 20),
                    label: const Text('Broadcast to Campus', style: TextStyle(fontWeight: FontWeight.bold)),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: plaza.accent,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final plaza = context.plaza;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final announcements = ref.watch(announcementsProvider);
    final activeCount = announcements.where((a) => a.isActive).length;
    final totalImpressions = announcements.fold<int>(0, (sum, a) => sum + a.impressionCount);

    return Scaffold(
      backgroundColor: plaza.bg,
      appBar: AppBar(
        backgroundColor: plaza.bg,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
          onPressed: () => context.pop(),
        ),
        title: const Text('Campus Broadcasts', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 18)),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _showCreateDialog,
        backgroundColor: plaza.accent,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add_rounded),
        label: const Text('New Broadcast', style: TextStyle(fontWeight: FontWeight.bold)),
      ),
      body: Column(
        children: [
          // Stats bar
          Container(
            margin: const EdgeInsets.fromLTRB(AppSpacing.lg, 8, AppSpacing.lg, 12),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: isDark ? Colors.white.withValues(alpha: 0.04) : Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.06)),
            ),
            child: Row(
              children: [
                _StatBadge(label: 'Total', value: '${announcements.length}', icon: Icons.campaign_outlined, color: Colors.blue),
                const SizedBox(width: 16),
                _StatBadge(label: 'Active', value: '$activeCount', icon: Icons.check_circle_outline, color: Colors.green),
                const SizedBox(width: 16),
                _StatBadge(label: 'Impressions', value: '$totalImpressions', icon: Icons.visibility_outlined, color: Colors.orange),
              ],
            ),
          ),

          // Announcement list
          Expanded(
            child: announcements.isEmpty
                ? Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.campaign_outlined, size: 64, color: plaza.textSecondary),
                        const SizedBox(height: 16),
                        const Text('No announcements yet', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
                        const SizedBox(height: 6),
                        Text('Create a broadcast to alert all campus students.', style: TextStyle(color: plaza.textSecondary)),
                      ],
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.fromLTRB(AppSpacing.lg, 0, AppSpacing.lg, 100),
                    itemCount: announcements.length,
                    itemBuilder: (context, index) {
                      final item = announcements[index];
                      final priorityColor = item.priority.color;

                      return Container(
                        margin: const EdgeInsets.only(bottom: 14),
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: isDark ? Colors.white.withValues(alpha: 0.04) : Colors.white,
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(
                            color: item.isPinned
                                ? Colors.amber.withValues(alpha: 0.5)
                                : item.isActive
                                    ? priorityColor.withValues(alpha: 0.3)
                                    : (isDark ? Colors.white10 : Colors.black12),
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // Top row: priority badge, category, pin, active toggle, delete
                            Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                  decoration: BoxDecoration(
                                    color: priorityColor,
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(item.priority.icon, size: 12, color: Colors.white),
                                      const SizedBox(width: 4),
                                      Text(
                                        item.priority.displayName.toUpperCase(),
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 10,
                                          fontWeight: FontWeight.w900,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  item.category,
                                  style: TextStyle(
                                    color: plaza.textSecondary,
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                if (item.displayOrder > 0) ...[
                                  const SizedBox(width: 6),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                    decoration: BoxDecoration(
                                      color: plaza.accent.withValues(alpha: 0.12),
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: Text(
                                      '#${item.displayOrder}',
                                      style: TextStyle(color: plaza.accent, fontSize: 10, fontWeight: FontWeight.w800),
                                    ),
                                  ),
                                ],
                                const Spacer(),
                                // Pin button
                                IconButton(
                                  icon: Icon(
                                    item.isPinned ? Icons.push_pin_rounded : Icons.push_pin_outlined,
                                    size: 18,
                                    color: item.isPinned ? Colors.amber.shade700 : plaza.textSecondary,
                                  ),
                                  tooltip: item.isPinned ? 'Unpin' : 'Pin to Top',
                                  onPressed: () {
                                    HapticFeedback.lightImpact();
                                    ref.read(announcementsProvider.notifier).togglePinned(item.id);
                                  },
                                  visualDensity: VisualDensity.compact,
                                  padding: EdgeInsets.zero,
                                  constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                                ),
                                Switch(
                                  value: item.isActive,
                                  onChanged: (_) {
                                    HapticFeedback.lightImpact();
                                    ref.read(announcementsProvider.notifier).toggleActive(item.id);
                                  },
                                ),
                                IconButton(
                                  icon: const Icon(Icons.delete_outline_rounded, color: Colors.redAccent, size: 20),
                                  onPressed: () {
                                    HapticFeedback.lightImpact();
                                    ref.read(announcementsProvider.notifier).deleteAnnouncement(item.id);
                                  },
                                  visualDensity: VisualDensity.compact,
                                  padding: EdgeInsets.zero,
                                  constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Text(item.title, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
                            const SizedBox(height: 4),
                            Text(item.message, style: TextStyle(color: plaza.textSecondary, fontSize: 13, height: 1.3)),
                            const SizedBox(height: 10),

                            // Bottom metadata row
                            Wrap(
                              spacing: 8,
                              runSpacing: 6,
                              children: [
                                _MetaChip(
                                  icon: Icons.calendar_today_rounded,
                                  label: DateFormat.yMMMd().add_jm().format(item.createdAt),
                                ),
                                _MetaChip(
                                  icon: Icons.visibility_rounded,
                                  label: '${item.impressionCount} views',
                                ),
                                if (item.targetAudience != null)
                                  _MetaChip(
                                    icon: Icons.people_rounded,
                                    label: item.targetAudience!.replaceAll('_', ' '),
                                    highlight: true,
                                  ),
                                if (item.scheduledStart != null)
                                  _MetaChip(
                                    icon: Icons.schedule_rounded,
                                    label: 'From ${DateFormat.MMMd().format(item.scheduledStart!)}',
                                  ),
                                if (item.scheduledEnd != null)
                                  _MetaChip(
                                    icon: Icons.event_busy_rounded,
                                    label: 'Until ${DateFormat.MMMd().format(item.scheduledEnd!)}',
                                  ),
                                if (item.actionUrl != null)
                                  _MetaChip(
                                    icon: Icons.link_rounded,
                                    label: item.actionUrl!,
                                    highlight: true,
                                  ),
                              ],
                            ),
                          ],
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

class _StatBadge extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  final Color color;

  const _StatBadge({required this.label, required this.value, required this.icon, required this.color});

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        children: [
          Icon(icon, color: color, size: 20),
          const SizedBox(height: 4),
          Text(value, style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16, color: color)),
          Text(label, style: TextStyle(color: context.plaza.textSecondary, fontSize: 10, fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }
}

class _MetaChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool highlight;

  const _MetaChip({required this.icon, required this.label, this.highlight = false});

  @override
  Widget build(BuildContext context) {
    final plaza = context.plaza;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: highlight ? plaza.accent.withValues(alpha: 0.1) : plaza.surfaceColor,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: highlight ? plaza.accent : plaza.textSecondary),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              label,
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w600,
                color: highlight ? plaza.accent : plaza.textSecondary,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }
}
