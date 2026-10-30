import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:plaza/core/theme/campus_colors.dart';
import 'package:plaza/core/theme/campus_typography.dart';
import 'package:plaza/core/theme/campus_spacing.dart';
import 'package:plaza/core/utils/cloudinary_url_helper.dart';
import 'package:plaza/core/services/resend_service.dart';
import 'package:plaza/shared/widgets/campus_card.dart';
import 'package:plaza/shared/widgets/campus_empty_state.dart';
import '../providers/admin_provider.dart';
import '../../auth/models/user_profile.dart';
import '../../verification/repositories/verification_repository.dart';

class AdminVerificationsScreen extends ConsumerWidget {
  const AdminVerificationsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final verificationsState = ref.watch(pendingVerificationsProvider);

    final bg = isDark ? CampusColors.backgroundDark : CampusColors.background;
    final textPrimary = isDark ? CampusColors.textPrimaryDark : CampusColors.textPrimary;
    final textSecondary = isDark ? CampusColors.textSecondaryDark : CampusColors.textSecondary;

    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
        title: Text(
          'Pending Verifications',
          style: GoogleFonts.instrumentSerif(
            fontSize: 22,
            fontWeight: FontWeight.w700,
            color: textPrimary,
          ),
        ),
        backgroundColor: bg,
        elevation: 0,
        scrolledUnderElevation: 0,
        leading: IconButton(
          icon: Icon(Icons.arrow_back_ios_new_rounded, size: 18, color: textPrimary),
          onPressed: () => context.canPop() ? context.pop() : context.go('/dashboard'),
        ),
        actions: [
          IconButton(
            icon: Icon(Icons.refresh_rounded, color: textPrimary),
            tooltip: 'Refresh Queue',
            onPressed: () {
              HapticFeedback.lightImpact();
              ref.invalidate(pendingVerificationsProvider);
              ref.invalidate(adminStatsProvider);
            },
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: RefreshIndicator(
        color: CampusColors.amber,
        onRefresh: () async {
          ref.invalidate(pendingVerificationsProvider);
          ref.invalidate(adminStatsProvider);
          await ref.read(pendingVerificationsProvider.future);
        },
        child: verificationsState.when(
          data: (users) {
            if (users.isEmpty) {
              return ListView(
                children: [
                  SizedBox(
                    height: MediaQuery.of(context).size.height * 0.7,
                    child: Center(
                      child: CampusEmptyState(
                        icon: Icons.verified_user_outlined,
                        title: 'All Caught Up!',
                        body: 'No pending student identity verifications awaiting moderation.',
                        ctaLabel: 'Refresh Queue',
                        onCta: () {
                          HapticFeedback.lightImpact();
                          ref.invalidate(pendingVerificationsProvider);
                        },
                      ),
                    ),
                  ),
                ],
              );
            }

            return ListView.separated(
              padding: const EdgeInsets.symmetric(
                horizontal: CampusSpacing.pagePadding,
                vertical: CampusSpacing.lg,
              ),
              itemCount: users.length,
              separatorBuilder: (context, index) => const SizedBox(height: CampusSpacing.lg),
              itemBuilder: (context, index) {
                final user = users[index];
                return CampusCard(
                  accentTop: true,
                  padding: const EdgeInsets.all(CampusSpacing.lg),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // User Identity Row
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          CircleAvatar(
                            radius: 26,
                            backgroundColor: CampusColors.amber.withAlpha(isDark ? 35 : 25),
                            backgroundImage: user.avatarUrl != null
                                ? CachedNetworkImageProvider(CloudinaryUrl.avatar(user.avatarUrl!))
                                : null,
                            child: user.avatarUrl == null
                                ? const Icon(Icons.person_rounded, color: CampusColors.amber, size: 28)
                                : null,
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        user.fullName ?? 'Campus Student',
                                        style: CampusTextStyles.headingMD(color: textPrimary),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                      decoration: BoxDecoration(
                                        color: CampusColors.amber.withAlpha(isDark ? 35 : 25),
                                        borderRadius: BorderRadius.circular(CampusRadius.full),
                                        border: Border.all(color: CampusColors.amber.withAlpha(80)),
                                      ),
                                      child: Text(
                                        'PENDING',
                                        style: CampusTextStyles.labelSM(color: CampusColors.amber),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 4),
                                if (user.email != null)
                                  Text(
                                    user.email!,
                                    style: CampusTextStyles.bodySM(color: textSecondary),
                                  ),
                                const SizedBox(height: 8),
                                Wrap(
                                  spacing: 6,
                                  runSpacing: 6,
                                  children: [
                                    _BadgeChip(
                                      label: (user.role ?? 'STUDENT').toUpperCase(),
                                      bgColor: CampusColors.amber.withAlpha(25),
                                      textColor: CampusColors.amber,
                                    ),
                                    if (user.matricNumber != null && user.matricNumber!.isNotEmpty)
                                      _BadgeChip(
                                        label: 'Matric: ${user.matricNumber}',
                                        bgColor: CampusColors.info.withAlpha(25),
                                        textColor: CampusColors.info,
                                      ),
                                    if (user.department != null && user.department!.isNotEmpty)
                                      _BadgeChip(
                                        label: '${user.department} ${user.level != null ? "(${user.level})" : ""}',
                                        bgColor: const Color(0xFF8B5CF6).withAlpha(25),
                                        textColor: const Color(0xFF8B5CF6),
                                      ),
                                    _BadgeChip(
                                      label: 'Campus: ${user.campusId?.toUpperCase() ?? "FULAFIA"}',
                                      bgColor: CampusColors.success.withAlpha(25),
                                      textColor: CampusColors.success,
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: CampusSpacing.lg),

                      // Document Previews
                      Text(
                        'Submitted Verification Credentials',
                        style: CampusTextStyles.labelMD(color: textSecondary),
                      ),
                      const SizedBox(height: CampusSpacing.sm),

                      if (user.studentIdUrl != null)
                        _DocPreviewTile(
                          title: 'Student ID Card (Front/Back)',
                          url: user.studentIdUrl!,
                          icon: Icons.badge_outlined,
                        ),
                      if (user.selfieWithIdUrl != null)
                        _DocPreviewTile(
                          title: 'Live Selfie Holding Student ID',
                          url: user.selfieWithIdUrl!,
                          icon: Icons.face_retouching_natural_rounded,
                        ),
                      if (user.ninUrl != null)
                        _DocPreviewTile(
                          title: 'National Identity Number (NIN)',
                          url: user.ninUrl!,
                          icon: Icons.credit_card_outlined,
                        ),
                      if (user.propertyDocUrl != null)
                        _DocPreviewTile(
                          title: 'Landlord Property Ownership Document',
                          url: user.propertyDocUrl!,
                          icon: Icons.description_outlined,
                        ),
                      if (user.studentIdUrl == null &&
                          user.selfieWithIdUrl == null &&
                          user.ninUrl == null &&
                          user.propertyDocUrl == null)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          child: Text(
                            'No documents provided in this request.',
                            style: CampusTextStyles.bodySM(color: textSecondary),
                          ),
                        ),

                      const SizedBox(height: CampusSpacing.lg),

                      // Moderation Action Buttons
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: () => _showRejectDialog(context, ref, user),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: CampusColors.error,
                                side: const BorderSide(color: CampusColors.error),
                                padding: const EdgeInsets.symmetric(vertical: 12),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(CampusRadius.md),
                                ),
                              ),
                              icon: const Icon(Icons.close_rounded, size: 18),
                              label: Text('Reject', style: CampusTextStyles.buttonMD(color: CampusColors.error)),
                            ),
                          ),
                          const SizedBox(width: CampusSpacing.md),
                          Expanded(
                            child: ElevatedButton.icon(
                              onPressed: () => _handleApprove(context, ref, user),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: CampusColors.success,
                                foregroundColor: Colors.white,
                                padding: const EdgeInsets.symmetric(vertical: 12),
                                elevation: 0,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(CampusRadius.md),
                                ),
                              ),
                              icon: const Icon(Icons.check_rounded, size: 18),
                              label: Text('Approve', style: CampusTextStyles.buttonMD(color: Colors.white)),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                );
              },
            );
          },
          loading: () => const Center(
            child: CircularProgressIndicator(color: CampusColors.amber),
          ),
          error: (err, _) => Center(
            child: Text(
              'Error loading verifications: $err',
              style: CampusTextStyles.bodyMD(color: CampusColors.error),
            ),
          ),
        ),
      ),
    );
  }

  void _handleApprove(BuildContext context, WidgetRef ref, UserProfile user) async {
    final scaffoldMsg = ScaffoldMessenger.of(context);
    try {
      HapticFeedback.mediumImpact();
      await ref
          .read(adminRepositoryProvider)
          .updateVerificationStatus(user.id, 'verified');

      try {
        await Supabase.instance.client.from('user_achievements').upsert({
          'user_id': user.id,
          'badge_id': 'verified_student',
        }, onConflict: 'user_id, badge_id');
      } catch (_) {}

      // Trigger Resend Verification Approval Email
      if (user.email != null && user.email!.isNotEmpty) {
        try {
          ResendService.sendVerificationStatusEmail(
            toEmail: user.email!,
            name: user.fullName ?? 'Student',
            isApproved: true,
            role: user.role,
          );
        } catch (_) {}
      }

      ref.invalidate(pendingVerificationsProvider);
      ref.invalidate(adminStatsProvider);
      scaffoldMsg.showSnackBar(
        SnackBar(
          content: Text('${user.fullName ?? "Student"} verified successfully! Notification sent.'),
          backgroundColor: CampusColors.success,
        ),
      );
    } catch (e) {
      scaffoldMsg.showSnackBar(
        SnackBar(content: Text('Approval failed: $e'), backgroundColor: CampusColors.error),
      );
    }
  }

  void _showRejectDialog(BuildContext context, WidgetRef ref, UserProfile user) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => _RejectVerificationSheet(
        user: user,
        onConfirm: (reason) async {
          Navigator.pop(ctx);
          final scaffoldMsg = ScaffoldMessenger.of(context);
          try {
            HapticFeedback.heavyImpact();
            await ref
                .read(adminRepositoryProvider)
                .updateVerificationStatus(user.id, 'rejected', reason: reason);

            if (user.email != null && user.email!.isNotEmpty) {
              try {
                ResendService.sendVerificationStatusEmail(
                  toEmail: user.email!,
                  name: user.fullName ?? 'Student',
                  isApproved: false,
                  rejectionReason: reason,
                  role: user.role,
                );
              } catch (_) {}
            }

            ref.invalidate(pendingVerificationsProvider);
            ref.invalidate(adminStatsProvider);
            scaffoldMsg.showSnackBar(
              SnackBar(
                content: Text('Verification rejected. Reason sent to ${user.email ?? "student"}.'),
                backgroundColor: CampusColors.amber,
              ),
            );
          } catch (e) {
            scaffoldMsg.showSnackBar(
              SnackBar(content: Text('Rejection failed: $e'), backgroundColor: CampusColors.error),
            );
          }
        },
      ),
    );
  }
}

class _RejectVerificationSheet extends StatefulWidget {
  final UserProfile user;
  final ValueChanged<String> onConfirm;

  const _RejectVerificationSheet({
    required this.user,
    required this.onConfirm,
  });

  @override
  State<_RejectVerificationSheet> createState() => _RejectVerificationSheetState();
}

class _RejectVerificationSheetState extends State<_RejectVerificationSheet> {
  final _controller = TextEditingController();
  String? _selectedChip;

  final _quickChips = const [
    'Blurry Photo',
    'ID Expired',
    'Name Mismatch',
    'Unrelated Document',
    'Fake ID',
  ];

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _selectChip(String chip) {
    setState(() {
      _selectedChip = chip;
      if (_controller.text.isEmpty) {
        _controller.text = chip;
      } else {
        _controller.text = '$chip: ${_controller.text}';
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final surface = isDark ? CampusColors.surfaceDark : CampusColors.surface;
    final textPrimary = isDark ? CampusColors.textPrimaryDark : CampusColors.textPrimary;
    final textSecondary = isDark ? CampusColors.textSecondaryDark : CampusColors.textSecondary;
    final border = isDark ? CampusColors.borderDark : CampusColors.border;

    return Container(
      padding: EdgeInsets.only(
        left: CampusSpacing.pagePadding,
        right: CampusSpacing.pagePadding,
        top: 24,
        bottom: MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      decoration: BoxDecoration(
        color: surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(CampusRadius.xl)),
        border: Border(top: BorderSide(color: border)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Reject Verification',
                style: CampusTextStyles.headingLG(color: textPrimary),
              ),
              IconButton(
                icon: Icon(Icons.close_rounded, color: textSecondary, size: 22),
                onPressed: () => Navigator.pop(context),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            'Select a quick reason below or specify custom instructions for ${widget.user.fullName ?? "the student"}.',
            style: CampusTextStyles.bodySM(color: textSecondary),
          ),
          const SizedBox(height: CampusSpacing.lg),

          // Quick-Chips
          Text(
            'QUICK REJECTION REASONS',
            style: CampusTextStyles.labelSM(color: CampusColors.amber),
          ),
          const SizedBox(height: CampusSpacing.sm),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: _quickChips.map((chip) {
              final isSelected = _selectedChip == chip;
              return InkWell(
                onTap: () {
                  HapticFeedback.selectionClick();
                  _selectChip(chip);
                },
                borderRadius: BorderRadius.circular(CampusRadius.full),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                  decoration: BoxDecoration(
                    color: isSelected
                        ? CampusColors.error.withAlpha(isDark ? 50 : 30)
                        : (isDark ? CampusColors.surfaceVariantDark : CampusColors.surfaceVariant),
                    borderRadius: BorderRadius.circular(CampusRadius.full),
                    border: Border.all(
                      color: isSelected ? CampusColors.error : border,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (isSelected) ...[
                        const Icon(Icons.check_circle_rounded, size: 14, color: CampusColors.error),
                        const SizedBox(width: 5),
                      ],
                      Text(
                        chip,
                        style: CampusTextStyles.labelMD(
                          color: isSelected ? CampusColors.error : textPrimary,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: CampusSpacing.lg),

          // Text Field
          TextField(
            controller: _controller,
            maxLines: 3,
            style: CampusTextStyles.bodyMD(color: textPrimary),
            decoration: InputDecoration(
              labelText: 'Rejection Details / Advice to Student',
              labelStyle: CampusTextStyles.bodySM(color: textSecondary),
              hintText: 'e.g., The student ID card is blurry. Please upload a clear photo in good lighting.',
              hintStyle: CampusTextStyles.bodySM(color: textSecondary.withAlpha(120)),
              filled: true,
              fillColor: isDark ? CampusColors.surfaceVariantDark : CampusColors.surfaceVariant,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(CampusRadius.md),
                borderSide: BorderSide(color: border),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(CampusRadius.md),
                borderSide: BorderSide(color: border),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(CampusRadius.md),
                borderSide: const BorderSide(color: CampusColors.amber, width: 1.5),
              ),
            ),
          ),
          const SizedBox(height: CampusSpacing.xl),

          // Action Buttons
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: () => Navigator.pop(context),
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    side: BorderSide(color: border),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(CampusRadius.md)),
                  ),
                  child: Text('Cancel', style: CampusTextStyles.buttonMD(color: textSecondary)),
                ),
              ),
              const SizedBox(width: CampusSpacing.md),
              Expanded(
                child: ElevatedButton(
                  onPressed: () {
                    final reason = _controller.text.trim();
                    if (reason.isEmpty) return;
                    widget.onConfirm(reason);
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: CampusColors.error,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(CampusRadius.md)),
                  ),
                  child: Text('Confirm Reject', style: CampusTextStyles.buttonMD(color: Colors.white)),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _DocPreviewTile extends ConsumerWidget {
  final String title;
  final String url;
  final IconData icon;

  const _DocPreviewTile({
    required this.title,
    required this.url,
    required this.icon,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textPrimary = isDark ? CampusColors.textPrimaryDark : CampusColors.textPrimary;
    final textSecondary = isDark ? CampusColors.textSecondaryDark : CampusColors.textSecondary;
    final border = isDark ? CampusColors.borderDark : CampusColors.border;

    return Padding(
      padding: const EdgeInsets.only(bottom: CampusSpacing.sm),
      child: Material(
        color: isDark ? CampusColors.surfaceVariantDark : CampusColors.surfaceVariant,
        borderRadius: BorderRadius.circular(CampusRadius.md),
        child: InkWell(
          borderRadius: BorderRadius.circular(CampusRadius.md),
          onTap: () async {
            final signedUrl = await ref
                .read(verificationRepositoryProvider)
                .getSignedDocumentUrl(url);
            if (!context.mounted) return;

            showDialog(
              context: context,
              builder: (dialogCtx) => Dialog(
                backgroundColor: Colors.transparent,
                insetPadding: const EdgeInsets.all(CampusSpacing.md),
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    InteractiveViewer(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(CampusRadius.lg),
                        child: CachedNetworkImage(
                          imageUrl: signedUrl,
                          memCacheWidth: 1000,
                          fit: BoxFit.contain,
                          width: double.infinity,
                          height: 420,
                          placeholder: (ctx, u) => Container(
                            color: isDark ? CampusColors.surfaceDark : Colors.white,
                            height: 320,
                            child: const Center(
                              child: CircularProgressIndicator(color: CampusColors.amber, strokeWidth: 2),
                            ),
                          ),
                          errorWidget: (ctx, u, err) => Container(
                            color: isDark ? CampusColors.surfaceDark : Colors.white,
                            height: 320,
                            child: Center(
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(Icons.broken_image_rounded, color: CampusColors.error, size: 36),
                                  const SizedBox(height: 8),
                                  Text('Unable to load document', style: CampusTextStyles.bodySM(color: textSecondary)),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    Positioned(
                      top: 10,
                      right: 10,
                      child: IconButton(
                        icon: const Icon(Icons.close_rounded, color: Colors.white, size: 24),
                        style: IconButton.styleFrom(backgroundColor: Colors.black.withAlpha(160)),
                        onPressed: () => Navigator.pop(dialogCtx),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(CampusRadius.md),
              border: Border.all(color: border),
            ),
            child: Row(
              children: [
                Icon(icon, size: 22, color: CampusColors.amber),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    title,
                    style: CampusTextStyles.headingSM(color: textPrimary),
                  ),
                ),
                Icon(Icons.visibility_outlined, size: 18, color: textSecondary),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _BadgeChip extends StatelessWidget {
  final String label;
  final Color bgColor;
  final Color textColor;

  const _BadgeChip({
    required this.label,
    required this.bgColor,
    required this.textColor,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(CampusRadius.xs),
      ),
      child: Text(
        label,
        style: CampusTextStyles.labelSM(color: textColor),
      ),
    );
  }
}
