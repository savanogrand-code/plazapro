import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart' hide TextDirection;

import 'package:plaza/core/theme/campus_colors.dart';
import 'package:plaza/core/theme/campus_typography.dart';
import 'package:plaza/core/theme/campus_spacing.dart';
import 'package:plaza/shared/widgets/campus_card.dart';
import 'package:plaza/shared/widgets/campus_empty_state.dart';
import '../providers/admin_events_provider.dart';
import '../../events/models/event_model.dart';

class AdminEventsScreen extends ConsumerStatefulWidget {
  const AdminEventsScreen({super.key});

  @override
  ConsumerState<AdminEventsScreen> createState() => _AdminEventsScreenState();
}

class _AdminEventsScreenState extends ConsumerState<AdminEventsScreen> {
  String _searchQuery = '';
  EventCategory? _selectedCategory;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final eventsAsync = ref.watch(adminEventsListProvider);

    final bg = isDark ? CampusColors.backgroundDark : CampusColors.background;
    final textPrimary = isDark ? CampusColors.textPrimaryDark : CampusColors.textPrimary;
    final textSecondary = isDark ? CampusColors.textSecondaryDark : CampusColors.textSecondary;
    final border = isDark ? CampusColors.borderDark : CampusColors.border;

    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
        title: Text(
          'Campus Events Moderation',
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
            if (Navigator.canPop(context)) {
              Navigator.pop(context);
            } else {
              context.go('/dashboard');
            }
          },
        ),
        actions: [
          IconButton(
            icon: Icon(Icons.refresh_rounded, color: textPrimary),
            tooltip: 'Refresh Events',
            onPressed: () {
              HapticFeedback.lightImpact();
              ref.invalidate(adminEventsListProvider);
            },
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1100),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Search & Filter header
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TextField(
                      decoration: InputDecoration(
                        hintText: 'Search event title, venue, or organizer...',
                        hintStyle: CampusTextStyles.bodyMD(color: textSecondary),
                        prefixIcon: Icon(Icons.search_rounded, color: textSecondary, size: 20),
                        suffixIcon: _searchQuery.isNotEmpty
                            ? IconButton(
                                icon: Icon(Icons.clear_rounded, size: 18, color: textSecondary),
                                onPressed: () => setState(() => _searchQuery = ''),
                              )
                            : null,
                        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                        filled: true,
                        fillColor: isDark ? CampusColors.surfaceDark : CampusColors.surface,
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
                      onChanged: (val) => setState(() => _searchQuery = val.trim()),
                    ),
                    const SizedBox(height: 10),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          _buildFilterChip('All Categories', _selectedCategory == null, () {
                            setState(() => _selectedCategory = null);
                          }, isDark),
                          const SizedBox(width: 8),
                          ...EventCategory.values.map((cat) {
                            final isSelected = _selectedCategory == cat;
                            return Padding(
                              padding: const EdgeInsets.only(right: 8),
                              child: _buildFilterChip(cat.displayName, isSelected, () {
                                setState(() => _selectedCategory = isSelected ? null : cat);
                              }, isDark),
                            );
                          }),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              // Events list
              Expanded(
                child: eventsAsync.when(
                  data: (events) {
                    final filtered = events.where((e) {
                      if (_selectedCategory != null && e.category != _selectedCategory) return false;
                      if (_searchQuery.isNotEmpty) {
                        final q = _searchQuery.toLowerCase();
                        final matchesTitle = e.title.toLowerCase().contains(q);
                        final matchesVenue = e.venue.toLowerCase().contains(q);
                        final matchesOrganizer = e.organizerName.toLowerCase().contains(q);
                        if (!matchesTitle && !matchesVenue && !matchesOrganizer) return false;
                      }
                      return true;
                    }).toList();

                    if (filtered.isEmpty) {
                      return CampusEmptyState(
                        icon: Icons.event_available_rounded,
                        title: _searchQuery.isEmpty ? 'No Campus Events' : 'No Matching Events',
                        body: _searchQuery.isEmpty
                            ? 'No student dinners, departmental socials, or workshops have been scheduled yet.'
                            : 'No events matched "$_searchQuery". Try clearing your search filters.',
                      );
                    }

                    return ListView.builder(
                      padding: const EdgeInsets.all(16),
                      itemCount: filtered.length,
                      itemBuilder: (context, index) {
                        final event = filtered[index];
                        return _buildEventCard(event, isDark, textPrimary, textSecondary, border);
                      },
                    );
                  },
                  loading: () => const Center(
                    child: CircularProgressIndicator(color: CampusColors.amber, strokeWidth: 2),
                  ),
                  error: (e, _) => Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text(
                        'Failed to load events: $e',
                        style: CampusTextStyles.bodyMD(color: CampusColors.error),
                        textAlign: TextAlign.center,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildFilterChip(String label, bool isSelected, VoidCallback onTap, bool isDark) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(CampusRadius.full),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        decoration: BoxDecoration(
          color: isSelected
              ? CampusColors.amber
              : (isDark ? CampusColors.surfaceDark : CampusColors.surface),
          borderRadius: BorderRadius.circular(CampusRadius.full),
          border: Border.all(
            color: isSelected
                ? CampusColors.amber
                : (isDark ? CampusColors.borderDark : CampusColors.border),
          ),
        ),
        child: Text(
          label,
          style: CampusTextStyles.labelSM(
            color: isSelected
                ? CampusColors.onAmber
                : (isDark ? CampusColors.textPrimaryDark : CampusColors.textPrimary),
          ).copyWith(fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500),
        ),
      ),
    );
  }

  Widget _buildEventCard(
    CampusEvent event,
    bool isDark,
    Color textPrimary,
    Color textSecondary,
    Color border,
  ) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: CampusCard(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                // Category Chip
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                  decoration: BoxDecoration(
                    color: CampusColors.amber.withAlpha(25),
                    borderRadius: BorderRadius.circular(CampusRadius.sm),
                    border: Border.all(color: CampusColors.amber.withAlpha(60)),
                  ),
                  child: Text(
                    event.category.displayName.toUpperCase(),
                    style: const TextStyle(
                      color: CampusColors.amber,
                      fontWeight: FontWeight.w900,
                      fontSize: 10,
                      letterSpacing: 0.5,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                // Date
                Text(
                  DateFormat.yMMMd().format(event.eventDate),
                  style: CampusTextStyles.labelSM(color: textSecondary),
                ),
                if (!event.isFree) ...[
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color: Colors.green.withAlpha(20),
                      borderRadius: BorderRadius.circular(CampusRadius.sm),
                    ),
                    child: Text(
                      '₦${event.regularPrice}',
                      style: const TextStyle(color: Colors.green, fontWeight: FontWeight.w700, fontSize: 11),
                    ),
                  ),
                ] else ...[
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color: Colors.blue.withAlpha(20),
                      borderRadius: BorderRadius.circular(CampusRadius.sm),
                    ),
                    child: const Text(
                      'FREE',
                      style: TextStyle(color: Colors.blue, fontWeight: FontWeight.w700, fontSize: 11),
                    ),
                  ),
                ],
                const Spacer(),
                // Delete Event
                IconButton(
                  icon: const Icon(Icons.delete_outline_rounded, color: CampusColors.error, size: 20),
                  tooltip: 'Delete Event',
                  onPressed: () => _confirmDelete(event),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              event.title,
              style: CampusTextStyles.headingSM(color: textPrimary),
            ),
            const SizedBox(height: 4),
            Row(
              children: [
                Icon(Icons.location_on_outlined, size: 14, color: textSecondary),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    '${event.venue} • Organized by ${event.organizerName}',
                    style: CampusTextStyles.bodySM(color: textSecondary),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => context.push('/event/${event.id}', extra: event),
                    icon: const Icon(Icons.visibility_outlined, size: 16),
                    label: const Text('View Event', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                    style: OutlinedButton.styleFrom(
                      side: BorderSide(color: border),
                      foregroundColor: textPrimary,
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(CampusRadius.md)),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: () async {
                      HapticFeedback.lightImpact();
                      final success = await ref
                          .read(adminEventsControllerProvider.notifier)
                          .toggleVerifyEvent(event.id, false);
                      if (mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                          backgroundColor: success ? CampusColors.success : CampusColors.error,
                          content: Text(
                            success ? 'Event approved and verified!' : 'Failed to update event status.',
                          ),
                        ));
                      }
                    },
                    icon: const Icon(Icons.verified_rounded, size: 16),
                    label: const Text('Verify / Approve', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: CampusColors.amber,
                      foregroundColor: CampusColors.onAmber,
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(CampusRadius.md)),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  void _confirmDelete(CampusEvent event) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Delete Campus Event?', style: GoogleFonts.instrumentSerif(fontSize: 22, fontWeight: FontWeight.bold)),
        content: Text('Are you sure you want to delete "${event.title}"? Attendees will no longer see this event in the campus calendar.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: CampusColors.error,
              foregroundColor: Colors.white,
            ),
            onPressed: () async {
              Navigator.pop(ctx);
              HapticFeedback.lightImpact();
              final success = await ref
                  .read(adminEventsControllerProvider.notifier)
                  .deleteEvent(event.id);
              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                  backgroundColor: success ? CampusColors.success : CampusColors.error,
                  content: Text(
                    success ? 'Event deleted successfully.' : 'Failed to delete event.',
                  ),
                ));
              }
            },
            child: const Text('Delete Event'),
          ),
        ],
      ),
    );
  }
}
