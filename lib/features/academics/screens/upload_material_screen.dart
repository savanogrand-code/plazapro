import 'dart:async';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show FunctionException;

import 'package:plaza/core/theme/app_theme.dart';
import 'package:plaza/core/theme/app_spacing.dart';
import 'package:plaza/core/providers/campus_provider.dart';
import 'package:plaza/core/theme/campus_colors.dart';
import 'package:plaza/features/auth/providers/auth_provider.dart';
import '../models/academic_material.dart';
import '../providers/academic_provider.dart';
import '../repositories/academic_repository.dart';
import '../utils/clean_photo.dart';
import '../utils/exam_text.dart';
import 'check_paper_screen.dart';

class UploadMaterialScreen extends ConsumerStatefulWidget {
  const UploadMaterialScreen({super.key});

  @override
  ConsumerState<UploadMaterialScreen> createState() => _UploadMaterialScreenState();
}

class _UploadMaterialScreenState extends ConsumerState<UploadMaterialScreen> {
  final _formKey = GlobalKey<FormState>();
  final _codeController = TextEditingController();
  final _titleController = TextEditingController();
  final _departmentController = TextEditingController();
  final _yearController = TextEditingController(text: '2024/2025 First Semester');
  final _descController = TextEditingController();

  String _faculty = 'Science';
  String _level = '100 Level';
  StudyMaterialType _materialType = StudyMaterialType.pastQuestion;
  bool _isSubmitting = false;
  bool _isScanning = false;
  bool _isWatermarkedCleanPaper = false;
  String? _scannedMessage;

  // Processed Document Attributes
  String? _pickedFileName;
  Uint8List? _fileBytes;
  String _fileFormat = 'PDF';
  String _fileSize = '0 KB';
  String? _processedFileUrl;
  String? _fileHash;
  String? _contentQuestions;
  String _semester = 'First Semester';

  /// The photos of a paper, in page order. Empty for a PDF.
  List<Uint8List> _photos = const [];

  /// The questions the AI typed out of the photos; empty when the photos themselves were stamped.
  String _paperText = '';
  bool _readTwice = true;
  bool _paperChecked = false;
  List<PaperDrawing> _drawings = const [];
  Map<String, dynamic>? _paper;

  /// What the clean paper was last made from. It is made again when the person changes any of it.
  String _madeFrom = '';

  Map<String, String> get _details => {
        'courseCode': _codeController.text.trim(),
        'courseTitle': _titleController.text.trim(),
        'faculty': _faculty,
        'department': _departmentController.text.trim(),
        'level': _level,
        'sessionYear': _yearController.text.trim(),
        'semester': _yearController.text.toLowerCase().contains('second') ? 'Second Semester' : 'First Semester',
        'materialType': _materialType.name,
      };
  String get _fingerprint => '$_paperText|$_details|${[for (final d in _drawings) d.toJson()]}';

  final List<String> _faculties = [
    'Science',
    'Arts & Humanities',
    'Social Sciences',
    'Basic Medical Sciences',
    'Agriculture',
    'Management Sciences',
  ];

  final List<String> _levels = [
    '100 Level',
    '200 Level',
    '300 Level',
    '400 Level',
    '500 Level',
  ];

  @override
  void dispose() {
    _codeController.dispose();
    _titleController.dispose();
    _departmentController.dispose();
    _yearController.dispose();
    _descController.dispose();
    super.dispose();
  }

  // ── 1. Pick PDF / Document File ──
  Future<void> _pickDocument() async {
    HapticFeedback.lightImpact();
    try {
      final files = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['pdf', 'doc', 'docx', 'ppt', 'pptx', 'png', 'jpg', 'jpeg'],
      );

      if (files.isNotEmpty) {
        final file = files.first;
        // Several photos are the pages of one paper
        final photos = [for (final f in files) if (RegExp(r'\.(jpe?g|png)$', caseSensitive: false).hasMatch(f.name)) f];
        final fileSizeNum = await file.length();

        if (fileSizeNum > 25 * 1024 * 1024) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('⚠️ File exceeds 25MB limit. Please compress or select a smaller file.'),
                backgroundColor: Colors.orange,
              ),
            );
          }
          return;
        }

        final bytes = await file.readAsBytes();
        final ext = (file.name.contains('.') ? file.name.split('.').last : 'PDF').toUpperCase();

        await _processDocumentWithPlazaAI(
          fileName: file.name,
          bytes: bytes,
          fileType: ext == 'PDF' ? 'application/pdf' : 'image/jpeg',
          fileFormat: ext,
          photos: photos.length == files.length ? [bytes, for (final f in photos.skip(1)) await f.readAsBytes()] : photos.contains(file) ? [bytes] : const [],
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error selecting file: $e'), backgroundColor: Colors.red),
        );
      }
    }
  }

  // ── 2. Snap Exam Paper via Camera ──
  Future<void> _snapExamPaper() async {
    HapticFeedback.lightImpact();
    try {
      final picker = ImagePicker();
      final pages = <Uint8List>[];
      while (true) {
        final image = await picker.pickImage(source: ImageSource.camera, imageQuality: 92, maxWidth: 2048);
        if (image != null) pages.add(await image.readAsBytes());
        if (pages.isEmpty || !mounted) return;
        final more = await showDialog<bool>(
          context: context,
          barrierDismissible: false,
          builder: (ctx) => AlertDialog(
            title: Text(pages.length == 1 ? 'Page 1 added' : '${pages.length} pages added'),
            content: const Text('Does the paper have another page?'),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Snap next page')),
              FilledButton(onPressed: () => Navigator.pop(ctx, false), child: const Text("That's all")),
            ],
          ),
        );
        if (!mounted) return;
        if (more != true) break;
      }
      {
        final bytes = pages.first;
        final fileName = 'Exam_${DateTime.now().millisecondsSinceEpoch}.jpg';

        await _processDocumentWithPlazaAI(
          fileName: fileName,
          bytes: bytes,
          fileType: 'image/jpeg',
          fileFormat: 'PDF',
          photos: pages,
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Camera error: $e'), backgroundColor: Colors.red),
        );
      }
    }
  }

  /// Takes the picked paper away again.
  void _dropPaper() => setState(() {
        _isScanning = false;
        _pickedFileName = null;
        _fileBytes = null;
        _photos = const [];
        _scannedMessage = null;
      });

  /// The AI didn't answer: ask it again with the same photos, or go on with the photos as they are.
  Future<void> _askAgain(String message, {int wait = 0, required String fileName, required List<Uint8List> photos}) async {
    final again = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        title: const Text("The AI didn't answer"),
        content: Text(message),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Send the photo instead')),
          _WaitButton(seconds: wait, label: 'Try again', onPressed: () => Navigator.pop(ctx, true)),
        ],
      ),
    );
    if (!mounted) return;
    if (again == null) return _dropPaper();
    return _processDocumentWithPlazaAI(fileName: fileName, bytes: photos.first, fileType: 'image/jpeg', fileFormat: 'PDF', photos: photos, cleaned: true, photoOnly: !again);
  }

  /// Some pages aren't clear: only those are photographed again, the others are kept.
  Future<void> _retake(List<int> pages, String message, {required String fileName, required List<Uint8List> photos, required bool photoOnly}) async {
    final next = [...photos], left = [...pages];
    while (left.isNotEmpty) {
      final page = left.first;
      final from = await showDialog<ImageSource>(
        context: context,
        barrierDismissible: false,
        builder: (ctx) => AlertDialog(
          title: Text(photos.length == 1 ? 'Take a clearer photo' : 'Take page $page again'),
          content: Text(photos.length == pages.length ? message : '$message\n\nYour other pages are fine and stay here.'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
            TextButton(onPressed: () => Navigator.pop(ctx, ImageSource.gallery), child: const Text('Choose a photo')),
            FilledButton(onPressed: () => Navigator.pop(ctx, ImageSource.camera), child: Text(photos.length == 1 ? 'Take it again' : 'Take page $page')),
          ],
        ),
      );
      if (!mounted) return;
      if (from == null) return _dropPaper();
      try {
        final image = await ImagePicker().pickImage(source: from, imageQuality: 92);
        if (image == null) continue; // back from the camera: ask once more
        next[page - 1] = await cleanPhoto(await image.readAsBytes());
        left.removeAt(0);
      } catch (e) {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("The photo couldn't be opened: $e"), backgroundColor: Colors.red));
      }
      if (!mounted) return;
    }
    return _processDocumentWithPlazaAI(fileName: fileName, bytes: next.first, fileType: 'image/jpeg', fileFormat: 'PDF', photos: next, cleaned: true, photoOnly: photoOnly);
  }

  // ── 3. Hybrid Two-Stage AI Processing & Watermarking Engine ──
  Future<void> _processDocumentWithPlazaAI({
    required String fileName,
    required Uint8List bytes,
    required String fileType,
    required String fileFormat,
    List<Uint8List> photos = const [],
    bool cleaned = false,
    bool photoOnly = false,
  }) async {
    final user = ref.read(authUserProvider).value;
    final uploaderName = user?.userMetadata?['full_name'] as String? ?? 'Campus Student';

    // Stage 1: Instant Local Heuristic Preview
    setState(() {
      _pickedFileName = fileName;
      _fileBytes = bytes;
      _fileFormat = fileFormat;
      _isScanning = true;
      _isWatermarkedCleanPaper = false;
      _processedFileUrl = null;
      _photos = photos;
      _paperText = '';
      _paperChecked = false;
      _drawings = const [];
      _paper = null;
      _contentQuestions = null;
      _scannedMessage = 'Reading the paper. This can take up to a minute...';
    });

    _smartScanFilename(fileName);

    // Stage 2: Background Cloud Processing via Edge Function
    try {
      if (photos.isNotEmpty) {
        if (!cleaned) photos = [for (final p in photos) await cleanPhoto(p)];
        bytes = photos.first;
        if (!mounted) return;
        setState(() {
          _photos = photos;
          _fileBytes = bytes;
        });
      }
      final repo = ref.read(academicRepositoryProvider);
      final result = await repo.processAcademicMaterial(
        fileName: fileName,
        fileBytes: bytes,
        fileType: fileType,
        uploaderName: uploaderName,
        uploaderId: user?.id,
        campusId: ref.read(activeCampusProvider).id,
        extraPages: photos.skip(1).toList(),
        photoOnly: photoOnly,
      );

      if (!mounted) return;

      if (result['retry'] == true) {
        return await _askAgain('${result['message']}', wait: (result['wait'] as num? ?? 0).toInt(), fileName: fileName, photos: photos);
      }

      // Pages that aren't clear are never used
      if (result['retake'] is List) {
        return await _retake([for (final p in result['retake'] as List) (p as num).toInt()], '${result['message']}', fileName: fileName, photos: photos, photoOnly: photoOnly);
      }

      // Case A: Reject if existing Plaza watermark is detected
      if (result['isWatermarkedByPlaza'] == true) {
        HapticFeedback.heavyImpact();
        setState(() {
          _isScanning = false;
          _pickedFileName = null;
          _fileBytes = null;
          _scannedMessage = null;
        });

        await showDialog(
          context: context,
          builder: (ctx) => AlertDialog(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
            title: const Row(
              children: [
                Icon(Icons.shield_rounded, color: Colors.red, size: 28),
                SizedBox(width: 10),
                Expanded(child: Text('Plaza Watermark Detected', style: TextStyle(fontWeight: FontWeight.bold))),
              ],
            ),
            content: const Text(
              'This document already bears the official Plaza Academic Watermark.\n\nTo preserve academic integrity and prevent duplicate archives, re-uploading existing Plaza documents is prohibited.',
              style: TextStyle(height: 1.4),
            ),
            actions: [
              ElevatedButton(
                onPressed: () => Navigator.pop(ctx),
                style: ElevatedButton.styleFrom(backgroundColor: Colors.red, foregroundColor: Colors.white),
                child: const Text('Understood'),
              ),
            ],
          ),
        );
        return;
      }

      // Case B: Reject if exact duplicate file or session exists
      if (result['isDuplicate'] == true) {
        HapticFeedback.mediumImpact();
        final existing = result['existingMaterial'] as Map<String, dynamic>?;
        setState(() {
          _isScanning = false;
          _pickedFileName = null;
          _fileBytes = null;
          _scannedMessage = null;
        });

        await showDialog(
          context: context,
          builder: (ctx) => AlertDialog(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
            title: const Row(
              children: [
                Icon(Icons.copy_rounded, color: Colors.amber, size: 28),
                SizedBox(width: 10),
                Expanded(child: Text('Already in Plaza Library', style: TextStyle(fontWeight: FontWeight.bold))),
              ],
            ),
            content: Text(
              result['message'] as String? ?? 'This exact academic paper is already available in the Plaza library.',
              style: const TextStyle(height: 1.4),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Cancel'),
              ),
              if (existing != null && existing['id'] != null)
                ElevatedButton.icon(
                  onPressed: () {
                    Navigator.pop(ctx);
                    context.push('/material/${existing['id']}');
                  },
                  icon: const Icon(Icons.open_in_new_rounded, size: 16),
                  label: const Text('View Existing Paper'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: CampusColors.amber,
                    foregroundColor: Colors.black,
                  ),
                ),
            ],
          ),
        );
        return;
      }

      // Case C: Success - Cloud Clean Paper Created & Metadata Extracted
      if (result['success'] == true) {
        HapticFeedback.mediumImpact();
        final meta = result['extractedMetadata'] as Map<String, dynamic>? ?? {};

        setState(() {
          _isScanning = false;
          _isWatermarkedCleanPaper = true;
          _processedFileUrl = result['processedFileUrl'] as String?;
          _fileHash = result['fileHash'] as String?;
          _fileSize = result['fileSize'] as String? ?? _fileSize;
          _fileFormat = 'PDF';
          _semester = meta['semester'] as String? ?? _semester;
          _contentQuestions = meta['transcribedQuestions'] as String?;
          _paperText = result['paperText'] as String? ?? '';
          _drawings = PaperDrawing.list(result['drawings']);
          _paper = result['paper'] as Map<String, dynamic>?;
          _readTwice = result['readTwice'] != false;

          // Auto-fill fields with AI extracted metadata
          if (meta['courseCode'] != null && (meta['courseCode'] as String).isNotEmpty) {
            _codeController.text = meta['courseCode'] as String;
          }
          if (meta['courseTitle'] != null && (meta['courseTitle'] as String).isNotEmpty) {
            _titleController.text = meta['courseTitle'] as String;
          }
          if (meta['department'] != null && (meta['department'] as String).isNotEmpty) {
            _departmentController.text = meta['department'] as String;
          }
          if ((meta['sessionYear'] as String? ?? '').isNotEmpty) {
            _yearController.text = '${meta['sessionYear']} $_semester';
          }
          if (meta['summary'] != null && (meta['summary'] as String).isNotEmpty) {
            _descController.text = meta['summary'] as String;
          }
          if (meta['faculty'] != null && _faculties.contains(meta['faculty'])) {
            _faculty = meta['faculty'] as String;
          }
          if (meta['level'] != null && _levels.contains(meta['level'])) {
            _level = meta['level'] as String;
          }
          if (meta['materialType'] != null) {
            _materialType = StudyMaterialTypeX.fromString(meta['materialType'] as String);
          }

          // Details the AI couldn't find come from the form, so the paper has to be made again with them
          _madeFrom = (result['missing'] as List? ?? const []).isEmpty ? _fingerprint : '';
          _scannedMessage = _paperText.isNotEmpty
              ? 'The AI typed out the questions. Check them against the photo before you send it.'
              : result['aiRead'] == true
              ? '✨ Plaza Verified Clean Paper Created: Official Watermark & Header Applied'
              : "Stamped, but the AI couldn't read this paper. Check every detail below.";
        });
      }
    } catch (e) {
      debugPrint('Cloud AI processing error, maintaining local preview: $e');
      // A photo only goes on after the server has checked it
      if (mounted && photos.isNotEmpty) {
        final said = e is FunctionException && e.status < 500 && e.details is Map ? (e.details as Map)['error'] : null;
        if (said == null) return _askAgain("The paper couldn't be read. Check your connection, then try again. Your photos are still here.", fileName: fileName, photos: photos);
        _dropPaper();
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$said'), backgroundColor: Colors.red));
        return;
      }
      if (mounted) {
        setState(() {
          _isScanning = false;
          _scannedMessage = '⚡ Local Scan Complete: Ready for review & upload';
        });
      }
    }
  }

  Future<void> _checkPaper() async {
    final words = await CheckPaperScreen.open(context, photos: _photos, text: _paperText, drawings: _drawings, readTwice: _readTwice, drawingsChecked: _paperChecked);
    if (words == null || !mounted) return;
    setState(() {
      _paperText = words.text;
      _drawings = words.drawings;
      _paperChecked = true;
      _scannedMessage = 'Questions checked. Your clean paper is ready to send.';
    });
  }

  /// Makes the clean paper again when the questions or course details were changed. False when that isn't possible.
  Future<bool> _remakePaper() async {
    final user = ref.read(authUserProvider).value;
    final result = await ref.read(academicRepositoryProvider).processAcademicMaterial(
          fileName: _pickedFileName ?? 'Exam.jpg',
          fileBytes: _photos.first,
          fileType: 'image/jpeg',
          uploaderName: user?.userMetadata?['full_name'] as String? ?? 'Campus Student',
          uploaderId: user?.id,
          campusId: ref.read(activeCampusProvider).id,
          extraPages: _photos.skip(1).toList(),
          paperText: _paperText,
          details: _details,
          drawings: _drawings,
        );
    if (!mounted) return false;
    if (result['success'] != true) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(result['message'] as String? ?? result['error'] as String? ?? "The clean paper couldn't be made. Try again."), backgroundColor: Colors.orange),
      );
      return false;
    }
    _processedFileUrl = result['processedFileUrl'] as String?;
    _fileHash = result['fileHash'] as String?;
    _fileSize = result['fileSize'] as String? ?? _fileSize;
    _paperText = result['paperText'] as String? ?? _paperText;
    _drawings = PaperDrawing.list(result['drawings']);
    _paper = result['paper'] as Map<String, dynamic>?;
    _contentQuestions = (result['extractedMetadata'] as Map?)?['transcribedQuestions'] as String? ?? _paperText;
    _madeFrom = _fingerprint;
    return true;
  }

  void _smartScanFilename(String rawName) {
    final nameWithoutExt = rawName.replaceAll(RegExp(r'\.[a-zA-Z0-9]+$'), '');
    final nameFormatted = nameWithoutExt.replaceAll('_', ' ').replaceAll('-', ' ');

    final codeRegex = RegExp(r'([A-Za-z]{2,4})\s*(\d{3})', caseSensitive: false);
    final match = codeRegex.firstMatch(nameFormatted);

    String detectedCode = '';
    if (match != null) {
      final prefix = match.group(1)!.toUpperCase();
      final num = match.group(2)!;
      detectedCode = '$prefix $num';
      _codeController.text = detectedCode;

      if (num.startsWith('1')) _level = '100 Level';
      if (num.startsWith('2')) _level = '200 Level';
      if (num.startsWith('3')) _level = '300 Level';
      if (num.startsWith('4')) _level = '400 Level';
      if (num.startsWith('5')) _level = '500 Level';
    }

    final lower = nameFormatted.toLowerCase();
    if (lower.contains('pq') || lower.contains('past question') || lower.contains('exam') || lower.contains('test')) {
      _materialType = StudyMaterialType.pastQuestion;
    } else if (lower.contains('handout') || lower.contains('lecture') || lower.contains('note') || lower.contains('module')) {
      _materialType = StudyMaterialType.handout;
    } else if (lower.contains('summary') || lower.contains('revision') || lower.contains('guide')) {
      _materialType = StudyMaterialType.summary;
    } else if (lower.contains('textbook') || lower.contains('book')) {
      _materialType = StudyMaterialType.textbook;
    }

    if (_titleController.text.trim().isEmpty) {
      if (detectedCode.isNotEmpty) {
        final remaining = nameFormatted.replaceAll(RegExp(r'([A-Za-z]{2,4})\s*(\d{3})', caseSensitive: false), '').trim();
        _titleController.text = remaining.isNotEmpty ? remaining : '$detectedCode Study Pack';
      } else {
        _titleController.text = nameFormatted;
      }
    }

    if (_descController.text.trim().isEmpty) {
      _descController.text = 'Complete ${_materialType.displayName} for ${detectedCode.isNotEmpty ? detectedCode : nameFormatted}. Clean, watermarked reference.';
    }
  }

  Future<void> _submit() async {
    if (_fileBytes == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('⚠️ Please select or photograph an exam paper first.'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    if (!_formKey.currentState!.validate()) return;

    if (_paperText.isNotEmpty && !_paperChecked) {
      await _checkPaper();
      return;
    }

    final user = ref.read(authUserProvider).value;
    if (user == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please sign in to upload course materials.')),
      );
      return;
    }

    setState(() => _isSubmitting = true);
    HapticFeedback.mediumImpact();

    try {
      if (_paperText.isNotEmpty && _fingerprint != _madeFrom && !await _remakePaper()) return;
      String finalUrl = _processedFileUrl ?? '';

      // A photo the server hasn't checked is never sent directly
      if (finalUrl.isEmpty && _photos.isNotEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("This photo wasn't checked yet. Add it again, then send it."), backgroundColor: Colors.orange));
        return;
      }

      // Fallback: If edge function processing did not pre-upload, upload raw file
      if (finalUrl.isEmpty) {
        finalUrl = await ref.read(academicRepositoryProvider).uploadDocumentFile(
              user.id,
              _pickedFileName ?? 'material.pdf',
              _fileBytes!,
            );
      }

      // Publish record to academic_materials
      final result = await ref.read(uploadMaterialControllerProvider.notifier).upload(
            courseCode: _codeController.text.trim(),
            courseTitle: _titleController.text.trim(),
            faculty: _faculty,
            department: _departmentController.text.trim(),
            level: _level,
            materialType: _materialType,
            fileUrl: finalUrl,
            fileFormat: _fileFormat,
            fileSize: _fileSize,
            description: _descController.text.trim(),
            sessionYear: _yearController.text.trim(),
            uploaderId: user.id,
            contentText: _contentQuestions,
            semester: _paperText.isNotEmpty ? _details['semester'] : _semester,
            hasWatermark: _isWatermarkedCleanPaper,
            isVerified: _isWatermarkedCleanPaper && _codeController.text.trim().isNotEmpty,
            fileHash: _fileHash,
            paper: _paper,
          );

      if (result != null && mounted) {
        HapticFeedback.heavyImpact();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(result.isVerified ? 'Published. Students can see it now.' : 'Thank you! An admin will check it before other students see it.'),
            backgroundColor: Colors.green,
            behavior: SnackBarBehavior.floating,
          ),
        );
        context.pop();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Upload failed: $e'), backgroundColor: Colors.red),
        );
      }
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final plaza = context.plaza;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: plaza.bg,
      appBar: AppBar(
        backgroundColor: plaza.bg,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.close_rounded),
          onPressed: () => context.canPop() ? context.pop() : context.go('/academics'),
        ),
        title: const Text(
          'Upload Academic Material 📚',
          style: TextStyle(fontWeight: FontWeight.w900, fontSize: 18),
        ),
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.lg),
          children: [
            // Contributor Recognition Banner
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: CampusColors.amber.withValues(alpha: isDark ? 0.15 : 0.1),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: CampusColors.amber.withValues(alpha: 0.3)),
              ),
              child: const Row(
                children: [
                  Icon(Icons.workspace_premium_rounded, color: CampusColors.amber, size: 22),
                  SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Plaza Verified Academic Archive: Documents are auto-cleaned, stamped with official anti-tamper watermark, and credited with your Verified Contributor badge.',
                      style: TextStyle(fontSize: 12, height: 1.35),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.lg),

            // ── DOCUMENT PICKER & SCANNER ──
            Text(
              '1. Scan or Select Document',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: plaza.accent),
            ),
            const SizedBox(height: 8),

            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: isDark ? Colors.white.withValues(alpha: 0.04) : Colors.white,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: _isWatermarkedCleanPaper
                      ? Colors.green.withValues(alpha: 0.6)
                      : (isDark ? Colors.white12 : Colors.black.withValues(alpha: 0.08)),
                  width: _isWatermarkedCleanPaper ? 1.5 : 1,
                ),
              ),
              child: _pickedFileName == null
                  ? Column(
                      children: [
                        Icon(Icons.document_scanner_rounded, size: 44, color: plaza.accent),
                        const SizedBox(height: 12),
                        const Text(
                          'Upload Past Question, Handout, or Notes',
                          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Snap the paper. The AI types out the questions on a clean Plaza paper, and you check them.',
                          style: TextStyle(color: plaza.textSecondary, fontSize: 12),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 16),
                        Row(
                          children: [
                            Expanded(
                              child: OutlinedButton.icon(
                                onPressed: _isScanning || _isSubmitting ? null : _snapExamPaper,
                                icon: const Icon(Icons.camera_alt_rounded, size: 18),
                                label: const Text('Snap Paper'),
                                style: OutlinedButton.styleFrom(
                                  padding: const EdgeInsets.symmetric(vertical: 12),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: ElevatedButton.icon(
                                onPressed: _isScanning || _isSubmitting ? null : _pickDocument,
                                icon: const Icon(Icons.upload_file_rounded, size: 18),
                                label: const Text('Select PDF/Doc'),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: plaza.accent,
                                  foregroundColor: Colors.white,
                                  padding: const EdgeInsets.symmetric(vertical: 12),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                ),
                              ),
                            ),
                          ],
                        ),
                        if (_isScanning) ...[
                          const SizedBox(height: 16),
                          const LinearProgressIndicator(),
                          const SizedBox(height: 8),
                          Text(
                            'Scanning paper content & checking watermarks...',
                            style: TextStyle(fontSize: 11, color: plaza.textSecondary),
                          ),
                        ],
                      ],
                    )
                  : Column(
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: (_isWatermarkedCleanPaper ? Colors.green : CampusColors.amber).withValues(alpha: 0.15),
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child: Icon(
                                _isWatermarkedCleanPaper
                                    ? Icons.verified_rounded
                                    : Icons.picture_as_pdf_rounded,
                                color: _isWatermarkedCleanPaper ? Colors.green : CampusColors.amber,
                                size: 28,
                              ),
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    _pickedFileName!,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
                                  ),
                                  const SizedBox(height: 4),
                                  Row(
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                        decoration: BoxDecoration(
                                          color: Colors.green.withValues(alpha: 0.2),
                                          borderRadius: BorderRadius.circular(6),
                                        ),
                                        child: Text(
                                          _fileFormat,
                                          style: const TextStyle(color: Colors.green, fontWeight: FontWeight.w900, fontSize: 10),
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Text(
                                        _fileSize,
                                        style: TextStyle(color: plaza.textSecondary, fontSize: 12, fontWeight: FontWeight.w600),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                            IconButton(
                              icon: const Icon(Icons.change_circle_outlined, color: Colors.blue),
                              tooltip: 'Select another file',
                              onPressed: _isScanning || _isSubmitting ? null : _pickDocument,
                            ),
                          ],
                        ),
                        if (_isScanning) ...[
                          const SizedBox(height: 14),
                          const LinearProgressIndicator(),
                          const SizedBox(height: 6),
                          Text(
                            'Processing clean paper format...',
                            style: TextStyle(fontSize: 11, color: plaza.textSecondary),
                          ),
                        ] else if (_scannedMessage != null) ...[
                          const SizedBox(height: 12),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                            decoration: BoxDecoration(
                              color: (_isWatermarkedCleanPaper ? Colors.green : Colors.blue).withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  _isWatermarkedCleanPaper ? Icons.verified_user_rounded : Icons.auto_awesome_rounded,
                                  color: _isWatermarkedCleanPaper ? Colors.green : Colors.blue,
                                  size: 16,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    _scannedMessage!,
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.bold,
                                      color: _isWatermarkedCleanPaper ? Colors.green : Colors.blue,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (_paperText.isNotEmpty) ...[
                            const SizedBox(height: 12),
                            SizedBox(
                              width: double.infinity,
                              child: OutlinedButton.icon(
                                onPressed: _isSubmitting ? null : _checkPaper,
                                icon: Icon(_paperChecked ? Icons.check_circle_rounded : Icons.fact_check_outlined, size: 18),
                                label: Text(
                                  _paperChecked
                                      ? 'Questions checked. Edit again'
                                      : checkCount(_paperText) > 0
                                          ? 'Check the questions (${checkCount(_paperText)} not certain)'
                                      : unclearCount(_paperText) > 0
                                          ? 'Check the questions (${unclearCount(_paperText)} unclear)'
                                          : 'Check the questions',
                                ),
                              ),
                            ),
                          ],
                        ],
                      ],
                    ),
            ),
            const SizedBox(height: AppSpacing.xl),

            // Course Info Section
            Text(
              '2. Course Information',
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
                  TextFormField(
                    controller: _codeController,
                    textCapitalization: TextCapitalization.characters,
                    decoration: const InputDecoration(
                      labelText: 'Course Code',
                      hintText: 'e.g. GST 111, CMP 201, MTH 111',
                      prefixIcon: Icon(Icons.code_rounded),
                    ),
                    validator: (val) => val == null || val.trim().isEmpty ? 'Required' : null,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _titleController,
                    decoration: const InputDecoration(
                      labelText: 'Course Title',
                      hintText: 'e.g. Introduction to Computer Science',
                      prefixIcon: Icon(Icons.menu_book_rounded),
                    ),
                    validator: (val) => val == null || val.trim().isEmpty ? 'Required' : null,
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<StudyMaterialType>(
                    isExpanded: true,
                    initialValue: _materialType,
                    decoration: const InputDecoration(
                      labelText: 'Material Type',
                      prefixIcon: Icon(Icons.category_outlined),
                    ),
                    items: StudyMaterialType.values
                        .map((t) => DropdownMenuItem(
                              value: t,
                              child: Text(t.displayName),
                            ))
                        .toList(),
                    onChanged: (val) {
                      if (val != null) setState(() => _materialType = val);
                    },
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.xl),

            // Faculty & Department Section
            Text(
              '3. Faculty & Academic Level',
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
                  DropdownButtonFormField<String>(
                    isExpanded: true,
                    initialValue: _faculty,
                    decoration: const InputDecoration(
                      labelText: 'Faculty',
                      prefixIcon: Icon(Icons.school_outlined),
                    ),
                    items: _faculties
                        .where((f) => f != 'All')
                        .map((fac) => DropdownMenuItem(value: fac, child: Text(fac)))
                        .toList(),
                    onChanged: (val) {
                      if (val != null) setState(() => _faculty = val);
                    },
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _departmentController,
                    decoration: const InputDecoration(
                      labelText: 'Department',
                      hintText: 'e.g. Computer Science / General Studies',
                      prefixIcon: Icon(Icons.domain_rounded),
                    ),
                    validator: (val) => val == null || val.trim().isEmpty ? 'Required' : null,
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    isExpanded: true,
                    initialValue: _level,
                    decoration: const InputDecoration(
                      labelText: 'Level',
                      prefixIcon: Icon(Icons.stairs_rounded),
                    ),
                    items: _levels
                        .where((l) => l != 'All')
                        .map((lvl) => DropdownMenuItem(value: lvl, child: Text(lvl)))
                        .toList(),
                    onChanged: (val) {
                      if (val != null) setState(() => _level = val);
                    },
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _yearController,
                    decoration: const InputDecoration(
                      labelText: 'Session & Semester',
                      hintText: 'e.g. 2023/2024 First Semester',
                      prefixIcon: Icon(Icons.calendar_today_rounded),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.xl),

            // Description / Scope
            Text(
              '4. Description & Overview',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: plaza.accent),
            ),
            const SizedBox(height: 8),
            TextFormField(
              controller: _descController,
              maxLines: 3,
              decoration: const InputDecoration(
                labelText: 'Material Summary',
                hintText: 'Describe key topics covered, exam structure, answer key availability...',
              ),
              validator: (val) => val == null || val.trim().isEmpty ? 'Required' : null,
            ),
            const SizedBox(height: AppSpacing.xxl),

            // Submit Button
            _isSubmitting
                ? const Center(child: CircularProgressIndicator())
                : ElevatedButton(
                    onPressed: _submit,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: plaza.accent,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    child: Text(
                      _paperText.isNotEmpty && !_paperChecked
                          ? 'Check the questions, then send'
                          : _isWatermarkedCleanPaper
                          ? 'Send clean paper'
                          : 'Send material',
                      style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16),
                    ),
                  ),
            const SizedBox(height: 40),
          ],
        ),
      ),
    );
  }
}

/// A button that can be pressed after some seconds, and counts them down.
class _WaitButton extends StatefulWidget {
  const _WaitButton({required this.seconds, required this.label, required this.onPressed});

  final int seconds;
  final String label;
  final VoidCallback onPressed;

  @override
  State<_WaitButton> createState() => _WaitButtonState();
}

class _WaitButtonState extends State<_WaitButton> {
  late int _left = widget.seconds;
  late final _timer = Timer.periodic(const Duration(seconds: 1), (t) {
    if (_left <= 1) t.cancel();
    setState(() => _left--);
  });

  @override
  void initState() {
    super.initState();
    if (_left > 0) _timer;
  }

  @override
  void dispose() {
    if (widget.seconds > 0) _timer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FilledButton(onPressed: _left > 0 ? null : widget.onPressed, child: Text(_left > 0 ? '${widget.label} in $_left s' : widget.label));
}
