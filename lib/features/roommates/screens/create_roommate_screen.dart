import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:plaza/core/theme/app_theme.dart';
import 'package:plaza/core/theme/app_spacing.dart';
import 'package:plaza/core/providers/campus_provider.dart';
import 'package:plaza/features/auth/providers/auth_provider.dart';
import '../models/roommate_model.dart';
import '../providers/roommate_provider.dart';

class CreateRoommateScreen extends ConsumerStatefulWidget {
  const CreateRoommateScreen({super.key});

  @override
  ConsumerState<CreateRoommateScreen> createState() => _CreateRoommateScreenState();
}

class _CreateRoommateScreenState extends ConsumerState<CreateRoommateScreen> {
  final _formKey = GlobalKey<FormState>();
  bool _hasRoom = true;
  String _roomType = 'Self-Contain';
  final _locationController = TextEditingController();
  final _amountController = TextEditingController();
  final _bioController = TextEditingController();

  String _moveInTimeline = 'Immediate';
  String _gender = 'Male';
  String _genderPref = 'any';

  // 7-Point Habits
  String _sleep = 'night_owl';
  String _cleanliness = 'neat';
  String _studyNoise = 'silent';
  String _visitors = 'weekends_only';
  String _cooking = 'cook_together';
  String _lifestyle = 'non_smoker';

  bool _isSubmitting = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final profile = ref.read(userProfileProvider).value;
      if (profile != null) {
        if (profile.bio?.toLowerCase().contains('female') == true) {
          setState(() => _gender = 'Female');
        }
      }
    });
  }

  @override
  void dispose() {
    _locationController.dispose();
    _amountController.dispose();
    _bioController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    final amount = int.tryParse(_amountController.text.replaceAll(',', '').trim()) ?? 0;
    if (amount <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter a valid amount')),
      );
      return;
    }

    setState(() => _isSubmitting = true);
    HapticFeedback.mediumImpact();

    final habits = RoommateHabits(
      sleep: _sleep,
      cleanliness: _cleanliness,
      studyNoise: _studyNoise,
      visitors: _visitors,
      cooking: _cooking,
      lifestyle: _lifestyle,
      genderPref: _genderPref,
    );

    final result = await ref.read(createRoommateControllerProvider.notifier).submitRequest(
          hasRoom: _hasRoom,
          roomType: _roomType,
          preferredLocation: _locationController.text.trim(),
          budgetMax: amount,
          rentSplit: _hasRoom ? amount : (amount / 2).round(),
          moveInTimeline: _moveInTimeline,
          gender: _gender,
          habits: habits,
          bioNote: _bioController.text.trim(),
        );

    setState(() => _isSubmitting = false);

    if (result != null && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('🎉 Roommate request published to Plaza Campus!'),
          behavior: SnackBarBehavior.floating,
        ),
      );
      context.pop();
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
        backgroundColor: plaza.bg,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.close_rounded),
          onPressed: () => context.pop(),
        ),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Post Roomie Request 🤝',
              style: TextStyle(fontWeight: FontWeight.w900, fontSize: 17),
            ),
            Row(
              children: [
                Icon(Icons.school_rounded, size: 12, color: plaza.accent),
                const SizedBox(width: 4),
                Text(
                  '${activeCampus.shortName} Campus Feed',
                  style: TextStyle(fontSize: 11, color: plaza.accent, fontWeight: FontWeight.bold),
                ),
              ],
            ),
          ],
        ),
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.lg),
          children: [
            // 1. Accommodation Status Selector
            Text(
              '1. Accommodation Status',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w800,
                color: plaza.accent,
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: _buildChoiceCard(
                    title: 'I Have a Room 🏠',
                    subtitle: 'Have a lodge, looking for roommate to split rent',
                    isSelected: _hasRoom,
                    onTap: () => setState(() => _hasRoom = true),
                    isDark: isDark,
                    plaza: plaza,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _buildChoiceCard(
                    title: 'Need a Room 🔎',
                    subtitle: 'Seeking accommodation and partner to rent together',
                    isSelected: !_hasRoom,
                    onTap: () => setState(() => _hasRoom = false),
                    isDark: isDark,
                    plaza: plaza,
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.xl),

            // 2. Room Type & Timeline
            Text(
              '2. Space & Move-in Timeline',
              style: TextStyle(
                fontSize: 15,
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
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Room Type', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: ['Single Room', 'Self-Contain', '2-Bedroom Flat', 'Apartment'].map((type) {
                      final isSel = _roomType == type;
                      return ChoiceChip(
                        label: Text(type),
                        selected: isSel,
                        onSelected: (val) {
                          if (val) setState(() => _roomType = type);
                        },
                      );
                    }).toList(),
                  ),
                  const Divider(height: 24),
                  const Text('Move-In Timeline', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: ['Immediate', 'Within 1 Month', 'Next Semester', 'Flexible'].map((time) {
                      final isSel = _moveInTimeline == time;
                      return ChoiceChip(
                        label: Text(time),
                        selected: isSel,
                        onSelected: (val) {
                          if (val) setState(() => _moveInTimeline = time);
                        },
                      );
                    }).toList(),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.xl),

            // 3. Location & Pricing
            Text(
              '3. Location & Budget',
              style: TextStyle(
                fontSize: 15,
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
                  TextFormField(
                    controller: _locationController,
                    decoration: InputDecoration(
                      labelText: 'Lodge / Area Near ${activeCampus.shortName}',
                      hintText: 'e.g. Precious Lodge, Campus Second Gate, Mararaba',
                      prefixIcon: const Icon(Icons.location_on_outlined),
                    ),
                    validator: (val) => val == null || val.trim().isEmpty ? 'Required' : null,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _amountController,
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(
                      labelText: _hasRoom ? 'Roommate Rent Share (₦ / year)' : 'Max Budget (₦ / year)',
                      hintText: 'e.g. 75000',
                      prefixIcon: const Icon(Icons.payments_outlined),
                    ),
                    validator: (val) => val == null || val.trim().isEmpty ? 'Required' : null,
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.xl),

            // 4. Gender Preferences
            Text(
              '4. Gender & Identity',
              style: TextStyle(
                fontSize: 15,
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
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Your Gender', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                  const SizedBox(height: 8),
                  Row(
                    children: ['Male', 'Female'].map((g) {
                      final isSel = _gender == g;
                      return Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ChoiceChip(
                          label: Text(g),
                          selected: isSel,
                          onSelected: (val) {
                            if (val) setState(() => _gender = g);
                          },
                        ),
                      );
                    }).toList(),
                  ),
                  const Divider(height: 24),
                  const Text('Roommate Gender Preference', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      ChoiceChip(
                        label: const Text('Same Gender Only'),
                        selected: _genderPref != 'any',
                        onSelected: (val) {
                          setState(() => _genderPref = _gender == 'Male' ? 'male_only' : 'female_only');
                        },
                      ),
                      const SizedBox(width: 8),
                      ChoiceChip(
                        label: const Text('Any Gender'),
                        selected: _genderPref == 'any',
                        onSelected: (val) {
                          setState(() => _genderPref = 'any');
                        },
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.xl),

            // 5. 7-Point Lifestyle & Compatibility Habits
            Text(
              '5. Lifestyle & Compatibility Habits',
              style: TextStyle(
                fontSize: 15,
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
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildHabitOption(
                    title: 'Sleep Schedule',
                    options: [
                      {'val': 'early_bird', 'label': '🌅 Early Bird'},
                      {'val': 'night_owl', 'label': '🌙 Night Owl'},
                      {'val': 'flexible', 'label': '⏰ Flexible'},
                    ],
                    current: _sleep,
                    onSelect: (v) => setState(() => _sleep = v),
                  ),
                  const Divider(height: 24),
                  _buildHabitOption(
                    title: 'Cleanliness Level',
                    options: [
                      {'val': 'neat', 'label': '🧼 Ultra Neat'},
                      {'val': 'moderate', 'label': '✨ Moderate'},
                      {'val': 'relaxed', 'label': '🛋️ Relaxed'},
                    ],
                    current: _cleanliness,
                    onSelect: (v) => setState(() => _cleanliness = v),
                  ),
                  const Divider(height: 24),
                  _buildHabitOption(
                    title: 'Study Environment',
                    options: [
                      {'val': 'silent', 'label': '🤫 Silent Pin-drop'},
                      {'val': 'music_ok', 'label': '🎧 Music / Group OK'},
                      {'val': 'flexible', 'label': '📖 Flexible'},
                    ],
                    current: _studyNoise,
                    onSelect: (v) => setState(() => _studyNoise = v),
                  ),
                  const Divider(height: 24),
                  _buildHabitOption(
                    title: 'Visitor & Guest Rules',
                    options: [
                      {'val': 'no_overnight', 'label': '🚫 No Overnight'},
                      {'val': 'weekends_only', 'label': '👥 Weekends Only'},
                      {'val': 'welcome', 'label': '🎉 Visitors Welcome'},
                    ],
                    current: _visitors,
                    onSelect: (v) => setState(() => _visitors = v),
                  ),
                  const Divider(height: 24),
                  _buildHabitOption(
                    title: 'Cooking Style',
                    options: [
                      {'val': 'cook_together', 'label': '🍲 Cook Together & Share'},
                      {'val': 'cook_separate', 'label': '🍳 Cook Separately'},
                      {'val': 'takeout', 'label': '🥡 Takeouts & Eateries'},
                    ],
                    current: _cooking,
                    onSelect: (v) => setState(() => _cooking = v),
                  ),
                  const Divider(height: 24),
                  _buildHabitOption(
                    title: 'Substances & Lifestyle',
                    options: [
                      {'val': 'non_smoker', 'label': '🚭 Non-Smoker'},
                      {'val': 'non_drinker', 'label': '🚫 Non-Drinker'},
                      {'val': 'any', 'label': '⚡ Flexible'},
                    ],
                    current: _lifestyle,
                    onSelect: (v) => setState(() => _lifestyle = v),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.xl),

            // 6. Bio & Details
            Text(
              '6. About You & Expectations',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w800,
                color: plaza.accent,
              ),
            ),
            const SizedBox(height: 8),
            TextFormField(
              controller: _bioController,
              maxLines: 3,
              decoration: const InputDecoration(
                labelText: 'Notes & Preferences',
                hintText: 'Describe your department, year, study schedule, or amenities (solar/generator, reading table)...',
              ),
            ),
            const SizedBox(height: AppSpacing.xxl),

            // Submit Button
            _isSubmitting
                ? const Center(child: CircularProgressIndicator())
                : ElevatedButton(
                    onPressed: _submit,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: plaza.accent,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    child: const Text(
                      'Publish Roomie Request',
                      style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16),
                    ),
                  ),
            const SizedBox(height: 40),
          ],
        ),
      ),
    );
  }

  Widget _buildChoiceCard({
    required String title,
    required String subtitle,
    required bool isSelected,
    required VoidCallback onTap,
    required bool isDark,
    required dynamic plaza,
  }) {
    return GestureDetector(
      onTap: () {
        HapticFeedback.selectionClick();
        onTap();
      },
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: isSelected
              ? (isDark ? plaza.accent.withValues(alpha: 0.2) : plaza.accent.withValues(alpha: 0.1))
              : (isDark ? Colors.white.withValues(alpha: 0.04) : Colors.white),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isSelected ? plaza.accent : (isDark ? Colors.white10 : Colors.black12),
            width: isSelected ? 2 : 1,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: TextStyle(
                fontWeight: FontWeight.w900,
                fontSize: 14,
                color: isSelected ? plaza.accent : null,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              subtitle,
              style: TextStyle(
                fontSize: 11,
                color: plaza.textSecondary,
                height: 1.2,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHabitOption({
    required String title,
    required List<Map<String, String>> options,
    required String current,
    required Function(String) onSelect,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: options.map((opt) {
            final isSel = current == opt['val'];
            return ChoiceChip(
              label: Text(opt['label']!),
              selected: isSel,
              onSelected: (val) {
                if (val) {
                  HapticFeedback.selectionClick();
                  onSelect(opt['val']!);
                }
              },
            );
          }).toList(),
        ),
      ],
    );
  }
}
