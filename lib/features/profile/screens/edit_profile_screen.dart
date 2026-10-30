import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as path;
import 'package:cached_network_image/cached_network_image.dart';

import 'package:plaza/core/theme/campus_colors.dart';
import 'package:plaza/core/theme/campus_typography.dart';
import 'package:plaza/core/theme/campus_spacing.dart';
import 'package:plaza/core/providers/campus_provider.dart';
import 'package:plaza/features/auth/providers/auth_provider.dart';
import 'package:plaza/shared/widgets/campus_button.dart';
import 'package:plaza/shared/widgets/campus_card.dart';
import '../../../core/services/cloudinary_service.dart';
import '../../../core/utils/cloudinary_url_helper.dart';

class EditProfileScreen extends ConsumerStatefulWidget {
  const EditProfileScreen({super.key});

  @override
  ConsumerState<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends ConsumerState<EditProfileScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _usernameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _bioController = TextEditingController();
  final _facultyController = TextEditingController();
  final _departmentController = TextEditingController();
  final _matricController = TextEditingController();
  String? _selectedLevel;

  bool _isLoading = false;
  String? _avatarUrl;
  XFile? _selectedImage;

  bool _canChangeUsername = true;
  int _daysUntilUsernameChange = 0;
  String? _originalUsername;
  String _role = 'student';
  String _verificationStatus = 'unverified';

  final List<String> _levels = [
    '100 Level',
    '200 Level',
    '300 Level',
    '400 Level',
    '500 Level',
    'Postgraduate'
  ];

  @override
  void initState() {
    super.initState();
    _loadProfile();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _usernameController.dispose();
    _phoneController.dispose();
    _bioController.dispose();
    _facultyController.dispose();
    _departmentController.dispose();
    _matricController.dispose();
    super.dispose();
  }

  Future<void> _loadProfile() async {
    final userId = Supabase.instance.client.auth.currentUser?.id;
    if (userId == null) return;

    final res = await Supabase.instance.client
        .from('profiles')
        .select()
        .eq('id', userId)
        .single();

    if (mounted) {
      final username = (res['username'] as String?) ??
          ((res['full_name'] as String?) ?? 'user').toLowerCase().replaceAll(' ', '_');
      final lastChangedStr = res['username_last_changed_at'] as String?;

      bool canChange = true;
      int daysLeft = 0;
      if (lastChangedStr != null) {
        final lastChanged = DateTime.parse(lastChangedStr);
        final diff = DateTime.now().difference(lastChanged).inDays;
        if (diff < 30) {
          canChange = false;
          daysLeft = 30 - diff;
        }
      }

      setState(() {
        _nameController.text = res['full_name'] ?? '';
        _usernameController.text = username;
        _originalUsername = username;
        _role = res['role'] ?? 'student';
        _verificationStatus = res['verification_status'] ?? 'unverified';
        _canChangeUsername = canChange;
        _daysUntilUsernameChange = daysLeft;
        _phoneController.text = res['phone_number'] ?? '';
        _bioController.text = res['bio'] ?? '';
        _facultyController.text = res['faculty'] ?? '';
        _departmentController.text = res['department'] ?? '';
        _matricController.text = res['matric_number'] ?? '';
        _selectedLevel = res['level'];
        _avatarUrl = res['avatar_url'];
      });
    }
  }

  Future<void> _pickImage() async {
    final picker = ImagePicker();
    final pickedFile =
        await picker.pickImage(source: ImageSource.gallery, imageQuality: 75);
    if (pickedFile != null) {
      setState(() => _selectedImage = pickedFile);
    }
  }

  Future<void> _saveProfile() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isLoading = true);
    try {
      final userId = Supabase.instance.client.auth.currentUser?.id;
      if (userId == null) throw Exception('Not authenticated');

      String? uploadedUrl = _avatarUrl;

      if (_selectedImage != null) {
        try {
          final cloudinaryUrl = await CloudinaryService.uploadProfileAvatar(_selectedImage!);
          if (cloudinaryUrl != null) {
            uploadedUrl = cloudinaryUrl;
          }
        } catch (_) {
          // Fallback to Supabase
        }

        if (uploadedUrl == _avatarUrl) {
          final ext = path.extension(_selectedImage!.path).isEmpty
              ? '.jpg'
              : path.extension(_selectedImage!.path);
          final fileName = '$userId-${DateTime.now().millisecondsSinceEpoch}$ext';
          final filePath = fileName;

          if (kIsWeb) {
            final bytes = await _selectedImage!.readAsBytes();
            await Supabase.instance.client.storage.from('avatars').uploadBinary(
                  filePath,
                  bytes,
                  fileOptions: const FileOptions(upsert: true),
                );
          } else {
            await Supabase.instance.client.storage.from('avatars').upload(
                  filePath,
                  File(_selectedImage!.path),
                  fileOptions: const FileOptions(upsert: true),
                );
          }

          uploadedUrl = Supabase.instance.client.storage
              .from('avatars')
              .getPublicUrl(filePath);
        }
      }

      final updateData = <String, dynamic>{
        if (_verificationStatus != 'verified' && _nameController.text.trim().isNotEmpty)
          'full_name': _nameController.text.trim(),
        'phone_number': _phoneController.text.trim(),
        'bio': _bioController.text.trim(),
        'faculty': _facultyController.text.trim(),
        'department': _departmentController.text.trim(),
        'matric_number': _matricController.text.trim(),
        if (_selectedLevel != null) 'level': _selectedLevel,
        'updated_at': DateTime.now().toIso8601String(),
      };

      final newUsername = _usernameController.text.trim().toLowerCase();
      if (_canChangeUsername && newUsername.isNotEmpty && newUsername != _originalUsername) {
        updateData['username'] = newUsername;
        updateData['username_last_changed_at'] = DateTime.now().toIso8601String();
      }

      if (uploadedUrl != null) {
        updateData['avatar_url'] = uploadedUrl;
      }

      await Supabase.instance.client
          .from('profiles')
          .update(updateData)
          .eq('id', userId);

      // Invalidate global auth and profile caches
      ref.invalidate(userProfileProvider);
      ref.invalidate(userProfileByIdProvider(userId));

      if (mounted) {
        HapticFeedback.lightImpact();
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Profile updated successfully!'),
          behavior: SnackBarBehavior.floating,
        ));
        Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error updating profile: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  InputDecoration _buildInputDecoration({
    required String labelText,
    required bool isDark,
    Widget? prefixIcon,
    Widget? suffixIcon,
    String? prefixText,
    String? helperText,
    Color? helperColor,
  }) {
    final textColor = isDark ? CampusColors.textPrimaryDark : CampusColors.textPrimary;
    final subColor = isDark ? CampusColors.textSecondaryDark : CampusColors.textSecondary;
    final borderColor = isDark ? CampusColors.borderDark : CampusColors.border;
    final fillColor = isDark ? CampusColors.surfaceDark : CampusColors.surfaceVariant;

    return InputDecoration(
      labelText: labelText,
      labelStyle: CampusTextStyles.bodyMD(color: subColor),
      prefixText: prefixText,
      prefixStyle: CampusTextStyles.headingMD(color: textColor),
      prefixIcon: prefixIcon,
      suffixIcon: suffixIcon,
      helperText: helperText,
      helperMaxLines: 2,
      helperStyle: CampusTextStyles.bodySM(color: helperColor ?? subColor),
      filled: true,
      fillColor: fillColor,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(CampusRadius.md),
        borderSide: BorderSide(color: borderColor),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(CampusRadius.md),
        borderSide: BorderSide(color: borderColor),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(CampusRadius.md),
        borderSide: const BorderSide(color: CampusColors.amber, width: 1.8),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(CampusRadius.md),
        borderSide: const BorderSide(color: CampusColors.error),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(CampusRadius.md),
        borderSide: const BorderSide(color: CampusColors.error, width: 1.8),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final activeCampus = ref.watch(activeCampusProvider);
    final bgColor = isDark ? CampusColors.backgroundDark : CampusColors.background;
    final textPrimary = isDark ? CampusColors.textPrimaryDark : CampusColors.textPrimary;
    final textSecondary = isDark ? CampusColors.textSecondaryDark : CampusColors.textSecondary;
    final isVerified = _verificationStatus == 'verified';

    return Scaffold(
      backgroundColor: bgColor,
      appBar: AppBar(
        title: Text(
          'Edit Campus Profile',
          style: CampusTextStyles.headingMD(color: textPrimary),
        ),
        backgroundColor: bgColor,
        elevation: 0,
        scrolledUnderElevation: 0,
        leading: IconButton(
          icon: Icon(
            Icons.arrow_back_ios_new_rounded,
            size: 18,
            color: textPrimary,
          ),
          onPressed: () => context.canPop() ? context.pop() : context.go('/profile'),
        ),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator(color: CampusColors.amber))
          : Form(
              key: _formKey,
              child: ListView(
                padding: const EdgeInsets.symmetric(
                  horizontal: CampusSpacing.lg,
                  vertical: CampusSpacing.md,
                ),
                children: [
                  // ── Avatar Section ──
                  Center(
                    child: Stack(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(4),
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: CampusColors.amber.withValues(alpha: 0.5),
                              width: 2.5,
                            ),
                          ),
                          child: CircleAvatar(
                            radius: 54,
                            backgroundColor: CampusColors.amber.withValues(alpha: 0.12),
                            backgroundImage: _selectedImage != null
                                ? (kIsWeb
                                    ? NetworkImage(_selectedImage!.path)
                                    : FileImage(File(_selectedImage!.path))
                                        as ImageProvider)
                                : (_avatarUrl != null
                                    ? CachedNetworkImageProvider(CloudinaryUrl.avatar(_avatarUrl!))
                                    : null),
                            child: _selectedImage == null && _avatarUrl == null
                                ? const Icon(
                                    Icons.person_rounded,
                                    size: 54,
                                    color: CampusColors.amber,
                                  )
                                : null,
                          ),
                        ),
                        Positioned(
                          bottom: 2,
                          right: 2,
                          child: GestureDetector(
                            onTap: _pickImage,
                            child: Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: CampusColors.amber,
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: bgColor,
                                  width: 2.5,
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: CampusColors.amber.withValues(alpha: 0.35),
                                    blurRadius: 8,
                                    offset: const Offset(0, 3),
                                  ),
                                ],
                              ),
                              child: const Icon(
                                Icons.camera_alt_rounded,
                                color: Colors.white,
                                size: 18,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: CampusSpacing.xl),

                  // ── Personal Info Section Header ──
                  Row(
                    children: [
                      const Icon(Icons.person_outline_rounded,
                          size: 18, color: CampusColors.amber),
                      const SizedBox(width: 8),
                      Text(
                        'Personal Details',
                        style: CampusTextStyles.headingSM(color: textPrimary),
                      ),
                    ],
                  ),
                  const SizedBox(height: CampusSpacing.sm),

                  CampusCard(
                    padding: const EdgeInsets.all(CampusSpacing.lg),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Role & Institution (Locked)
                        TextFormField(
                          key: ValueKey('role_${activeCampus.id}_$_role'),
                          initialValue:
                              '${_role.toUpperCase()} • ${activeCampus.name} (${activeCampus.shortName})',
                          readOnly: true,
                          style: CampusTextStyles.bodyMD(color: textPrimary),
                          decoration: _buildInputDecoration(
                            labelText: 'Role & Institution',
                            isDark: isDark,
                            prefixIcon: const Icon(Icons.verified_user_outlined,
                                size: 20, color: CampusColors.amber),
                            suffixIcon: Icon(Icons.lock_rounded,
                                size: 16, color: textSecondary),
                            helperText: 'Locked to registration & campus verification records.',
                          ),
                        ),
                        const SizedBox(height: CampusSpacing.md),

                        // Full Name (Editable before verification, locked after)
                        TextFormField(
                          controller: _nameController,
                          readOnly: isVerified,
                          style: CampusTextStyles.bodyMD(color: textPrimary),
                          decoration: _buildInputDecoration(
                            labelText: 'Full Legal Name',
                            isDark: isDark,
                            prefixIcon: const Icon(Icons.badge_outlined,
                                size: 20, color: CampusColors.amber),
                            suffixIcon: isVerified
                                ? const Icon(Icons.lock_rounded,
                                    size: 16, color: CampusColors.success)
                                : Icon(Icons.edit_outlined,
                                    size: 16, color: textSecondary),
                            helperText: isVerified
                                ? 'Identity verified. Locked to your verified student document.'
                                : 'Enter your full legal name as it appears on your student ID.',
                            helperColor: isVerified ? CampusColors.success : null,
                          ),
                          validator: (val) {
                            if (val == null || val.trim().isEmpty) {
                              return 'Please enter your full legal name';
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: CampusSpacing.md),

                        // Username (30-day cooldown)
                        TextFormField(
                          controller: _usernameController,
                          readOnly: !_canChangeUsername,
                          style: CampusTextStyles.bodyMD(color: textPrimary),
                          decoration: _buildInputDecoration(
                            labelText: 'Campus Handle / Username',
                            prefixText: '@',
                            isDark: isDark,
                            prefixIcon: const Icon(Icons.alternate_email_rounded,
                                size: 20, color: CampusColors.amber),
                            suffixIcon: _canChangeUsername
                                ? Icon(Icons.edit_outlined,
                                    size: 16, color: textSecondary)
                                : const Icon(Icons.lock_clock_rounded,
                                    size: 16, color: CampusColors.amber),
                            helperText: _canChangeUsername
                                ? 'Can be updated once every 30 days.'
                                : 'Cooldown active: can update again in $_daysUntilUsernameChange days.',
                            helperColor: _canChangeUsername ? null : CampusColors.amber,
                          ),
                          validator: (val) {
                            if (val == null || val.trim().isEmpty) {
                              return 'Username cannot be empty';
                            }
                            if (!RegExp(r'^[a-zA-Z0-9_]{3,20}$').hasMatch(val.trim())) {
                              return '3-20 characters: letters, numbers, underscores only';
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: CampusSpacing.md),

                        // Phone Number
                        TextFormField(
                          controller: _phoneController,
                          keyboardType: TextInputType.phone,
                          style: CampusTextStyles.bodyMD(color: textPrimary),
                          decoration: _buildInputDecoration(
                            labelText: 'Phone Number (WhatsApp)',
                            isDark: isDark,
                            prefixIcon: const Icon(Icons.phone_outlined,
                                size: 20, color: CampusColors.amber),
                            helperText: 'Used by students & sellers for deal coordination.',
                          ),
                        ),
                        const SizedBox(height: CampusSpacing.md),

                        // Bio
                        TextFormField(
                          controller: _bioController,
                          maxLines: 2,
                          style: CampusTextStyles.bodyMD(color: textPrimary),
                          decoration: _buildInputDecoration(
                            labelText: 'Short Bio / About You',
                            isDark: isDark,
                            prefixIcon: const Icon(Icons.info_outline_rounded,
                                size: 20, color: CampusColors.amber),
                            helperText: 'A quick sentence introducing yourself to campus.',
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: CampusSpacing.xl),

                  // ── Campus Academic Details Header ──
                  Row(
                    children: [
                      const Icon(Icons.school_outlined,
                          size: 18, color: CampusColors.amber),
                      const SizedBox(width: 8),
                      Text(
                        'Campus & Academic Info',
                        style: CampusTextStyles.headingSM(color: textPrimary),
                      ),
                    ],
                  ),
                  const SizedBox(height: CampusSpacing.sm),

                  CampusCard(
                    padding: const EdgeInsets.all(CampusSpacing.lg),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        TextFormField(
                          controller: _facultyController,
                          style: CampusTextStyles.bodyMD(color: textPrimary),
                          decoration: _buildInputDecoration(
                            labelText: 'Faculty (e.g. Science, Computing)',
                            isDark: isDark,
                            prefixIcon: const Icon(Icons.account_balance_outlined,
                                size: 20, color: CampusColors.amber),
                          ),
                        ),
                        const SizedBox(height: CampusSpacing.md),
                        TextFormField(
                          controller: _departmentController,
                          style: CampusTextStyles.bodyMD(color: textPrimary),
                          decoration: _buildInputDecoration(
                            labelText: 'Department (e.g. Computer Science)',
                            isDark: isDark,
                            prefixIcon: const Icon(Icons.menu_book_rounded,
                                size: 20, color: CampusColors.amber),
                          ),
                        ),
                        const SizedBox(height: CampusSpacing.md),
                        DropdownButtonFormField<String>(
                          initialValue: _selectedLevel,
                          dropdownColor: isDark
                              ? CampusColors.surfaceDark
                              : CampusColors.surface,
                          style: CampusTextStyles.bodyMD(color: textPrimary),
                          decoration: _buildInputDecoration(
                            labelText: 'Current Level',
                            isDark: isDark,
                            prefixIcon: const Icon(Icons.stairs_rounded,
                                size: 20, color: CampusColors.amber),
                          ),
                          items: _levels
                              .map((lvl) => DropdownMenuItem(
                                    value: lvl,
                                    child: Text(
                                      lvl,
                                      style: CampusTextStyles.bodyMD(color: textPrimary),
                                    ),
                                  ))
                              .toList(),
                          onChanged: (val) =>
                              setState(() => _selectedLevel = val),
                        ),
                        const SizedBox(height: CampusSpacing.md),
                        TextFormField(
                          controller: _matricController,
                          style: CampusTextStyles.bodyMD(color: textPrimary),
                          decoration: _buildInputDecoration(
                            labelText: 'Matriculation / Student ID Number',
                            isDark: isDark,
                            prefixIcon: const Icon(Icons.pin_outlined,
                                size: 20, color: CampusColors.amber),
                            helperText: 'Confidential. Only used to cross-verify campus identity.',
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: CampusSpacing.xxl),

                  CampusButton(
                    label: 'Save Profile Changes',
                    isLoading: _isLoading,
                    onTap: _saveProfile,
                  ),
                  const SizedBox(height: CampusSpacing.xxl),
                ],
              ),
            ),
    );
  }
}
