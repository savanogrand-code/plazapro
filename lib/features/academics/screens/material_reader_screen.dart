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
      bottomNavigationBar: hasValidFile && !_hasLoadError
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
      body: hasValidFile && !_hasLoadError
          ? _buildPdfViewer()
          : _buildDocumentFallbackView(textDark, readerBg),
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
}
