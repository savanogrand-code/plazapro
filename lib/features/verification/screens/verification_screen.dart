import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import 'package:plaza/core/providers/campus_provider.dart';
import 'package:plaza/core/theme/campus_colors.dart';
import 'package:plaza/core/theme/campus_shadows.dart';
import 'package:plaza/core/theme/campus_spacing.dart';
import 'package:plaza/core/theme/campus_typography.dart';
import 'package:plaza/shared/widgets/campus_button.dart';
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
        final cardBg = isDark ? CampusColors.surfaceDark : CampusColors.surface;
        final textPrimary = isDark ? CampusColors.textPrimaryDark : CampusColors.textPrimary;
        final textSecondary = isDark ? CampusColors.textSecondaryDark : CampusColors.textSecondary;

        return Container(
          padding: const EdgeInsets.all(CampusSpacing.xl),
          decoration: BoxDecoration(
            color: cardBg,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(CampusRadius.xxl)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Select Photo Source 📸',
                style: CampusTextStyles.headingMD(color: textPrimary),
              ),
              const SizedBox(height: CampusSpacing.lg),
              ListTile(
                leading: Container(
                  padding: const EdgeInsets.all(CampusSpacing.sm + 2),
                  decoration: BoxDecoration(
                    color: CampusColors.amber.withValues(alpha: 0.12),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.camera_alt_rounded, color: CampusColors.amber),
                ),
                title: Text('Take Photo with Camera', style: CampusTextStyles.headingSM(color: textPrimary)),
                subtitle: Text('Ensure good lighting and sharp text', style: CampusTextStyles.bodySM(color: textSecondary)),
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
              const SizedBox(height: CampusSpacing.sm),
              ListTile(
                leading: Container(
                  padding: const EdgeInsets.all(CampusSpacing.sm + 2),
                  decoration: BoxDecoration(
                    color: CampusColors.amber.withValues(alpha: 0.12),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.photo_library_rounded, color: CampusColors.amber),
                ),
                title: Text('Choose from Gallery', style: CampusTextStyles.headingSM(color: textPrimary)),
                subtitle: Text('Upload existing document snapshot', style: CampusTextStyles.bodySM(color: textSecondary)),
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
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final profile = ref.watch(userProfileProvider).value;
    final verificationState = ref.watch(verificationControllerProvider);
    final activeCampus = ref.watch(activeCampusProvider);

    final isVerified = profile?.isVerified ?? false;
    final isPending = profile?.verificationStatus == 'pending';
    final role = profile?.role ?? 'student';
    final isLandlord = role == 'landlord' || role == 'both';

    final bgColor = isDark ? CampusColors.backgroundDark : CampusColors.background;
    final cardBg = isDark ? CampusColors.surfaceDark : CampusColors.surface;
    final borderColor = isDark ? CampusColors.borderDark : CampusColors.border;
    final textPrimary = isDark ? CampusColors.textPrimaryDark : CampusColors.textPrimary;
    final textSecondary = isDark ? CampusColors.textSecondaryDark : CampusColors.textSecondary;

    return Scaffold(
      backgroundColor: bgColor,
      appBar: AppBar(
        backgroundColor: bgColor,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: Icon(Icons.arrow_back_ios_new_rounded, size: 18, color: textPrimary),
          onPressed: () => context.canPop() ? context.pop() : context.go('/home'),
        ),
        title: Text(
          'Identity Verification',
          style: CampusTextStyles.displayMD(color: textPrimary),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(CampusSpacing.lg),
        children: [
          // ── Status Banner ──
          if (isVerified)
            _buildVerifiedBanner(isDark)
          else if (isPending)
            _buildPendingBanner(isDark)
          else
            _buildUnverifiedIntroBanner(isLandlord),

          const SizedBox(height: CampusSpacing.xl),

          // ── Trust & Safety Benefits ──
          Container(
            padding: const EdgeInsets.all(CampusSpacing.lg),
            decoration: BoxDecoration(
              color: cardBg,
              borderRadius: BorderRadius.circular(CampusRadius.xl),
              border: Border.all(color: borderColor),
              boxShadow: isDark ? CampusShadows.none : CampusShadows.cardLight,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.shield_rounded, color: CampusColors.amber, size: 20),
                    const SizedBox(width: CampusSpacing.sm),
                    Text(
                      'Verification Benefits',
                      style: CampusTextStyles.headingSM(color: textPrimary),
                    ),
                  ],
                ),
                const SizedBox(height: CampusSpacing.md),
                _buildBenefitItem('Verified Badge displayed on your profile and listings', textSecondary),
                _buildBenefitItem('Access to Roommate matching and accommodation requests', textSecondary),
                _buildBenefitItem('Faster inquiries and higher peer trust', textSecondary),
                _buildBenefitItem('Protected against impersonation and scam accounts', textSecondary),
              ],
            ),
          ),
          const SizedBox(height: CampusSpacing.xl),

          if (!isVerified) ...[
            Text(
              isLandlord
                  ? 'Landlord / Agent Verification'
                  : (profile?.role == 'guest')
                      ? 'Campus Guest Verification'
                      : 'Student Verification Studio',
              style: CampusTextStyles.headingMD(color: textPrimary),
            ),
            const SizedBox(height: CampusSpacing.md),

            if (role == 'student') ...[
              // Student Step 1: Matric Number
              Container(
                padding: const EdgeInsets.all(CampusSpacing.lg),
                decoration: BoxDecoration(
                  color: cardBg,
                  borderRadius: BorderRadius.circular(CampusRadius.lg),
                  border: Border.all(color: borderColor),
                  boxShadow: isDark ? CampusShadows.none : CampusShadows.cardLight,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '1. Matriculation / Registration Number',
                      style: CampusTextStyles.headingSM(color: textPrimary),
                    ),
                    const SizedBox(height: CampusSpacing.sm),
                    TextField(
                      controller: _matricController,
                      style: CampusTextStyles.bodyMD(color: textPrimary),
                      decoration: InputDecoration(
                        hintText: 'e.g. 210103001 or ${activeCampus.shortName}/SCI/21/0402',
                        hintStyle: CampusTextStyles.bodyMD(color: textSecondary),
                        filled: true,
                        fillColor: isDark ? CampusColors.surfaceVariantDark : CampusColors.surfaceVariant,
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
                          borderSide: const BorderSide(color: CampusColors.amber, width: 2),
                        ),
                        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: CampusSpacing.md),

              // Student Step 2: Student ID Card Photo
              _buildDocUploadCard(
                title: '2. Student ID Card Snapshot',
                subtitle: 'Ensure your full name, photo, and matric number are clearly legible.',
                file: _studentIdFile,
                icon: Icons.badge_outlined,
                onTap: () => _pickImage((f) => setState(() => _studentIdFile = f)),
                isDark: isDark,
              ),
              const SizedBox(height: CampusSpacing.md),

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
              const SizedBox(height: CampusSpacing.md),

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
              const SizedBox(height: CampusSpacing.md),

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

            const SizedBox(height: CampusSpacing.xl),

            // Submit Button
            CampusButton(
              label: isPending ? 'Update Documents' : 'Submit for Verification',
              isLoading: verificationState.isLoading,
              onTap: () => _submit(role),
            ),

            if (!isVerified) ...[
              const SizedBox(height: CampusSpacing.md),
              TextButton(
                onPressed: () => context.canPop() ? context.pop() : context.go('/home'),
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  foregroundColor: textSecondary,
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      'Browse Campus First (Limited Privileges)',
                      style: CampusTextStyles.labelMD(color: textSecondary),
                    ),
                    const SizedBox(width: 6),
                    Icon(Icons.arrow_forward_rounded, size: 14, color: textSecondary),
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

  Widget _buildVerifiedBanner(bool isDark) {
    return Container(
      padding: const EdgeInsets.all(CampusSpacing.lg),
      decoration: BoxDecoration(
        color: CampusColors.success.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(CampusRadius.xl),
        border: Border.all(color: CampusColors.success.withValues(alpha: 0.3)),
      ),
      child: Row(
        children: [
          const Icon(Icons.verified_rounded, color: CampusColors.success, size: 40),
          const SizedBox(width: CampusSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Account Verified',
                  style: CampusTextStyles.headingMD(color: CampusColors.success),
                ),
                const SizedBox(height: 4),
                Text(
                  'Your student identity has been verified by the Plaza Trust & Safety team.',
                  style: CampusTextStyles.bodySM(color: isDark ? CampusColors.textSecondaryDark : CampusColors.textSecondary),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPendingBanner(bool isDark) {
    return Container(
      padding: const EdgeInsets.all(CampusSpacing.lg),
      decoration: BoxDecoration(
        color: CampusColors.amber.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(CampusRadius.xl),
        border: Border.all(color: CampusColors.amber.withValues(alpha: 0.3)),
      ),
      child: Row(
        children: [
          const Icon(Icons.hourglass_top_rounded, color: CampusColors.amber, size: 36),
          const SizedBox(width: CampusSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Verification Under Review',
                  style: CampusTextStyles.headingMD(color: CampusColors.amber),
                ),
                const SizedBox(height: 4),
                Text(
                  'Our campus safety team is reviewing your documents. Approvals usually take 1-2 hours.',
                  style: CampusTextStyles.bodySM(color: isDark ? CampusColors.textSecondaryDark : CampusColors.textSecondary),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildUnverifiedIntroBanner(bool isLandlord) {
    return Container(
      padding: const EdgeInsets.all(CampusSpacing.xl),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [
            Color(0xFF1B4332), // Forest deep green
            CampusColors.amber,
          ],
        ),
        borderRadius: BorderRadius.circular(CampusRadius.xl),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(CampusSpacing.sm),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.2),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.verified_user_rounded, color: Colors.white, size: 24),
              ),
              const SizedBox(width: CampusSpacing.md),
              Text(
                isLandlord ? 'Landlord Verification' : 'Student Verification',
                style: CampusTextStyles.headingMD(color: Colors.white),
              ),
            ],
          ),
          const SizedBox(height: CampusSpacing.md),
          Text(
            'Upload your official credentials to get your verified checkmark and build 100% trust with the campus community.',
            style: CampusTextStyles.bodySM(color: Colors.white70),
          ),
        ],
      ),
    );
  }

  Widget _buildBenefitItem(String text, Color textColor) {
    return Padding(
      padding: const EdgeInsets.only(bottom: CampusSpacing.sm),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.check_circle_outline_rounded, size: 16, color: CampusColors.amber),
          const SizedBox(width: CampusSpacing.sm),
          Expanded(
            child: Text(
              text,
              style: CampusTextStyles.bodySM(color: textColor),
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
    final cardBg = isDark ? CampusColors.surfaceDark : CampusColors.surface;
    final borderColor = isDark ? CampusColors.borderDark : CampusColors.border;
    final textPrimary = isDark ? CampusColors.textPrimaryDark : CampusColors.textPrimary;
    final textSecondary = isDark ? CampusColors.textSecondaryDark : CampusColors.textSecondary;

    return Container(
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(CampusRadius.lg),
        border: Border.all(
          color: file != null
              ? CampusColors.success.withValues(alpha: 0.5)
              : borderColor,
        ),
        boxShadow: isDark ? CampusShadows.none : CampusShadows.cardLight,
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(CampusSpacing.lg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(CampusSpacing.md),
                    decoration: BoxDecoration(
                      color: file != null
                          ? CampusColors.success.withValues(alpha: 0.15)
                          : CampusColors.amber.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(CampusRadius.md),
                    ),
                    child: Icon(
                      file != null ? Icons.check_circle_rounded : icon,
                      color: file != null ? CampusColors.success : CampusColors.amber,
                      size: 22,
                    ),
                  ),
                  const SizedBox(width: CampusSpacing.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          style: CampusTextStyles.headingSM(color: textPrimary),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          subtitle,
                          style: CampusTextStyles.bodySM(color: textSecondary),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              if (file != null) ...[
                const SizedBox(height: CampusSpacing.md),
                Container(
                  height: 120,
                  width: double.infinity,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(CampusRadius.md),
                    border: Border.all(color: CampusColors.success.withValues(alpha: 0.3)),
                    image: DecorationImage(
                      image: kIsWeb
                          ? NetworkImage(file.path)
                          : FileImage(File(file.path)) as ImageProvider,
                      fit: BoxFit.cover,
                    ),
                  ),
                ),
                const SizedBox(height: CampusSpacing.sm),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    TextButton.icon(
                      onPressed: onTap,
                      icon: const Icon(Icons.refresh_rounded, size: 14),
                      label: Text('Change Photo', style: CampusTextStyles.labelMD(color: CampusColors.amber)),
                    ),
                  ],
                ),
              ] else ...[
                const SizedBox(height: CampusSpacing.md),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(vertical: CampusSpacing.md),
                  decoration: BoxDecoration(
                    color: isDark ? CampusColors.surfaceVariantDark : CampusColors.surfaceVariant,
                    borderRadius: BorderRadius.circular(CampusRadius.md),
                    border: Border.all(color: borderColor),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(Icons.add_a_photo_outlined, size: 18, color: CampusColors.amber),
                      const SizedBox(width: CampusSpacing.sm),
                      Text(
                        'Snap or Upload Document',
                        style: CampusTextStyles.labelMD(color: CampusColors.amber),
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
