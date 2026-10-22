import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:plaza/core/theme/app_theme.dart';
import 'package:plaza/core/theme/app_spacing.dart';
import 'package:plaza/features/auth/providers/auth_provider.dart';
import 'package:plaza/shared/widgets/universal_share_sheet.dart';
import 'package:plaza/shared/widgets/guest_prompt_sheet.dart';
import '../../../core/constants/app_constants.dart';
import '../models/academic_material.dart';
import '../providers/academic_provider.dart';
import '../repositories/academic_repository.dart';

class MaterialDetailScreen extends ConsumerStatefulWidget {
  final AcademicMaterial material;

  const MaterialDetailScreen({super.key, required this.material});

  @override
  ConsumerState<MaterialDetailScreen> createState() => _MaterialDetailScreenState();
}

class _MaterialDetailScreenState extends ConsumerState<MaterialDetailScreen> {
  bool _hasUpvoted = false;
  bool _isDownloading = false;

  Future<void> _handleUpvote() async {
    final user = ref.read(authUserProvider).value;
    if (user == null) {
      GuestPromptSheet.show(
        context,
        actionTitle: 'Sign in to Upvote Material',
        message: 'Create a free Plaza account to bookmark past questions and vote helpful study materials for your faculty.',
      );
      return;
    }

    if (_hasUpvoted) return;
    setState(() => _hasUpvoted = true);
    HapticFeedback.lightImpact();
    await ref.read(upvoteMaterialControllerProvider.notifier).upvote(widget.material.id);
  }

  Future<void> _handleDownload() async {
    setState(() => _isDownloading = true);
    HapticFeedback.mediumImpact();
    await ref.read(academicRepositoryProvider).incrementDownload(widget.material.id);
    ref.invalidate(academicMaterialsFeedProvider);

    await Future.delayed(const Duration(milliseconds: 600));
    if (mounted) {
      setState(() => _isDownloading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('✅ ${widget.material.courseCode} ${widget.material.materialType.displayName} opened!'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final plaza = context.plaza;
    final isDark = theme.brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: plaza.bg,
      appBar: AppBar(
        backgroundColor: plaza.bg,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
          onPressed: () => context.pop(),
        ),
        title: Text(
          widget.material.courseCode,
          style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 18),
        ),
        actions: [
          IconButton(
            icon: Icon(
              ref.watch(savedAcademicMaterialsProvider.notifier).isBookmarked(widget.material.id)
                  ? Icons.bookmark_rounded
                  : Icons.bookmark_border_rounded,
              color: ref.watch(savedAcademicMaterialsProvider.notifier).isBookmarked(widget.material.id)
                  ? plaza.accent
                  : null,
            ),
            tooltip: 'Save to Study Bookmarks',
            onPressed: () {
              final user = ref.read(authUserProvider).value;
              if (user == null) {
                GuestPromptSheet.show(
                  context,
                  actionTitle: 'Sign in to Bookmark Material',
                  message: 'Sign in to save this past question or handout to your personal academic vault.',
                );
                return;
              }
              HapticFeedback.lightImpact();
              final isBookmarked = ref
                  .read(savedAcademicMaterialsProvider.notifier)
                  .isBookmarked(widget.material.id);
              ref
                  .read(savedAcademicMaterialsProvider.notifier)
                  .toggleBookmark(widget.material.id);
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(isBookmarked
                      ? 'Removed from Study Bookmarks'
                      : 'Saved to Study Bookmarks! 🔖'),
                  behavior: SnackBarBehavior.floating,
                  duration: const Duration(seconds: 1),
                ),
              );
            },
          ),
          IconButton(
            icon: const Icon(Icons.share_outlined),
            tooltip: 'Share Course Material',
            onPressed: () {
              HapticFeedback.lightImpact();
              UniversalShareSheet.show(
                context,
                title: '${widget.material.courseCode}: ${widget.material.courseTitle}',
                subtitle: '${widget.material.materialType.displayName} • ${widget.material.department}',
                categoryLabel: 'Academic Material',
                categoryColor: Colors.indigo,
                deepLink: '${AppConstants.webAppUrl}/academics/${widget.material.id}',
                shareText: 'Study ${widget.material.courseCode} (${widget.material.courseTitle}) on Plaza Academic Vault: ${AppConstants.webAppUrl}/academics/${widget.material.id}',
              );
            },
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.lg),
        children: [
          // ── Hero Document Card ──
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: isDark ? Colors.white.withValues(alpha: 0.04) : Colors.white,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(
                color: isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.06),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.red.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: const Icon(Icons.picture_as_pdf_rounded, color: Colors.red, size: 32),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: plaza.accent.withValues(alpha: 0.15),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              widget.material.materialType.displayName,
                              style: TextStyle(
                                color: plaza.accent,
                                fontWeight: FontWeight.w900,
                                fontSize: 11,
                              ),
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            widget.material.courseCode,
                            style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 20),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Text(
                  widget.material.courseTitle,
                  style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16, height: 1.3),
                ),
                const SizedBox(height: 16),

                // Metrics Row (Size, Downloads, Upvotes)
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: isDark ? Colors.white.withValues(alpha: 0.04) : Colors.black.withValues(alpha: 0.03),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: [
                      _buildMetric(Icons.storage_rounded, widget.material.fileSize, 'File Size'),
                      _buildMetric(Icons.download_rounded, '${widget.material.downloadCount}', 'Downloads'),
                      _buildMetric(Icons.thumb_up_alt_rounded, '${widget.material.upvoteCount + (_hasUpvoted ? 1 : 0)}', 'Helpful'),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.xl),

          // ── Course & Department Details ──
          Text(
            'Academic Classification',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: plaza.accent),
          ),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: isDark ? Colors.white.withValues(alpha: 0.04) : Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.06),
              ),
            ),
            child: Column(
              children: [
                _buildInfoRow(Icons.school_outlined, 'Faculty', widget.material.faculty),
                const Divider(height: 20),
                _buildInfoRow(Icons.menu_book_rounded, 'Department', widget.material.department),
                const Divider(height: 20),
                _buildInfoRow(Icons.stairs_rounded, 'Academic Level', widget.material.level),
                const Divider(height: 20),
                _buildInfoRow(Icons.calendar_today_rounded, 'Session / Exam Year', widget.material.sessionYear),
                const Divider(height: 20),
                _buildInfoRow(Icons.person_pin_rounded, 'Verified Uploader', '${widget.material.uploaderName} (${widget.material.uploaderRole})'),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.xl),

          // ── Description & Exam Scope ──
          Text(
            'Material Summary & Exam Scope',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: plaza.accent),
          ),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: isDark ? Colors.white.withValues(alpha: 0.04) : Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.06),
              ),
            ),
            child: Text(
              widget.material.description,
              style: theme.textTheme.bodyMedium?.copyWith(height: 1.4, fontSize: 14),
            ),
          ),
          const SizedBox(height: AppSpacing.xxl),

          // ── Action Buttons (Read Pages / Download / Upvote) ──
          _isDownloading
              ? const Center(child: CircularProgressIndicator())
              : Column(
                  children: [
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        onPressed: () {
                          HapticFeedback.mediumImpact();
                          context.push('/material-reader/${widget.material.id}', extra: widget.material);
                        },
                        icon: const Icon(Icons.auto_stories_rounded, size: 20),
                        label: const Text(
                          '📖 Read & Preview Document Pages',
                          style: TextStyle(fontWeight: FontWeight.w900, fontSize: 15),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.blue.shade700,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        onPressed: _handleDownload,
                        icon: const Icon(Icons.file_download_rounded, size: 20),
                        label: Text(
                          'Download ${widget.material.fileFormat} File (${widget.material.fileSize})',
                          style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 14),
                        ),
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        onPressed: _handleUpvote,
                        icon: Icon(
                          _hasUpvoted ? Icons.thumb_up_alt_rounded : Icons.thumb_up_alt_outlined,
                          size: 18,
                          color: _hasUpvoted ? Colors.green : null,
                        ),
                        label: Text(
                          _hasUpvoted ? 'Marked as Helpful 👍' : 'Vote as Helpful for Exams',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: _hasUpvoted ? Colors.green : null,
                          ),
                        ),
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
          const SizedBox(height: 40),
        ],
      ),
    );
  }

  Widget _buildMetric(IconData icon, String value, String label) {
    return Column(
      children: [
        Icon(icon, size: 18, color: Colors.grey),
        const SizedBox(height: 4),
        Text(value, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 14)),
        Text(label, style: const TextStyle(fontSize: 10, color: Colors.grey)),
      ],
    );
  }

  Widget _buildInfoRow(IconData icon, String label, String value) {
    return Row(
      children: [
        Icon(icon, size: 18, color: Colors.grey),
        const SizedBox(width: 10),
        Text(label, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
        const Spacer(),
        Flexible(
          child: Text(
            value,
            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }
}
