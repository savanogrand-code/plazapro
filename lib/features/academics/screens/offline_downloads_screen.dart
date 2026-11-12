import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:plaza/core/services/document_cache_service.dart';
import 'package:plaza/core/theme/campus_colors.dart';
import 'package:plaza/core/theme/campus_spacing.dart';
import 'package:plaza/core/theme/campus_typography.dart';
import 'package:plaza/features/academics/models/academic_material.dart';
import 'package:plaza/shared/widgets/campus_card.dart';
import 'package:plaza/shared/widgets/campus_empty_state.dart';

class OfflineDownloadsScreen extends ConsumerStatefulWidget {
  const OfflineDownloadsScreen({super.key});

  @override
  ConsumerState<OfflineDownloadsScreen> createState() => _OfflineDownloadsScreenState();
}

class _OfflineDownloadsScreenState extends ConsumerState<OfflineDownloadsScreen> {
  List<AcademicMaterial> _cachedMaterials = [];
  bool _isLoading = true;
  int _totalCacheSizeBytes = 0;
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    _loadCachedDocuments();
  }

  Future<void> _loadCachedDocuments() async {
    setState(() => _isLoading = true);
    try {
      final indexList = await DocumentCacheService.getCachedMaterialsIndex();
      final totalBytes = await DocumentCacheService.getTotalDocumentCacheSizeBytes();

      final materials = indexList
          .map((json) => AcademicMaterial.fromJson(json))
          .toList();

      if (mounted) {
        setState(() {
          _cachedMaterials = materials;
          _totalCacheSizeBytes = totalBytes;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _removeDocument(AcademicMaterial material) async {
    HapticFeedback.lightImpact();
    final success = await DocumentCacheService.removeCachedDocument(material.id);
    if (success && mounted) {
      setState(() {
        _cachedMaterials.removeWhere((m) => m.id == material.id);
      });
      final totalBytes = await DocumentCacheService.getTotalDocumentCacheSizeBytes();
      if (mounted) {
        setState(() => _totalCacheSizeBytes = totalBytes);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('${material.courseCode} removed from offline storage.'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  Future<void> _confirmClearAll() async {
    HapticFeedback.mediumImpact();
    final shouldClear = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Clear All Offline Downloads?', style: GoogleFonts.instrumentSerif(fontSize: 22, fontWeight: FontWeight.bold)),
        content: const Text(
          'This will remove all downloaded past questions and handouts from your device storage. You will need internet to download them again.',
          style: TextStyle(height: 1.4),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: CampusColors.error,
              foregroundColor: Colors.white,
            ),
            child: const Text('Clear All'),
          ),
        ],
      ),
    );

    if (shouldClear == true) {
      await DocumentCacheService.clearAllCachedDocuments();
      if (mounted) {
        setState(() {
          _cachedMaterials.clear();
          _totalCacheSizeBytes = 0;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('All offline study materials cleared from device storage.'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = isDark ? CampusColors.backgroundDark : CampusColors.background;
    final textPrimary = isDark ? CampusColors.textPrimaryDark : CampusColors.textPrimary;
    final textSecondary = isDark ? CampusColors.textSecondaryDark : CampusColors.textSecondary;
    final border = isDark ? CampusColors.borderDark : CampusColors.border;

    final filtered = _cachedMaterials.where((m) {
      if (_searchQuery.isEmpty) return true;
      final q = _searchQuery.toLowerCase();
      return m.courseCode.toLowerCase().contains(q) ||
          m.courseTitle.toLowerCase().contains(q) ||
          m.department.toLowerCase().contains(q);
    }).toList();

    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
        backgroundColor: bg,
        elevation: 0,
        scrolledUnderElevation: 0,
        leading: IconButton(
          icon: Icon(Icons.arrow_back_ios_new_rounded, size: 18, color: textPrimary),
          onPressed: () {
            if (Navigator.canPop(context)) {
              Navigator.pop(context);
            } else {
              context.go('/academics');
            }
          },
        ),
        title: Text(
          'Offline Study Vault',
          style: CampusTextStyles.displayMD(color: textPrimary),
        ),
        actions: [
          if (_cachedMaterials.isNotEmpty)
            IconButton(
              icon: const Icon(Icons.delete_sweep_outlined, color: CampusColors.error),
              tooltip: 'Clear All Downloads',
              onPressed: _confirmClearAll,
            ),
          const SizedBox(width: CampusSpacing.xs),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator(color: CampusColors.amber, strokeWidth: 2))
          : Column(
              children: [
                // Storage Usage Header
                Padding(
                  padding: const EdgeInsets.fromLTRB(CampusSpacing.lg, CampusSpacing.xs, CampusSpacing.lg, CampusSpacing.sm),
                  child: Container(
                    padding: const EdgeInsets.all(CampusSpacing.md),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [Color(0xFF0F2027), Color(0xFF203A43), Color(0xFF2C5364)],
                      ),
                      borderRadius: BorderRadius.circular(CampusRadius.lg),
                    ),
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.12),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(Icons.offline_pin_rounded, color: Colors.greenAccent, size: 24),
                        ),
                        const SizedBox(width: CampusSpacing.md),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${_cachedMaterials.length} Documents Saved Offline',
                                style: CampusTextStyles.labelLG(color: Colors.white),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '${DocumentCacheService.formatBytes(_totalCacheSizeBytes)} device storage • Read anytime with zero mobile data',
                                style: CampusTextStyles.labelSM(color: Colors.white70),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                // Search Bar (when materials exist)
                if (_cachedMaterials.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(CampusSpacing.lg, CampusSpacing.xs, CampusSpacing.lg, CampusSpacing.sm),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: CampusSpacing.md),
                      decoration: BoxDecoration(
                        color: isDark ? CampusColors.surfaceDark : CampusColors.surface,
                        borderRadius: BorderRadius.circular(CampusRadius.lg),
                        border: Border.all(color: border),
                      ),
                      child: Row(
                        children: [
                          Icon(Icons.search_rounded, size: 20, color: textSecondary),
                          const SizedBox(width: CampusSpacing.sm),
                          Expanded(
                            child: TextField(
                              onChanged: (val) => setState(() => _searchQuery = val.trim()),
                              style: CampusTextStyles.bodyMD(color: textPrimary),
                              decoration: InputDecoration(
                                hintText: 'Search saved offline courses...',
                                hintStyle: CampusTextStyles.bodyMD(color: textSecondary),
                                border: InputBorder.none,
                                isDense: true,
                                contentPadding: const EdgeInsets.symmetric(vertical: CampusSpacing.md),
                              ),
                            ),
                          ),
                          if (_searchQuery.isNotEmpty)
                            GestureDetector(
                              onTap: () => setState(() => _searchQuery = ''),
                              child: Icon(Icons.close_rounded, size: 18, color: textSecondary),
                            ),
                        ],
                      ),
                    ),
                  ),

                // Cached Documents List
                Expanded(
                  child: _cachedMaterials.isEmpty
                      ? Center(
                          child: CampusEmptyState(
                            icon: Icons.cloud_download_outlined,
                            title: 'No Offline Materials Saved',
                            body: 'Download past examination questions and course handouts while connected so you can study anytime with zero data.',
                            ctaLabel: 'Browse Past Questions',
                            onCta: () => context.go('/academics'),
                          ),
                        )
                      : filtered.isEmpty
                          ? Center(
                              child: CampusEmptyState(
                                icon: Icons.search_off_rounded,
                                title: 'No Saved Document Found',
                                body: 'No offline document matched "$_searchQuery".',
                              ),
                            )
                          : ListView.builder(
                              padding: const EdgeInsets.fromLTRB(CampusSpacing.lg, CampusSpacing.xs, CampusSpacing.lg, CampusSpacing.xl),
                              itemCount: filtered.length,
                              itemBuilder: (context, index) {
                                final mat = filtered[index];
                                return _buildOfflineCard(mat, isDark, textPrimary, textSecondary, border);
                              },
                            ),
                ),
              ],
            ),
    );
  }

  Widget _buildOfflineCard(
    AcademicMaterial mat,
    bool isDark,
    Color textPrimary,
    Color textSecondary,
    Color border,
  ) {
    return Padding(
      padding: const EdgeInsets.only(bottom: CampusSpacing.sm),
      child: CampusCard(
        padding: const EdgeInsets.all(CampusSpacing.md),
        child: InkWell(
          onTap: () {
            HapticFeedback.lightImpact();
            context.push('/material-reader/${mat.id}', extra: mat);
          },
          child: Row(
            children: [
              // PDF Format Icon
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: Colors.red.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                alignment: Alignment.center,
                child: const Text(
                  'PDF',
                  style: TextStyle(fontWeight: FontWeight.w900, fontSize: 12, color: Colors.red),
                ),
              ),
              const SizedBox(width: CampusSpacing.md),

              // Course Details
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: CampusColors.amber.withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            mat.courseCode,
                            style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 12, color: CampusColors.amber),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                          decoration: BoxDecoration(
                            color: Colors.green.withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.offline_pin_rounded, size: 10, color: Colors.green),
                              SizedBox(width: 2),
                              Text('OFFLINE', style: TextStyle(fontSize: 8, fontWeight: FontWeight.w800, color: Colors.green)),
                            ],
                          ),
                        ),
                        const Spacer(),
                        Text(
                          mat.fileSize,
                          style: CampusTextStyles.labelSM(color: textSecondary),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      mat.courseTitle,
                      style: CampusTextStyles.headingSM(color: textPrimary),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${mat.department} • ${mat.sessionYear}',
                      style: CampusTextStyles.bodySM(color: textSecondary),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: CampusSpacing.sm),

              // Delete from offline action
              IconButton(
                icon: Icon(Icons.delete_outline_rounded, color: textSecondary, size: 20),
                tooltip: 'Remove from Offline',
                onPressed: () => _removeDocument(mat),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
