import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:plaza/core/theme/app_theme.dart';
import '../../../core/theme/campus_colors.dart';
import '../../../core/theme/campus_spacing.dart';
import '../../../core/theme/campus_shadows.dart';
import '../../../core/utils/currency_helper.dart';
import '../../../shared/widgets/plaza_image.dart';
import '../../../shared/widgets/plaza_avatar.dart';
import '../../../shared/widgets/keep_alive_wrapper.dart';
import '../models/roommate_model.dart';
import '../utils/compatibility_calc.dart';
import '../providers/roommate_provider.dart';
import '../../auth/providers/auth_provider.dart';

class RoommateCard extends ConsumerWidget {
  final RoommateRequest request;

  const RoommateCard({super.key, required this.request});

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

    return KeepAliveWrapper(
      child: Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: isDark ? CampusColors.surfaceDark : CampusColors.surface,
        borderRadius: BorderRadius.circular(CampusRadius.xl),
        border: Border.all(
          color: isHighMatch
              ? CampusColors.amber.withValues(alpha: 0.5)
              : (isDark ? CampusColors.borderDark : CampusColors.border),
          width: isHighMatch ? 1.5 : 1,
        ),
        boxShadow: isDark ? CampusShadows.none : CampusShadows.cardLight,
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () {
          HapticFeedback.lightImpact();
          context.push('/roommate/${request.id}', extra: request);
        },
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Top Row: Avatar, Student Name, Compatibility Badge
              Row(
                children: [
                  PlazaAvatar(
                    avatarUrl: request.userAvatar,
                    name: request.userName,
                    radius: 24,
                    isVerified: request.isVerified,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                request.userName,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w900,
                                  fontSize: 16,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            if (request.isVerified) ...[
                              const SizedBox(width: 4),
                              const Icon(Icons.verified_rounded, size: 16, color: Colors.blue),
                            ],
                          ],
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${request.department ?? request.faculty ?? "Student"} • ${request.level ?? "300L"}',
                          style: TextStyle(
                            fontSize: 12,
                            color: plaza.textSecondary,
                            fontWeight: FontWeight.w600,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 4),
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                color: plaza.accent.withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                request.roomType,
                                style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: plaza.accent),
                              ),
                            ),
                            const SizedBox(width: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                color: isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.05),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(Icons.schedule_rounded, size: 10, color: Colors.grey),
                                  const SizedBox(width: 3),
                                  Text(
                                    request.moveInTimeline,
                                    style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w600),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  // Compatibility Score Badge
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: isHighMatch
                          ? Colors.green.withValues(alpha: 0.12)
                          : Colors.orange.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: isHighMatch
                            ? Colors.green.withValues(alpha: 0.3)
                            : Colors.orange.withValues(alpha: 0.3),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          isHighMatch ? Icons.bolt_rounded : Icons.handshake_outlined,
                          size: 14,
                          color: isHighMatch ? Colors.green : Colors.orange,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          '${matchResult.scorePercentage}% Match',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w900,
                            color: isHighMatch ? Colors.green : Colors.orange,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              if (matchResult.matchingHighlights.isNotEmpty) ...[
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: Colors.green.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: Colors.green.withValues(alpha: 0.2)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.stars_rounded, color: Colors.green, size: 14),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          matchResult.matchingHighlights.first,
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            color: Colors.green,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 14),

              // Accommodation Type Badge & Price Row
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: request.hasRoom
                      ? (isDark ? Colors.blue.withValues(alpha: 0.15) : Colors.blue.withValues(alpha: 0.08))
                      : (isDark ? Colors.purple.withValues(alpha: 0.15) : Colors.purple.withValues(alpha: 0.08)),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: [
                    Icon(
                      request.hasRoom ? Icons.house_rounded : Icons.search_rounded,
                      size: 16,
                      color: request.hasRoom ? Colors.blue : Colors.purple,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        request.hasRoom ? 'Has Room to Share' : 'Looking for Room & Partner',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 13,
                          color: request.hasRoom ? Colors.blue : Colors.purple,
                        ),
                      ),
                    ),
                    Text(
                      request.hasRoom
                          ? 'Split: ${PlazaCurrency.format(request.rentSplit, period: 'yr')}'
                          : 'Budget: ≤ ${PlazaCurrency.format(request.budgetMax)}',
                      style: TextStyle(
                        fontWeight: FontWeight.w900,
                        fontSize: 13,
                        color: isDark ? Colors.white : Colors.black87,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),

              // Location Pin
              Row(
                children: [
                  Icon(Icons.location_on_outlined, size: 14, color: plaza.textSecondary),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(
                      request.preferredLocation,
                      style: TextStyle(
                        fontSize: 12,
                        color: plaza.textSecondary,
                        fontWeight: FontWeight.w600,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),

              // Bio Note snippet
              if (request.bioNote.isNotEmpty) ...[
                Text(
                  request.bioNote,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontSize: 13,
                    height: 1.3,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 10),
              ],

              // Photos preview if has photos
              if (request.photos.isNotEmpty) ...[
                SizedBox(
                  height: 72,
                  child: ListView.builder(
                    scrollDirection: Axis.horizontal,
                    itemCount: request.photos.length,
                    itemBuilder: (context, idx) => Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: PlazaImage(
                        imageUrl: request.photos[idx],
                        width: 100,
                        height: 72,
                        borderRadius: BorderRadius.circular(10),
                        category: PlazaImageCategory.housing,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
              ],

              // Lifestyle Tags
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  _buildHabitChip(request.habits.sleepLabel, isDark),
                  _buildHabitChip(request.habits.cleanlinessLabel, isDark),
                  _buildHabitChip(request.habits.cookingLabel, isDark),
                ],
              ),
              const SizedBox(height: 14),

              // Bottom Action Button
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: () {
                    HapticFeedback.lightImpact();
                    context.push('/roommate/${request.id}', extra: request);
                  },
                  icon: const Icon(Icons.handshake_rounded, size: 18),
                  label: const Text('View Compatibility & Connect',
                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: isDark ? Colors.white12 : Colors.black87,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

  Widget _buildHabitChip(String label, bool isDark) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: isDark ? Colors.white.withValues(alpha: 0.05) : Colors.black.withValues(alpha: 0.04),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.06),
        ),
      ),
      child: Text(
        label,
        style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
      ),
    );
  }
}
