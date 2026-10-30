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
import '../providers/admin_roommates_provider.dart';
import '../../roommates/models/roommate_model.dart';

class AdminRoommatesScreen extends ConsumerStatefulWidget {
  const AdminRoommatesScreen({super.key});

  @override
  ConsumerState<AdminRoommatesScreen> createState() => _AdminRoommatesScreenState();
}

class _AdminRoommatesScreenState extends ConsumerState<AdminRoommatesScreen> {
  String _searchQuery = '';
  bool? _hasRoomFilter; // null = all, true = has room, false = room hunter
  String? _statusFilter; // null = all, 'open', 'closed'

  final _currencyFormatter = NumberFormat.currency(symbol: '₦', decimalDigits: 0);

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final roommatesAsync = ref.watch(adminRoommatesListProvider);

    final bg = isDark ? CampusColors.backgroundDark : CampusColors.background;
    final textPrimary = isDark ? CampusColors.textPrimaryDark : CampusColors.textPrimary;
    final textSecondary = isDark ? CampusColors.textSecondaryDark : CampusColors.textSecondary;
    final border = isDark ? CampusColors.borderDark : CampusColors.border;

    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
        title: Text(
          'Roommate Requests Moderation',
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
            tooltip: 'Refresh Requests',
            onPressed: () {
              HapticFeedback.lightImpact();
              ref.invalidate(adminRoommatesListProvider);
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
                        hintText: 'Search student name, preferred lodge/area, or bio note...',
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
                          _buildFilterChip('All Types', _hasRoomFilter == null, () {
                            setState(() => _hasRoomFilter = null);
                          }, isDark),
                          const SizedBox(width: 8),
                          _buildFilterChip('Has Room (Host)', _hasRoomFilter == true, () {
                            setState(() => _hasRoomFilter = _hasRoomFilter == true ? null : true);
                          }, isDark),
                          const SizedBox(width: 8),
                          _buildFilterChip('Room Hunter', _hasRoomFilter == false, () {
                            setState(() => _hasRoomFilter = _hasRoomFilter == false ? null : false);
                          }, isDark),
                          const SizedBox(width: 14),
                          Container(width: 1, height: 20, color: border),
                          const SizedBox(width: 14),
                          _buildFilterChip('Status: All', _statusFilter == null, () {
                            setState(() => _statusFilter = null);
                          }, isDark),
                          const SizedBox(width: 8),
                          _buildFilterChip('Status: Open Only', _statusFilter == 'open', () {
                            setState(() => _statusFilter = _statusFilter == 'open' ? null : 'open');
                          }, isDark),
                          const SizedBox(width: 8),
                          _buildFilterChip('Status: Closed', _statusFilter == 'closed', () {
                            setState(() => _statusFilter = _statusFilter == 'closed' ? null : 'closed');
                          }, isDark),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              // Roommates list
              Expanded(
                child: roommatesAsync.when(
                  data: (requests) {
                    final filtered = requests.where((r) {
                      if (_hasRoomFilter != null && r.hasRoom != _hasRoomFilter) return false;
                      if (_statusFilter != null && r.status != _statusFilter) return false;
                      if (_searchQuery.isNotEmpty) {
                        final q = _searchQuery.toLowerCase();
                        final matchesName = r.userName.toLowerCase().contains(q);
                        final matchesLoc = r.preferredLocation.toLowerCase().contains(q);
                        final matchesBio = r.bioNote.toLowerCase().contains(q);
                        final matchesRoomType = r.roomType.toLowerCase().contains(q);
                        if (!matchesName && !matchesLoc && !matchesBio && !matchesRoomType) return false;
                      }
                      return true;
                    }).toList();

                    if (filtered.isEmpty) {
                      return CampusEmptyState(
                        icon: Icons.people_outline_rounded,
                        title: _searchQuery.isEmpty ? 'No Roommate Requests' : 'No Matching Requests',
                        body: _searchQuery.isEmpty
                            ? 'No students have posted roommate requests or room shares yet.'
                            : 'No roommate requests matched "$_searchQuery". Try searching a different location.',
                      );
                    }

                    return ListView.builder(
                      padding: const EdgeInsets.all(16),
                      itemCount: filtered.length,
                      itemBuilder: (context, index) {
                        final req = filtered[index];
                        return _buildRoommateCard(req, isDark, textPrimary, textSecondary, border);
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
                        'Failed to load roommate requests: $e',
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

  Widget _buildRoommateCard(
    RoommateRequest req,
    bool isDark,
    Color textPrimary,
    Color textSecondary,
    Color border,
  ) {
    final isClosed = req.status == 'closed';

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: CampusCard(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                // Tag: Has Room vs Hunter
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                  decoration: BoxDecoration(
                    color: (req.hasRoom ? CampusColors.amber : Colors.teal).withAlpha(25),
                    borderRadius: BorderRadius.circular(CampusRadius.sm),
                    border: Border.all(
                      color: (req.hasRoom ? CampusColors.amber : Colors.teal).withAlpha(60),
                    ),
                  ),
                  child: Text(
                    (req.hasRoom ? 'HAS ROOM TO SHARE' : 'ROOM HUNTER'),
                    style: TextStyle(
                      color: req.hasRoom ? CampusColors.amber : Colors.teal,
                      fontWeight: FontWeight.w900,
                      fontSize: 10,
                      letterSpacing: 0.5,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  'Max Budget: ${_currencyFormatter.format(req.budgetMax)}',
                  style: CampusTextStyles.labelSM(color: CampusColors.amber).copyWith(fontWeight: FontWeight.bold),
                ),
                const Spacer(),
                // Status Badge
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                  decoration: BoxDecoration(
                    color: (isClosed ? CampusColors.error : CampusColors.success).withAlpha(20),
                    borderRadius: BorderRadius.circular(CampusRadius.sm),
                  ),
                  child: Text(
                    req.status.toUpperCase(),
                    style: TextStyle(
                      color: isClosed ? CampusColors.error : CampusColors.success,
                      fontSize: 10,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              req.bioNote.isNotEmpty ? req.bioNote : '${req.roomType} request around ${req.preferredLocation}',
              style: CampusTextStyles.headingSM(color: textPrimary),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                Icon(Icons.location_on_outlined, size: 14, color: textSecondary),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    'Preferred: ${req.preferredLocation} • Move-in: ${req.moveInTimeline}',
                    style: CampusTextStyles.bodySM(color: textSecondary),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Row(
              children: [
                Icon(Icons.person_outline_rounded, size: 14, color: textSecondary),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    'Posted by ${req.userName}${req.faculty != null ? " • ${req.faculty} (${req.level ?? ""})" : ""}',
                    style: CampusTextStyles.labelSM(color: textSecondary),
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
                    onPressed: () => context.push('/roommate/${req.id}', extra: req),
                    icon: const Icon(Icons.visibility_outlined, size: 16),
                    label: const Text('View Post', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                    style: OutlinedButton.styleFrom(
                      side: BorderSide(color: border),
                      foregroundColor: textPrimary,
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(CampusRadius.md)),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton(
                  icon: Icon(
                    isClosed ? Icons.lock_open_rounded : Icons.lock_outline_rounded,
                    color: isClosed ? CampusColors.success : Colors.orange,
                    size: 20,
                  ),
                  tooltip: isClosed ? 'Reopen Post' : 'Close Post',
                  onPressed: () async {
                    HapticFeedback.lightImpact();
                    await ref
                        .read(adminRoommatesControllerProvider.notifier)
                        .toggleRequestStatus(req.id, req.status);
                  },
                ),
                IconButton(
                  icon: const Icon(Icons.delete_outline_rounded, color: CampusColors.error, size: 20),
                  tooltip: 'Delete Post',
                  onPressed: () => _confirmDelete(req),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  void _confirmDelete(RoommateRequest req) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Delete Roommate Request?', style: GoogleFonts.instrumentSerif(fontSize: 22, fontWeight: FontWeight.bold)),
        content: Text('Are you sure you want to delete this roommate request by "${req.userName}"? Other students will no longer see this post.'),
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
                  .read(adminRoommatesControllerProvider.notifier)
                  .deleteRequest(req.id);
              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                  backgroundColor: success ? CampusColors.success : CampusColors.error,
                  content: Text(
                    success ? 'Request deleted successfully.' : 'Failed to delete request.',
                  ),
                ));
              }
            },
            child: const Text('Delete Post'),
          ),
        ],
      ),
    );
  }
}
