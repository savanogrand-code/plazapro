import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as path;

import 'package:plaza/core/theme/app_theme.dart';
import 'package:plaza/core/theme/app_spacing.dart';
import 'package:plaza/core/providers/campus_provider.dart';
import 'package:plaza/features/auth/providers/auth_provider.dart';
import '../../../core/services/cloudinary_service.dart';
import '../../../core/utils/cloudinary_url_helper.dart';
import 'package:cached_network_image/cached_network_image.dart';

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

  final List<String> _levels = ['100 Level', '200 Level', '300 Level', '400 Level', '500 Level', 'Postgraduate'];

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
        } catch (e) {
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
          content: Text('✅ Profile updated successfully!'),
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

  @override
  Widget build(BuildContext context) {
    final plaza = context.plaza;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final activeCampus = ref.watch(activeCampusProvider);

    return Scaffold(
      backgroundColor: plaza.bg,
      appBar: AppBar(
        title: const Text('Edit Profile & Campus Info',
            style: TextStyle(fontWeight: FontWeight.w900, fontSize: 18)),
        backgroundColor: plaza.bg,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
          onPressed: () => context.canPop() ? context.pop() : context.go('/profile'),
        ),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : Form(
              key: _formKey,
              child: ListView(
                padding: const EdgeInsets.all(AppSpacing.lg),
                children: [
                  // Avatar Section
                  Center(
                    child: Stack(
                      children: [
                        CircleAvatar(
                          radius: 54,
                          backgroundColor: plaza.accent.withValues(alpha: 0.15),
                          backgroundImage: _selectedImage != null
                              ? (kIsWeb
                                  ? NetworkImage(_selectedImage!.path)
                                  : FileImage(File(_selectedImage!.path))
                                      as ImageProvider)
                              : (_avatarUrl != null
                                  ? CachedNetworkImageProvider(CloudinaryUrl.avatar(_avatarUrl!))
                                  : null),
                          child: _selectedImage == null && _avatarUrl == null
                              ? Icon(Icons.person, size: 54, color: plaza.accent)
                              : null,
                        ),
                        Positioned(
                          bottom: 0,
                          right: 0,
                          child: GestureDetector(
                            onTap: _pickImage,
                            child: Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: plaza.accent,
                                shape: BoxShape.circle,
                                border: Border.all(color: plaza.bg, width: 2),
                              ),
                              child: const Icon(Icons.camera_alt_rounded,
                                  color: Colors.white, size: 18),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xl),

                  // Personal Info Section
                  Text('Personal Details',
                      style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: plaza.accent)),
                  const SizedBox(height: AppSpacing.sm),
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: isDark
                          ? Colors.white.withValues(alpha: 0.04)
                          : Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                          color: isDark
                              ? Colors.white10
                              : Colors.black.withValues(alpha: 0.06)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Role & Institution (Locked)
                        TextFormField(
                          key: ValueKey('role_${activeCampus.id}_$_role'),
                          initialValue: '${_role.toUpperCase()} • ${activeCampus.name} (${activeCampus.shortName})',
                          readOnly: true,
                          decoration: const InputDecoration(
                            labelText: 'Role & Institution',
                            prefixIcon: Icon(Icons.verified_user_outlined),
                            suffixIcon: Icon(Icons.lock_rounded, size: 16, color: Colors.grey),
                            helperText: 'Locked to registration & verification documents.',
                          ),
                        ),
                        const SizedBox(height: 14),

                        // Full Name (Editable before verification, locked after)
                        TextFormField(
                          controller: _nameController,
                          readOnly: _verificationStatus == 'verified',
                          decoration: InputDecoration(
                            labelText: 'Full Legal Name',
                            prefixIcon: const Icon(Icons.badge_outlined),
                            suffixIcon: _verificationStatus == 'verified'
                                ? const Icon(Icons.lock_rounded, size: 16, color: Colors.grey)
                                : const Icon(Icons.edit_outlined, size: 16),
                            helperText: _verificationStatus == 'verified'
                                ? 'Identity verified. Locked to your verified student document.'
                                : 'Enter your full legal name as it appears on your student ID.',
                          ),
                          validator: (val) {
                            if (val == null || val.trim().isEmpty) {
                              return 'Please enter your full legal name';
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: 14),

                        // Username (30-day cooldown)
                        TextFormField(
                          controller: _usernameController,
                          readOnly: !_canChangeUsername,
                          decoration: InputDecoration(
                            labelText: 'Username',
                            prefixText: '@',
                            prefixIcon: const Icon(Icons.alternate_email_rounded),
                            suffixIcon: _canChangeUsername
                                ? const Icon(Icons.edit_outlined, size: 16)
                                : const Icon(Icons.lock_clock_rounded, size: 16, color: Colors.amber),
                            helperText: _canChangeUsername
                                ? 'Can be changed once every 30 days.'
                                : 'Cooldown active. Can change in $_daysUntilUsernameChange days.',
                            helperStyle: TextStyle(
                              color: _canChangeUsername ? null : Colors.amber.shade800,
                              fontWeight: _canChangeUsername ? null : FontWeight.w600,
                            ),
                          ),
                          validator: (val) {
                            if (val == null || val.trim().isEmpty) return 'Username cannot be empty';
                            if (!RegExp(r'^[a-zA-Z0-9_]{3,20}$').hasMatch(val.trim())) {
                              return '3-20 characters: letters, numbers, underscores only';
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: 14),

                        // Phone Number
                        TextFormField(
                          controller: _phoneController,
                          keyboardType: TextInputType.phone,
                          decoration: const InputDecoration(
                            labelText: 'Phone Number (WhatsApp)',
                            prefixIcon: Icon(Icons.phone_outlined),
                          ),
                        ),
                        const SizedBox(height: 14),

                        // Bio
                        TextFormField(
                          controller: _bioController,
                          maxLines: 2,
                          decoration: const InputDecoration(
                            labelText: 'Short Bio / About You',
                            prefixIcon: Icon(Icons.info_outline_rounded),
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: AppSpacing.xl),

                  // Campus Academic Details
                  Text('Campus & Academic Info',
                      style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: plaza.accent)),
                  const SizedBox(height: AppSpacing.sm),
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: isDark
                          ? Colors.white.withValues(alpha: 0.04)
                          : Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                          color: isDark
                              ? Colors.white10
                              : Colors.black.withValues(alpha: 0.06)),
                    ),
                    child: Column(
                      children: [
                        TextFormField(
                          controller: _facultyController,
                          decoration: const InputDecoration(
                            labelText: 'Faculty (e.g. Science, Arts)',
                            prefixIcon: Icon(Icons.school_outlined),
                          ),
                        ),
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: _departmentController,
                          decoration: const InputDecoration(
                            labelText: 'Department (e.g. Computer Science)',
                            prefixIcon: Icon(Icons.menu_book_rounded),
                          ),
                        ),
                        const SizedBox(height: 12),
                        DropdownButtonFormField<String>(
                          initialValue: _selectedLevel,
                          decoration: const InputDecoration(
                            labelText: 'Current Level',
                            prefixIcon: Icon(Icons.stairs_rounded),
                          ),
                          items: _levels
                              .map((lvl) => DropdownMenuItem(
                                    value: lvl,
                                    child: Text(lvl),
                                  ))
                              .toList(),
                          onChanged: (val) =>
                              setState(() => _selectedLevel = val),
                        ),
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: _matricController,
                          decoration: const InputDecoration(
                            labelText: 'Matriculation / Student ID Number',
                            prefixIcon: Icon(Icons.pin_outlined),
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: AppSpacing.xxl),
                  ElevatedButton(
                    onPressed: _saveProfile,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: plaza.accent,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    child: const Text('Save Profile Changes',
                        style: TextStyle(
                            fontWeight: FontWeight.w800, fontSize: 16)),
                  ),
                  const SizedBox(height: 40),
                ],
              ),
            ),
    );
  }
}
