import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:plaza/core/theme/app_theme.dart';
import 'package:plaza/core/theme/app_spacing.dart';
import 'package:plaza/features/auth/providers/auth_provider.dart';
import '../models/academic_material.dart';
import '../providers/academic_provider.dart';
import '../repositories/academic_repository.dart';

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
  final _yearController = TextEditingController(text: '2024/2025 Session');
  final _descController = TextEditingController();

  String _faculty = 'Science';
  String _level = '100 Level';
  StudyMaterialType _materialType = StudyMaterialType.pastQuestion;
  bool _isSubmitting = false;
  bool _isScanning = false;
  String? _scannedMessage;

  // Picked Document Data
  PlatformFile? _pickedFile;
  Uint8List? _fileBytes;
  String _fileFormat = 'PDF';
  String _fileSize = '0 KB';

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

  Future<void> _pickDocument() async {
    HapticFeedback.lightImpact();
    setState(() {
      _isScanning = true;
      _scannedMessage = null;
    });

    try {
      final files = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['pdf', 'doc', 'docx', 'ppt', 'pptx', 'txt', 'png', 'jpg', 'jpeg'],
      );

      if (files.isNotEmpty) {
        final file = files.first;
        final fileSizeNum = await file.length();

        // 25MB Maximum upload threshold to prevent out-of-memory errors
        if (fileSizeNum > 25 * 1024 * 1024) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('⚠️ File exceeds the maximum allowed size of 25MB. Please compress or choose a smaller file.'),
                backgroundColor: Colors.orange,
                behavior: SnackBarBehavior.floating,
              ),
            );
          }
          return;
        }

        final bytes = await file.readAsBytes();
        final ext = (file.name.contains('.') ? file.name.split('.').last : 'PDF').toUpperCase();
        
        // Calculate human readable file size
        String sizeText = '1.0 MB';
        if (fileSizeNum < 1024 * 1024) {
          sizeText = '${(fileSizeNum / 1024).toStringAsFixed(1)} KB';
        } else {
          sizeText = '${(fileSizeNum / (1024 * 1024)).toStringAsFixed(1)} MB';
        }

        setState(() {
          _pickedFile = file;
          _fileBytes = bytes;
          _fileFormat = ext;
          _fileSize = sizeText;
        });

        // ── Smart File Scanner: Auto-detect course code & metadata from filename ──
        _smartScanFilename(file.name);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error selecting file: $e'), backgroundColor: Colors.red),
        );
      }
    } finally {
      if (mounted) setState(() => _isScanning = false);
    }
  }

  void _smartScanFilename(String rawName) {
    final nameWithoutExt = rawName.replaceAll(RegExp(r'\.[a-zA-Z0-9]+$'), '');
    final nameFormatted = nameWithoutExt.replaceAll('_', ' ').replaceAll('-', ' ');

    // 1. Detect Course Code Pattern (e.g., GST 111, CSC 201, BIO 102, CHM101, MTH 111)
    final codeRegex = RegExp(r'([A-Za-z]{2,4})\s*(\d{3})', caseSensitive: false);
    final match = codeRegex.firstMatch(nameFormatted);

    String detectedCode = '';
    if (match != null) {
      final prefix = match.group(1)!.toUpperCase();
      final num = match.group(2)!;
      detectedCode = '$prefix $num';
      _codeController.text = detectedCode;

      // Auto-detect level based on 100, 200, etc.
      if (num.startsWith('1')) _level = '100 Level';
      if (num.startsWith('2')) _level = '200 Level';
      if (num.startsWith('3')) _level = '300 Level';
      if (num.startsWith('4')) _level = '400 Level';
      if (num.startsWith('5')) _level = '500 Level';
    }

    // 2. Detect Material Type Keywords
    final lower = nameFormatted.toLowerCase();
    if (lower.contains('pq') || lower.contains('past question') || lower.contains('exam') || lower.contains('test')) {
      _materialType = StudyMaterialType.pastQuestion;
    } else if (lower.contains('handout') || lower.contains('lecture') || lower.contains('note') || lower.contains('module')) {
      _materialType = StudyMaterialType.handout;
    } else if (lower.contains('summary') || lower.contains('revision') || lower.contains('jamb') || lower.contains('guide')) {
      _materialType = StudyMaterialType.summary;
    } else if (lower.contains('textbook') || lower.contains('book')) {
      _materialType = StudyMaterialType.textbook;
    }

    // 3. Auto-populate Course Title
    if (_titleController.text.trim().isEmpty) {
      if (detectedCode.isNotEmpty) {
        final remaining = nameFormatted.replaceAll(RegExp(r'([A-Za-z]{2,4})\s*(\d{3})', caseSensitive: false), '').trim();
        _titleController.text = remaining.isNotEmpty ? remaining : '$detectedCode Study Pack';
      } else {
        _titleController.text = nameFormatted;
      }
    }

    // 4. Auto-populate Summary/Description if empty
    if (_descController.text.trim().isEmpty) {
      _descController.text = 'Complete ${_materialType.displayName} for ${detectedCode.isNotEmpty ? detectedCode : nameFormatted}. Clean, well-formatted reference for study & revision.';
    }

    setState(() {
      _scannedMessage = detectedCode.isNotEmpty 
          ? '⚡ Smart Scan: Auto-filled course details from "$rawName"' 
          : '⚡ Smart Scan: Loaded "$rawName"';
    });
  }

  Future<void> _submit() async {
    if (_pickedFile == null || _fileBytes == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('⚠️ Please select a document to upload.'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    if (!_formKey.currentState!.validate()) return;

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
      // 1. Upload the physical document to Supabase Storage
      final fileUrl = await ref.read(academicRepositoryProvider).uploadDocumentFile(
            user.id,
            _pickedFile!.name,
            _fileBytes!,
          );

      // 2. Publish record to academic_materials
      final result = await ref.read(uploadMaterialControllerProvider.notifier).upload(
            courseCode: _codeController.text.trim(),
            courseTitle: _titleController.text.trim(),
            faculty: _faculty,
            department: _departmentController.text.trim(),
            level: _level,
            materialType: _materialType,
            fileUrl: fileUrl,
            fileFormat: _fileFormat,
            fileSize: _fileSize,
            description: _descController.text.trim(),
            sessionYear: _yearController.text.trim(),
          );

      if (result != null && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('🎉 Academic material uploaded successfully to Plaza!'),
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
            // Rep Permission Banner
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colors.blue.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: Colors.blue.withValues(alpha: 0.2)),
              ),
              child: const Row(
                children: [
                  Icon(Icons.verified_user_rounded, color: Colors.blue, size: 22),
                  SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Course Rep & Academic Contributor Portal. Upload past questions, lecture handouts, and exam summaries.',
                      style: TextStyle(fontSize: 12, color: Colors.blue, height: 1.3),
                    ),
                  ),
                ],
              ),
            ),
            // ── DOCUMENT PICKER & SCANNER ──
            Text(
              '1. Select Document / Past Question',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: plaza.accent),
            ),
            const SizedBox(height: 8),

            GestureDetector(
              onTap: _isScanning || _isSubmitting ? null : _pickDocument,
              child: Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: isDark ? Colors.white.withValues(alpha: 0.04) : Colors.white,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: _pickedFile != null ? Colors.green.withValues(alpha: 0.6) : (isDark ? Colors.white12 : Colors.black.withValues(alpha: 0.08)),
                    width: _pickedFile != null ? 1.5 : 1,
                  ),
                ),
                child: _pickedFile == null
                    ? Column(
                        children: [
                          Icon(Icons.upload_file_rounded, size: 48, color: plaza.accent),
                          const SizedBox(height: 12),
                          const Text(
                            'Tap to Select PDF, Word, or Document',
                            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Supports PDF, DOCX, PPTX, TXT, Images (Max 25MB)',
                            style: TextStyle(color: plaza.textSecondary, fontSize: 12),
                          ),
                          if (_isScanning) ...[
                            const SizedBox(height: 14),
                            const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2)),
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
                                  color: Colors.green.withValues(alpha: 0.15),
                                  borderRadius: BorderRadius.circular(14),
                                ),
                                child: Icon(
                                  _fileFormat == 'PDF' ? Icons.picture_as_pdf_rounded : Icons.description_rounded,
                                  color: Colors.green,
                                  size: 28,
                                ),
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      _pickedFile!.name,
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
                                tooltip: 'Choose another file',
                                onPressed: _pickDocument,
                              ),
                            ],
                          ),
                          if (_scannedMessage != null) ...[
                            const SizedBox(height: 12),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                              decoration: BoxDecoration(
                                color: Colors.blue.withValues(alpha: 0.1),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Row(
                                children: [
                                  const Icon(Icons.auto_awesome_rounded, color: Colors.blue, size: 14),
                                  const SizedBox(width: 6),
                                  Expanded(
                                    child: Text(
                                      _scannedMessage!,
                                      style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.blue),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ],
                      ),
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
                    decoration: const InputDecoration(
                      labelText: 'Course Code',
                      hintText: 'e.g. GST 111, CSC 201, MTH 111',
                      prefixIcon: Icon(Icons.code_rounded),
                    ),
                    validator: (val) => val == null || val.trim().isEmpty ? 'Required' : null,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _titleController,
                    decoration: const InputDecoration(
                      labelText: 'Course Title',
                      hintText: 'e.g. Communication in English I',
                      prefixIcon: Icon(Icons.menu_book_rounded),
                    ),
                    validator: (val) => val == null || val.trim().isEmpty ? 'Required' : null,
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<StudyMaterialType>(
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
                      labelText: 'Session / Exam Year',
                      hintText: 'e.g. 2024/2025 Semester 1',
                      prefixIcon: Icon(Icons.calendar_today_rounded),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.xl),

            // Description / Scope
            Text(
              '4. Description & Scope',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: plaza.accent),
            ),
            const SizedBox(height: 8),
            TextFormField(
              controller: _descController,
              maxLines: 3,
              decoration: const InputDecoration(
                labelText: 'Material Summary',
                hintText: 'Describe key topics covered, exam tips, answer key availability...',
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
                    child: const Text(
                      'Publish Material to Academic Hub',
                      style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16),
                    ),
                  ),
            const SizedBox(height: 40),
          ],
        ),
      ),
    );
  }
}
