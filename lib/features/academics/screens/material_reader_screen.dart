import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:share_plus/share_plus.dart';
import 'package:syncfusion_flutter_pdfviewer/pdfviewer.dart';

import 'package:plaza/core/theme/app_theme.dart';
import 'package:plaza/core/theme/app_colors.dart';
import 'package:plaza/core/services/document_cache_service.dart';
import '../models/academic_material.dart';
import '../utils/exam_text.dart';
import '../providers/academic_provider.dart';
import '../repositories/academic_repository.dart';

class MaterialReaderScreen extends ConsumerStatefulWidget {
  final AcademicMaterial material;

  const MaterialReaderScreen({super.key, required this.material});

  @override
  ConsumerState<MaterialReaderScreen> createState() => _MaterialReaderScreenState();
}

class _MaterialReaderScreenState extends ConsumerState<MaterialReaderScreen> {
  late PdfViewerController _pdfViewerController;
  int _currentPage = 1;
  int _pageCount = 0;
  bool _isNightMode = false;
  bool _isCached = false;
  bool _isDownloading = false;
  String? _cachedFilePath;
  bool _hasLoadError = false;
  String? _errorMessage;
  bool _isAiTextMode = false;

  @override
  void initState() {
    super.initState();
    _pdfViewerController = PdfViewerController();
    _checkOfflineCache();
    // Record download/read count in background
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(academicRepositoryProvider).incrementDownload(widget.material.id);
    });
  }

  @override
  void dispose() {
    _pdfViewerController.dispose();
    super.dispose();
  }

  Future<void> _checkOfflineCache() async {
    final cachedPath = await DocumentCacheService.getCachedFilePath(widget.material.id);
    if (mounted) {
      setState(() {
        _cachedFilePath = cachedPath;
        _isCached = cachedPath != null;
      });
    }
  }

  Future<void> _toggleOfflineDownload() async {
    HapticFeedback.lightImpact();
    final plaza = context.plaza;
    if (_isCached) {
      // Remove from offline cache
      await DocumentCacheService.removeCachedDocument(widget.material.id);
      if (mounted) {
        setState(() {
          _isCached = false;
          _cachedFilePath = null;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Removed from offline downloads.')),
        );
      }
    } else {
      if (widget.material.fileUrl.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Document file is not yet available for download.')),
        );
        return;
      }

      setState(() => _isDownloading = true);
      final path = await DocumentCacheService.downloadAndCacheDocument(
        widget.material.id,
        widget.material.fileUrl,
        metadata: widget.material.toJson(),
      );
      if (mounted) {
        setState(() {
          _isDownloading = false;
          if (path != null) {
            _isCached = true;
            _cachedFilePath = path;
          }
        });
        if (path != null) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('${widget.material.courseCode} saved for offline reading! 📥'),
              backgroundColor: plaza.accent,
            ),
          );
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Failed to download document for offline reading.')),
          );
        }
      }
    }
  }

  Future<void> _shareMaterial() async {
    HapticFeedback.lightImpact();
    final text = 'Check out ${widget.material.courseCode} (${widget.material.courseTitle}) on Plaza Campus!\n'
        'Type: ${widget.material.materialType.displayName}\n'
        'Session: ${widget.material.sessionYear}\n'
        '${widget.material.fileUrl.isNotEmpty ? widget.material.fileUrl : 'https://plaza.app/academics'}';
    try {
      await SharePlus.instance.share(
        ShareParams(
          text: text,
          subject: '${widget.material.courseCode} Study Material',
        ),
      );
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final plaza = context.plaza;
    final isBookmarked = ref
        .watch(savedAcademicMaterialsProvider.notifier)
        .isBookmarked(widget.material.id);

    final readerBg = _isNightMode ? const Color(0xFF14141E) : const Color(0xFFF7F7F7);
    final textDark = _isNightMode ? Colors.white70 : const Color(0xFF2B2B2B);

    final bool hasValidFile = widget.material.fileUrl.isNotEmpty || _cachedFilePath != null;

    return Scaffold(
      backgroundColor: readerBg,
      appBar: AppBar(
        backgroundColor: readerBg,
        elevation: 0,
        leading: IconButton(
          icon: Icon(Icons.arrow_back_ios_new_rounded, size: 20, color: textDark),
          onPressed: () => context.canPop() ? context.pop() : context.go('/academics'),
        ),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  widget.material.courseCode,
                  style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16, color: textDark),
                ),
                if (_isCached) ...[
                  const SizedBox(width: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                    decoration: BoxDecoration(
                      color: plaza.accent.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.offline_pin_rounded, size: 10, color: plaza.accent),
                        const SizedBox(width: 2),
                        Text(
                          'OFFLINE',
                          style: TextStyle(fontSize: 8, fontWeight: FontWeight.w800, color: plaza.accent),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
            Text(
              widget.material.courseTitle,
              style: TextStyle(fontSize: 11, color: textDark.withValues(alpha: 0.7)),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
        actions: [
          // Dual Mode Toggle: PDF vs Clean AI Text
          Container(
            height: 28,
            margin: const EdgeInsets.only(right: 4),
            padding: const EdgeInsets.all(2),
            decoration: BoxDecoration(
              color: _isNightMode ? Colors.white12 : Colors.black.withValues(alpha: 0.07),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                GestureDetector(
                  onTap: () {
                    HapticFeedback.selectionClick();
                    setState(() => _isAiTextMode = false);
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: !_isAiTextMode ? plaza.accent : Colors.transparent,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      'PDF',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        color: !_isAiTextMode ? Colors.black : textDark,
                      ),
                    ),
                  ),
                ),
                GestureDetector(
                  onTap: () {
                    HapticFeedback.selectionClick();
                    setState(() => _isAiTextMode = true);
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: _isAiTextMode ? plaza.accent : Colors.transparent,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.auto_awesome_rounded, size: 11, color: _isAiTextMode ? Colors.black : textDark),
                        const SizedBox(width: 3),
                        Text(
                          'AI Text',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            color: _isAiTextMode ? Colors.black : textDark,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          // Night mode toggle
          IconButton(
            icon: Icon(
              _isNightMode ? Icons.light_mode_rounded : Icons.dark_mode_rounded,
              color: textDark,
              size: 20,
            ),
            tooltip: _isNightMode ? 'Light Mode' : 'Night Mode',
            onPressed: () {
              HapticFeedback.selectionClick();
              setState(() => _isNightMode = !_isNightMode);
            },
          ),
          // Offline download button
          if (_isDownloading)
            const Padding(
              padding: EdgeInsets.all(14.0),
              child: SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            )
          else
            IconButton(
              icon: Icon(
                _isCached ? Icons.cloud_done_rounded : Icons.cloud_download_outlined,
                color: _isCached ? plaza.accent : textDark,
                size: 22,
              ),
              tooltip: _isCached ? 'Downloaded (Offline Ready)' : 'Download for Offline',
              onPressed: _toggleOfflineDownload,
            ),
          // Share button
          IconButton(
            icon: Icon(Icons.share_outlined, color: textDark, size: 20),
            tooltip: 'Share',
            onPressed: _shareMaterial,
          ),
          // Bookmark toggle
          IconButton(
            icon: Icon(
              isBookmarked ? Icons.bookmark_rounded : Icons.bookmark_outline_rounded,
              color: isBookmarked ? plaza.accent : textDark,
              size: 22,
            ),
            tooltip: 'Bookmark',
            onPressed: () {
              HapticFeedback.lightImpact();
              ref.read(savedAcademicMaterialsProvider.notifier).toggleBookmark(widget.material.id);
            },
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openAiStudySolver(context),
        backgroundColor: plaza.accent,
        foregroundColor: Colors.black,
        elevation: 3,
        icon: const Icon(Icons.auto_awesome_rounded, size: 18),
        label: const Text(
          'AI Study Solver',
          style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
        ),
      ),
      bottomNavigationBar: !_isAiTextMode && hasValidFile && !_hasLoadError
          ? Container(
              height: 56,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              decoration: BoxDecoration(
                color: _isNightMode ? const Color(0xFF1E1E2C) : Colors.white,
                border: Border(
                  top: BorderSide(
                    color: _isNightMode ? Colors.white12 : Colors.black.withValues(alpha: 0.08),
                  ),
                ),
              ),
              child: Row(
                children: [
                  // Page jump indicator
                  Text(
                    'Page $_currentPage of ${_pageCount > 0 ? _pageCount : '?'}',
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 12,
                      color: textDark,
                    ),
                  ),
                  const Spacer(),
                  // Zoom controls
                  IconButton(
                    icon: Icon(Icons.zoom_out_rounded, size: 20, color: textDark),
                    tooltip: 'Zoom Out',
                    onPressed: () {
                      HapticFeedback.selectionClick();
                      if (_pdfViewerController.zoomLevel > 1.0) {
                        _pdfViewerController.zoomLevel = (_pdfViewerController.zoomLevel - 0.25).clamp(1.0, 3.0);
                      }
                    },
                  ),
                  IconButton(
                    icon: Icon(Icons.zoom_in_rounded, size: 20, color: textDark),
                    tooltip: 'Zoom In',
                    onPressed: () {
                      HapticFeedback.selectionClick();
                      _pdfViewerController.zoomLevel = (_pdfViewerController.zoomLevel + 0.25).clamp(1.0, 3.0);
                    },
                  ),
                  const SizedBox(width: 8),
                  // Previous Page
                  IconButton(
                    icon: Icon(Icons.chevron_left_rounded, size: 24, color: textDark),
                    onPressed: _currentPage > 1
                        ? () {
                            HapticFeedback.selectionClick();
                            _pdfViewerController.previousPage();
                          }
                        : null,
                  ),
                  // Next Page
                  IconButton(
                    icon: Icon(Icons.chevron_right_rounded, size: 24, color: textDark),
                    onPressed: _currentPage < _pageCount
                        ? () {
                            HapticFeedback.selectionClick();
                            _pdfViewerController.nextPage();
                          }
                        : null,
                  ),
                ],
              ),
            )
          : null,
      body: Column(
        children: [
          _buildPlazaWatermarkHeader(context),
          Expanded(
            child: _isAiTextMode
                ? _buildCleanQuestionsView(textDark, readerBg)
                : (hasValidFile && !_hasLoadError
                    ? _buildPdfViewer()
                    : _buildDocumentFallbackView(textDark, readerBg)),
          ),
        ],
      ),
    );
  }

  Widget _buildPdfViewer() {
    Widget viewer;

    if (!kIsWeb && _cachedFilePath != null) {
      viewer = SfPdfViewer.file(
        File(_cachedFilePath!),
        controller: _pdfViewerController,
        onPageChanged: (PdfPageChangedDetails details) {
          setState(() => _currentPage = details.newPageNumber);
        },
        onDocumentLoaded: (PdfDocumentLoadedDetails details) {
          setState(() {
            _pageCount = details.document.pages.count;
            _hasLoadError = false;
          });
        },
        onDocumentLoadFailed: (PdfDocumentLoadFailedDetails details) {
          setState(() {
            _hasLoadError = true;
            _errorMessage = details.description;
          });
        },
      );
    } else {
      viewer = SfPdfViewer.network(
        widget.material.fileUrl,
        controller: _pdfViewerController,
        onPageChanged: (PdfPageChangedDetails details) {
          setState(() => _currentPage = details.newPageNumber);
        },
        onDocumentLoaded: (PdfDocumentLoadedDetails details) {
          setState(() {
            _pageCount = details.document.pages.count;
            _hasLoadError = false;
          });
        },
        onDocumentLoadFailed: (PdfDocumentLoadFailedDetails details) {
          setState(() {
            _hasLoadError = true;
            _errorMessage = details.description;
          });
        },
      );
    }

    if (_isNightMode) {
      return ColorFiltered(
        colorFilter: const ColorFilter.matrix([
          -1, 0, 0, 0, 255, // red
          0, -1, 0, 0, 255, // green
          0, 0, -1, 0, 255, // blue
          0, 0, 0, 1, 0, // alpha
        ]),
        child: viewer,
      );
    }

    return viewer;
  }

  Widget _buildDocumentFallbackView(Color textColor, Color bgColor) {
    final plaza = context.plaza;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: _isNightMode ? AppColors.darkSurface : Colors.white,
            borderRadius: BorderRadius.circular(20),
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
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(
                  color: plaza.accent.withValues(alpha: 0.1),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.menu_book_rounded,
                  size: 32,
                  color: plaza.accent,
                ),
              ),
              const SizedBox(height: 16),
              Text(
                widget.material.courseCode,
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w900,
                  color: textColor,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 6),
              Text(
                widget.material.courseTitle,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: textColor.withValues(alpha: 0.8),
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),
              Divider(color: textColor.withValues(alpha: 0.1)),
              const SizedBox(height: 12),
              _buildInfoRow('Material Type', widget.material.materialType.displayName, textColor),
              _buildInfoRow('Session', widget.material.sessionYear, textColor),
              _buildInfoRow('Faculty', widget.material.faculty, textColor),
              _buildInfoRow('Department', widget.material.department, textColor),
              _buildInfoRow('Uploaded By', '${widget.material.uploaderName} (${widget.material.uploaderRole})', textColor),
              if (widget.material.description.isNotEmpty) ...[
                const SizedBox(height: 12),
                Text(
                  widget.material.description,
                  style: TextStyle(fontSize: 12, fontStyle: FontStyle.italic, color: textColor.withValues(alpha: 0.7)),
                  textAlign: TextAlign.center,
                ),
              ],
              const SizedBox(height: 20),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.amber.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.amber.withValues(alpha: 0.3)),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.info_outline_rounded, color: Colors.amber, size: 20),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        _hasLoadError
                            ? 'PDF preview could not be streamed (${_errorMessage ?? 'Network timeout'}). Tap to retry or open when online.'
                            : 'This verified course handout has been indexed. Digital PDF upload from the Course Rep is processing.',
                        style: TextStyle(fontSize: 11, color: textColor),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildInfoRow(String label, String value, Color textColor) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: TextStyle(fontSize: 12, color: textColor.withValues(alpha: 0.6))),
          Text(value, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: textColor)),
        ],
      ),
    );
  }

  // ── Official Plaza Clean Watermark Header ──
  Widget _buildPlazaWatermarkHeader(BuildContext context) {
    final plaza = context.plaza;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        color: _isNightMode ? const Color(0xFF1E1E2C) : const Color(0xFFF1F5F9),
        border: Border(
          bottom: BorderSide(
            color: _isNightMode ? Colors.white12 : Colors.black.withValues(alpha: 0.06),
          ),
        ),
      ),
      child: Row(
        children: [
          Icon(Icons.shield_outlined, size: 14, color: plaza.accent),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'PLAZA VERIFIED ARCHIVE • FREE STUDENT RESOURCE',
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.4,
                color: plaza.accent,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          if (widget.material.isVerified) ...[
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: Colors.green.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(4),
              ),
              child: const Text(
                'VERIFIED',
                style: TextStyle(fontSize: 9, fontWeight: FontWeight.w800, color: Colors.green),
              ),
            ),
          ] else ...[
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: Colors.amber.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(4),
              ),
              child: const Text(
                'COMMUNITY',
                style: TextStyle(fontSize: 9, fontWeight: FontWeight.w800, color: Colors.amber),
              ),
            ),
          ],
        ],
      ),
    );
  }

  // ── AI Clean Text & Questions Mode ──
  Widget _buildCleanQuestionsView(Color textColor, Color bgColor) {
    final plaza = context.plaza;
    final questionsText = widget.material.contentText?.trim() ?? '';
    final hasExtractedText = questionsText.isNotEmpty;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 80),
      children: [
        // Exam Metadata Card
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: _isNightMode ? const Color(0xFF1E1E2C) : Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: _isNightMode ? Colors.white12 : Colors.black.withValues(alpha: 0.08),
            ),
          ),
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
                      widget.material.courseCode,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w900,
                        color: plaza.accent,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    widget.material.sessionYear,
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: textColor),
                  ),
                  const Spacer(),
                  Icon(Icons.auto_awesome_rounded, size: 14, color: plaza.accent),
                  const SizedBox(width: 4),
                  Text(
                    'AI Clean Text',
                    style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: plaza.accent),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                widget.material.courseTitle,
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: textColor),
              ),
              const SizedBox(height: 4),
              Text(
                '${widget.material.faculty} • ${widget.material.department} (${widget.material.level})',
                style: TextStyle(fontSize: 11, color: textColor.withValues(alpha: 0.65)),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        if (hasExtractedText) ...[
          // Render questions outline
          Padding(
            padding: const EdgeInsets.only(left: 4, bottom: 8),
            child: Text(
              'Transcribed Exam Questions & Topics',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w800,
                color: textColor,
              ),
            ),
          ),
          ..._parseQuestionsIntoCards(questionsText, textColor, plaza.accent),
        ] else ...[
          // Fallback guidance when text was not OCR'd
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: _isNightMode ? const Color(0xFF1E1E2C) : Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: _isNightMode ? Colors.white12 : Colors.black.withValues(alpha: 0.08),
              ),
            ),
            child: Column(
              children: [
                Icon(Icons.document_scanner_rounded, size: 40, color: plaza.accent),
                const SizedBox(height: 12),
                Text(
                  'Original Exam Paper Available in PDF View',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: textColor),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 8),
                Text(
                  'Switch to the "PDF" tab to read the full high-resolution exam sheet, or tap below to ask the AI Study Buddy to explain any topic from ${widget.material.courseCode}.',
                  style: TextStyle(fontSize: 12, color: textColor.withValues(alpha: 0.7)),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 16),
                ElevatedButton.icon(
                  onPressed: () => _openAiStudySolver(context),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: plaza.accent,
                    foregroundColor: Colors.black,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                  icon: const Icon(Icons.auto_awesome_rounded, size: 16),
                  label: const Text('Ask AI Study Assistant', style: TextStyle(fontWeight: FontWeight.w800)),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  List<Widget> _parseQuestionsIntoCards(String text, Color textColor, Color accent) {
    final List<Widget> cards = [];

    int qIndex = 1;
    for (final block in examBlocks(text)) {
      final cleanLine = block.text;
      if (block.isHeading) {
        cards.add(Padding(
          padding: const EdgeInsets.fromLTRB(4, 8, 4, 12),
          child: Text(cleanLine, style: TextStyle(fontSize: 13, height: 1.45, fontWeight: FontWeight.w700, color: textColor)),
        ));
        continue;
      }

      cards.add(
        Container(
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: _isNightMode ? const Color(0xFF1E1E2C) : Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: _isNightMode ? Colors.white12 : Colors.black.withValues(alpha: 0.06),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 22,
                    height: 22,
                    decoration: BoxDecoration(
                      color: accent.withValues(alpha: 0.15),
                      shape: BoxShape.circle,
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      block.number.isEmpty ? '$qIndex' : block.number,
                      style: TextStyle(fontSize: 11, fontWeight: FontWeight.w900, color: accent),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      block.number.isEmpty ? 'Exam Question / Topic' : 'Question ${block.number}',
                      style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: accent),
                    ),
                  ),
                  IconButton(
                    icon: Icon(Icons.copy_rounded, size: 16, color: textColor.withValues(alpha: 0.6)),
                    tooltip: 'Copy Question',
                    onPressed: () {
                      Clipboard.setData(ClipboardData(text: cleanLine));
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Question copied to clipboard! 📋')),
                      );
                    },
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                cleanLine,
                style: TextStyle(fontSize: 13, height: 1.4, color: textColor),
              ),
              const SizedBox(height: 12),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton.icon(
                  onPressed: () => _openAiStudySolver(context, initialQuestion: cleanLine),
                  style: TextButton.styleFrom(
                    backgroundColor: accent.withValues(alpha: 0.12),
                    foregroundColor: accent,
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                  ),
                  icon: const Icon(Icons.auto_awesome_rounded, size: 14),
                  label: const Text(
                    'Solve & Explain',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
      qIndex++;
    }

    return cards;
  }

  // ── AI Study Solver Bottom Sheet ──
  void _openAiStudySolver(BuildContext context, {String? initialQuestion}) {
    HapticFeedback.lightImpact();
    final plaza = context.plaza;
    final textController = TextEditingController(text: initialQuestion ?? '');
    String selectedMode = 'step-by-step';
    bool isLoading = false;
    String? solutionResult;
    String? errorText;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: _isNightMode ? const Color(0xFF191924) : Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            final bottomPadding = MediaQuery.of(ctx).viewInsets.bottom;
            final sheetText = _isNightMode ? Colors.white70 : const Color(0xFF222222);

            return Padding(
              padding: EdgeInsets.fromLTRB(20, 16, 20, 20 + bottomPadding),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Handle Bar
                    Center(
                      child: Container(
                        width: 40,
                        height: 4,
                        decoration: BoxDecoration(
                          color: sheetText.withValues(alpha: 0.2),
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Header
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: plaza.accent.withValues(alpha: 0.15),
                            shape: BoxShape.circle,
                          ),
                          child: Icon(Icons.auto_awesome_rounded, color: plaza.accent, size: 20),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Plaza AI Study Assistant',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w900,
                                  color: sheetText,
                                ),
                              ),
                              Text(
                                '${widget.material.courseCode} • ${widget.material.courseTitle}',
                                style: TextStyle(fontSize: 11, color: sheetText.withValues(alpha: 0.65)),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          icon: Icon(Icons.close_rounded, color: sheetText),
                          onPressed: () => Navigator.pop(sheetContext),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),

                    // Mode Selector Chips
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          _buildModeChip('step-by-step', 'Step-by-Step Answer', selectedMode, (m) {
                            setModalState(() => selectedMode = m);
                          }, plaza.accent, sheetText),
                          const SizedBox(width: 8),
                          _buildModeChip('marking-tips', 'Marking Scheme Tips', selectedMode, (m) {
                            setModalState(() => selectedMode = m);
                          }, plaza.accent, sheetText),
                          const SizedBox(width: 8),
                          _buildModeChip('summary', 'Key Formulas & Summary', selectedMode, (m) {
                            setModalState(() => selectedMode = m);
                          }, plaza.accent, sheetText),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),

                    // Question TextField
                    TextField(
                      controller: textController,
                      maxLines: 3,
                      minLines: 2,
                      style: TextStyle(fontSize: 13, color: sheetText),
                      decoration: InputDecoration(
                        hintText: 'Enter an exam question or topic from this paper...',
                        hintStyle: TextStyle(fontSize: 13, color: sheetText.withValues(alpha: 0.5)),
                        filled: true,
                        fillColor: _isNightMode ? const Color(0xFF222230) : const Color(0xFFF6F8FA),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide.none,
                        ),
                        contentPadding: const EdgeInsets.all(12),
                      ),
                    ),
                    const SizedBox(height: 14),

                    // Solve Button
                    SizedBox(
                      width: double.infinity,
                      height: 46,
                      child: ElevatedButton.icon(
                        onPressed: isLoading
                            ? null
                            : () async {
                                final q = textController.text.trim();
                                if (q.isEmpty) {
                                  setModalState(() => errorText = 'Please type or paste a question.');
                                  return;
                                }

                                setModalState(() {
                                  isLoading = true;
                                  errorText = null;
                                  solutionResult = null;
                                });
                                HapticFeedback.mediumImpact();

                                try {
                                  final explanation = await ref.read(academicRepositoryProvider).solveQuestion(
                                        courseCode: widget.material.courseCode,
                                        courseTitle: widget.material.courseTitle,
                                        question: q,
                                        mode: selectedMode,
                                        campusId: widget.material.campusId,
                                      );

                                  setModalState(() {
                                    isLoading = false;
                                    solutionResult = explanation;
                                  });
                                } catch (e) {
                                  setModalState(() {
                                    isLoading = false;
                                    errorText = 'Could not generate solution: $e';
                                  });
                                }
                              },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: plaza.accent,
                          foregroundColor: Colors.black,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                          elevation: 0,
                        ),
                        icon: isLoading
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(strokeWidth: 2, color: Colors.black),
                              )
                            : const Icon(Icons.bolt_rounded, size: 18),
                        label: Text(
                          isLoading ? 'Analyzing Question...' : 'Generate Exam Solution',
                          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
                        ),
                      ),
                    ),

                    if (errorText != null) ...[
                      const SizedBox(height: 10),
                      Text(errorText!, style: const TextStyle(color: Colors.redAccent, fontSize: 12)),
                    ],

                    // Render Generated Solution
                    if (solutionResult != null) ...[
                      const SizedBox(height: 16),
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: _isNightMode ? const Color(0xFF222230) : const Color(0xFFF8FAFC),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: _isNightMode ? Colors.white12 : Colors.black.withValues(alpha: 0.07),
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Icon(Icons.check_circle_rounded, size: 16, color: Colors.green.shade400),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: Text(
                                    'Model Examination Explanation',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w800,
                                      color: sheetText,
                                    ),
                                  ),
                                ),
                                IconButton(
                                  icon: const Icon(Icons.copy_rounded, size: 16),
                                  tooltip: 'Copy Explanation',
                                  onPressed: () {
                                    Clipboard.setData(ClipboardData(text: solutionResult!));
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(content: Text('Explanation copied! 📋')),
                                    );
                                  },
                                ),
                              ],
                            ),
                            const Divider(height: 16),
                            SelectableText(
                              solutionResult!,
                              style: TextStyle(
                                fontSize: 13,
                                height: 1.5,
                                color: sheetText,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildModeChip(
    String modeKey,
    String label,
    String currentMode,
    Function(String) onSelect,
    Color accent,
    Color textColor,
  ) {
    final isSelected = currentMode == modeKey;
    return GestureDetector(
      onTap: () => onSelect(modeKey),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: isSelected ? accent : (_isNightMode ? Colors.white10 : Colors.black.withValues(alpha: 0.05)),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isSelected ? accent : Colors.transparent,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w700,
            color: isSelected ? Colors.black : textColor,
          ),
        ),
      ),
    );
  }
}
