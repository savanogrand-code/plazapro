import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:plaza/core/theme/app_theme.dart';
import 'package:plaza/core/theme/app_spacing.dart';
import 'package:plaza/core/theme/campus_colors.dart';
import 'package:plaza/features/auth/providers/auth_provider.dart';
import 'package:plaza/features/chat/providers/chat_provider.dart';
import 'package:plaza/shared/widgets/universal_share_sheet.dart';
import 'package:plaza/shared/widgets/guest_prompt_sheet.dart';
import 'package:plaza/shared/widgets/report_bottom_sheet.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/utils/currency_helper.dart';
import '../../../shared/utils/plaza_share_formatter.dart';
import '../../../shared/widgets/plaza_image.dart';
import '../../../shared/widgets/plaza_avatar.dart';
import '../models/roommate_model.dart';
import '../utils/compatibility_calc.dart';
import '../providers/roommate_provider.dart';
import '../widgets/roommate_agreement_sheet.dart';

class RoommateDetailScreen extends ConsumerWidget {
  final RoommateRequest request;

  const RoommateDetailScreen({super.key, required this.request});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final plaza = context.plaza;
    final isDark = theme.brightness == Brightness.dark;

    final userHabits = ref.watch(currentUserHabitsProvider);
    final userProfile = ref.watch(userProfileProvider).value;
    final myRequests = ref.watch(myRoommatesProvider).valueOrNull;
    final userBudget = (myRequests != null && myRequests.isNotEmpty)
        ? myRequests.first.budgetMax
        : ref.watch(roommateFilterProvider).maxBudget;

    final matchResult = CompatibilityCalculator.calculate(
      userHabits,
      request.habits,
      userFaculty: userProfile?.faculty,
      candidateFaculty: request.faculty,
      userDepartment: userProfile?.department,
      candidateDepartment: request.department,
      userBudget: userBudget,
      candidateBudget: request.budgetMax,
    );
    final isHighMatch = matchResult.scorePercentage >= 75;

    return Scaffold(
      backgroundColor: plaza.bg,
      appBar: AppBar(
        backgroundColor: plaza.bg,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
          onPressed: () => context.canPop() ? context.pop() : context.go('/roommates'),
        ),
        title: Text(
          request.userName,
          style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 18),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.share_outlined),
            tooltip: 'Share Roommate Request',
            onPressed: () {
              HapticFeedback.lightImpact();
              final deepLink = '${AppConstants.webAppUrl}/roommates/${request.id}';
              final formattedMessage = PlazaShareFormatter.formatRoommate(
                name: request.userName,
                lodgeName: request.preferredLocation,
                budget: request.budgetMax.toInt(),
                department: request.department,
                gender: request.gender,
                deepLink: deepLink,
              );

              UniversalShareSheet.show(
                context,
                title: '${request.userName} (Roommate Match)',
                subtitle: 'Budget: ${PlazaCurrency.format(request.budgetMax.toInt())} • ${request.department ?? "Student"}',
                categoryLabel: 'Roommate Match',
                categoryColor: Colors.teal,
                imageUrl: request.userAvatar,
                deepLink: deepLink,
                shareText: formattedMessage,
              );
            },
          ),
          PopupMenuButton<String>(
            icon: const Icon(Icons.more_vert_rounded),
            onSelected: (val) {
              if (val == 'report') {
                ReportBottomSheet.show(
                  context,
                  targetId: request.id,
                  targetType: 'roommate',
                  reportedUserId: request.userId,
                );
              }
            },
            itemBuilder: (ctx) => [
              const PopupMenuItem(
                value: 'report',
                child: Row(
                  children: [
                    Icon(Icons.flag_outlined, size: 18, color: Colors.redAccent),
                    SizedBox(width: 8),
                    Text('Report Request', style: TextStyle(color: Colors.redAccent)),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.lg),
        children: [
          // ── Student Header Card ──
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: isDark ? Colors.white.withValues(alpha: 0.04) : Colors.white,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(
                color: isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.06),
              ),
            ),
            child: Column(
              children: [
                PlazaAvatar(
                  avatarUrl: request.userAvatar,
                  name: request.userName,
                  radius: 44,
                  isVerified: request.isVerified,
                ),
                const SizedBox(height: 12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      request.userName,
                      style: const TextStyle(
                        fontWeight: FontWeight.w900,
                        fontSize: 20,
                      ),
                    ),
                    if (request.isVerified) ...[
                      const SizedBox(width: 6),
                      const Icon(Icons.verified_rounded, color: Colors.blue, size: 20),
                    ],
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  '${request.department ?? "Student"} • ${request.faculty ?? "Faculty"} • ${request.level ?? "300L"}',
                  style: TextStyle(
                    color: plaza.textSecondary,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 16),

                // Compatibility Score Highlight Gauge
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  decoration: BoxDecoration(
                    color: isHighMatch
                        ? Colors.green.withValues(alpha: 0.12)
                        : Colors.orange.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: isHighMatch
                          ? Colors.green.withValues(alpha: 0.3)
                          : Colors.orange.withValues(alpha: 0.3),
                    ),
                  ),
                  child: Column(
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Row(
                            children: [
                              Icon(
                                isHighMatch ? Icons.bolt_rounded : Icons.handshake_outlined,
                                color: isHighMatch ? Colors.green : Colors.orange,
                                size: 20,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                matchResult.verdict,
                                style: TextStyle(
                                  fontWeight: FontWeight.w900,
                                  fontSize: 14,
                                  color: isHighMatch ? Colors.green : Colors.orange,
                                ),
                              ),
                            ],
                          ),
                          Text(
                            '${matchResult.scorePercentage}%',
                            style: TextStyle(
                              fontWeight: FontWeight.w900,
                              fontSize: 18,
                              color: isHighMatch ? Colors.green : Colors.orange,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: LinearProgressIndicator(
                          value: matchResult.scorePercentage / 100,
                          backgroundColor: isHighMatch
                              ? Colors.green.withValues(alpha: 0.2)
                              : Colors.orange.withValues(alpha: 0.2),
                          valueColor: AlwaysStoppedAnimation(
                              isHighMatch ? Colors.green : Colors.orange),
                          minHeight: 6,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.xl),

          // ── Accommodation Details ──
          Text(
            'Accommodation & Financials',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: plaza.accent,
            ),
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
                _buildInfoRow(
                  icon: request.hasRoom ? Icons.house_rounded : Icons.search_rounded,
                  label: 'Status',
                  value: request.hasRoom ? 'Has Room to Share' : 'Looking to Hunt Together',
                  valueColor: request.hasRoom ? Colors.blue : Colors.purple,
                ),
                const Divider(height: 20),
                _buildInfoRow(
                  icon: Icons.meeting_room_outlined,
                  label: 'Room Type',
                  value: request.roomType,
                ),
                const Divider(height: 20),
                _buildInfoRow(
                  icon: Icons.schedule_rounded,
                  label: 'Move-in Timeline',
                  value: request.moveInTimeline,
                ),
                const Divider(height: 20),
                _buildInfoRow(
                  icon: Icons.location_on_outlined,
                  label: 'Location / Lodge',
                  value: request.preferredLocation,
                ),
                const Divider(height: 20),
                _buildInfoRow(
                  icon: Icons.payments_outlined,
                  label: request.hasRoom ? 'Rent Split Share' : 'Max Budget',
                  value: request.hasRoom
                      ? '${PlazaCurrency.format(request.rentSplit)} / person / yr'
                      : '≤ ${PlazaCurrency.format(request.budgetMax)} / yr',
                  isBold: true,
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.xl),

          // ── Matching Highlights ──
          if (matchResult.matchingHighlights.isNotEmpty) ...[
            Text(
              'Shared Compatibility Highlights 🔥',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: plaza.accent,
              ),
            ),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.green.withValues(alpha: 0.06),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: Colors.green.withValues(alpha: 0.2)),
              ),
              child: Column(
                children: matchResult.matchingHighlights
                    .map((h) => Padding(
                          padding: const EdgeInsets.symmetric(vertical: 4),
                          child: Row(
                            children: [
                              const Icon(Icons.check_circle_rounded,
                                  size: 16, color: Colors.green),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  h,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 13,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ))
                    .toList(),
              ),
            ),
            const SizedBox(height: AppSpacing.xl),
          ],

          // ── Potential Friction Points if any ──
          if (matchResult.frictionPoints.isNotEmpty) ...[
            Text(
              'Habit Differences to Discuss 💡',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: Colors.orange.shade800,
              ),
            ),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.orange.withValues(alpha: 0.06),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: Colors.orange.withValues(alpha: 0.2)),
              ),
              child: Column(
                children: matchResult.frictionPoints
                    .map((f) => Padding(
                          padding: const EdgeInsets.symmetric(vertical: 4),
                          child: Row(
                            children: [
                              const Icon(Icons.info_outline_rounded,
                                  size: 16, color: Colors.orange),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  f,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w600,
                                    fontSize: 13,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ))
                    .toList(),
              ),
            ),
            const SizedBox(height: AppSpacing.xl),
          ],

          // ── Lifestyle Habits Breakdown ──
          Text(
            'Daily Habits & House Rules',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: plaza.accent,
            ),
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
                _buildInfoRow(
                  icon: Icons.nightlight_round,
                  label: 'Sleep Routine',
                  value: request.habits.sleepLabel,
                ),
                const Divider(height: 20),
                _buildInfoRow(
                  icon: Icons.cleaning_services_rounded,
                  label: 'Cleanliness',
                  value: request.habits.cleanlinessLabel,
                ),
                const Divider(height: 20),
                _buildInfoRow(
                  icon: Icons.volume_down_rounded,
                  label: 'Study Noise',
                  value: request.habits.studyLabel,
                ),
                const Divider(height: 20),
                _buildInfoRow(
                  icon: Icons.people_outline_rounded,
                  label: 'Visitors Rule',
                  value: request.habits.visitorsLabel,
                ),
                const Divider(height: 20),
                _buildInfoRow(
                  icon: Icons.restaurant_rounded,
                  label: 'Cooking Style',
                  value: request.habits.cookingLabel,
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.xl),

          // ── Photos Gallery if available ──
          if (request.photos.isNotEmpty) ...[
            Text(
              'Lodge / Room Photos',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: plaza.accent,
              ),
            ),
            const SizedBox(height: 8),
            SizedBox(
              height: 140,
              child: ListView.builder(
                scrollDirection: Axis.horizontal,
                itemCount: request.photos.length,
                itemBuilder: (ctx, idx) => Padding(
                  padding: const EdgeInsets.only(right: 12),
                  child: PlazaImage(
                    imageUrl: request.photos[idx],
                    width: 200,
                    height: 140,
                    borderRadius: BorderRadius.circular(16),
                    category: PlazaImageCategory.housing,
                  ),
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.xl),
          ],

          // ── Bio Note ──
          if (request.bioNote.isNotEmpty) ...[
            Text(
              'Personal Note',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: plaza.accent,
              ),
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
              child: Text(
                request.bioNote,
                style: const TextStyle(fontSize: 14, height: 1.4),
              ),
            ),
            const SizedBox(height: AppSpacing.xxl),
          ],

          // ── Bottom Action Buttons ──
          Consumer(
            builder: (context, ref, _) {
              final currentUserId = ref.watch(authUserProvider).value?.id;
              final handshakes = ref.watch(userHandshakesProvider).valueOrNull ?? [];
              final existing = handshakes
                  .where((h) =>
                      h.requestId == request.id ||
                      (h.senderId == currentUserId && h.receiverId == request.userId))
                  .firstOrNull;

              final isAccepted = existing != null && existing.isAccepted;
              final isPending = existing != null && existing.isPending;

              return Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () {
                        if (currentUserId == null) {
                          GuestPromptSheet.show(
                            context,
                            actionTitle: 'Sign in to Connect with Roommates',
                            message: 'Sign in to send compatibility inquiries and chat with verified student roommates.',
                          );
                          return;
                        }
                        if (currentUserId == request.userId) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('This is your own roommate listing!')),
                          );
                          return;
                        }

                        if (isAccepted) {
                          RoommateAgreementSheet.show(
                            context,
                            handshake: existing,
                            request: request,
                          );
                          return;
                        }

                        if (isPending) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('Handshake request already pending approval ⏳')),
                          );
                          return;
                        }

                        _showHandshakeModal(
                          context,
                          ref,
                          matchResult.scorePercentage,
                          matchResult.matchingHighlights,
                        );
                      },
                      icon: Icon(
                        isAccepted
                            ? Icons.description_outlined
                            : (isPending ? Icons.hourglass_top_rounded : Icons.handshake_rounded),
                        size: 18,
                      ),
                      label: Text(
                        isAccepted
                            ? 'Agreement 📜'
                            : (isPending ? 'Pending ⏳' : 'Connect 🤝'),
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        side: BorderSide(
                          color: isAccepted
                              ? CampusColors.success
                              : (isPending ? Colors.grey : plaza.accent),
                        ),
                        foregroundColor: isAccepted
                            ? CampusColors.success
                            : (isPending ? Colors.grey : plaza.accent),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    flex: 2,
                    child: ElevatedButton.icon(
                      onPressed: () async {
                        final currentUserId = ref.read(authUserProvider).value?.id;
                        if (currentUserId == null) {
                          GuestPromptSheet.show(
                            context,
                            actionTitle: 'Sign in to Connect with Roommates',
                            message: 'Sign in to send compatibility inquiries and chat with verified student roommates.',
                          );
                          return;
                        }

                        HapticFeedback.mediumImpact();

                        if (currentUserId == request.userId) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('This is your own roommate request!')),
                          );
                          return;
                        }

                        final convId = await ref
                            .read(startChatControllerProvider.notifier)
                            .startChat(
                              listingId: request.id,
                              listingType: 'housing',
                              ownerId: request.userId,
                              initialMessage: '👋 Hi ${request.userName.split(" ").first}, I saw your roommate profile on Plaza (${request.preferredLocation}, Budget: ₦${request.budgetMax.toInt()}) and I would like to connect!',
                            );

                        if (convId != null && context.mounted) {
                          context.push('/chat/$convId', extra: request.userName);
                        }
                      },
                      icon: const Icon(Icons.chat_bubble_rounded, size: 18),
                      label: Text(
                        'Chat ${request.userName.split(" ").first}',
                        style: const TextStyle(fontWeight: FontWeight.w900),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: plaza.accent,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
          const SizedBox(height: 40),
        ],
      ),
    );
  }

  Widget _buildInfoRow({
    required IconData icon,
    required String label,
    required String value,
    Color? valueColor,
    bool isBold = false,
  }) {
    return Row(
      children: [
        Icon(icon, size: 18, color: Colors.grey),
        const SizedBox(width: 10),
        Text(label, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
        const Spacer(),
        Flexible(
          child: Text(
            value,
            style: TextStyle(
              fontWeight: isBold ? FontWeight.w900 : FontWeight.bold,
              fontSize: 13,
              color: valueColor,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }

  void _showHandshakeModal(
    BuildContext context,
    WidgetRef ref,
    int matchScore,
    List<String> highlights,
  ) {
    final noteController = TextEditingController();

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: Row(
          children: [
            const Icon(Icons.handshake_rounded, color: CampusColors.amber, size: 28),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'Connect with ${request.userName.split(" ").first}',
                style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 18),
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: CampusColors.amber.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                '$matchScore% Compatibility Score ✨',
                style: const TextStyle(color: CampusColors.amber, fontWeight: FontWeight.bold, fontSize: 12),
              ),
            ),
            const SizedBox(height: 12),
            const Text(
              'Sending a handshake protects student privacy. Phone numbers and WhatsApp are revealed only after mutual acceptance.',
              style: TextStyle(fontSize: 13, color: Colors.grey, height: 1.3),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: noteController,
              maxLines: 3,
              decoration: InputDecoration(
                hintText: 'Introduce yourself (e.g. 300L student, quiet study, looking to move in next month)...',
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
                contentPadding: const EdgeInsets.all(12),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () async {
              Navigator.pop(ctx);
              final success = await ref.read(handshakeControllerProvider.notifier).sendHandshake(
                    requestId: request.id,
                    receiverId: request.userId,
                    compatibilityScore: matchScore,
                    sharedHighlights: highlights,
                    introNote: noteController.text.trim(),
                  );
              if (context.mounted) {
                if (success) {
                  HapticFeedback.heavyImpact();
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      backgroundColor: CampusColors.success,
                      content: Text('🤝 Handshake request sent to ${request.userName}!'),
                      behavior: SnackBarBehavior.floating,
                    ),
                  );
                } else {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Could not send handshake or already sent!'),
                      behavior: SnackBarBehavior.floating,
                    ),
                  );
                }
              }
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: CampusColors.amber,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            child: const Text('Send Handshake 🤝', style: TextStyle(fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }
}
