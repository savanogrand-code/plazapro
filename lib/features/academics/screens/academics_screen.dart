import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:plaza/core/theme/app_theme.dart';
import 'package:plaza/shared/widgets/plaza_empty_state.dart';
import 'package:plaza/shared/widgets/plaza_skeleton.dart';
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
    final plaza = context.plaza;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final filter = ref.watch(academicFilterProvider);
    final materialsAsync = ref.watch(academicMaterialsFeedProvider);

    return Scaffold(
      backgroundColor: plaza.bg,
      appBar: AppBar(
        backgroundColor: plaza.bg,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
          onPressed: () {
            if (context.canPop()) {
              context.pop();
            } else {
              context.go('/home');
            }
          },
        ),
        title: const Text(
          'Academic Resources',
          style: TextStyle(fontWeight: FontWeight.w900, fontSize: 18),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.cloud_upload_outlined),
            tooltip: 'Upload Study Material',
            onPressed: () {
              HapticFeedback.lightImpact();
              context.push('/upload-material');
            },
          ),
          // Saved Bookmarks Button with Badge
          IconButton(
            icon: Icon(
              _showOnlyBookmarks ? Icons.bookmark_rounded : Icons.bookmark_border_rounded,
              color: _showOnlyBookmarks ? plaza.accent : null,
            ),
            tooltip: 'My Study Bookmarks',
            onPressed: () {
              HapticFeedback.lightImpact();
              setState(() => _showOnlyBookmarks = !_showOnlyBookmarks);
            },
          ),
          IconButton(
            icon: const Icon(Icons.tune_rounded),
            tooltip: 'Filter Faculty & Department',
            onPressed: () => _showFilterSheet(context),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () async => ref.refresh(academicMaterialsFeedProvider),
        child: Column(
          children: [
            // Course Search Bar
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                decoration: BoxDecoration(
                  color: isDark ? Colors.white.withValues(alpha: 0.05) : Colors.black.withValues(alpha: 0.04),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.06),
                  ),
                ),
                child: Row(
                  children: [
                    Icon(Icons.search_rounded, size: 20, color: plaza.textSecondary),
                    const SizedBox(width: 8),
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
                        decoration: InputDecoration(
                          hintText: 'Search course code (e.g. GST 111, CSC 201)...',
                          hintStyle: TextStyle(
                            fontSize: 13,
                            color: plaza.textSecondary.withValues(alpha: 0.8),
                          ),
                          border: InputBorder.none,
                          isDense: true,
                          contentPadding: const EdgeInsets.symmetric(vertical: 12),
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
                        child: Icon(Icons.close_rounded, size: 18, color: plaza.textSecondary),
                      ),
                  ],
                ),
              ),
            ),

            // High-Yield Quick GST Shortcut Banner
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      Colors.blue.shade700,
                      Colors.indigo.shade800,
                    ],
                  ),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.auto_stories_rounded, color: Colors.white, size: 22),
                    const SizedBox(width: 10),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'General Studies (GST) Repository',
                            style: TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w900,
                              fontSize: 13,
                            ),
                          ),
                          Text(
                            'Access verified past questions for 100L - 200L GST exams',
                            style: TextStyle(color: Colors.white70, fontSize: 11),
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
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: const Text(
                          'View GST',
                          style: TextStyle(
                            color: Colors.blue,
                            fontSize: 11,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 6),

            // Material Type Tabs (Past Questions, Handouts, Summaries, Textbooks)
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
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
                  const SizedBox(width: 8),
                  ...StudyMaterialType.values.map((type) {
                    final isSel = filter.materialType == type;
                    return Padding(
                      padding: const EdgeInsets.only(right: 8),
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
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
              child: SizedBox(
                height: 32,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: _levels.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 8),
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
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                        decoration: BoxDecoration(
                          color: isSel
                              ? (isDark ? Colors.white24 : Colors.black12)
                              : Colors.transparent,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: isSel
                                ? Colors.transparent
                                : (isDark ? Colors.white10 : Colors.black12),
                          ),
                        ),
                        child: Text(
                          lvl,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: isSel ? FontWeight.w900 : FontWeight.w600,
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
            const Divider(height: 1),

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
                            child: PlazaEmptyState(
                              title: 'No bookmarked study materials',
                              subtitle: 'Tap the bookmark icon on any course handout or past question to save it for offline revision.',
                              icon: Icons.bookmark_border_rounded,
                              actionLabel: 'Browse All Materials',
                              onAction: () {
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
                          child: PlazaEmptyState(
                            title: isFiltered ? 'No study materials found' : 'No materials uploaded yet',
                            subtitle: isFiltered
                                ? 'Try clearing your search query or faculty filter, or upload this handout yourself!'
                                : 'Be the first student or course rep to share lecture notes, slides, or past questions.',
                            icon: isFiltered ? Icons.search_off_rounded : Icons.menu_book_rounded,
                            actionLabel: 'Upload Study Material',
                            actionIcon: Icons.cloud_upload_outlined,
                            onAction: () {
                              HapticFeedback.lightImpact();
                              context.push('/upload-material');
                            },
                            secondaryActionLabel: isFiltered ? 'Reset Filters' : null,
                            onSecondaryAction: isFiltered
                                ? () {
                                    HapticFeedback.selectionClick();
                                    _searchController.clear();
                                    ref.read(academicFilterProvider.notifier).state = const AcademicFilterState();
                                  }
                                : null,
                          ),
                        ),
                      ],
                    );
                  }

                  final screenWidth = MediaQuery.of(context).size.width;
                  if (screenWidth > 700) {
                    return GridView.builder(
                      physics: const BouncingScrollPhysics(),
                      padding: const EdgeInsets.all(16),
                      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 2,
                        crossAxisSpacing: 14,
                        mainAxisSpacing: 14,
                        childAspectRatio: 2.3,
                      ),
                      itemCount: displayList.length,
                      itemBuilder: (context, index) {
                        return AcademicMaterialCard(material: displayList[index]);
                      },
                    );
                  }

                  return ListView.builder(
                    physics: const BouncingScrollPhysics(),
                    padding: const EdgeInsets.all(16),
                    itemCount: displayList.length,
                    itemBuilder: (context, index) {
                      return AcademicMaterialCard(material: displayList[index]);
                    },
                  );
                },
                loading: () => ListView.builder(
                  padding: const EdgeInsets.all(16),
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: 5,
                  itemBuilder: (_, _) => const PlazaAcademicSkeletonRow(),
                ),
                error: (err, _) => PlazaErrorView(
                  message: 'Could not load academic materials: $err',
                  onRetry: () => ref.refresh(academicMaterialsFeedProvider),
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
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: isSelected
              ? (isDark ? Colors.white : Colors.black)
              : (isDark ? Colors.white.withValues(alpha: 0.06) : Colors.black.withValues(alpha: 0.04)),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isSelected
                ? Colors.transparent
                : (isDark ? Colors.white12 : Colors.black.withValues(alpha: 0.08)),
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: isSelected
                ? (isDark ? Colors.black : Colors.white)
                : (isDark ? Colors.white70 : Colors.black87),
            fontWeight: isSelected ? FontWeight.w900 : FontWeight.w600,
            fontSize: 12,
          ),
        ),
      ),
    );
  }

  void _showFilterSheet(BuildContext context) {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        final currentFilter = ref.read(academicFilterProvider);
        String selectedFac = currentFilter.faculty;

        return StatefulBuilder(
          builder: (context, setSheetState) => Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Filter by Faculty',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
                const SizedBox(height: 16),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: _faculties.map((f) {
                    final isSel = selectedFac == f;
                    return ChoiceChip(
                      label: Text(f),
                      selected: isSel,
                      onSelected: (val) {
                        if (val) setSheetState(() => selectedFac = f);
                      },
                    );
                  }).toList(),
                ),
                const SizedBox(height: 24),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: () {
                      ref.read(academicFilterProvider.notifier).state =
                          currentFilter.copyWith(faculty: selectedFac);
                      Navigator.pop(ctx);
                    },
                    child: const Text('Apply Faculty Filter'),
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
