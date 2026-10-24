import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import 'package:plaza/core/providers/campus_provider.dart';
import 'package:plaza/core/theme/app_theme.dart';
import 'package:plaza/core/theme/app_spacing.dart';
import 'package:plaza/core/theme/app_colors.dart';
import '../../auth/providers/auth_provider.dart';
import '../providers/verification_provider.dart';

class VerificationScreen extends ConsumerStatefulWidget {
  const VerificationScreen({super.key});

  @override
  ConsumerState<VerificationScreen> createState() => _VerificationScreenState();
}

class _VerificationScreenState extends ConsumerState<VerificationScreen> {
  final _matricController = TextEditingController();

  XFile? _studentIdFile;
  XFile? _selfieWithIdFile;
  XFile? _ninFile;
  XFile? _propertyDocFile;

  final _picker = ImagePicker();

  @override
  void dispose() {
    _matricController.dispose();
    super.dispose();
  }

  Future<void> _pickImage(void Function(XFile) onPicked, {bool preferCamera = false}) async {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (context) {
        final isDark = Theme.of(context).brightness == Brightness.dark;
        return Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: isDark ? AppColors.darkSurface : Colors.white,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Select Photo Source 📸',
                style: TextStyle(fontWeight: FontWeight.w900, fontSize: 18),
              ),
              const SizedBox(height: 16),
              ListTile(
                leading: Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: Colors.blue.withValues(alpha: 0.12),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.camera_alt_rounded, color: Colors.blue),
                ),
                title: const Text('Take Photo with Camera', style: TextStyle(fontWeight: FontWeight.bold)),
                subtitle: const Text('Ensure good lighting and sharp text', style: TextStyle(fontSize: 12)),
                onTap: () async {
                  Navigator.pop(context);
                  final file = await _picker.pickImage(
                    source: ImageSource.camera,
                    imageQuality: 80,
                    maxWidth: 1280,
                    preferredCameraDevice: preferCamera ? CameraDevice.front : CameraDevice.rear,
                  );
                  if (file != null) onPicked(file);
                },
              ),
              const SizedBox(height: 8),
              ListTile(
                leading: Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: Colors.purple.withValues(alpha: 0.12),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.photo_library_rounded, color: Colors.purple),
                ),
                title: const Text('Choose from Gallery', style: TextStyle(fontWeight: FontWeight.bold)),
                subtitle: const Text('Upload existing document snapshot', style: TextStyle(fontSize: 12)),
                onTap: () async {
                  Navigator.pop(context);
                  final file = await _picker.pickImage(
                    source: ImageSource.gallery,
                    imageQuality: 80,
                    maxWidth: 1280,
                  );
                  if (file != null) onPicked(file);
                },
              ),
            ],
          ),
        );
      },
    );
  }

  void _submit(String role) {
    HapticFeedback.mediumImpact();
    if (role == 'student') {
      if (_matricController.text.trim().isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Please enter your Matriculation / Reg Number')),
        );
        return;
      }
      if (_studentIdFile == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Please snap or upload your Student ID card photo')),
        );
        return;
      }
      if (_selfieWithIdFile == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Please take a selfie holding your Student ID')),
        );
        return;
      }

      ref.read(verificationControllerProvider.notifier).submitStudentVerification(
            studentId: _studentIdFile!,
            selfieWithId: _selfieWithIdFile!,
            matricNumber: _matricController.text.trim(),
          );
    } else if (role == 'guest') {
      if (_ninFile == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Please upload your Government ID or NIN slip')),
        );
        return;
      }
      if (_selfieWithIdFile == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Please take a selfie holding your ID')),
        );
        return;
      }

      ref.read(verificationControllerProvider.notifier).submitGuestVerification(
            ninDoc: _ninFile!,
            selfieWithId: _selfieWithIdFile!,
          );
    } else {
      if (_ninFile == null || _propertyDocFile == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Please upload both NIN and Property Documents')),
        );
        return;
      }
      ref
          .read(verificationControllerProvider.notifier)
          .submitLandlordVerification(_ninFile!, _propertyDocFile!);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final plaza = context.plaza;
    final isDark = theme.brightness == Brightness.dark;
    final profile = ref.watch(userProfileProvider).value;
    final verificationState = ref.watch(verificationControllerProvider);
    final activeCampus = ref.watch(activeCampusProvider);

    final isVerified = profile?.isVerified ?? false;
    final isPending = profile?.verificationStatus == 'pending';
    final role = profile?.role ?? 'student';
    final isLandlord = role == 'landlord' || role == 'both';

    return Scaffold(
      backgroundColor: plaza.bg,
      appBar: AppBar(
        backgroundColor: plaza.bg,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
          onPressed: () => context.canPop() ? context.pop() : context.go('/home'),
        ),
        title: const Text(
          'Identity Verification',
          style: TextStyle(fontWeight: FontWeight.w900, fontSize: 18),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.lg),
        children: [
          // ── Status Banner ──
          if (isVerified)
            _buildVerifiedBanner(plaza, isDark)
          else if (isPending)
            _buildPendingBanner(plaza, isDark)
          else
            _buildUnverifiedIntroBanner(plaza, isDark, isLandlord),

          const SizedBox(height: 24),

          // ── Trust & Safety Benefits ──
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: isDark ? Colors.white.withValues(alpha: 0.04) : Colors.white,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.06),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Icons.shield_rounded, color: plaza.accent, size: 20),
                    const SizedBox(width: 8),
                    const Text(
                      'Verification Benefits',
                      style: TextStyle(fontWeight: FontWeight.w900, fontSize: 15),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                _buildBenefitItem('Verified Badge displayed on your profile and listings', plaza),
                _buildBenefitItem('Access to Roommate matching and accommodation requests', plaza),
                _buildBenefitItem('Faster inquiries and higher peer trust', plaza),
                _buildBenefitItem('Protected against impersonation and scam accounts', plaza),
              ],
            ),
          ),
          const SizedBox(height: 24),

          if (!isVerified) ...[
            Text(
              isLandlord
                  ? 'Landlord / Agent Verification'
                  : (profile?.role == 'guest')
                      ? 'Campus Guest Verification'
                      : 'Student Verification Studio',
              style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 18),
            ),
            const SizedBox(height: 12),

            if (role == 'student') ...[
              // Student Step 1: Matric Number
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: isDark ? Colors.white.withValues(alpha: 0.04) : Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: isDark ? Colors.white10 : Colors.black12),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      '1. Matriculation / Registration Number',
                      style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
                    ),
                    const SizedBox(height: 6),
                    TextField(
                      controller: _matricController,
                      decoration: InputDecoration(
                        hintText: 'e.g. 210103001 or ${activeCampus.shortName}/SCI/21/0402',
                        border: const OutlineInputBorder(),
                        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),

              // Student Step 2: Student ID Card Photo
              _buildDocUploadCard(
                title: '2. Student ID Card Snapshot',
                subtitle: 'Ensure your full name, photo, and matric number are clearly legible.',
                file: _studentIdFile,
                icon: Icons.badge_outlined,
                onTap: () => _pickImage((f) => setState(() => _studentIdFile = f)),
                isDark: isDark,
              ),
              const SizedBox(height: 14),

              // Student Step 3: Selfie with ID Card
              _buildDocUploadCard(
                title: '3. Selfie Holding Your Student ID',
                subtitle: 'Hold your ID card beside your face so our safety team can verify your identity.',
                file: _selfieWithIdFile,
                icon: Icons.face_retouching_natural_rounded,
                onTap: () => _pickImage((f) => setState(() => _selfieWithIdFile = f), preferCamera: true),
                isDark: isDark,
              ),
            ] else if (role == 'guest') ...[
              // Guest Step 1: NIN Document
              _buildDocUploadCard(
                title: '1. Government ID / NIN Slip',
                subtitle: 'National Identity Card, Driver’s License, or Voter’s Card.',
                file: _ninFile,
                icon: Icons.credit_card_rounded,
                onTap: () => _pickImage((f) => setState(() => _ninFile = f)),
                isDark: isDark,
              ),
              const SizedBox(height: 14),

              // Guest Step 2: Selfie holding ID
              _buildDocUploadCard(
                title: '2. Selfie Holding Your ID',
                subtitle: 'Hold your identity card beside your face so our safety team can verify your identity.',
                file: _selfieWithIdFile,
                icon: Icons.face_retouching_natural_rounded,
                onTap: () => _pickImage((f) => setState(() => _selfieWithIdFile = f), preferCamera: true),
                isDark: isDark,
              ),
            ] else ...[
              // Landlord Step 1: NIN Document
              _buildDocUploadCard(
                title: '1. Government ID / NIN Slip',
                subtitle: 'National Identity Card, Driver’s License, or Voter’s Card.',
                file: _ninFile,
                icon: Icons.credit_card_rounded,
                onTap: () => _pickImage((f) => setState(() => _ninFile = f)),
                isDark: isDark,
              ),
              const SizedBox(height: 14),

              // Landlord Step 2: Property Proof
              _buildDocUploadCard(
                title: '2. Property / Caretaker Authorization Proof',
                subtitle: 'Hostel utility bill, tenancy caretaker letter, or land receipt.',
                file: _propertyDocFile,
                icon: Icons.apartment_rounded,
                onTap: () => _pickImage((f) => setState(() => _propertyDocFile = f)),
                isDark: isDark,
              ),
            ],

            const SizedBox(height: 24),

            // Submit Button
            verificationState.isLoading
                ? const Center(child: CircularProgressIndicator())
                : ElevatedButton.icon(
                    onPressed: () => _submit(role),
                    icon: const Icon(Icons.verified_user_rounded, size: 20),
                    label: Text(
                      isPending ? 'Update Documents' : 'Submit for Verification',
                      style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: plaza.accent,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                  ),

            if (!isVerified) ...[
              const SizedBox(height: 12),
              TextButton(
                onPressed: () => context.canPop() ? context.pop() : context.go('/home'),
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  foregroundColor: plaza.textSecondary,
                ),
                child: const Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      'Browse Campus First (Limited Privileges)',
                      style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                    ),
                    SizedBox(width: 6),
                    Icon(Icons.arrow_forward_rounded, size: 14),
                  ],
                ),
              ),
            ],
          ],
          const SizedBox(height: 40),
        ],
      ),
    );
  }

  Widget _buildVerifiedBanner(PlazaThemeExtension plaza, bool isDark) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.green.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.green.withValues(alpha: 0.3)),
      ),
      child: const Row(
        children: [
          Icon(Icons.verified_rounded, color: Colors.green, size: 40),
          SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Account Verified',
                  style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16, color: Colors.green),
                ),
                SizedBox(height: 4),
                Text(
                  'Your student identity has been verified by the Plaza Trust & Safety team.',
                  style: TextStyle(fontSize: 12, height: 1.3),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPendingBanner(PlazaThemeExtension plaza, bool isDark) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.orange.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.orange.withValues(alpha: 0.3)),
      ),
      child: const Row(
        children: [
          Icon(Icons.hourglass_top_rounded, color: Colors.orange, size: 36),
          SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Verification Under Review',
                  style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16, color: Colors.orange),
                ),
                SizedBox(height: 4),
                Text(
                  'Our campus safety team is reviewing your documents. Approvals usually take 1-2 hours.',
                  style: TextStyle(fontSize: 12, height: 1.3),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildUnverifiedIntroBanner(PlazaThemeExtension plaza, bool isDark, bool isLandlord) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            Colors.blue.shade800,
            plaza.accent,
          ],
        ),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.2),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.verified_user_rounded, color: Colors.white, size: 24),
              ),
              const SizedBox(width: 10),
              Text(
                isLandlord ? 'Landlord Verification' : 'Student Verification',
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w900,
                  fontSize: 18,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          const Text(
            'Upload your official credentials to get your verified checkmark and build 100% trust with the campus community.',
            style: TextStyle(color: Colors.white70, fontSize: 13, height: 1.3),
          ),
        ],
      ),
    );
  }

  Widget _buildBenefitItem(String text, PlazaThemeExtension plaza) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.check_circle_outline_rounded, size: 16, color: plaza.accent),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, height: 1.3),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDocUploadCard({
    required String title,
    required String subtitle,
    required XFile? file,
    required IconData icon,
    required VoidCallback onTap,
    required bool isDark,
  }) {
    final plaza = context.plaza;

    return Container(
      decoration: BoxDecoration(
        color: isDark ? Colors.white.withValues(alpha: 0.04) : Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: file != null
              ? Colors.green.withValues(alpha: 0.4)
              : (isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.08)),
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: file != null
                          ? Colors.green.withValues(alpha: 0.15)
                          : plaza.accent.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      file != null ? Icons.check_circle_rounded : icon,
                      color: file != null ? Colors.green : plaza.accent,
                      size: 22,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 14),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          subtitle,
                          style: TextStyle(fontSize: 11, color: plaza.textSecondary),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              if (file != null) ...[
                const SizedBox(height: 12),
                Container(
                  height: 120,
                  width: double.infinity,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.green.withValues(alpha: 0.3)),
                    image: DecorationImage(
                      image: kIsWeb
                          ? NetworkImage(file.path)
                          : FileImage(File(file.path)) as ImageProvider,
                      fit: BoxFit.cover,
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    TextButton.icon(
                      onPressed: onTap,
                      icon: const Icon(Icons.refresh_rounded, size: 14),
                      label: const Text('Change Photo', style: TextStyle(fontSize: 12)),
                    ),
                  ],
                ),
              ] else ...[
                const SizedBox(height: 12),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  decoration: BoxDecoration(
                    color: isDark ? Colors.white.withValues(alpha: 0.04) : Colors.black.withValues(alpha: 0.03),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: plaza.borderColor,
                      style: BorderStyle.solid,
                    ),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.add_a_photo_outlined, size: 18, color: plaza.accent),
                      const SizedBox(width: 8),
                      Text(
                        'Snap or Upload Document',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 13,
                          color: plaza.accent,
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
    );
  }
}
