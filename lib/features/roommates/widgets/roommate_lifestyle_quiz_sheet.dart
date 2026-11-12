import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:plaza/core/theme/campus_colors.dart';
import 'package:plaza/core/theme/campus_spacing.dart';
import 'package:plaza/core/theme/campus_typography.dart';
import 'package:plaza/shared/widgets/campus_button.dart';
import '../models/roommate_model.dart';
import '../providers/roommate_provider.dart';

class RoommateLifestyleQuizSheet extends ConsumerStatefulWidget {
  const RoommateLifestyleQuizSheet({super.key});

  static Future<void> show(BuildContext context) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => const RoommateLifestyleQuizSheet(),
    );
  }

  @override
  ConsumerState<RoommateLifestyleQuizSheet> createState() => _RoommateLifestyleQuizSheetState();
}

class _RoommateLifestyleQuizSheetState extends ConsumerState<RoommateLifestyleQuizSheet> {
  int _currentStep = 0;

  String _sleep = 'night_owl';
  String _cleanliness = 'neat';
  String _studyNoise = 'music_ok';
  String _visitors = 'weekends_only';
  String _cooking = 'cook_together';
  String _lifestyle = 'non_smoker';

  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    final current = ref.read(currentUserHabitsProvider);
    _sleep = current.sleep;
    _cleanliness = current.cleanliness;
    _studyNoise = current.studyNoise;
    _visitors = current.visitors;
    _cooking = current.cooking;
    _lifestyle = current.lifestyle;
  }

  Future<void> _saveHabits() async {
    setState(() => _isSaving = true);
    HapticFeedback.mediumImpact();

    final habits = RoommateHabits(
      sleep: _sleep,
      cleanliness: _cleanliness,
      studyNoise: _studyNoise,
      visitors: _visitors,
      cooking: _cooking,
      lifestyle: _lifestyle,
    );

    await ref.read(currentUserHabitsProvider.notifier).saveHabits(habits);

    if (!mounted) return;
    setState(() => _isSaving = false);
    HapticFeedback.heavyImpact();
    Navigator.pop(context);

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        backgroundColor: CampusColors.emerald,
        content: Row(
          children: [
            Icon(Icons.check_circle_rounded, color: Colors.white),
            SizedBox(width: 10),
            Text('Lifestyle quiz saved! Compatibility scores updated ✨', style: TextStyle(fontWeight: FontWeight.bold)),
          ],
        ),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textPrimary = isDark ? CampusColors.textPrimaryDark : CampusColors.textPrimary;
    final textSecondary = isDark ? CampusColors.textSecondaryDark : CampusColors.textSecondary;
    final cardBg = isDark ? const Color(0xFF0F172A) : Colors.white;

    final steps = [
      _QuizStep(
        title: 'Sleep Cycle & Study Nights 🌙',
        subtitle: 'When does your room usually turn the lights off?',
        options: [
          _QuizOption(
            title: 'Night Owl 🌙',
            subtitle: 'Active late nights, late studying, late bedtime',
            val: 'night_owl',
          ),
          _QuizOption(
            title: 'Early Bird 🌅',
            subtitle: 'Early lights-out, early morning study & classes',
            val: 'early_bird',
          ),
          _QuizOption(
            title: 'Flexible Hours ⏰',
            subtitle: 'Can adjust to room schedule easily',
            val: 'flexible',
          ),
        ],
        selectedVal: _sleep,
        onSelect: (val) => setState(() => _sleep = val),
      ),
      _QuizStep(
        title: 'Cleanliness & Space Tidiness 🧼',
        subtitle: 'What is your room organization standard?',
        options: [
          _QuizOption(
            title: 'Ultra-Neat & Tidy 🧼',
            subtitle: 'Shoes at the door, bed made, daily sweeping',
            val: 'neat',
          ),
          _QuizOption(
            title: 'Moderately Clean ✨',
            subtitle: 'Keeps common area tidy, sweeps every couple days',
            val: 'moderate',
          ),
          _QuizOption(
            title: 'Relaxed & Easygoing 🛋️',
            subtitle: 'Comfortable with lived-in space',
            val: 'relaxed',
          ),
        ],
        selectedVal: _cleanliness,
        onSelect: (val) => setState(() => _cleanliness = val),
      ),
      _QuizStep(
        title: 'Study Atmosphere & Noise 🤫',
        subtitle: 'How do you prefer your study room atmosphere?',
        options: [
          _QuizOption(
            title: 'Pin-Drop Silence 🤫',
            subtitle: 'Zero background noise or conversation during exams',
            val: 'silent',
          ),
          _QuizOption(
            title: 'Headphones / Soft Music 🎧',
            subtitle: 'Low ambient audio or headphones is fine',
            val: 'music_ok',
          ),
          _QuizOption(
            title: 'Group Study & Discussion 👥',
            subtitle: 'Likes revising together and asking questions',
            val: 'flexible',
          ),
        ],
        selectedVal: _studyNoise,
        onSelect: (val) => setState(() => _studyNoise = val),
      ),
      _QuizStep(
        title: 'Visitors & Overnight Guests 👥',
        subtitle: 'What are your lodge guest and visitation rules?',
        options: [
          _QuizOption(
            title: 'No Overnight Guests 🚫',
            subtitle: 'Strict privacy: roommates only overnight',
            val: 'no_overnight',
          ),
          _QuizOption(
            title: 'Weekends Only 🗓️',
            subtitle: 'Friends welcome during daylight and on weekends',
            val: 'weekends_only',
          ),
          _QuizOption(
            title: 'Visitors Welcome 🎉',
            subtitle: 'Social lodge: friends and course mates welcome anytime',
            val: 'welcome',
          ),
        ],
        selectedVal: _visitors,
        onSelect: (val) => setState(() => _visitors = val),
      ),
      _QuizStep(
        title: 'Cooking & Grocery Sharing 🍲',
        subtitle: 'How do you handle meals and gas/groceries?',
        options: [
          _QuizOption(
            title: 'Cook Together & Split 🍲',
            subtitle: 'Pool money for rice, oil, seasonings and cook together',
            val: 'cook_together',
          ),
          _QuizOption(
            title: 'Cook Separately 🍳',
            subtitle: 'Own pots, own stove space, own provisions',
            val: 'cook_separate',
          ),
          _QuizOption(
            title: 'Takeouts & Campus Cafeteria 🥡',
            subtitle: 'Rarely cook, rely on campus food deliveries',
            val: 'takeout',
          ),
        ],
        selectedVal: _cooking,
        onSelect: (val) => setState(() => _cooking = val),
      ),
      _QuizStep(
        title: 'Lifestyle & Habit Priorities 🚭',
        subtitle: 'Key personal environment preference:',
        options: [
          _QuizOption(
            title: 'Non-Smoker / Quiet 🚭',
            subtitle: 'Smoke-free room and tranquil living',
            val: 'non_smoker',
          ),
          _QuizOption(
            title: 'Social / Outgoing 🥂',
            subtitle: 'Enjoys campus nightlife and social hangouts',
            val: 'non_drinker',
          ),
          _QuizOption(
            title: 'Any Lifestyle 🤝',
            subtitle: 'Very open-minded to different roommate personalities',
            val: 'any',
          ),
        ],
        selectedVal: _lifestyle,
        onSelect: (val) => setState(() => _lifestyle = val),
      ),
    ];

    final currentStepData = steps[_currentStep];
    final progress = (_currentStep + 1) / steps.length;

    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.88,
      ),
      padding: const EdgeInsets.fromLTRB(CampusSpacing.xl, CampusSpacing.lg, CampusSpacing.xl, CampusSpacing.xxl),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header Bar
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Lifestyle Compatibility Quiz',
                style: CampusTextStyles.headingMD(color: textPrimary),
              ),
              IconButton(
                icon: const Icon(Icons.close_rounded),
                onPressed: () => Navigator.pop(context),
              ),
            ],
          ),
          const SizedBox(height: CampusSpacing.xs),
          Text(
            'Step ${_currentStep + 1} of ${steps.length} • Powers your campus match scores',
            style: CampusTextStyles.bodySM(color: textSecondary),
          ),
          const SizedBox(height: CampusSpacing.md),

          // Progress Bar
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: progress,
              backgroundColor: isDark ? Colors.white10 : Colors.black12,
              valueColor: const AlwaysStoppedAnimation<Color>(CampusColors.amber),
              minHeight: 6,
            ),
          ),
          const SizedBox(height: CampusSpacing.xl),

          // Step Question
          Text(
            currentStepData.title,
            style: CampusTextStyles.headingMD(color: textPrimary),
          ),
          const SizedBox(height: CampusSpacing.xs),
          Text(
            currentStepData.subtitle,
            style: CampusTextStyles.bodyMD(color: textSecondary),
          ),
          const SizedBox(height: CampusSpacing.lg),

          // Options List
          Expanded(
            child: ListView.separated(
              itemCount: currentStepData.options.length,
              separatorBuilder: (_, __) => const SizedBox(height: CampusSpacing.md),
              itemBuilder: (context, idx) {
                final opt = currentStepData.options[idx];
                final isSelected = currentStepData.selectedVal == opt.val;

                return GestureDetector(
                  onTap: () {
                    HapticFeedback.lightImpact();
                    currentStepData.onSelect(opt.val);
                  },
                  child: Container(
                    padding: const EdgeInsets.all(CampusSpacing.lg),
                    decoration: BoxDecoration(
                      color: isSelected
                          ? CampusColors.amber.withValues(alpha: 0.12)
                          : (isDark ? Colors.white.withValues(alpha: 0.04) : Colors.black.withValues(alpha: 0.02)),
                      borderRadius: BorderRadius.circular(CampusRadius.lg),
                      border: Border.all(
                        color: isSelected
                            ? CampusColors.amber
                            : (isDark ? Colors.white10 : Colors.black12),
                        width: isSelected ? 2 : 1,
                      ),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                opt.title,
                                style: TextStyle(
                                  fontWeight: FontWeight.w900,
                                  fontSize: 16,
                                  color: isSelected ? CampusColors.amber : textPrimary,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                opt.subtitle,
                                style: CampusTextStyles.bodySM(color: textSecondary),
                              ),
                            ],
                          ),
                        ),
                        Container(
                          width: 22,
                          height: 22,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: isSelected ? CampusColors.amber : Colors.transparent,
                            border: Border.all(
                              color: isSelected ? CampusColors.amber : Colors.grey,
                              width: 2,
                            ),
                          ),
                          child: isSelected
                              ? const Icon(Icons.check, size: 14, color: Colors.white)
                              : null,
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),

          const SizedBox(height: CampusSpacing.md),

          // Navigation buttons
          Row(
            children: [
              if (_currentStep > 0)
                Expanded(
                  flex: 1,
                  child: OutlinedButton(
                    onPressed: () {
                      HapticFeedback.lightImpact();
                      setState(() => _currentStep--);
                    },
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(CampusRadius.lg)),
                    ),
                    child: const Text('Back'),
                  ),
                ),
              if (_currentStep > 0) const SizedBox(width: CampusSpacing.md),
              Expanded(
                flex: 2,
                child: CampusButton(
                  label: _currentStep < steps.length - 1 ? 'Next Question →' : 'Save My Lifestyle Vibe ✨',
                  isLoading: _isSaving,
                  onTap: () {
                    if (_currentStep < steps.length - 1) {
                      HapticFeedback.lightImpact();
                      setState(() => _currentStep++);
                    } else {
                      _saveHabits();
                    }
                  },
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _QuizStep {
  final String title;
  final String subtitle;
  final List<_QuizOption> options;
  final String selectedVal;
  final ValueChanged<String> onSelect;

  _QuizStep({
    required this.title,
    required this.subtitle,
    required this.options,
    required this.selectedVal,
    required this.onSelect,
  });
}

class _QuizOption {
  final String title;
  final String subtitle;
  final String val;

  _QuizOption({
    required this.title,
    required this.subtitle,
    required this.val,
  });
}
