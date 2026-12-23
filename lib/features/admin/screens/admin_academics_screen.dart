import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:plaza/core/theme/campus_colors.dart';
import 'package:plaza/core/theme/campus_typography.dart';
import 'package:plaza/core/theme/campus_spacing.dart';
import 'package:plaza/shared/widgets/campus_card.dart';
import 'package:plaza/shared/widgets/campus_empty_state.dart';
import '../providers/admin_academics_provider.dart';
import '../../academics/models/academic_material.dart';
import '../../academics/screens/check_paper_screen.dart';
import '../../academics/utils/exam_text.dart';

class AdminAcademicsScreen extends ConsumerStatefulWidget {
  const AdminAcademicsScreen({super.key});

  @override
  ConsumerState<AdminAcademicsScreen> createState() => _AdminAcademicsScreenState();
}

class _AdminAcademicsScreenState extends ConsumerState<AdminAcademicsScreen> {
  String _searchQuery = '';
  StudyMaterialType? _selectedType;
  int _verificationFilter = 0; // 0: All, 1: Pending Moderation, 2: Verified Archive

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final materialsAsync = ref.watch(adminAcademicsListProvider);

    final bg = isDark ? CampusColors.backgroundDark : CampusColors.background;
    final textPrimary = isDark ? CampusColors.textPrimaryDark : CampusColors.textPrimary;
    final textSecondary = isDark ? CampusColors.textSecondaryDark : CampusColors.textSecondary;
    final border = isDark ? CampusColors.borderDark : CampusColors.border;

    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
        title: Text(
          'Academic Materials Moderation',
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
          ElevatedButton.icon(
            onPressed: () {
              HapticFeedback.lightImpact();
              context.push('/admin/academics/ingest');
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: CampusColors.amber,
              foregroundColor: CampusColors.onAmber,
              elevation: 0,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(CampusRadius.md)),
            ),
            icon: const Icon(Icons.auto_awesome_rounded, size: 16),
            label: const Text(
              '⚡ AI Bulk Ingest',
              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
            ),
          ),
          const SizedBox(width: 8),
          IconButton(
            icon: Icon(Icons.refresh_rounded, color: textPrimary),
            tooltip: 'Refresh Materials',
            onPressed: () {
              HapticFeedback.lightImpact();
              ref.invalidate(adminAcademicsListProvider);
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
                        hintText: 'Search course code (e.g. GST 111, CSC 201), title, or department...',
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
                    // Moderation Status Filter Pills
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          _buildFilterChip('All Status', _verificationFilter == 0, () {
                            setState(() => _verificationFilter = 0);
                          }, isDark),
                          const SizedBox(width: 8),
                          _buildFilterChip('⏳ Pending Review', _verificationFilter == 1, () {
                            setState(() => _verificationFilter = 1);
                          }, isDark),
                          const SizedBox(width: 8),
                          _buildFilterChip('✅ Verified Archive', _verificationFilter == 2, () {
                            setState(() => _verificationFilter = 2);
                          }, isDark),
                        ],
                      ),
                    ),
                    const SizedBox(height: 8),
                    // Material Type Filter Pills
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          _buildFilterChip('All Types', _selectedType == null, () {
                            setState(() => _selectedType = null);
                          }, isDark),
                          const SizedBox(width: 8),
                          ...StudyMaterialType.values.map((type) {
                            final isSelected = _selectedType == type;
                            return Padding(
                              padding: const EdgeInsets.only(right: 8),
                              child: _buildFilterChip(type.displayName, isSelected, () {
                                setState(() => _selectedType = isSelected ? null : type);
                              }, isDark),
                            );
                          }),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              // Materials list
              Expanded(
                child: materialsAsync.when(
                  data: (materials) {
                    final filtered = materials.where((m) {
                      if (_verificationFilter == 1 && m.isVerified) return false;
                      if (_verificationFilter == 2 && !m.isVerified) return false;
                      if (_selectedType != null && m.materialType != _selectedType) return false;
                      if (_searchQuery.isNotEmpty) {
                        final q = _searchQuery.toLowerCase();
                        final matchesCode = m.courseCode.toLowerCase().contains(q);
                        final matchesTitle = m.courseTitle.toLowerCase().contains(q);
                        final matchesDept = m.department.toLowerCase().contains(q);
                        final matchesFaculty = m.faculty.toLowerCase().contains(q);
                        final matchesUploader = m.uploaderName.toLowerCase().contains(q);
                        if (!matchesCode && !matchesTitle && !matchesDept && !matchesFaculty && !matchesUploader) {
                          return false;
                        }
                      }
                      return true;
                    }).toList();

                    if (filtered.isEmpty) {
                      return CampusEmptyState(
                        icon: Icons.menu_book_rounded,
                        title: _searchQuery.isEmpty ? 'No Academic Materials' : 'No Matching Materials',
                        body: _searchQuery.isEmpty
                            ? 'No past questions, lecture handouts, or revision summaries have been submitted yet.'
                            : 'No materials matched "$_searchQuery". Try searching a different course code.',
                      );
                    }

                    return ListView.builder(
                      padding: const EdgeInsets.all(16),
                      itemCount: filtered.length,
                      itemBuilder: (context, index) {
                        final mat = filtered[index];
                        return _buildMaterialCard(mat, isDark, textPrimary, textSecondary, border);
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
                        'Failed to load materials: $e',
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

  Widget _buildMaterialCard(
    AcademicMaterial mat,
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
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                // Course Code Badge
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: CampusColors.amber.withAlpha(25),
                    borderRadius: BorderRadius.circular(CampusRadius.sm),
                    border: Border.all(color: CampusColors.amber.withAlpha(60)),
                  ),
                  child: Text(
                    mat.courseCode,
                    style: const TextStyle(
                      color: CampusColors.amber,
                      fontWeight: FontWeight.w900,
                      fontSize: 12,
                      letterSpacing: 0.5,
                    ),
                  ),
                ),
                // Material Type Badge
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: Colors.blue.withAlpha(20),
                    borderRadius: BorderRadius.circular(CampusRadius.sm),
                  ),
                  child: Text(
                    mat.materialType.displayName,
                    style: const TextStyle(
                      color: Colors.blue,
                      fontWeight: FontWeight.w700,
                      fontSize: 11,
                    ),
                  ),
                ),
                if (mat.isVerified)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: CampusColors.success.withAlpha(20),
                      borderRadius: BorderRadius.circular(CampusRadius.sm),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.verified_rounded, size: 12, color: CampusColors.success),
                        SizedBox(width: 4),
                        Text(
                          'Verified',
                          style: TextStyle(color: CampusColors.success, fontWeight: FontWeight.w800, fontSize: 11),
                        ),
                      ],
                    ),
                  )
                else
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: CampusColors.amber.withAlpha(25),
                      borderRadius: BorderRadius.circular(CampusRadius.sm),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.hourglass_empty_rounded, size: 12, color: CampusColors.amber),
                        SizedBox(width: 4),
                        Text(
                          'Pending Review',
                          style: TextStyle(color: CampusColors.amber, fontWeight: FontWeight.w800, fontSize: 11),
                        ),
                      ],
                    ),
                  ),
                // Format & Size
                Text(
                  '${mat.fileFormat} • ${mat.fileSize}',
                  style: CampusTextStyles.labelSM(color: textSecondary),
                ),
                    ],
                  ),
                ),
                // Delete button
                IconButton(
                  icon: const Icon(Icons.delete_outline_rounded, color: CampusColors.error, size: 20),
                  tooltip: 'Delete Material',
                  onPressed: () => _confirmDelete(mat),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              mat.courseTitle,
              style: CampusTextStyles.headingSM(color: textPrimary),
            ),
            const SizedBox(height: 4),
            Text(
              '${mat.faculty} • ${mat.department} (${mat.level}) • Session: ${mat.sessionYear}',
              style: CampusTextStyles.bodySM(color: textSecondary),
            ),
            const SizedBox(height: 4),
            Row(
              children: [
                Icon(Icons.person_outline_rounded, size: 14, color: textSecondary),
                const SizedBox(width: 4),
                Text(
                  'Uploaded by ${mat.uploaderName} (${mat.uploaderRole})',
                  style: CampusTextStyles.labelSM(color: textSecondary),
                ),
                const Spacer(),
                Icon(Icons.download_rounded, size: 14, color: textSecondary),
                const SizedBox(width: 2),
                Text('${mat.downloadCount} dl', style: CampusTextStyles.labelSM(color: textSecondary)),
                const SizedBox(width: 10),
                Icon(Icons.thumb_up_alt_outlined, size: 14, color: textSecondary),
                const SizedBox(width: 2),
                Text('${mat.upvoteCount}', style: CampusTextStyles.labelSM(color: textSecondary)),
              ],
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => context.push('/material/${mat.id}', extra: mat),
                    icon: const Icon(Icons.visibility_outlined, size: 16),
                    label: const Text('Inspect Material', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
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
                    onPressed: _approving != null ? null : () async {
                      HapticFeedback.lightImpact();
                      if (!mat.isVerified) {
                        if (!await _fineIfAlreadyThere(mat)) return;
                        if (_hasTypedPaper(mat)) return _checkAndApprove(mat);
                      }
                      final success = await ref
                          .read(adminAcademicsControllerProvider.notifier)
                          .toggleVerifyMaterial(mat.id, mat.isVerified);
                      if (mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                          backgroundColor: success ? CampusColors.success : CampusColors.error,
                          content: Text(
                            success
                                ? (mat.isVerified
                                    ? 'Hidden from students until an admin approves it again.'
                                    : 'Approved. Students can see it now.')
                                : 'Failed to update material verification status.',
                          ),
                        ));
                      }
                    },
                    icon: Icon(mat.isVerified ? Icons.undo_rounded : Icons.verified_rounded, size: 16),
                    label: Text(
                      mat.isVerified
                          ? 'Hide from students'
                          : _approving == mat.id
                              ? 'Working...'
                              : _hasTypedPaper(mat)
                                  ? 'Check and approve'
                                  : 'Approve',
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: mat.isVerified ? (isDark ? Colors.white12 : Colors.black12) : CampusColors.amber,
                      foregroundColor: mat.isVerified ? textPrimary : CampusColors.onAmber,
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

  String? _approving; // the paper being opened or made

  bool _hasTypedPaper(AcademicMaterial m) => '${m.paper?['text'] ?? ''}'.trim().isNotEmpty && (m.paper?['photos'] as List? ?? const []).isNotEmpty;

  void _say(String text, {bool bad = false}) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text), backgroundColor: bad ? CampusColors.error : CampusColors.success));

  Future<bool> _fineIfAlreadyThere(AcademicMaterial mat) async {
    try {
      if (await ref.read(adminAcademicsControllerProvider.notifier).othersLike(mat) == 0) return true;
    } catch (_) {
      if (mounted) _say("Couldn't check for copies. Try again.", bad: true);
      return false;
    }
    if (!mounted) return false;
    return await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('Already in the library'),
            content: Text('Students can already see a paper for ${mat.courseCode}, ${mat.sessionYear}. Approve this one too?'),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
              FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Continue')),
            ],
          ),
        ) ??
        false;
  }

  Future<void> _checkAndApprove(AcademicMaterial mat) async {
    final papers = ref.read(adminAcademicsControllerProvider.notifier);
    setState(() => _approving = mat.id);
    try {
      final photos = await papers.originalPhotos(mat);
      if (!mounted) return;
      final checked = await CheckPaperScreen.open(
        context,
        photos: photos,
        text: '${mat.paper!['text']}',
        drawings: PaperDrawing.list(mat.paper!['drawings']),
        doneLabel: 'Approve',
        blurry: (mat.paper!['blurry'] as List? ?? const []).isNotEmpty,
      );
      if (checked == null || !mounted) return;
      await papers.approveTyped(mat, photos, checked.text, checked.drawings);
      if (mounted) _say('Approved. Students can see the clean paper now.');
    } catch (e) {
      if (mounted) _say("That didn't work, so students still can't see it. $e", bad: true);
    } finally {
      if (mounted) setState(() => _approving = null);
    }
  }

  void _confirmDelete(AcademicMaterial mat) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(mat.isVerified ? 'Delete Academic Material?' : 'Refuse and delete this paper?', style: GoogleFonts.instrumentSerif(fontSize: 22, fontWeight: FontWeight.bold)),
        content: Text('Are you sure you want to delete "${mat.courseCode}: ${mat.courseTitle}"? ${mat.isVerified ? 'Students will no longer be able to download it.' : 'Students never see it.'} Its original photos are deleted too.'),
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
                  .read(adminAcademicsControllerProvider.notifier)
                  .deleteMaterial(mat);
              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                  backgroundColor: success ? CampusColors.success : CampusColors.error,
                  content: Text(
                    success ? 'Material deleted successfully.' : 'Failed to delete material.',
                  ),
                ));
              }
            },
            child: const Text('Delete Material'),
          ),
        ],
      ),
    );
  }
}
