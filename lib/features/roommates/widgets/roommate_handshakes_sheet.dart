import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:plaza/core/theme/campus_colors.dart';
import 'package:plaza/core/theme/campus_spacing.dart';
import 'package:plaza/core/theme/campus_typography.dart';
import 'package:plaza/features/auth/providers/auth_provider.dart';
import 'package:plaza/features/chat/providers/chat_provider.dart';
import 'package:plaza/shared/widgets/plaza_avatar.dart';
import '../models/roommate_model.dart';
import '../providers/roommate_provider.dart';
import 'roommate_agreement_sheet.dart';

class RoommateHandshakesSheet extends ConsumerStatefulWidget {
  const RoommateHandshakesSheet({super.key});

  static Future<void> show(BuildContext context) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => const RoommateHandshakesSheet(),
    );
  }

  @override
  ConsumerState<RoommateHandshakesSheet> createState() => _RoommateHandshakesSheetState();
}

class _RoommateHandshakesSheetState extends ConsumerState<RoommateHandshakesSheet> {
  String? _processingHandshakeId;

  Future<void> _acceptHandshake(RoommateHandshake handshake) async {
    setState(() => _processingHandshakeId = handshake.id);
    HapticFeedback.mediumImpact();

    String? threadId;
    try {
      threadId = await ref.read(startChatControllerProvider.notifier).startChat(
            listingId: handshake.requestId,
            listingType: 'housing',
            ownerId: handshake.senderId,
            initialMessage: '🤝 We connected on Plaza Roommates! Let\'s coordinate our lodge arrangements.',
          );
    } catch (_) {}

    final success = await ref
        .read(handshakeControllerProvider.notifier)
        .updateStatus(
          handshakeId: handshake.id,
          status: 'accepted',
          chatThreadId: threadId,
        );

    if (!mounted) return;
    setState(() => _processingHandshakeId = null);

    if (success) {
      HapticFeedback.heavyImpact();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: CampusColors.success,
          content: Text('Connected with ${handshake.senderName ?? "Roommate"}! Contact info unmasked 🤝'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Future<void> _declineHandshake(RoommateHandshake handshake) async {
    setState(() => _processingHandshakeId = handshake.id);
    HapticFeedback.lightImpact();

    await ref
        .read(handshakeControllerProvider.notifier)
        .updateStatus(
          handshakeId: handshake.id,
          status: 'declined',
        );

    if (mounted) {
      setState(() => _processingHandshakeId = null);
    }
  }

  Future<void> _launchWhatsApp(String phone, String name) async {
    String cleaned = phone.replaceAll(RegExp(r'[^0-9]'), '');
    if (cleaned.startsWith('0')) cleaned = '234${cleaned.substring(1)}';

    final text = Uri.encodeComponent(
      'Hi $name! I accepted your roommate connection request on Plaza. Are you free to discuss lodge arrangements?',
    );
    final uri = Uri.parse('https://wa.me/$cleaned?text=$text');
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textPrimary = isDark ? CampusColors.textPrimaryDark : CampusColors.textPrimary;
    final textSecondary = isDark ? CampusColors.textSecondaryDark : CampusColors.textSecondary;
    final cardBg = isDark ? const Color(0xFF0F172A) : Colors.white;

    final handshakesAsync = ref.watch(userHandshakesProvider);
    final currentUser = ref.watch(authUserProvider).value;

    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.85,
      ),
      padding: const EdgeInsets.all(CampusSpacing.xl),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  const Icon(Icons.handshake_rounded, color: CampusColors.amber, size: 26),
                  const SizedBox(width: CampusSpacing.sm),
                  Text(
                    'Roommate Handshakes',
                    style: CampusTextStyles.headingMD(color: textPrimary),
                  ),
                ],
              ),
              IconButton(
                icon: const Icon(Icons.close_rounded),
                onPressed: () => Navigator.pop(context),
              ),
            ],
          ),
          const SizedBox(height: CampusSpacing.xs),
          Text(
            'Mutual connections protect student privacy. Phone numbers are unlocked only upon mutual acceptance.',
            style: CampusTextStyles.bodySM(color: textSecondary),
          ),
          const SizedBox(height: CampusSpacing.lg),

          Expanded(
            child: handshakesAsync.when(
              data: (handshakes) {
                if (handshakes.isEmpty) {
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.all(32),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.handshake_outlined, size: 56, color: textSecondary.withValues(alpha: 0.5)),
                          const SizedBox(height: CampusSpacing.md),
                          Text(
                            'No Handshake Requests Yet',
                            style: CampusTextStyles.headingSM(color: textPrimary),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Browse campus roommate listings and send connection requests to start matching!',
                            textAlign: TextAlign.center,
                            style: CampusTextStyles.bodySM(color: textSecondary),
                          ),
                        ],
                      ),
                    ),
                  );
                }

                return ListView.separated(
                  itemCount: handshakes.length,
                  separatorBuilder: (_, __) => const SizedBox(height: CampusSpacing.md),
                  itemBuilder: (context, idx) {
                    final h = handshakes[idx];
                    final isSender = h.senderId == currentUser?.id;
                    final otherName = isSender ? (h.receiverName ?? 'Student') : (h.senderName ?? 'Student');
                    final otherAvatar = isSender ? h.receiverAvatar : h.senderAvatar;
                    final otherPhone = isSender ? h.receiverPhone : h.senderPhone;
                    final isPending = h.status == 'pending';
                    final isAccepted = h.status == 'accepted';
                    final isProcessingThis = _processingHandshakeId == h.id;

                    return Container(
                      padding: const EdgeInsets.all(CampusSpacing.lg),
                      decoration: BoxDecoration(
                        color: isDark ? Colors.white.withValues(alpha: 0.04) : Colors.black.withValues(alpha: 0.02),
                        borderRadius: BorderRadius.circular(CampusRadius.xl),
                        border: Border.all(
                          color: isAccepted
                              ? CampusColors.success.withValues(alpha: 0.4)
                              : (isDark ? Colors.white12 : Colors.black12),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              PlazaAvatar(
                                avatarUrl: otherAvatar,
                                name: otherName,
                                radius: 22,
                              ),
                              const SizedBox(width: CampusSpacing.md),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Text(
                                          otherName,
                                          style: CampusTextStyles.headingSM(color: textPrimary),
                                        ),
                                        const SizedBox(width: CampusSpacing.xs),
                                        Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                          decoration: BoxDecoration(
                                            color: CampusColors.amber.withValues(alpha: 0.15),
                                            borderRadius: BorderRadius.circular(6),
                                          ),
                                          child: Text(
                                            '${h.compatibilityScore}% Match',
                                            style: const TextStyle(
                                              fontSize: 10,
                                              fontWeight: FontWeight.w900,
                                              color: CampusColors.amber,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                    Text(
                                      isAccepted
                                          ? 'Connected Roommates 🤝'
                                          : (isSender ? 'Invitation Sent (Waiting)' : 'Wants to Connect With You'),
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                        color: isAccepted ? CampusColors.success : textSecondary,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),

                          if (h.introNote != null && h.introNote!.isNotEmpty) ...[
                            const SizedBox(height: CampusSpacing.md),
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.all(CampusSpacing.sm),
                              decoration: BoxDecoration(
                                color: isDark ? Colors.black26 : Colors.white,
                                borderRadius: BorderRadius.circular(CampusRadius.md),
                              ),
                              child: Text(
                                '"${h.introNote}"',
                                style: TextStyle(
                                  fontStyle: FontStyle.italic,
                                  fontSize: 12,
                                  color: textSecondary,
                                ),
                              ),
                            ),
                          ],

                          const SizedBox(height: CampusSpacing.md),

                          // Action Rows
                          if (isPending && !isSender) ...[
                            Row(
                              children: [
                                Expanded(
                                  child: OutlinedButton(
                                    onPressed: isProcessingThis ? null : () => _declineHandshake(h),
                                    style: OutlinedButton.styleFrom(
                                      foregroundColor: Colors.redAccent,
                                      side: const BorderSide(color: Colors.redAccent),
                                      padding: const EdgeInsets.symmetric(vertical: 10),
                                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                    ),
                                    child: const Text('Pass ✕'),
                                  ),
                                ),
                                const SizedBox(width: CampusSpacing.md),
                                Expanded(
                                  flex: 2,
                                  child: ElevatedButton(
                                    onPressed: isProcessingThis ? null : () => _acceptHandshake(h),
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: CampusColors.success,
                                      foregroundColor: Colors.white,
                                      padding: const EdgeInsets.symmetric(vertical: 10),
                                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                    ),
                                    child: isProcessingThis
                                        ? const SizedBox(
                                            width: 16,
                                            height: 16,
                                            child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                                          )
                                        : const Text('Accept & Connect 🤝', style: TextStyle(fontWeight: FontWeight.w900)),
                                  ),
                                ),
                              ],
                            ),
                          ] else if (isAccepted) ...[
                            Row(
                              children: [
                                if (otherPhone != null && otherPhone.isNotEmpty)
                                  Expanded(
                                    child: ElevatedButton.icon(
                                      onPressed: () => _launchWhatsApp(otherPhone, otherName),
                                      icon: const Icon(Icons.chat_rounded, size: 16),
                                      label: const Text('WhatsApp', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: const Color(0xFF25D366),
                                        foregroundColor: Colors.white,
                                        padding: const EdgeInsets.symmetric(vertical: 10),
                                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                      ),
                                    ),
                                  ),
                                if (otherPhone != null && otherPhone.isNotEmpty)
                                  const SizedBox(width: CampusSpacing.sm),
                                if (h.request != null)
                                  Expanded(
                                    child: OutlinedButton.icon(
                                      onPressed: () {
                                        RoommateAgreementSheet.show(
                                          context,
                                          handshake: h,
                                          request: h.request!,
                                        );
                                      },
                                      icon: const Icon(Icons.description_outlined, size: 16),
                                      label: const Text('Agreement 📜', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                                      style: OutlinedButton.styleFrom(
                                        foregroundColor: CampusColors.amber,
                                        side: const BorderSide(color: CampusColors.amber),
                                        padding: const EdgeInsets.symmetric(vertical: 10),
                                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ],
                        ],
                      ),
                    );
                  },
                );
              },
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (err, _) => Center(child: Text('Error: $err')),
            ),
          ),
        ],
      ),
    );
  }
}
