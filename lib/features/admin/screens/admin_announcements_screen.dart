import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart' hide TextDirection;

import 'package:plaza/core/theme/campus_colors.dart';
import 'package:plaza/core/theme/campus_typography.dart';
import 'package:plaza/core/theme/campus_spacing.dart';
import 'package:plaza/core/models/campus_model.dart';
import 'package:plaza/shared/widgets/campus_card.dart';
import 'package:plaza/shared/widgets/campus_empty_state.dart';
import '../models/campus_announcement.dart';
import '../providers/announcement_provider.dart';
import '../providers/admin_campus_provider.dart';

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
  String _category = 'General Notice';
  String? _targetCampusId; // null = all campuses
  DateTime? _scheduledStart;
  DateTime? _scheduledEnd;
  String? _targetAudience;

  final _categories = [
    'Exam Schedule',
    'ASUU Strike',
    'Power/Water Outage',
    'Campus Security Alert',
    'General Notice',
    'Marketplace & Housing',
  ];

  final _audiences = [
    {'label': 'All Students', 'value': null},
    {'label': 'Students Only', 'value': 'student'},
    {'label': 'Hostel Owners & Landlords', 'value': 'hostel_owner'},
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
    _scheduledStart = null;
    _scheduledEnd = null;
    _targetAudience = null;
    _targetCampusId = ref.read(adminCampusProvider);
    _priority = AnnouncementPriority.info;
    _category = 'General Notice';

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (modalCtx) => StatefulBuilder(
        builder: (modalCtx, setModalState) {
          final isDark = Theme.of(modalCtx).brightness == Brightness.dark;
          final surface = isDark ? CampusColors.surfaceDark : CampusColors.surface;
          final textPrimary = isDark ? CampusColors.textPrimaryDark : CampusColors.textPrimary;
          final textSecondary = isDark ? CampusColors.textSecondaryDark : CampusColors.textSecondary;
          final border = isDark ? CampusColors.borderDark : CampusColors.border;

          return Container(
            padding: EdgeInsets.only(
              bottom: MediaQuery.of(modalCtx).viewInsets.bottom,
            ),
            decoration: BoxDecoration(
              color: surface,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(CampusRadius.xl)),
              border: Border(top: BorderSide(color: border)),
            ),
            child: SafeArea(
              top: false,
              child: ListView(
                shrinkWrap: true,
                padding: const EdgeInsets.all(CampusSpacing.lg),
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      margin: const EdgeInsets.only(bottom: 16),
                      decoration: BoxDecoration(
                        color: border,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  Text(
                    'Compose Campus Broadcast',
                    style: CampusTextStyles.headingLG(color: textPrimary),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Publish a prominent banner notice displayed to students on their feed.',
                    style: CampusTextStyles.bodySM(color: textSecondary),
                  ),
                  const SizedBox(height: CampusSpacing.lg),

                  // Target Campus Selector
                  Text('TARGET CAMPUS', style: CampusTextStyles.labelSM(color: CampusColors.amber)),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      _buildChipChoice(
                        label: 'All Campuses',
                        isSelected: _targetCampusId == null,
                        isDark: isDark,
                        onTap: () => setModalState(() => _targetCampusId = null),
                      ),
                      ...(ref.read(adminCampusesProvider).value ?? const <CampusModel>[]).where((c) => c.isActive || c.id == _targetCampusId).map((c) => _buildChipChoice(
                            label: c.shortName,
                            isSelected: _targetCampusId == c.id,
                            isDark: isDark,
                            onTap: () => setModalState(() => _targetCampusId = c.id),
                          )),
                    ],
                  ),
                  const SizedBox(height: CampusSpacing.lg),

                  // Category Picker
                  Text('ANNOUNCEMENT CATEGORY', style: CampusTextStyles.labelSM(color: CampusColors.amber)),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: _categories.map((cat) {
                      return _buildChipChoice(
                        label: cat,
                        isSelected: _category == cat,
                        isDark: isDark,
                        onTap: () => setModalState(() => _category = cat),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: CampusSpacing.lg),

                  // Target Audience Picker
                  Text('TARGET AUDIENCE', style: CampusTextStyles.labelSM(color: CampusColors.amber)),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: _audiences.map((aud) {
                      final isSelected = _targetAudience == aud['value'];
                      return _buildChipChoice(
                        label: aud['label'] as String,
                        isSelected: isSelected,
                        isDark: isDark,
                        onTap: () => setModalState(() => _targetAudience = aud['value']),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: CampusSpacing.lg),

                  // Priority Level Picker
                  Text('PRIORITY LEVEL', style: CampusTextStyles.labelSM(color: CampusColors.amber)),
                  const SizedBox(height: 6),
                  Row(
                    children: AnnouncementPriority.values.map((pri) {
                      final isSelected = _priority == pri;
                      return Expanded(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                          child: InkWell(
                            onTap: () => setModalState(() => _priority = pri),
                            borderRadius: BorderRadius.circular(CampusRadius.sm),
                            child: Container(
                              padding: const EdgeInsets.symmetric(vertical: 8),
                              decoration: BoxDecoration(
                                color: isSelected
                                    ? pri.color.withAlpha(isDark ? 45 : 25)
                                    : (isDark ? CampusColors.surfaceVariantDark : CampusColors.surfaceVariant),
                                borderRadius: BorderRadius.circular(CampusRadius.sm),
                                border: Border.all(
                                  color: isSelected ? pri.color : border,
                                ),
                              ),
                              child: Column(
                                children: [
                                  Icon(pri.icon, color: pri.color, size: 18),
                                  const SizedBox(height: 3),
                                  Text(
                                    pri.displayName,
                                    style: CampusTextStyles.labelSM(color: isSelected ? pri.color : textSecondary),
                                    textAlign: TextAlign.center,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: CampusSpacing.lg),

                  // Title
                  TextField(
                    controller: _titleController,
                    style: CampusTextStyles.bodyMD(color: textPrimary),
                    decoration: InputDecoration(
                      labelText: 'Announcement Title',
                      labelStyle: CampusTextStyles.bodySM(color: textSecondary),
                      hintText: 'e.g., FULAFIA First Semester Exam Schedule Released',
                      hintStyle: CampusTextStyles.bodySM(color: textSecondary),
                      filled: true,
                      fillColor: isDark ? CampusColors.surfaceVariantDark : CampusColors.surfaceVariant,
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(CampusRadius.md), borderSide: BorderSide(color: border)),
                      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(CampusRadius.md), borderSide: BorderSide(color: border)),
                      focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(CampusRadius.md), borderSide: const BorderSide(color: CampusColors.amber, width: 1.5)),
                    ),
                  ),
                  const SizedBox(height: CampusSpacing.md),

                  // Message
                  TextField(
                    controller: _messageController,
                    maxLines: 3,
                    style: CampusTextStyles.bodyMD(color: textPrimary),
                    decoration: InputDecoration(
                      labelText: 'Full Broadcast Message',
                      labelStyle: CampusTextStyles.bodySM(color: textSecondary),
                      hintText: 'Detailed information, campus directives, and guidance...',
                      hintStyle: CampusTextStyles.bodySM(color: textSecondary),
                      filled: true,
                      fillColor: isDark ? CampusColors.surfaceVariantDark : CampusColors.surfaceVariant,
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(CampusRadius.md), borderSide: BorderSide(color: border)),
                      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(CampusRadius.md), borderSide: BorderSide(color: border)),
                      focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(CampusRadius.md), borderSide: const BorderSide(color: CampusColors.amber, width: 1.5)),
                    ),
                  ),
                  const SizedBox(height: CampusSpacing.md),

                  // Schedule Dates
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () async {
                            final picked = await _pickDate(modalCtx, _scheduledStart);
                            if (picked != null) {
                              setModalState(() => _scheduledStart = picked);
                            }
                          },
                          style: OutlinedButton.styleFrom(
                            side: BorderSide(color: border),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(CampusRadius.md)),
                            padding: const EdgeInsets.symmetric(vertical: 12),
                          ),
                          icon: const Icon(Icons.schedule_rounded, size: 16, color: CampusColors.amber),
                          label: Text(
                            _scheduledStart != null
                                ? 'Start: ${DateFormat.MMMd().format(_scheduledStart!)}'
                                : 'Start Date',
                            style: CampusTextStyles.labelMD(color: textPrimary),
                          ),
                        ),
                      ),
                      const SizedBox(width: CampusSpacing.md),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () async {
                            final picked = await _pickDate(modalCtx, _scheduledEnd);
                            if (picked != null) {
                              setModalState(() => _scheduledEnd = picked);
                            }
                          },
                          style: OutlinedButton.styleFrom(
                            side: BorderSide(color: border),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(CampusRadius.md)),
                            padding: const EdgeInsets.symmetric(vertical: 12),
                          ),
                          icon: const Icon(Icons.event_busy_rounded, size: 16, color: CampusColors.amber),
                          label: Text(
                            _scheduledEnd != null
                                ? 'End: ${DateFormat.MMMd().format(_scheduledEnd!)}'
                                : 'End Date',
                            style: CampusTextStyles.labelMD(color: textPrimary),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: CampusSpacing.md),

                  // Action Link (Optional)
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _actionLabelController,
                          style: CampusTextStyles.bodyMD(color: textPrimary),
                          decoration: InputDecoration(
                            labelText: 'CTA Button Label',
                            labelStyle: CampusTextStyles.bodySM(color: textSecondary),
                            hintText: 'e.g., View Exam PDF',
                            filled: true,
                            fillColor: isDark ? CampusColors.surfaceVariantDark : CampusColors.surfaceVariant,
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(CampusRadius.md), borderSide: BorderSide(color: border)),
                            enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(CampusRadius.md), borderSide: BorderSide(color: border)),
                            focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(CampusRadius.md), borderSide: const BorderSide(color: CampusColors.amber, width: 1.5)),
                          ),
                        ),
                      ),
                      const SizedBox(width: CampusSpacing.md),
                      Expanded(
                        child: TextField(
                          controller: _actionUrlController,
                          style: CampusTextStyles.bodyMD(color: textPrimary),
                          decoration: InputDecoration(
                            labelText: 'In-App Route',
                            labelStyle: CampusTextStyles.bodySM(color: textSecondary),
                            hintText: 'e.g., /academics',
                            filled: true,
                            fillColor: isDark ? CampusColors.surfaceVariantDark : CampusColors.surfaceVariant,
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(CampusRadius.md), borderSide: BorderSide(color: border)),
                            enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(CampusRadius.md), borderSide: BorderSide(color: border)),
                            focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(CampusRadius.md), borderSide: const BorderSide(color: CampusColors.amber, width: 1.5)),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: CampusSpacing.xl),

                  // Submit Broadcast Button
                  ElevatedButton.icon(
                    onPressed: () {
                      final title = _titleController.text.trim();
                      final msg = _messageController.text.trim();
                      if (title.isEmpty || msg.isEmpty) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Please enter announcement title and message body.'),
                            backgroundColor: CampusColors.error,
                          ),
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
                            campusId: _targetCampusId,
                          );

                      _titleController.clear();
                      _messageController.clear();
                      _actionUrlController.clear();
                      _actionLabelController.clear();

                      Navigator.pop(modalCtx);
                      HapticFeedback.mediumImpact();
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('📢 Campus broadcast published successfully!'),
                          backgroundColor: CampusColors.success,
                        ),
                      );
                    },
                    icon: const Icon(Icons.campaign_rounded, size: 20),
                    label: Text('Broadcast Notice', style: CampusTextStyles.buttonLG(color: Colors.white)),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: CampusColors.amber,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(CampusRadius.md)),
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

  Widget _buildChipChoice({
    required String label,
    required bool isSelected,
    required bool isDark,
    required VoidCallback onTap,
  }) {
    final border = isDark ? CampusColors.borderDark : CampusColors.border;
    final textPrimary = isDark ? CampusColors.textPrimaryDark : CampusColors.textPrimary;
    final textSecondary = isDark ? CampusColors.textSecondaryDark : CampusColors.textSecondary;

    return InkWell(
      onTap: () {
        HapticFeedback.selectionClick();
        onTap();
      },
      borderRadius: BorderRadius.circular(CampusRadius.full),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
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

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final announcements = ref.watch(adminAnnouncementsProvider);
    final activeCount = announcements.where((a) => a.isActive).length;
    final totalImpressions = announcements.fold<int>(0, (sum, a) => sum + a.impressionCount);

    final bg = isDark ? CampusColors.backgroundDark : CampusColors.background;
    final textPrimary = isDark ? CampusColors.textPrimaryDark : CampusColors.textPrimary;
    final textSecondary = isDark ? CampusColors.textSecondaryDark : CampusColors.textSecondary;

    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
        title: Text(
          'Campus Broadcasts',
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
          onPressed: () {
            if (context.canPop()) {
              context.pop();
            } else {
              context.go('/');
            }
          },
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _showCreateDialog,
        backgroundColor: CampusColors.amber,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add_rounded),
        label: Text('New Broadcast', style: CampusTextStyles.buttonMD(color: Colors.white)),
      ),
      body: Column(
        children: [
          // KPI Stats bar
          Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: CampusSpacing.pagePadding,
              vertical: CampusSpacing.sm,
            ),
            child: CampusCard(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Row(
                children: [
                  _StatBadge(
                    label: 'Total',
                    value: '${announcements.length}',
                    icon: Icons.campaign_outlined,
                    color: const Color(0xFF6366F1),
                  ),
                  const SizedBox(width: 16),
                  _StatBadge(
                    label: 'Active',
                    value: '$activeCount',
                    icon: Icons.check_circle_outline_rounded,
                    color: CampusColors.success,
                  ),
                  const SizedBox(width: 16),
                  _StatBadge(
                    label: 'Impressions',
                    value: '$totalImpressions',
                    icon: Icons.visibility_outlined,
                    color: CampusColors.amber,
                  ),
                ],
              ),
            ),
          ),

          // Announcement list
          Expanded(
            child: announcements.isEmpty
                ? Center(
                    child: CampusEmptyState(
                      icon: Icons.campaign_outlined,
                      title: 'No Broadcast Announcements',
                      body: 'Publish high-visibility notices to inform all students on campus.',
                      ctaLabel: 'Compose Broadcast',
                      onCta: _showCreateDialog,
                    ),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.fromLTRB(
                      CampusSpacing.pagePadding,
                      8,
                      CampusSpacing.pagePadding,
                      100,
                    ),
                    itemCount: announcements.length,
                    separatorBuilder: (_, index) => const SizedBox(height: CampusSpacing.sm),
                    itemBuilder: (context, index) {
                      final item = announcements[index];
                      final priorityColor = item.priority.color;

                      return CampusCard(
                        accentTop: item.isPinned,
                        padding: const EdgeInsets.all(CampusSpacing.lg),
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
                                    borderRadius: BorderRadius.circular(CampusRadius.xs),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(item.priority.icon, size: 12, color: Colors.white),
                                      const SizedBox(width: 4),
                                      Text(
                                        item.priority.displayName.toUpperCase(),
                                        style: CampusTextStyles.labelSM(color: Colors.white),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  item.category,
                                  style: CampusTextStyles.headingSM(color: textPrimary),
                                ),
                                if (item.campusId != null) ...[
                                  const SizedBox(width: 6),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                    decoration: BoxDecoration(
                                      color: CampusColors.amber.withAlpha(25),
                                      borderRadius: BorderRadius.circular(CampusRadius.xs),
                                    ),
                                    child: Text(
                                      item.campusId!.toUpperCase(),
                                      style: CampusTextStyles.labelSM(color: CampusColors.amber),
                                    ),
                                  ),
                                ],
                                const Spacer(),
                                IconButton(
                                  icon: Icon(
                                    item.isPinned ? Icons.push_pin_rounded : Icons.push_pin_outlined,
                                    size: 18,
                                    color: item.isPinned ? CampusColors.amber : textSecondary,
                                  ),
                                  tooltip: item.isPinned ? 'Unpin' : 'Pin to Top Hero',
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
                                  activeThumbColor: CampusColors.amber,
                                  onChanged: (_) {
                                    HapticFeedback.lightImpact();
                                    ref.read(announcementsProvider.notifier).toggleActive(item.id);
                                  },
                                ),
                                IconButton(
                                  icon: const Icon(Icons.delete_outline_rounded, color: CampusColors.error, size: 18),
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
                            Text(
                              item.title,
                              style: CampusTextStyles.headingSM(color: textPrimary),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              item.message,
                              style: CampusTextStyles.bodySM(color: textSecondary),
                            ),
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
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textSecondary = isDark ? CampusColors.textSecondaryDark : CampusColors.textSecondary;

    return Expanded(
      child: Column(
        children: [
          Icon(icon, color: color, size: 20),
          const SizedBox(height: 4),
          Text(value, style: CampusTextStyles.headingSM(color: color)),
          Text(label, style: CampusTextStyles.labelSM(color: textSecondary)),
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
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textPrimary = isDark ? CampusColors.textPrimaryDark : CampusColors.textPrimary;
    final textSecondary = isDark ? CampusColors.textSecondaryDark : CampusColors.textSecondary;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: highlight
            ? CampusColors.amber.withAlpha(isDark ? 35 : 20)
            : (isDark ? CampusColors.surfaceVariantDark : CampusColors.surfaceVariant),
        borderRadius: BorderRadius.circular(CampusRadius.xs),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: highlight ? CampusColors.amber : textSecondary),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              label,
              style: CampusTextStyles.labelSM(
                color: highlight ? CampusColors.amber : textPrimary,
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
