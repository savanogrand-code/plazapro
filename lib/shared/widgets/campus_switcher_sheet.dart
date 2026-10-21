import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../core/models/campus_model.dart';
import '../../core/providers/campus_provider.dart';
import '../../core/repositories/campus_repository.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../features/auth/providers/auth_provider.dart';

class CampusSwitcherSheet extends ConsumerStatefulWidget {
  const CampusSwitcherSheet({super.key});

  static Future<void> show(BuildContext context) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => const CampusSwitcherSheet(),
    );
  }

  @override
  ConsumerState<CampusSwitcherSheet> createState() => _CampusSwitcherSheetState();
}

class _CampusSwitcherSheetState extends ConsumerState<CampusSwitcherSheet> {
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _showRequestCampusDialog(BuildContext context) {
    final nameController = TextEditingController();
    final stateController = TextEditingController();
    final notesController = TextEditingController();
    bool isSubmitting = false;

    showDialog(
      context: context,
      builder: (dialogCtx) => StatefulBuilder(
        builder: (context, setDialogState) {
          final plaza = context.plaza;
          return AlertDialog(
            backgroundColor: plaza.surfaceColor,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
            title: Text(
              'Request Your Campus 🎓',
              style: GoogleFonts.plusJakartaSans(fontWeight: FontWeight.bold, fontSize: 18),
            ),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Don\'t see your university? Let us know so our campus team can verify hostel zones and launch Plaza for your students.',
                    style: TextStyle(fontSize: 13, color: plaza.textSecondary),
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: nameController,
                    decoration: InputDecoration(
                      labelText: 'University Name (e.g. LASU, UniPort)',
                      labelStyle: TextStyle(fontSize: 13, color: plaza.textSecondary),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: stateController,
                    decoration: InputDecoration(
                      labelText: 'State (e.g. Lagos, Rivers)',
                      labelStyle: TextStyle(fontSize: 13, color: plaza.textSecondary),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: notesController,
                    maxLines: 2,
                    decoration: InputDecoration(
                      labelText: 'Any student reps or hostel notes? (Optional)',
                      labelStyle: TextStyle(fontSize: 13, color: plaza.textSecondary),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogCtx),
                child: Text('Cancel', style: TextStyle(color: plaza.textSecondary)),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: plaza.accent,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                onPressed: isSubmitting
                    ? null
                    : () async {
                        final campusName = nameController.text.trim();
                        if (campusName.isEmpty) return;

                        setDialogState(() => isSubmitting = true);
                        final userId = ref.read(authUserProvider).value?.id;
                        final email = ref.read(authUserProvider).value?.email;

                        await ref.read(campusRepositoryProvider).submitCampusRequest(
                              campusName: campusName,
                              state: stateController.text.trim(),
                              studentEmail: email,
                              notes: notesController.text.trim(),
                              userId: userId,
                            );

                        if (dialogCtx.mounted) {
                          Navigator.pop(dialogCtx);
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text('Request for $campusName submitted! We will notify you.'),
                              backgroundColor: plaza.accent,
                            ),
                          );
                        }
                      },
                child: isSubmitting
                    ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                    : const Text('Submit Request'),
              ),
            ],
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final plaza = context.plaza;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final activeCampus = ref.watch(activeCampusProvider);
    final campusesAsync = ref.watch(campusesListProvider);

    return Container(
      height: MediaQuery.of(context).size.height * 0.75,
      decoration: BoxDecoration(
        color: plaza.surfaceColor,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.15),
            blurRadius: 20,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: Column(
        children: [
          const SizedBox(height: 12),
          // Drag handle
          Center(
            child: Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: isDark ? Colors.white24 : Colors.black12,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          const SizedBox(height: 16),
          // Title
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: plaza.accent.withValues(alpha: 0.1),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(Icons.school_rounded, color: plaza.accent, size: 22),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Select Active Campus',
                        style: GoogleFonts.plusJakartaSans(
                          fontWeight: FontWeight.bold,
                          fontSize: 18,
                          color: isDark ? Colors.white : AppColors.darkSurface,
                        ),
                      ),
                      Text(
                        'Browsing listings & academic materials for ${activeCampus.shortName}',
                        style: TextStyle(
                          fontSize: 12,
                          color: plaza.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          // Search bar
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: TextField(
              controller: _searchController,
              onChanged: (val) => setState(() => _searchQuery = val.trim().toLowerCase()),
              decoration: InputDecoration(
                hintText: 'Search university or state...',
                hintStyle: TextStyle(fontSize: 14, color: plaza.textSecondary),
                prefixIcon: Icon(Icons.search_rounded, size: 20, color: plaza.textSecondary),
                filled: true,
                fillColor: isDark ? Colors.white.withValues(alpha: 0.05) : Colors.black.withValues(alpha: 0.04),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: BorderSide.none,
                ),
                contentPadding: const EdgeInsets.symmetric(vertical: 12),
              ),
            ),
          ),
          const SizedBox(height: 12),
          // Campuses list
          Expanded(
            child: campusesAsync.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (err, stack) => _buildCampusListView(CampusModel.defaultCampuses, activeCampus),
              data: (campuses) {
                final filtered = campuses.where((c) {
                  if (_searchQuery.isEmpty) return true;
                  return c.name.toLowerCase().contains(_searchQuery) ||
                      c.shortName.toLowerCase().contains(_searchQuery) ||
                      c.city.toLowerCase().contains(_searchQuery) ||
                      c.state.toLowerCase().contains(_searchQuery);
                }).toList();
                return _buildCampusListView(filtered, activeCampus);
              },
            ),
          ),
          // Footer: Request My Campus
          Container(
            padding: EdgeInsets.fromLTRB(20, 12, 20, MediaQuery.of(context).padding.bottom + 12),
            decoration: BoxDecoration(
              color: isDark ? Colors.white.withValues(alpha: 0.02) : Colors.black.withValues(alpha: 0.02),
              border: Border(top: BorderSide(color: isDark ? Colors.white12 : Colors.black12)),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'Studying at another school?',
                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: plaza.textSecondary),
                      ),
                      Text(
                        'Request Plaza launch on your campus',
                        style: TextStyle(fontSize: 11, color: plaza.textSecondary.withValues(alpha: 0.8)),
                      ),
                    ],
                  ),
                ),
                OutlinedButton.icon(
                  onPressed: () => _showRequestCampusDialog(context),
                  icon: const Icon(Icons.add_location_alt_outlined, size: 16),
                  label: const Text('Request Campus', style: TextStyle(fontSize: 12)),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: plaza.accent,
                    side: BorderSide(color: plaza.accent.withValues(alpha: 0.5)),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCampusListView(List<CampusModel> campuses, CampusModel activeCampus) {
    if (campuses.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.location_off_outlined, size: 40, color: Colors.grey),
              const SizedBox(height: 12),
              const Text('No university matching your search', style: TextStyle(fontWeight: FontWeight.bold)),
              const SizedBox(height: 6),
              const Text('You can request your university below.', style: TextStyle(fontSize: 12, color: Colors.grey)),
            ],
          ),
        ),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
      itemCount: campuses.length,
      separatorBuilder: (context, index) => const Divider(height: 1, indent: 56),
      itemBuilder: (context, index) {
        final campus = campuses[index];
        final isSelected = campus.id == activeCampus.id;
        final isDark = Theme.of(context).brightness == Brightness.dark;
        final plaza = context.plaza;

        return ListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          leading: Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: isSelected
                  ? plaza.accent.withValues(alpha: 0.15)
                  : (isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.05)),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Center(
              child: Text(
                campus.shortName.length > 4 ? campus.shortName.substring(0, 4) : campus.shortName,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w900,
                  color: isSelected ? plaza.accent : (isDark ? Colors.white70 : Colors.black87),
                ),
              ),
            ),
          ),
          title: Text(
            campus.name,
            style: TextStyle(
              fontSize: 14,
              fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
              color: isDark ? Colors.white : AppColors.darkSurface,
            ),
          ),
          subtitle: Text(
            '${campus.city}, ${campus.state}',
            style: TextStyle(
              fontSize: 12,
              color: isSelected ? plaza.accent : Colors.grey,
            ),
          ),
          trailing: isSelected
              ? Icon(Icons.check_circle_rounded, color: plaza.accent, size: 22)
              : null,
          onTap: () {
            HapticFeedback.lightImpact();
            ref.read(activeCampusProvider.notifier).setCampus(campus);
            Navigator.pop(context);
          },
        );
      },
    );
  }
}
