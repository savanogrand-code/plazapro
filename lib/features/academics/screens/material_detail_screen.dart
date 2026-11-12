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
import '../../../core/services/document_cache_service.dart';
import '../../../shared/utils/plaza_share_formatter.dart';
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
  bool _isOfflineCached = false;

  @override
  void initState() {
    super.initState();
    _checkCacheStatus();
  }

  Future<void> _checkCacheStatus() async {
    final cached = await DocumentCacheService.isDocumentCached(widget.material.id);
    if (mounted) setState(() => _isOfflineCached = cached);
  }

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
    if (_isDownloading) return;
    setState(() => _isDownloading = true);
    HapticFeedback.mediumImpact();

    await ref.read(academicRepositoryProvider).incrementDownload(widget.material.id);
    ref.invalidate(academicMaterialsFeedProvider);

    // Download to local cache with offline metadata index
    await DocumentCacheService.downloadAndCacheDocument(
      widget.material.id,
      widget.material.fileUrl,
      metadata: widget.material.toJson(),
    );

    if (mounted) {
      setState(() {
        _isDownloading = false;
        _isOfflineCached = true;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('✅ ${widget.material.courseCode} saved offline! You can read it anytime with zero mobile data.'),
          backgroundColor: Colors.green.shade800,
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
          onPressed: () => context.canPop() ? context.pop() : context.go('/academics'),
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
              final deepLink = '${AppConstants.webAppUrl}/academics/${widget.material.id}';
              final formattedMessage = PlazaShareFormatter.formatStudyMaterial(
                courseCode: widget.material.courseCode,
                courseTitle: widget.material.courseTitle,
                faculty: widget.material.faculty,
                materialType: widget.material.materialType.displayName,
                fileSize: widget.material.fileSize,
                deepLink: deepLink,
              );

              UniversalShareSheet.show(
                context,
                title: '${widget.material.courseCode}: ${widget.material.courseTitle}',
                subtitle: '${widget.material.materialType.displayName} • ${widget.material.department}',
                categoryLabel: 'Academic Material',
                categoryColor: Colors.indigo,
                deepLink: deepLink,
                shareText: formattedMessage,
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
                          Row(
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
                              const SizedBox(width: 8),
                              if (widget.material.isVerified)
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                  decoration: BoxDecoration(
                                    color: Colors.green.withValues(alpha: 0.15),
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: const Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(Icons.verified_rounded, size: 12, color: Colors.green),
                                      SizedBox(width: 4),
                                      Text(
                                        'Verified',
                                        style: TextStyle(color: Colors.green, fontWeight: FontWeight.w800, fontSize: 11),
                                      ),
                                    ],
                                  ),
                                )
                              else
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                  decoration: BoxDecoration(
                                    color: Colors.amber.withValues(alpha: 0.15),
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: const Text(
                                    'Community',
                                    style: TextStyle(color: Colors.amber, fontWeight: FontWeight.w800, fontSize: 11),
                                  ),
                                ),
                            ],
                          ),
                          const SizedBox(height: 6),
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

                if (widget.material.hasWatermark) ...[
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    decoration: BoxDecoration(
                      color: Colors.amber.withValues(alpha: isDark ? 0.15 : 0.08),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.amber.withValues(alpha: 0.35)),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.verified_rounded, color: Colors.amber, size: 20),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Plaza Verified Clean Watermark',
                                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Colors.amber),
                              ),
                              Text(
                                'Certified archival format with official anti-tamper FULAFIA security stamp.',
                                style: TextStyle(fontSize: 11, color: plaza.textSecondary),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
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
          if (_isOfflineCached)
            Container(
              margin: const EdgeInsets.only(bottom: 14),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(
                color: Colors.green.withValues(alpha: isDark ? 0.15 : 0.08),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.green.withValues(alpha: 0.3)),
              ),
              child: const Row(
                children: [
                  Icon(Icons.offline_pin_rounded, color: Colors.green, size: 18),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Saved to Device • Read anytime with zero mobile data!',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: Colors.green,
                      ),
                    ),
                  ),
                ],
              ),
            ),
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
                        label: Text(
                          _isOfflineCached ? '📖 Open Reader (Dual-Mode & AI)' : '📖 Open Reader & AI Solver',
                          style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15),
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
                        icon: Icon(
                          _isOfflineCached ? Icons.check_circle_rounded : Icons.file_download_rounded,
                          size: 20,
                          color: _isOfflineCached ? Colors.green : null,
                        ),
                        label: Text(
                          _isOfflineCached
                              ? 'Saved Offline (${widget.material.fileSize})'
                              : 'Download for Offline Reading (${widget.material.fileSize})',
                          style: TextStyle(
                            fontWeight: FontWeight.w900,
                            fontSize: 14,
                            color: _isOfflineCached ? Colors.green : null,
                          ),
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
