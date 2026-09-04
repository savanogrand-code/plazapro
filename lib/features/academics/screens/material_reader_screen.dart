import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:plaza/core/theme/app_theme.dart';
import 'package:plaza/core/theme/app_colors.dart';
import '../models/academic_material.dart';
import '../providers/academic_provider.dart';

class MaterialReaderScreen extends ConsumerStatefulWidget {
  final AcademicMaterial material;

  const MaterialReaderScreen({super.key, required this.material});

  @override
  ConsumerState<MaterialReaderScreen> createState() => _MaterialReaderScreenState();
}

class _MaterialReaderScreenState extends ConsumerState<MaterialReaderScreen> {
  int _currentPage = 1;
  final int _totalPages = 4;
  double _zoomLevel = 1.0;
  bool _isNightMode = false;

  final PageController _pageController = PageController();

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final plaza = context.plaza;
    final isBookmarked = ref
        .watch(savedAcademicMaterialsProvider.notifier)
        .isBookmarked(widget.material.id);

    final readerBg = _isNightMode ? const Color(0xFF181824) : const Color(0xFFFAF9F6);
    final textDark = _isNightMode ? Colors.white70 : const Color(0xFF2B2B2B);

    return Scaffold(
      backgroundColor: readerBg,
      appBar: AppBar(
        backgroundColor: readerBg,
        elevation: 0,
        leading: IconButton(
          icon: Icon(Icons.arrow_back_ios_new_rounded, size: 20, color: textDark),
          onPressed: () => context.pop(),
        ),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              widget.material.courseCode,
              style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16, color: textDark),
            ),
            Text(
              'Page $_currentPage of $_totalPages',
              style: const TextStyle(fontSize: 11, color: Colors.grey, fontWeight: FontWeight.bold),
            ),
          ],
        ),
        actions: [
          // Night/Light Mode Toggle
          IconButton(
            icon: Icon(_isNightMode ? Icons.light_mode_rounded : Icons.dark_mode_rounded,
                color: textDark),
            tooltip: 'Reading Theme',
            onPressed: () {
              HapticFeedback.lightImpact();
              setState(() => _isNightMode = !_isNightMode);
            },
          ),
          // Bookmark Study Note
          IconButton(
            icon: Icon(
              isBookmarked ? Icons.bookmark_rounded : Icons.bookmark_border_rounded,
              color: isBookmarked ? plaza.accent : textDark,
            ),
            tooltip: 'Bookmark Page',
            onPressed: () {
              HapticFeedback.lightImpact();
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
          // Share
          IconButton(
            icon: Icon(Icons.share_outlined, color: textDark),
            onPressed: () {
              HapticFeedback.lightImpact();
              Clipboard.setData(ClipboardData(
                  text: 'Check out ${widget.material.courseCode} on Plaza Study Hub!'));
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Study link copied! 📋'),
                  behavior: SnackBarBehavior.floating,
                ),
              );
            },
          ),
        ],
      ),
      bottomNavigationBar: Container(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        decoration: BoxDecoration(
          color: readerBg,
          border: Border(
            top: BorderSide(
              color: _isNightMode ? Colors.white10 : Colors.black12,
            ),
          ),
        ),
        child: SafeArea(
          top: false,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              // Previous Page
              IconButton(
                icon: const Icon(Icons.chevron_left_rounded, size: 28),
                onPressed: _currentPage > 1
                    ? () {
                        HapticFeedback.selectionClick();
                        _pageController.previousPage(
                          duration: const Duration(milliseconds: 250),
                          curve: Curves.easeInOut,
                        );
                      }
                    : null,
              ),

              // Zoom Controls
              Row(
                children: [
                  IconButton(
                    icon: const Icon(Icons.remove_circle_outline_rounded),
                    onPressed: _zoomLevel > 0.85
                        ? () => setState(() => _zoomLevel -= 0.15)
                        : null,
                  ),
                  Text(
                    '${(_zoomLevel * 100).toInt()}%',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: textDark),
                  ),
                  IconButton(
                    icon: const Icon(Icons.add_circle_outline_rounded),
                    onPressed: _zoomLevel < 1.45
                        ? () => setState(() => _zoomLevel += 0.15)
                        : null,
                  ),
                ],
              ),

              // Next Page
              IconButton(
                icon: const Icon(Icons.chevron_right_rounded, size: 28),
                onPressed: _currentPage < _totalPages
                    ? () {
                        HapticFeedback.selectionClick();
                        _pageController.nextPage(
                          duration: const Duration(milliseconds: 250),
                          curve: Curves.easeInOut,
                        );
                      }
                    : null,
              ),
            ],
          ),
        ),
      ),
      body: PageView(
        controller: _pageController,
        onPageChanged: (idx) => setState(() => _currentPage = idx + 1),
        children: [
          _buildExamPage(1, textDark, readerBg),
          _buildExamPage(2, textDark, readerBg),
          _buildExamPage(3, textDark, readerBg),
          _buildExamPage(4, textDark, readerBg),
        ],
      ),
    );
  }

  Widget _buildExamPage(int pageNum, Color textColor, Color bgColor) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Transform.scale(
        scale: _zoomLevel,
        alignment: Alignment.topCenter,
        child: Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: _isNightMode ? AppColors.darkSurface : Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: _isNightMode ? Colors.white12 : Colors.black.withValues(alpha: 0.08),
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.05),
                blurRadius: 16,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Page University Header
              Center(
                child: Column(
                  children: [
                    Text(
                      'FEDERAL UNIVERSITY OF LAFIA',
                      style: TextStyle(
                        fontFamily: 'serif',
                        fontWeight: FontWeight.w900,
                        fontSize: 14,
                        letterSpacing: 1.2,
                        color: textColor,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'FACULTY OF ${widget.material.faculty.toUpperCase()}',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.8,
                        color: textColor.withValues(alpha: 0.8),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'DEPARTMENT OF ${widget.material.department.toUpperCase()}',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: Colors.grey,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                      decoration: BoxDecoration(
                        border: Border.all(color: Colors.grey.withValues(alpha: 0.4)),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        '${widget.material.courseCode}: ${widget.material.courseTitle.toUpperCase()}',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w900,
                          color: textColor,
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      '${widget.material.sessionYear} • Time Allowed: 2 Hours',
                      style: const TextStyle(fontSize: 10, color: Colors.grey, fontStyle: FontStyle.italic),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              Divider(color: textColor.withValues(alpha: 0.2)),
              const SizedBox(height: 12),

              // Page Content
              if (pageNum == 1) ...[
                Text(
                  'SECTION A: OBJECTIVE & CORE CONCEPTS (Answer All)',
                  style: TextStyle(fontWeight: FontWeight.w900, fontSize: 13, color: textColor),
                ),
                const SizedBox(height: 14),
                _buildQuestion(1, 'Define the primary objective of this course module and outline its key principles.', textColor),
                _buildQuestion(2, 'Which of the following best describes the fundamental theorem discussed in lecture week 3?\n[A] Empirical Formulation  [B] Systematic Hypothesis\n[C] Inductive Reasoning   [D] Deductive Synthesis', textColor),
                _buildQuestion(3, 'Explain why standard protocols must be maintained during analytical evaluations.', textColor),
                _buildQuestion(4, 'State the mathematical relationship between the variables under standard campus conditions.', textColor),
              ] else if (pageNum == 2) ...[
                Text(
                  'SECTION B: ESSAY & DETAILED ANALYSIS',
                  style: TextStyle(fontWeight: FontWeight.w900, fontSize: 13, color: textColor),
                ),
                const SizedBox(height: 14),
                _buildQuestion(5, 'With the aid of a well-labeled schematic diagram, illustrate and describe the complete operational workflow.', textColor),
                _buildQuestion(6, 'Differentiate clearly between theoretical derivations and real-world empirical implementations.', textColor),
                _buildQuestion(7, 'Evaluate three practical case studies from Nigerian institutions demonstrating these concepts.', textColor),
              ] else if (pageNum == 3) ...[
                Text(
                  'SECTION C: PAST EXAM REVISION & FORMULAE',
                  style: TextStyle(fontWeight: FontWeight.w900, fontSize: 13, color: textColor),
                ),
                const SizedBox(height: 14),
                _buildQuestion(8, 'High-Yield Formula Reference:\n• Formula 1: ΔE = mc² / (1 - v²/c²)\n• Formula 2: Total Efficiency = (Output Power / Input Power) × 100%', textColor),
                _buildQuestion(9, 'Common Exam Pitfalls & Examiner Tips:\n- Always write unit measurements.\n- State assumptions before beginning derivations.', textColor),
              ] else ...[
                Text(
                  'VERIFIED ANSWER KEYS & WORKED SOLUTIONS',
                  style: TextStyle(fontWeight: FontWeight.w900, fontSize: 13, color: Colors.green),
                ),
                const SizedBox(height: 14),
                _buildQuestion('Ans 1', 'Verified solution key verified by Departmental Course Representative Ibrahim Sani.', textColor),
                _buildQuestion('Ans 2', 'Correct Option: [C] Inductive Reasoning. Justification: Lecture 4, Slide 22.', textColor),
                _buildQuestion('Ans 3', 'Analytical calibration ensures reproducibility and error margin reduction ≤ 0.05.', textColor),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildQuestion(dynamic num, String text, Color textColor) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: BoxDecoration(
              color: Colors.blue.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(6),
            ),
            child: Text(
              '$num.',
              style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 11, color: Colors.blue),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                fontSize: 13,
                height: 1.4,
                color: textColor,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
