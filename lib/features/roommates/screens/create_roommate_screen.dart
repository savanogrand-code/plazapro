import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:plaza/core/theme/app_theme.dart';
import 'package:plaza/core/theme/app_spacing.dart';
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
  final _locationController = TextEditingController();
  final _amountController = TextEditingController();
  final _bioController = TextEditingController();

  // 7-Point Habits
  String _sleep = 'night_owl';
  String _cleanliness = 'neat';
  String _studyNoise = 'silent';
  String _visitors = 'weekends_only';
  String _cooking = 'cook_together';
  final String _lifestyle = 'non_smoker';
  final String _genderPref = 'any';

  bool _isSubmitting = false;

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
          preferredLocation: _locationController.text.trim(),
          budgetMax: _hasRoom ? amount : amount,
          rentSplit: _hasRoom ? amount : (amount / 2).round(),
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
    final theme = Theme.of(context);
    final plaza = context.plaza;
    final isDark = theme.brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: plaza.bg,
      appBar: AppBar(
        backgroundColor: plaza.bg,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.close_rounded),
          onPressed: () => context.pop(),
        ),
        title: const Text(
          'Post Roomie Request 🤝',
          style: TextStyle(fontWeight: FontWeight.w900, fontSize: 18),
        ),
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.lg),
          children: [
            // Status Selector Card
            Text(
              '1. Accommodation Status',
              style: TextStyle(
                fontSize: 16,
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
                    subtitle: 'Looking for a roommate to split rent',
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
                    subtitle: 'Looking for a roommate to hunt together',
                    isSelected: !_hasRoom,
                    onTap: () => setState(() => _hasRoom = false),
                    isDark: isDark,
                    plaza: plaza,
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.xl),

            // Location & Pricing
            Text(
              '2. Location & Budget',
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
                  TextFormField(
                    controller: _locationController,
                    decoration: const InputDecoration(
                      labelText: 'Lodge / Area Name',
                      hintText: 'e.g. Precious Lodge, Campus Gate, Mararaba',
                      prefixIcon: Icon(Icons.location_on_outlined),
                    ),
                    validator: (val) => val == null || val.trim().isEmpty ? 'Required' : null,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _amountController,
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(
                      labelText: _hasRoom ? 'Roommate Rent Share (₦ / year)' : 'Max Budget (₦ / year)',
                      hintText: 'e.g. 50000',
                      prefixIcon: const Icon(Icons.payments_outlined),
                    ),
                    validator: (val) => val == null || val.trim().isEmpty ? 'Required' : null,
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.xl),

            // 7-Point Lifestyle & Compatibility
            Text(
              '3. Lifestyle & Compatibility Habits',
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
                      {'val': 'silent', 'label': '🤫 Silent'},
                      {'val': 'music_ok', 'label': '🎧 Music OK'},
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
                      {'val': 'welcome', 'label': '🎉 Welcome'},
                    ],
                    current: _visitors,
                    onSelect: (v) => setState(() => _visitors = v),
                  ),
                  const Divider(height: 24),
                  _buildHabitOption(
                    title: 'Cooking Style',
                    options: [
                      {'val': 'cook_together', 'label': '🍲 Cook Together'},
                      {'val': 'cook_separate', 'label': '🍳 Separate'},
                      {'val': 'takeout', 'label': '🥡 Takeouts'},
                    ],
                    current: _cooking,
                    onSelect: (v) => setState(() => _cooking = v),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.xl),

            // Bio & Details
            Text(
              '4. About You & Expectations',
              style: TextStyle(
                fontSize: 16,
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
                hintText: 'Mention utilities (light/water generator, reading table, department preference)...',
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
