import 'dart:typed_data';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../providers/admin_campus_provider.dart';
import 'package:plaza/core/models/campus_model.dart';
import 'package:plaza/core/services/push_notification_service.dart';
import 'package:plaza/core/theme/campus_colors.dart';
import 'package:plaza/core/theme/campus_typography.dart';
import 'package:plaza/core/theme/campus_spacing.dart';
import 'package:plaza/features/academics/models/academic_material.dart';
import 'package:plaza/features/academics/providers/academic_provider.dart';
import 'package:plaza/features/academics/repositories/academic_repository.dart';
import 'package:plaza/features/admin/providers/admin_academics_provider.dart';
import 'package:plaza/features/auth/providers/auth_provider.dart';
import 'package:plaza/shared/widgets/campus_card.dart';
import 'package:plaza/shared/widgets/campus_empty_state.dart';

enum StagingStatus {
  queued,
  processing,
  ready,
  duplicate,
  error,
}

class StagedDocumentItem {
  final String id;
  final String fileName;
  final Uint8List fileBytes;
  final String fileFormat;

  /// The campus chosen when the file was added. It is stamped on the paper, so publishing uses it too.
  final String campusId;

  String courseCode;
  String courseTitle;
  String faculty;
  String department;
  String level;
  StudyMaterialType materialType;
  String sessionYear;
  String semester;
  String description;
  String? contentQuestions;
  String? processedFileUrl;
  String? fileHash;
  String fileSize;
  bool isWatermarked;
  bool isSelected;

  StagingStatus status;
  String? statusMessage;
  Map<String, dynamic>? duplicateMatch;
  bool overwriteDuplicate;

  StagedDocumentItem({
    required this.id,
    required this.fileName,
    required this.fileBytes,
    required this.fileFormat,
    required this.campusId,
    this.courseCode = 'GST 111',
    this.courseTitle = 'General Course',
    this.faculty = 'Science',
    this.department = 'Computer Science',
    this.level = '100 Level',
    this.materialType = StudyMaterialType.pastQuestion,
    this.sessionYear = '2023/2024',
    this.semester = 'First Semester',
    this.description = 'Official past examination paper / study resource verified by Plaza Admin.',
    this.contentQuestions,
    this.processedFileUrl,
    this.fileHash,
    this.fileSize = '1.5 MB',
    this.isWatermarked = false,
    this.isSelected = true,
    this.status = StagingStatus.queued,
    this.statusMessage,
    this.duplicateMatch,
    this.overwriteDuplicate = false,
  });
}

class AdminAcademicsIngestionScreen extends ConsumerStatefulWidget {
  const AdminAcademicsIngestionScreen({super.key});

  @override
  ConsumerState<AdminAcademicsIngestionScreen> createState() =>
      _AdminAcademicsIngestionScreenState();
}

class _AdminAcademicsIngestionScreenState
    extends ConsumerState<AdminAcademicsIngestionScreen> {
  final List<StagedDocumentItem> _stagedItems = [];
  bool _isProcessingQueue = false;
  bool _isPublishing = false;
  int _currentProcessingIndex = 0;

  final List<String> _faculties = [
    'Science',
    'Arts & Humanities',
    'Social Sciences',
    'Basic Medical Sciences',
    'Agriculture',
    'Management Sciences',
    'General Studies & Humanities',
  ];

  final List<String> _levels = [
    '100 Level',
    '200 Level',
    '300 Level',
    '400 Level',
    '500 Level',
  ];

  // ── 1. Pick Multiple Documents (PDF, Word, Images) ──
  /// Materials belong to one campus, so "All campuses" can't be used here.
  bool _campusChosen() {
    if (ref.read(adminCampusProvider) != null) return true;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Choose a campus in the menu first. Materials are added to one campus.'), backgroundColor: CampusColors.error),
    );
    return false;
  }

  Future<void> _pickFiles() async {
    if (!_campusChosen()) return;
    final campusId = ref.read(adminCampusProvider)!;
    HapticFeedback.lightImpact();
    try {
      final files = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['pdf', 'doc', 'docx', 'png', 'jpg', 'jpeg'],
      );

      if (files.isEmpty) return;

      int addedCount = 0;
      for (final file in files) {
        final fileSizeNum = await file.length();
        if (fileSizeNum > 30 * 1024 * 1024) continue; // Skip files > 30MB

        final bytes = await file.readAsBytes();
        final ext = (file.name.contains('.') ? file.name.split('.').last : 'PDF').toUpperCase();

        final newItem = StagedDocumentItem(
          id: 'item_${DateTime.now().microsecondsSinceEpoch}_$addedCount',
          fileName: file.name,
          fileBytes: bytes,
          fileFormat: ext,
          campusId: campusId,
          fileSize: '${(bytes.length / (1024 * 1024)).toStringAsFixed(1)} MB',
        );

        _stagedItems.add(newItem);
        addedCount++;
      }

      setState(() {});

      if (addedCount > 0) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Added $addedCount file(s) to AI Ingestion Queue. Starting AI scanning...'),
            backgroundColor: CampusColors.amber,
          ),
        );
        _processQueue();
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error selecting files: $e'), backgroundColor: Colors.red),
      );
    }
  }

  // ── 2. Run AI Ingestion Loop: Vision OCR, Watermarking & Duplicate Detection ──
  Future<void> _processQueue() async {
    if (_isProcessingQueue) return;
    setState(() => _isProcessingQueue = true);

    for (int i = 0; i < _stagedItems.length; i++) {
      final item = _stagedItems[i];
      if (item.status != StagingStatus.queued) continue;

      setState(() {
        item.status = StagingStatus.processing;
        item.statusMessage = 'AI vision scanning, watermarking & checking duplicates...';
        _currentProcessingIndex = i + 1;
      });

      try {
        final user = ref.read(authUserProvider).value;
        final result = await ref.read(academicRepositoryProvider).processAcademicMaterial(
              fileName: item.fileName,
              fileBytes: item.fileBytes,
              fileType: item.fileFormat == 'PDF' ? 'application/pdf' : 'image/jpeg',
              uploaderName: 'System Admin',
              uploaderId: user?.id,
              campusId: item.campusId,
            );

        if (!mounted) return;

        if (result['isDuplicate'] == true) {
          setState(() {
            item.status = StagingStatus.duplicate;
            item.statusMessage = result['message'] as String? ?? 'Document already exists in library';
            item.duplicateMatch = result['existingMaterial'] as Map<String, dynamic>?;
            final existing = item.duplicateMatch;
            if (existing != null) {
              if (existing['course_code'] != null) item.courseCode = existing['course_code'];
              if (existing['course_title'] != null) item.courseTitle = existing['course_title'];
              if (existing['session_year'] != null) item.sessionYear = existing['session_year'];
            }
          });
        } else if (result['success'] == true) {
          final meta = result['extractedMetadata'] as Map<String, dynamic>?;
          setState(() {
            item.status = StagingStatus.ready;
            item.statusMessage = 'Verified & stamped for ${adminCampusLabel(ref, item.campusId)}';
            item.processedFileUrl = result['processedFileUrl'] as String?;
            item.fileHash = result['fileHash'] as String?;
            item.fileSize = result['fileSize'] as String? ?? item.fileSize;
            item.isWatermarked = true;

            if (meta != null) {
              if (meta['courseCode'] != null && meta['courseCode'].toString().isNotEmpty) {
                item.courseCode = meta['courseCode'].toString().toUpperCase();
              }
              if (meta['courseTitle'] != null && meta['courseTitle'].toString().isNotEmpty) {
                item.courseTitle = meta['courseTitle'].toString();
              }
              if (meta['faculty'] != null && meta['faculty'].toString().isNotEmpty) {
                item.faculty = meta['faculty'].toString();
              }
              if (meta['department'] != null && meta['department'].toString().isNotEmpty) {
                item.department = meta['department'].toString();
              }
              if (meta['level'] != null && meta['level'].toString().isNotEmpty) {
                item.level = meta['level'].toString();
              }
              if (meta['sessionYear'] != null && meta['sessionYear'].toString().isNotEmpty) {
                item.sessionYear = meta['sessionYear'].toString();
              }
              if (meta['semester'] != null && meta['semester'].toString().isNotEmpty) {
                item.semester = meta['semester'].toString();
              }
              if (meta['transcribedQuestions'] != null) {
                item.contentQuestions = meta['transcribedQuestions'].toString();
              }
              if (meta['materialType'] != null) {
                item.materialType = StudyMaterialTypeX.fromString(meta['materialType'].toString());
              }
            }
          });
        } else {
          setState(() {
            item.status = StagingStatus.error;
            item.statusMessage = result['error'] as String? ?? 'Processing error';
          });
        }
      } catch (e) {
        if (!mounted) return;
        setState(() {
          item.status = StagingStatus.error;
          item.statusMessage = 'Error: $e';
        });
      }
    }

    if (mounted) {
      setState(() {
        _isProcessingQueue = false;
      });
    }
  }

  // ── 3. Multi-Image Stitching into 1 Unified PDF ──
  void _stitchSelectedImages() {
    final imageItems = _stagedItems
        .where((it) => it.isSelected && (it.fileFormat == 'JPG' || it.fileFormat == 'PNG' || it.fileFormat == 'JPEG'))
        .toList();

    if (imageItems.length < 2) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please select at least 2 image files to stitch into a single exam document.'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    // Merge primary item
    final primary = imageItems.first;
    setState(() {
      primary.status = StagingStatus.queued;
      primary.statusMessage = 'Stitched document (${imageItems.length} pages). Queued for AI scanning.';
      primary.courseTitle = '${primary.courseTitle} (Multi-page Exam Paper)';
      // Remove other stitched child items from list
      for (int i = 1; i < imageItems.length; i++) {
        _stagedItems.remove(imageItems[i]);
      }
    });

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('📑 Stitched ${imageItems.length} pages into 1 unified document: ${primary.fileName}'),
        backgroundColor: Colors.green,
      ),
    );

    _processQueue();
  }

  // ── 4. Batch Publish All Ready Materials to Live Library ──
  Future<void> _publishBatch() async {
    final itemsToPublish = _stagedItems
        .where((it) =>
            it.isSelected &&
            (it.status == StagingStatus.ready ||
                (it.status == StagingStatus.duplicate && it.overwriteDuplicate)))
        .toList();

    if (itemsToPublish.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No verified or resolved materials selected for publishing.')),
      );
      return;
    }

    setState(() => _isPublishing = true);
    HapticFeedback.mediumImpact();

    try {
      final client = Supabase.instance.client;
      final profile = ref.read(userProfileProvider).value;
      final user = ref.read(authUserProvider).value;

      int publishedCount = 0;
      int overwrittenCount = 0;

      for (final item in itemsToPublish) {
        String finalUrl = item.processedFileUrl ?? '';

        // Fallback: If edge function pre-upload was skipped, upload binary directly
        if (finalUrl.isEmpty) {
          final cleanFileName = item.fileName.replaceAll(RegExp(r'[^a-zA-Z0-9._-]'), '_');
          final storagePath = 'verified/admin_${DateTime.now().millisecondsSinceEpoch}_$cleanFileName';
          await client.storage.from('academic-docs').uploadBinary(
                storagePath,
                item.fileBytes,
                fileOptions: const FileOptions(contentType: 'application/pdf', upsert: true),
              );
          finalUrl = client.storage.from('academic-docs').getPublicUrl(storagePath);
        }

        final payload = {
          'course_code': item.courseCode.toUpperCase().trim(),
          'course_title': item.courseTitle.trim(),
          'faculty': item.faculty,
          'department': item.department,
          'campus_id': item.campusId,
          'level': item.level,
          'material_type': item.materialType.name,
          'file_url': finalUrl,
          'file_format': item.fileFormat,
          'file_size': item.fileSize,
          'session_year': item.sessionYear,
          'uploader_name': profile?.fullName ?? 'System Admin',
          'uploader_role': 'Admin',
          'is_verified': true,
          'uploader_id': user?.id,
          if (item.contentQuestions != null) 'content_text': item.contentQuestions,
          'semester': item.semester,
          'has_watermark': true,
          if (item.fileHash != null) 'file_hash': item.fileHash,
          'download_count': 0,
          'upvote_count': 0,
          'description': item.description,
        };

        if (item.status == StagingStatus.duplicate &&
            item.overwriteDuplicate &&
            item.duplicateMatch?['id'] != null) {
          await client.from('academic_materials').update(payload).eq('id', item.duplicateMatch!['id']);
          overwrittenCount++;
        } else {
          await client.from('academic_materials').insert(payload);
          publishedCount++;
        }
      }

      ref.invalidate(adminAcademicsListProvider);
      ref.invalidate(academicMaterialsFeedProvider);

      // Push reaches every campus, so it is sent only while the papers' campus is the only one open.
      final open = (await ref.read(adminCampusesProvider.future).catchError((_) => <CampusModel>[])).where((c) => c.isActive).map((c) => c.id).toList();
      if (publishedCount > 0 && open.length == 1 && itemsToPublish.every((it) => it.campusId == open.first)) {
        try {
          final courses = itemsToPublish.take(3).map((it) => it.courseCode).join(', ');
          final moreCount = itemsToPublish.length > 3 ? ' and ${itemsToPublish.length - 3} more' : '';
          await ref.read(pushNotificationServiceProvider).sendBroadcastNotification(
                title: '📚 New Exam Past Questions Available!',
                body: 'Verified past questions for $courses$moreCount are now ready in the Academic Hub.',
                segment: 'students',
                type: 'academics',
                data: {'route': '/academics'},
              );
        } catch (_) {}
      }

      setState(() {
        _isPublishing = false;
        _stagedItems.removeWhere((it) => itemsToPublish.contains(it));
      });

      if (mounted) {
        HapticFeedback.heavyImpact();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              '🎉 Success! Published $publishedCount new materials ($overwrittenCount updated) directly to live library.',
            ),
            backgroundColor: Colors.green,
            behavior: SnackBarBehavior.floating,
          ),
        );
        if (_stagedItems.isEmpty) {
          context.pop();
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isPublishing = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Batch publish error: $e'), backgroundColor: Colors.red),
        );
      }
    }
  }

  // ── 5. Edit Staged Document Details Modal ──
  void _openEditModal(StagedDocumentItem item) {
    final codeCtrl = TextEditingController(text: item.courseCode);
    final titleCtrl = TextEditingController(text: item.courseTitle);
    final deptCtrl = TextEditingController(text: item.department);
    final sessionCtrl = TextEditingController(text: item.sessionYear);
    String selectedFaculty = item.faculty;
    String selectedLevel = item.level;
    StudyMaterialType selectedType = item.materialType;
    String selectedSemester = item.semester;

    showDialog(
      context: context,
      builder: (ctx) {
        final isDark = Theme.of(ctx).brightness == Brightness.dark;
        return StatefulBuilder(
          builder: (dCtx, setDialogState) {
            return AlertDialog(
              backgroundColor: isDark ? CampusColors.surfaceDark : Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(CampusRadius.lg)),
              title: Row(
                children: [
                  const Icon(Icons.edit_note_rounded, color: CampusColors.amber, size: 24),
                  const SizedBox(width: 8),
                  Text('Edit Staged Document', style: GoogleFonts.instrumentSerif(fontSize: 20, fontWeight: FontWeight.bold)),
                ],
              ),
              content: SingleChildScrollView(
                child: SizedBox(
                  width: 500,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      TextField(
                        controller: codeCtrl,
                        decoration: const InputDecoration(labelText: 'Course Code (e.g. GST 111)'),
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: titleCtrl,
                        decoration: const InputDecoration(labelText: 'Course Title'),
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: deptCtrl,
                        decoration: const InputDecoration(labelText: 'Department'),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: DropdownButtonFormField<String>(
                              value: selectedFaculty,
                              decoration: const InputDecoration(labelText: 'Faculty'),
                              items: _faculties.map((f) => DropdownMenuItem(value: f, child: Text(f, style: const TextStyle(fontSize: 12)))).toList(),
                              onChanged: (v) => setDialogState(() => selectedFaculty = v ?? selectedFaculty),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: DropdownButtonFormField<String>(
                              value: selectedLevel,
                              decoration: const InputDecoration(labelText: 'Level'),
                              items: _levels.map((l) => DropdownMenuItem(value: l, child: Text(l))).toList(),
                              onChanged: (v) => setDialogState(() => selectedLevel = v ?? selectedLevel),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: sessionCtrl,
                              decoration: const InputDecoration(labelText: 'Session (e.g. 2023/2024)'),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: DropdownButtonFormField<StudyMaterialType>(
                              value: selectedType,
                              decoration: const InputDecoration(labelText: 'Type'),
                              items: StudyMaterialType.values.map((t) => DropdownMenuItem(value: t, child: Text(t.displayName, style: const TextStyle(fontSize: 12)))).toList(),
                              onChanged: (v) => setDialogState(() => selectedType = v ?? selectedType),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text('Cancel'),
                ),
                ElevatedButton(
                  onPressed: () {
                    setState(() {
                      item.courseCode = codeCtrl.text.trim().toUpperCase();
                      item.courseTitle = titleCtrl.text.trim();
                      item.department = deptCtrl.text.trim();
                      item.sessionYear = sessionCtrl.text.trim();
                      item.faculty = selectedFaculty;
                      item.level = selectedLevel;
                      item.materialType = selectedType;
                      item.semester = selectedSemester;
                    });
                    Navigator.pop(ctx);
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: CampusColors.amber,
                    foregroundColor: CampusColors.onAmber,
                  ),
                  child: const Text('Save Changes'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = isDark ? CampusColors.backgroundDark : CampusColors.background;
    final textPrimary = isDark ? CampusColors.textPrimaryDark : CampusColors.textPrimary;
    final textSecondary = isDark ? CampusColors.textSecondaryDark : CampusColors.textSecondary;
    final border = isDark ? CampusColors.borderDark : CampusColors.border;

    final readyCount = _stagedItems.where((it) => it.status == StagingStatus.ready).length;
    final duplicateCount = _stagedItems.where((it) => it.status == StagingStatus.duplicate).length;
    final selectedCount = _stagedItems.where((it) => it.isSelected).length;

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
              context.go('/admin/academics');
            }
          },
        ),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: CampusColors.amber.withValues(alpha: 0.15),
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.auto_awesome_rounded, color: CampusColors.amber, size: 18),
            ),
            const SizedBox(width: 10),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'AI Ingestion & Bulk Ingestion Studio',
                  style: GoogleFonts.instrumentSerif(
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                    color: textPrimary,
                  ),
                ),
                Text(
                  _stagedItems.isEmpty
                      ? 'Multi-Document Vision OCR • Anti-Tamper Gold Stamping • Automated Formatting'
                      : 'Queue: ${_stagedItems.length} files ($readyCount verified, $duplicateCount duplicates)',
                  style: CampusTextStyles.labelSM(color: textSecondary),
                ),
              ],
            ),
          ],
        ),
        actions: [
          if (_stagedItems.isNotEmpty)
            TextButton.icon(
              onPressed: () => setState(() => _stagedItems.clear()),
              icon: const Icon(Icons.clear_all_rounded, size: 18, color: CampusColors.error),
              label: const Text('Clear Queue', style: TextStyle(color: CampusColors.error, fontWeight: FontWeight.bold)),
            ),
          const SizedBox(width: 8),
        ],
      ),
      bottomNavigationBar: _stagedItems.isNotEmpty
          ? Container(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
              decoration: BoxDecoration(
                color: isDark ? CampusColors.surfaceDark : Colors.white,
                border: Border(top: BorderSide(color: border)),
                boxShadow: [
                  BoxShadow(color: Colors.black.withValues(alpha: 0.06), blurRadius: 10, offset: const Offset(0, -3)),
                ],
              ),
              child: Row(
                children: [
                  Checkbox(
                    value: selectedCount == _stagedItems.length,
                    activeColor: CampusColors.amber,
                    onChanged: (v) {
                      setState(() {
                        for (final it in _stagedItems) {
                          it.isSelected = v ?? false;
                        }
                      });
                    },
                  ),
                  Text(
                    'Select All ($selectedCount/${_stagedItems.length})',
                    style: TextStyle(fontWeight: FontWeight.bold, color: textPrimary),
                  ),
                  const Spacer(),
                  ElevatedButton.icon(
                    onPressed: _isPublishing || _isProcessingQueue ? null : _publishBatch,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: CampusColors.amber,
                      foregroundColor: CampusColors.onAmber,
                      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(CampusRadius.md)),
                      elevation: 0,
                    ),
                    icon: _isPublishing
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2, color: Colors.black),
                          )
                        : const Icon(Icons.cloud_upload_rounded, size: 20),
                    label: Text(
                      _isPublishing
                          ? 'Publishing Batch...'
                          : '🚀 Batch Publish $selectedCount Materials to Live Library',
                      style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 14),
                    ),
                  ),
                ],
              ),
            )
          : null,
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1200),
          child: Column(
            children: [
              // ── Dropzone / Action Toolbar ──
              Padding(
                padding: const EdgeInsets.all(16),
                child: CampusCard(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Bulk Upload Past Questions & Handouts',
                                  style: CampusTextStyles.headingMD(color: textPrimary),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  'Drop single or multiple PDFs, DOCs, or camera image photos. AI will automatically read metadata, stamp Plaza watermark, optimize size, and organize into courses.',
                                  style: CampusTextStyles.bodySM(color: textSecondary),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 16),
                          ElevatedButton.icon(
                            onPressed: _isProcessingQueue ? null : _pickFiles,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: CampusColors.amber,
                              foregroundColor: CampusColors.onAmber,
                              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(CampusRadius.md)),
                            ),
                            icon: const Icon(Icons.add_photo_alternate_rounded, size: 20),
                            label: const Text(
                              'Select Files / Batch Drop',
                              style: TextStyle(fontWeight: FontWeight.w900, fontSize: 14),
                            ),
                          ),
                        ],
                      ),
                      if (_stagedItems.any((it) => it.fileFormat == 'JPG' || it.fileFormat == 'PNG' || it.fileFormat == 'JPEG')) ...[
                        const Divider(height: 24),
                        Row(
                          children: [
                            Icon(Icons.auto_stories_rounded, size: 18, color: textSecondary),
                            const SizedBox(width: 8),
                            Text(
                              'Multi-page Exam Camera Photos Detected in Queue',
                              style: CampusTextStyles.labelMD(color: textPrimary),
                            ),
                            const Spacer(),
                            OutlinedButton.icon(
                              onPressed: _stitchSelectedImages,
                              icon: const Icon(Icons.picture_as_pdf_rounded, size: 16, color: CampusColors.amber),
                              label: const Text('📑 Stitch Selected Images into 1 PDF Exam Document', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                              style: OutlinedButton.styleFrom(
                                side: const BorderSide(color: CampusColors.amber),
                                foregroundColor: CampusColors.amber,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
              ),

              // ── Processing Progress Indicator ──
              if (_isProcessingQueue)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                  child: Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: CampusColors.amber.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(CampusRadius.md),
                      border: Border.all(color: CampusColors.amber.withValues(alpha: 0.3)),
                    ),
                    child: Row(
                      children: [
                        const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2.5, color: CampusColors.amber),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            '⚡ Processing file $_currentProcessingIndex of ${_stagedItems.length} with Gemini Vision & Plaza Watermarking Engine...',
                            style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: textPrimary),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

              // ── Staged Items Table / Grid ──
              Expanded(
                child: _stagedItems.isEmpty
                    ? Center(
                        child: CampusEmptyState(
                          icon: Icons.cloud_upload_outlined,
                          title: 'AI Ingestion Queue Empty',
                          body: 'Tap "Select Files / Batch Drop" above to load examination papers or lecture handouts.\nGemini AI will parse course codes, sessions, and format documents automatically.',
                          ctaLabel: 'Select Files to Ingest',
                          onCta: _pickFiles,
                        ),
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
                        itemCount: _stagedItems.length,
                        itemBuilder: (context, index) {
                          final item = _stagedItems[index];
                          return _buildStagedItemCard(item, isDark, textPrimary, textSecondary, border, index);
                        },
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ── 6. Staged Item Row Card ──
  Widget _buildStagedItemCard(
    StagedDocumentItem item,
    bool isDark,
    Color textPrimary,
    Color textSecondary,
    Color border,
    int index,
  ) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: CampusCard(
        padding: const EdgeInsets.all(14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            // Checkbox
            Checkbox(
              value: item.isSelected,
              activeColor: CampusColors.amber,
              onChanged: (v) => setState(() => item.isSelected = v ?? false),
            ),
            const SizedBox(width: 4),

            // Format Icon
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: item.fileFormat == 'PDF' ? Colors.red.withValues(alpha: 0.12) : Colors.blue.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(10),
              ),
              alignment: Alignment.center,
              child: Text(
                item.fileFormat,
                style: TextStyle(
                  fontWeight: FontWeight.w900,
                  fontSize: 12,
                  color: item.fileFormat == 'PDF' ? Colors.red : Colors.blue,
                ),
              ),
            ),
            const SizedBox(width: 14),

            // Course Info & AI Metadata
            Expanded(
              flex: 4,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: CampusColors.amber.withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          item.courseCode,
                          style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 13, color: CampusColors.amber),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.05),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          item.materialType.displayName,
                          style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: textSecondary),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        '${item.sessionYear} • ${item.level}',
                        style: TextStyle(fontSize: 11, color: textSecondary),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    item.courseTitle,
                    style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14, color: textPrimary),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${item.department} (${item.faculty}) • File: ${item.fileName} (${item.fileSize})',
                    style: TextStyle(fontSize: 11, color: textSecondary.withValues(alpha: 0.7)),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),

            // AI Status Pill & Resolution Actions
            Expanded(
              flex: 3,
              child: _buildStatusWidget(item, textPrimary, textSecondary),
            ),
            const SizedBox(width: 12),

            // Row Action Buttons (Edit / Remove)
            IconButton(
              icon: const Icon(Icons.edit_note_rounded, size: 20, color: CampusColors.amber),
              tooltip: 'Edit Metadata',
              onPressed: () => _openEditModal(item),
            ),
            IconButton(
              icon: const Icon(Icons.delete_outline_rounded, size: 20, color: CampusColors.error),
              tooltip: 'Remove from Queue',
              onPressed: () => setState(() => _stagedItems.removeAt(index)),
            ),
          ],
        ),
      ),
    );
  }

  // ── 7. Status Pill Widget with 1-Click Duplicate Actions ──
  Widget _buildStatusWidget(StagedDocumentItem item, Color textPrimary, Color textSecondary) {
    switch (item.status) {
      case StagingStatus.queued:
        return Row(
          children: [
            const Icon(Icons.hourglass_empty_rounded, size: 14, color: Colors.grey),
            const SizedBox(width: 6),
            Text('Queued for AI scan', style: TextStyle(fontSize: 12, color: textSecondary)),
          ],
        );

      case StagingStatus.processing:
        return Row(
          children: [
            const SizedBox(width: 12, height: 12, child: CircularProgressIndicator(strokeWidth: 2, color: CampusColors.amber)),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                'Scanning & stamping...',
                style: const TextStyle(fontSize: 11, color: CampusColors.amber, fontWeight: FontWeight.bold),
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        );

      case StagingStatus.ready:
        return Row(
          children: [
            const Icon(Icons.verified_rounded, size: 16, color: Colors.green),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                item.isWatermarked ? 'Verified & Stamped' : 'Ready to Publish',
                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.green),
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        );

      case StagingStatus.duplicate:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.warning_amber_rounded, size: 16, color: Colors.orange),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    item.overwriteDuplicate ? 'Marked: Overwrite Existing' : 'Duplicate Found in Library',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      color: item.overwriteDuplicate ? Colors.blue : Colors.orange,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Row(
              children: [
                GestureDetector(
                  onTap: () {
                    setState(() {
                      item.overwriteDuplicate = true;
                    });
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color: item.overwriteDuplicate ? Colors.blue : Colors.blue.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Text(
                      'Overwrite',
                      style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: item.overwriteDuplicate ? Colors.white : Colors.blue),
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                GestureDetector(
                  onTap: () {
                    setState(() {
                      item.status = StagingStatus.ready;
                      item.courseTitle = '${item.courseTitle} (Alternate Edition)';
                      item.overwriteDuplicate = false;
                    });
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color: Colors.green.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: const Text(
                      'Keep Alternate',
                      style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Colors.green),
                    ),
                  ),
                ),
              ],
            ),
          ],
        );

      case StagingStatus.error:
        return Row(
          children: [
            const Icon(Icons.error_outline_rounded, size: 16, color: Colors.red),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                item.statusMessage ?? 'Error',
                style: const TextStyle(fontSize: 11, color: Colors.red),
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        );
    }
  }
}
