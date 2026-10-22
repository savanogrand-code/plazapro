import 'package:flutter/material.dart';
import '../../../core/utils/cloudinary_url_helper.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:plaza/core/theme/app_theme.dart';
import 'package:plaza/core/theme/app_spacing.dart';
import 'package:plaza/core/services/resend_service.dart';
import '../providers/admin_provider.dart';
import '../../auth/models/user_profile.dart';
import '../../verification/repositories/verification_repository.dart';

class AdminVerificationsScreen extends ConsumerWidget {
  const AdminVerificationsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final plaza = context.plaza;
    final theme = Theme.of(context);
    final verificationsState = ref.watch(pendingVerificationsProvider);

    return Scaffold(
      backgroundColor: plaza.bg,
      appBar: AppBar(
        title: const Text('Pending Verifications'),
        backgroundColor: plaza.surfaceColor,
        elevation: 0,
        scrolledUnderElevation: 0,
      ),
      body: RefreshIndicator(
        color: plaza.accent,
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
                    height: MediaQuery.of(context).size.height * 0.6,
                    child: Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.verified_user_outlined,
                            size: 80,
                            color: plaza.textSecondary.withValues(alpha: 0.5),
                          ),
                          const SizedBox(height: AppSpacing.lg),
                          Text(
                            'All Caught Up!',
                            style: theme.textTheme.headlineSmall?.copyWith(
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: AppSpacing.sm),
                          Text(
                            'No pending verifications at the moment.',
                            style: theme.textTheme.bodyLarge?.copyWith(
                              color: plaza.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              );
            }

            return ListView.separated(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.lg,
                vertical: AppSpacing.xl,
              ),
              itemCount: users.length,
              separatorBuilder: (context, index) =>
                  const SizedBox(height: AppSpacing.xl),
              itemBuilder: (context, index) {
                final user = users[index];
                return Container(
                  decoration: BoxDecoration(
                    color: plaza.surfaceColor,
                    borderRadius: AppSpacing.borderRadiusXl,
                    border: Border.all(color: plaza.borderColor.withValues(alpha: 0.5)),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.05),
                        blurRadius: 10,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Header Section
                      Container(
                        padding: const EdgeInsets.all(AppSpacing.lg),
                        color: plaza.accent.withValues(alpha: 0.05),
                        child: Row(
                          children: [
                            CircleAvatar(
                              radius: 24,
                              backgroundColor: plaza.accent.withValues(alpha: 0.15),
                              backgroundImage: user.avatarUrl != null 
                                  ? CachedNetworkImageProvider(CloudinaryUrl.avatar(user.avatarUrl!)) 
                                  : null,
                              child: user.avatarUrl == null 
                                  ? Icon(Icons.person, color: plaza.accent, size: 28)
                                  : null,
                            ),
                            const SizedBox(width: AppSpacing.md),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    user.fullName ?? 'Unknown User',
                                    style: theme.textTheme.titleMedium?.copyWith(
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Wrap(
                                    spacing: 6,
                                    runSpacing: 4,
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                        decoration: BoxDecoration(
                                          color: plaza.accent.withValues(alpha: 0.12),
                                          borderRadius: BorderRadius.circular(4),
                                        ),
                                        child: Text(
                                          (user.role ?? 'STUDENT').toUpperCase(),
                                          style: TextStyle(
                                            color: plaza.accent,
                                            fontWeight: FontWeight.w900,
                                            fontSize: 10,
                                          ),
                                        ),
                                      ),
                                      if (user.matricNumber != null && user.matricNumber!.isNotEmpty)
                                        Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                          decoration: BoxDecoration(
                                            color: Colors.blue.withValues(alpha: 0.1),
                                            borderRadius: BorderRadius.circular(4),
                                          ),
                                          child: Text(
                                            'Matric: ${user.matricNumber}',
                                            style: const TextStyle(
                                              color: Colors.blue,
                                              fontWeight: FontWeight.w700,
                                              fontSize: 10,
                                            ),
                                          ),
                                        ),
                                      if (user.department != null && user.department!.isNotEmpty)
                                        Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                          decoration: BoxDecoration(
                                            color: Colors.purple.withValues(alpha: 0.1),
                                            borderRadius: BorderRadius.circular(4),
                                          ),
                                          child: Text(
                                            '${user.department} (${user.level ?? "Level"})',
                                            style: const TextStyle(
                                              color: Colors.purple,
                                              fontWeight: FontWeight.w700,
                                              fontSize: 10,
                                            ),
                                          ),
                                        ),
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                        decoration: BoxDecoration(
                                          color: Colors.teal.withValues(alpha: 0.1),
                                          borderRadius: BorderRadius.circular(4),
                                        ),
                                        child: Text(
                                          'Campus: ${user.campusId?.toUpperCase() ?? "FULAFIA"}',
                                          style: const TextStyle(
                                            color: Colors.teal,
                                            fontWeight: FontWeight.w700,
                                            fontSize: 10,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      // Documents Section
                      Padding(
                        padding: const EdgeInsets.all(AppSpacing.lg),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Uploaded Documents',
                              style: theme.textTheme.titleSmall?.copyWith(
                                color: plaza.textSecondary,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: AppSpacing.md),
                            if (user.studentIdUrl != null)
                              _DocCard(
                                title: 'Student ID Card',
                                url: user.studentIdUrl!,
                                icon: Icons.badge_outlined,
                              ),
                            if (user.selfieWithIdUrl != null)
                              _DocCard(
                                title: 'Selfie Holding Student ID',
                                url: user.selfieWithIdUrl!,
                                icon: Icons.face_retouching_natural_rounded,
                              ),
                            if (user.ninUrl != null)
                              _DocCard(
                                title: 'NIN Document',
                                url: user.ninUrl!,
                                icon: Icons.credit_card_outlined,
                              ),
                            if (user.propertyDocUrl != null)
                              _DocCard(
                                title: 'Property Document',
                                url: user.propertyDocUrl!,
                                icon: Icons.description_outlined,
                              ),
                            if (user.studentIdUrl == null &&
                                user.selfieWithIdUrl == null &&
                                user.ninUrl == null &&
                                user.propertyDocUrl == null)
                              Padding(
                                padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
                                child: Text(
                                  'No documents provided.',
                                  style: TextStyle(
                                    fontStyle: FontStyle.italic,
                                    color: plaza.textSecondary,
                                  ),
                                ),
                              ),
                            const SizedBox(height: AppSpacing.xl),
                            // Action Buttons
                            Row(
                              children: [
                                Expanded(
                                  child: OutlinedButton.icon(
                                    onPressed: () => _handleReject(context, ref, user),
                                    style: OutlinedButton.styleFrom(
                                      foregroundColor: theme.colorScheme.error,
                                      side: BorderSide(color: theme.colorScheme.error),
                                      padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
                                    ),
                                    icon: const Icon(Icons.close_rounded),
                                    label: const Text('Reject'),
                                  ),
                                ),
                                const SizedBox(width: AppSpacing.md),
                                Expanded(
                                  child: ElevatedButton.icon(
                                    onPressed: () => _handleApprove(context, ref, user),
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: Colors.green,
                                      foregroundColor: Colors.white,
                                      padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
                                    ),
                                    icon: const Icon(Icons.check_rounded),
                                    label: const Text('Approve'),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                );
              },
            );
          },
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (err, stack) => Center(
            child: Text(
              'Error: $err',
              style: TextStyle(color: theme.colorScheme.error),
            ),
          ),
        ),
      ),
    );
  }

  void _handleApprove(BuildContext context, WidgetRef ref, UserProfile user) async {
    final scaffoldMsg = ScaffoldMessenger.of(context);
    try {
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
        const SnackBar(
          content: Text('User verified successfully & confirmation email dispatched!'),
          backgroundColor: Colors.green,
        ),
      );
    } catch (e) {
      scaffoldMsg.showSnackBar(
        SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red),
      );
    }
  }

  void _handleReject(BuildContext context, WidgetRef ref, UserProfile user) {
    final controller = TextEditingController();
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Reject Verification'),
        content: TextField(
          controller: controller,
          decoration: const InputDecoration(
            labelText: 'Reason for rejection',
            hintText: 'e.g. Document is blurry or invalid',
          ),
          maxLines: 3,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () async {
              if (controller.text.trim().isEmpty) return;
              final reason = controller.text.trim();
              Navigator.pop(context);

              final scaffoldMsg = ScaffoldMessenger.of(context);
              try {
                await ref
                    .read(adminRepositoryProvider)
                    .updateVerificationStatus(user.id, 'rejected', reason: reason);

                // Trigger Resend Verification Rejection Advisory Email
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
                  const SnackBar(
                    content: Text('Verification rejected and update email dispatched.'),
                    backgroundColor: Colors.orange,
                  ),
                );
              } catch (e) {
                scaffoldMsg.showSnackBar(
                  SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red),
                );
              }
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
              foregroundColor: Colors.white,
            ),
            child: const Text('Confirm Reject'),
          ),
        ],
      ),
    );
  }
}

class _DocCard extends ConsumerWidget {
  final String title;
  final String url;
  final IconData icon;

  const _DocCard({
    required this.title,
    required this.url,
    required this.icon,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final plaza = context.plaza;
    final theme = Theme.of(context);
    
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: InkWell(
        onTap: () async {
          // Resolve signed URL for private bucket access
          final signedUrl = await ref
              .read(verificationRepositoryProvider)
              .getSignedDocumentUrl(url);
          if (!context.mounted) return;

          showDialog(
            context: context,
            builder: (context) => Dialog(
              backgroundColor: Colors.transparent,
              insetPadding: const EdgeInsets.all(AppSpacing.md),
              child: Stack(
                alignment: Alignment.center,
                children: [
                  InteractiveViewer(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: CachedNetworkImage(
                        imageUrl: signedUrl,
                        memCacheWidth: 1000,
                        fit: BoxFit.contain,
                        width: double.infinity,
                        height: 380,
                        placeholder: (context, url) => Container(
                          color: Colors.grey.shade200,
                          height: 300,
                          child: const Center(child: CircularProgressIndicator(strokeWidth: 2)),
                        ),
                        errorWidget: (context, url, error) => Container(
                          color: Colors.grey.shade300,
                          height: 300,
                          child: const Center(child: Icon(Icons.broken_image_rounded, color: Colors.grey)),
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    top: 0,
                    right: 0,
                    child: IconButton(
                      icon: const Icon(Icons.close_rounded, color: Colors.white, size: 28),
                      style: IconButton.styleFrom(
                        backgroundColor: Colors.black.withValues(alpha: 0.6),
                      ),
                      onPressed: () => Navigator.pop(context),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
        borderRadius: BorderRadius.circular(8),
        child: Container(
          padding: const EdgeInsets.all(AppSpacing.md),
          decoration: BoxDecoration(
            color: plaza.bg,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: plaza.borderColor),
          ),
          child: Row(
            children: [
              Icon(icon, size: 24, color: plaza.accent),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Text(
                  title,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              Icon(
                Icons.visibility_outlined,
                size: 20,
                color: plaza.textSecondary,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
