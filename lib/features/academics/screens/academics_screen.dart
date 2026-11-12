import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:plaza/core/theme/campus_colors.dart';
import 'package:plaza/core/theme/campus_spacing.dart';
import 'package:plaza/core/theme/campus_typography.dart';
import 'package:plaza/shared/widgets/campus_button.dart';
import 'package:plaza/shared/widgets/campus_empty_state.dart';
import 'package:plaza/shared/widgets/campus_skeleton.dart';
import 'package:plaza/shared/widgets/plaza_error_view.dart';
import '../models/academic_material.dart';
import '../providers/academic_provider.dart';
import '../widgets/academic_material_card.dart';

class AcademicsScreen extends ConsumerStatefulWidget {
  const AcademicsScreen({super.key});

  @override
  ConsumerState<AcademicsScreen> createState() => _AcademicsScreenState();
}

class _AcademicsScreenState extends ConsumerState<AcademicsScreen> {
  final TextEditingController _searchController = TextEditingController();
  bool _showOnlyBookmarks = false;
  Timer? _debounce;

  final List<String> _faculties = [
    'All',
    'Science',
    'Arts & Humanities',
    'Social Sciences',
    'Basic Medical Sciences',
    'Agriculture',
    'Management Sciences',
  ];

  final List<String> _levels = [
    'All',
    '100 Level',
    '200 Level',
    '300 Level',
    '400 Level',
    '500 Level',
  ];

  @override
  void dispose() {
    _debounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final filter = ref.watch(academicFilterProvider);
    final materialsAsync = ref.watch(academicMaterialsFeedProvider);

    final bgColor = isDark ? CampusColors.backgroundDark : CampusColors.background;
    final textPrimary = isDark ? CampusColors.textPrimaryDark : CampusColors.textPrimary;
    final textSecondary = isDark ? CampusColors.textSecondaryDark : CampusColors.textSecondary;
    final borderColor = isDark ? CampusColors.borderDark : CampusColors.border;

    return Scaffold(
      backgroundColor: bgColor,
      appBar: AppBar(
        backgroundColor: bgColor,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: Icon(Icons.arrow_back_ios_new_rounded, size: 18, color: textPrimary),
          onPressed: () {
            if (context.canPop()) {
              context.pop();
            } else {
              context.go('/home');
            }
          },
        ),
        title: Text(
          'Academic Resources',
          style: CampusTextStyles.displayMD(color: textPrimary),
        ),
        actions: [
          IconButton(
            icon: Icon(Icons.cloud_upload_outlined, color: textPrimary),
            tooltip: 'Upload Study Material',
            onPressed: () {
              HapticFeedback.lightImpact();
              context.push('/upload-material');
            },
          ),
          // Offline Study Vault Button
          IconButton(
            icon: Icon(Icons.offline_pin_outlined, color: textPrimary),
            tooltip: 'Offline Study Vault',
            onPressed: () {
              HapticFeedback.lightImpact();
              context.push('/academics/downloads');
            },
          ),
          // Saved Bookmarks Button with Badge
          IconButton(
            icon: Icon(
              _showOnlyBookmarks ? Icons.bookmark_rounded : Icons.bookmark_border_rounded,
              color: _showOnlyBookmarks ? CampusColors.amber : textPrimary,
            ),
            tooltip: 'My Study Bookmarks',
            onPressed: () {
              HapticFeedback.lightImpact();
              setState(() => _showOnlyBookmarks = !_showOnlyBookmarks);
            },
          ),
          IconButton(
            icon: Icon(Icons.tune_rounded, color: textPrimary),
            tooltip: 'Filter Faculty & Department',
            onPressed: () => _showFilterSheet(context),
          ),
          const SizedBox(width: CampusSpacing.xs),
        ],
      ),
      body: RefreshIndicator(
        color: CampusColors.amber,
        onRefresh: () async => ref.refresh(academicMaterialsFeedProvider),
        child: Column(
          children: [
            // Course Search Bar
            Padding(
              padding: const EdgeInsets.fromLTRB(CampusSpacing.lg, CampusSpacing.xs, CampusSpacing.lg, CampusSpacing.sm),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: CampusSpacing.md),
                decoration: BoxDecoration(
                  color: isDark ? CampusColors.surfaceDark : CampusColors.surface,
                  borderRadius: BorderRadius.circular(CampusRadius.lg),
                  border: Border.all(color: borderColor),
                ),
                child: Row(
                  children: [
                    Icon(Icons.search_rounded, size: 20, color: textSecondary),
                    const SizedBox(width: CampusSpacing.sm),
                    Expanded(
                      child: TextField(
                        controller: _searchController,
                        onChanged: (val) {
                          _debounce?.cancel();
                          _debounce = Timer(const Duration(milliseconds: 300), () {
                            ref.read(academicFilterProvider.notifier).state =
                                filter.copyWith(searchQuery: val.trim());
                          });
                        },
                        style: CampusTextStyles.bodyMD(color: textPrimary),
                        decoration: InputDecoration(
                          hintText: 'Search course code (e.g. GST 111, CSC 201)...',
                          hintStyle: CampusTextStyles.bodyMD(color: textSecondary),
                          border: InputBorder.none,
                          isDense: true,
                          contentPadding: const EdgeInsets.symmetric(vertical: CampusSpacing.md),
                        ),
                      ),
                    ),
                    if (_searchController.text.isNotEmpty)
                      GestureDetector(
                        onTap: () {
                          _searchController.clear();
                          ref.read(academicFilterProvider.notifier).state =
                              filter.copyWith(searchQuery: '');
                        },
                        child: Icon(Icons.close_rounded, size: 18, color: textSecondary),
                      ),
                  ],
                ),
              ),
            ),

            // High-Yield Quick GST Shortcut Banner
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: CampusSpacing.lg, vertical: CampusSpacing.xs),
              child: Container(
                padding: const EdgeInsets.all(CampusSpacing.md),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [
                      Color(0xFF1B4332), // Forest deep green
                      Color(0xFF2D6A4F),
                    ],
                  ),
                  borderRadius: BorderRadius.circular(CampusRadius.lg),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.auto_stories_rounded, color: Colors.white, size: 22),
                    const SizedBox(width: CampusSpacing.md),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'General Studies (GST) Repository',
                            style: CampusTextStyles.labelLG(color: Colors.white),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Access verified past questions for 100L - 200L GST exams',
                            style: CampusTextStyles.labelSM(color: Colors.white70),
                          ),
                        ],
                      ),
                    ),
                    GestureDetector(
                      onTap: () {
                        HapticFeedback.lightImpact();
                        _searchController.text = 'GST';
                        ref.read(academicFilterProvider.notifier).state =
                            filter.copyWith(searchQuery: 'GST');
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: CampusSpacing.md,
                          vertical: CampusSpacing.xs + 2,
                        ),
                        decoration: BoxDecoration(
                          color: CampusColors.amber,
                          borderRadius: BorderRadius.circular(CampusRadius.sm),
                        ),
                        child: Text(
                          'View GST',
                          style: CampusTextStyles.labelSM(color: Colors.white),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: CampusSpacing.xs),

            // Material Type Tabs (Past Questions, Handouts, Summaries, Textbooks)
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: CampusSpacing.lg, vertical: CampusSpacing.xs),
              child: Row(
                children: [
                  _buildTabChip(
                    label: 'All Materials',
                    isSelected: filter.materialType == null,
                    onTap: () {
                      HapticFeedback.selectionClick();
                      ref.read(academicFilterProvider.notifier).state =
                          filter.copyWith(clearMaterialType: true);
                    },
                    isDark: isDark,
                  ),
                  const SizedBox(width: CampusSpacing.sm),
                  ...StudyMaterialType.values.map((type) {
                    final isSel = filter.materialType == type;
                    return Padding(
                      padding: const EdgeInsets.only(right: CampusSpacing.sm),
                      child: _buildTabChip(
                        label: type.displayName,
                        isSelected: isSel,
                        onTap: () {
                          HapticFeedback.selectionClick();
                          ref.read(academicFilterProvider.notifier).state =
                              isSel ? filter.copyWith(clearMaterialType: true) : filter.copyWith(materialType: type);
                        },
                        isDark: isDark,
                      ),
                    );
                  }),
                ],
              ),
            ),

            // Level Filter Row (100L - 500L)
            Padding(
              padding: const EdgeInsets.fromLTRB(CampusSpacing.lg, CampusSpacing.xs, CampusSpacing.lg, CampusSpacing.sm),
              child: SizedBox(
                height: 32,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: _levels.length,
                  separatorBuilder: (_, _) => const SizedBox(width: CampusSpacing.sm),
                  itemBuilder: (context, idx) {
                    final lvl = _levels[idx];
                    final isSel = filter.level == lvl;
                    return GestureDetector(
                      onTap: () {
                        HapticFeedback.selectionClick();
                        ref.read(academicFilterProvider.notifier).state =
                            filter.copyWith(level: lvl);
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: CampusSpacing.md, vertical: CampusSpacing.xs),
                        decoration: BoxDecoration(
                          color: isSel
                              ? (isDark ? CampusColors.surfaceVariantDark : CampusColors.surfaceVariant)
                              : Colors.transparent,
                          borderRadius: BorderRadius.circular(CampusRadius.sm),
                          border: Border.all(
                            color: isSel
                                ? CampusColors.amber.withValues(alpha: 0.4)
                                : borderColor,
                          ),
                        ),
                        child: Text(
                          lvl,
                          style: CampusTextStyles.labelMD(
                            color: isSel ? CampusColors.amber : textSecondary,
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
            Divider(
              height: 1,
              color: isDark ? CampusColors.dividerDark : CampusColors.divider,
            ),

            // Materials List Feed
            Expanded(
              child: materialsAsync.when(
                data: (materials) {
                  final bookmarks = ref.watch(savedAcademicMaterialsProvider);
                  final displayList = _showOnlyBookmarks
                      ? materials.where((m) => bookmarks.contains(m.id)).toList()
                      : materials;

                  if (displayList.isEmpty) {
                    final isFiltered = filter.faculty != 'All' ||
                        filter.level != 'All' ||
                        filter.materialType != null ||
                        filter.searchQuery.isNotEmpty;

                    if (_showOnlyBookmarks) {
                      return ListView(
                        physics: const AlwaysScrollableScrollPhysics(),
                        children: [
                          SizedBox(
                            height: MediaQuery.of(context).size.height * 0.52,
                            child: CampusEmptyState(
                              title: 'No bookmarked study materials',
                              body: 'Tap the bookmark icon on any course handout or past question to save it for offline revision.',
                              icon: Icons.bookmark_border_rounded,
                              ctaLabel: 'Browse All Materials',
                              onCta: () {
                                HapticFeedback.lightImpact();
                                setState(() => _showOnlyBookmarks = false);
                              },
                            ),
                          ),
                        ],
                      );
                    }

                    return ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      children: [
                        SizedBox(
                          height: MediaQuery.of(context).size.height * 0.52,
                          child: CampusEmptyState(
                            title: isFiltered ? 'No study materials found' : 'No materials uploaded yet',
                            body: isFiltered
                                ? 'Try clearing your search query or faculty filter, or upload this handout yourself!'
                                : 'Be the first student or course rep to share lecture notes, slides, or past questions.',
                            icon: isFiltered ? Icons.search_off_rounded : Icons.menu_book_rounded,
                            ctaLabel: 'Upload Study Material',
                            onCta: () {
                              HapticFeedback.lightImpact();
                              context.push('/upload-material');
                            },
                          ),
                        ),
                      ],
                    );
                  }

                  final screenWidth = MediaQuery.of(context).size.width;
                  if (screenWidth > 700) {
                    return GridView.builder(
                      physics: const BouncingScrollPhysics(),
                      padding: const EdgeInsets.all(CampusSpacing.lg),
                      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 2,
                        crossAxisSpacing: CampusSpacing.md,
                        mainAxisSpacing: CampusSpacing.md,
                        childAspectRatio: screenWidth > 900 ? 2.2 : 1.8,
                      ),
                      itemCount: displayList.length,
                      itemBuilder: (context, index) {
                        return AcademicMaterialCard(material: displayList[index]);
                      },
                    );
                  }

                  return ListView.builder(
                    physics: const BouncingScrollPhysics(),
                    padding: const EdgeInsets.all(CampusSpacing.lg),
                    itemCount: displayList.length,
                    itemBuilder: (context, index) {
                      return AcademicMaterialCard(material: displayList[index]);
                    },
                  );
                },
                loading: () => ListView.builder(
                  padding: const EdgeInsets.all(CampusSpacing.lg),
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: 5,
                  itemBuilder: (_, _) => const Padding(
                    padding: EdgeInsets.only(bottom: CampusSpacing.md),
                    child: CampusSkeleton(
                      height: 110,
                      borderRadius: CampusRadius.lg,
                    ),
                  ),
                ),
                error: (err, _) => Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.wifi_off_rounded, size: 48, color: CampusColors.amber),
                        const SizedBox(height: 12),
                        Text(
                          'You are Offline',
                          style: CampusTextStyles.headingMD(color: textPrimary),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Cannot reach campus server. You can still access all your saved past questions and handouts in the Offline Study Vault.',
                          style: CampusTextStyles.bodySM(color: textSecondary),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 16),
                        ElevatedButton.icon(
                          onPressed: () => context.push('/academics/downloads'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: CampusColors.amber,
                            foregroundColor: CampusColors.onAmber,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(CampusRadius.md)),
                          ),
                          icon: const Icon(Icons.offline_pin_rounded, size: 18),
                          label: const Text('Open Offline Study Vault', style: TextStyle(fontWeight: FontWeight.bold)),
                        ),
                        const SizedBox(height: 8),
                        TextButton(
                          onPressed: () => ref.refresh(academicMaterialsFeedProvider),
                          child: const Text('Retry Connection'),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTabChip({
    required String label,
    required bool isSelected,
    required VoidCallback onTap,
    required bool isDark,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.symmetric(horizontal: CampusSpacing.md, vertical: CampusSpacing.sm - 1),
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
          style: CampusTextStyles.labelMD(
            color: isSelected
                ? Colors.white
                : (isDark ? CampusColors.textPrimaryDark : CampusColors.textPrimary),
          ),
        ),
      ),
    );
  }

  void _showFilterSheet(BuildContext context) {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(CampusRadius.xxl)),
      ),
      builder: (ctx) {
        final currentFilter = ref.read(academicFilterProvider);
        String selectedFac = currentFilter.faculty;

        return StatefulBuilder(
          builder: (context, setSheetState) => Padding(
            padding: const EdgeInsets.all(CampusSpacing.xl),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Filter by Faculty', style: CampusTextStyles.headingMD()),
                const SizedBox(height: CampusSpacing.lg),
                Wrap(
                  spacing: CampusSpacing.sm,
                  runSpacing: CampusSpacing.sm,
                  children: _faculties.map((f) {
                    final isSel = selectedFac == f;
                    return ChoiceChip(
                      label: Text(f),
                      selected: isSel,
                      selectedColor: CampusColors.amber.withValues(alpha: 0.2),
                      onSelected: (val) {
                        if (val) setSheetState(() => selectedFac = f);
                      },
                    );
                  }).toList(),
                ),
                const SizedBox(height: CampusSpacing.xl),
                SizedBox(
                  width: double.infinity,
                  child: CampusButton(
                    label: 'Apply Faculty Filter',
                    onTap: () {
                      ref.read(academicFilterProvider.notifier).state =
                          currentFilter.copyWith(faculty: selectedFac);
                      Navigator.pop(ctx);
                    },
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
