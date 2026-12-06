import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:plaza/core/providers/campus_provider.dart';
import 'package:plaza/core/theme/app_theme.dart';
import 'package:plaza/core/theme/app_colors.dart';
import '../providers/auth_provider.dart';

class RoleSelectionScreen extends ConsumerStatefulWidget {
  const RoleSelectionScreen({super.key});

  @override
  ConsumerState<RoleSelectionScreen> createState() =>
      _RoleSelectionScreenState();
}

class _RoleSelectionScreenState extends ConsumerState<RoleSelectionScreen> {
  String? _selectedRole = 'student';

  void _submit() {
    if (_selectedRole == null) return;

    HapticFeedback.mediumImpact();
    final user = ref.read(authUserProvider).value;
    if (user != null) {
      final name = user.userMetadata?['full_name'] as String?;
      ref.read(authControllerProvider.notifier).updateRole(
            user.id,
            _selectedRole!,
            fullName: name,
          );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final plaza = context.plaza;
    final isDark = theme.brightness == Brightness.dark;
    final authState = ref.watch(authControllerProvider);
    final activeCampus = ref.watch(activeCampusProvider);

    ref.listen<AsyncValue>(authControllerProvider, (_, state) {
      if (!state.isLoading && state.hasError) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              state.error.toString().replaceAll('Exception: ', ''),
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
            backgroundColor: theme.colorScheme.error,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    });

    return Scaffold(
      backgroundColor: plaza.bg,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 20.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 12),

              // Editorial Headline
              Text(
                'Choose Your Role',
                style: GoogleFonts.dmSerifDisplay(
                  fontSize: 32,
                  fontWeight: FontWeight.bold,
                  letterSpacing: -0.5,
                  color: isDark ? Colors.white : AppColors.lightTextPrimary,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Plaza verifies campus members to keep ${activeCampus.shortName} safe. Select how you will primarily use the platform.',
                style: TextStyle(
                  color: plaza.textSecondary,
                  fontSize: 14,
                  height: 1.5,
                ),
              ),
              const SizedBox(height: 28),

              // Student / Buyer Card
              _buildRoleCard(
                title: 'Student / Campus Member',
                subtitle: 'Find housing & trade within the campus community',
                badge: '🎓 Most Popular',
                icon: Icons.school_rounded,
                role: 'student',
                accentColor: const Color(0xFF2563EB),
                isDark: isDark,
                features: const [
                  'Browse verified hostels & lodges near campus',
                  'Buy and sell gadgets, books & dorm essentials',
                  'Instant direct chat with peers and landlords',
                  'Verified Student Badge with matric number',
                ],
              ),
              const SizedBox(height: 18),

              // Landlord / Property Host Card
              _buildRoleCard(
                title: 'Landlord / Property Host',
                subtitle: 'List accommodation & reach verified student tenants',
                badge: '🏠 Property Owners',
                icon: Icons.real_estate_agent_rounded,
                role: 'landlord',
                accentColor: const Color(0xFF107C41),
                isDark: isDark,
                features: const [
                  'List hostels, lodges & self-contain apartments',
                  'Upload video walk-throughs & amenity photos',
                  'Receive direct inquiries from verified students',
                  'Official Landlord Badge with NIN verification',
                ],
              ),
              const SizedBox(height: 18),

              // Guest / Campus Resident Card
              _buildRoleCard(
                title: 'Campus Guest / Resident',
                subtitle: 'Buy & sell items or find off-campus housing',
                badge: '🛍️ Non-Student / Resident',
                icon: Icons.person_outline_rounded,
                role: 'guest',
                accentColor: const Color(0xFFD97706),
                isDark: isDark,
                features: const [
                  'Browse verified hostels & lodges near campus',
                  'Buy and sell gadgets, books & personal items',
                  'Instant direct chat with verified students & hosts',
                  'Verified Resident Badge with ID verification',
                ],
              ),
              const SizedBox(height: 20),

              // Role Guidance Notice
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: isDark
                      ? const Color(0xFF78350F).withValues(alpha: 0.15)
                      : const Color(0xFFFFFBEB),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: isDark
                        ? const Color(0xFFD97706).withValues(alpha: 0.25)
                        : const Color(0xFFFDE68A),
                  ),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(
                      Icons.verified_user_outlined,
                      color: Color(0xFFB45309),
                      size: 20,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Select your primary campus role to get started. You can update your permissions or apply for host privileges anytime in Settings.',
                        style: TextStyle(
                          fontSize: 12.5,
                          color: isDark
                              ? const Color(0xFFFDE68A)
                              : const Color(0xFF92400E),
                          fontWeight: FontWeight.w600,
                          height: 1.4,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),

              // Submit Button
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: _selectedRole == null || authState.isLoading
                      ? null
                      : _submit,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: plaza.accent,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                    elevation: _selectedRole != null ? 2 : 0,
                  ),
                  child: authState.isLoading
                      ? const SizedBox(
                          height: 22,
                          width: 22,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.5,
                            color: Colors.white,
                          ),
                        )
                      : Text(
                          _selectedRole == null
                              ? 'Select a Role to Continue'
                              : 'Continue as ${_selectedRole == 'student' ? 'Student' : _selectedRole == 'landlord' ? 'Landlord' : 'Guest'} →',
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 16,
                          ),
                        ),
                ),
              ),
              const SizedBox(height: 16),

              // Sign Out fallback
              Center(
                child: TextButton(
                  onPressed: authState.isLoading
                      ? null
                      : () {
                          HapticFeedback.lightImpact();
                          ref.read(authControllerProvider.notifier).signOut();
                        },
                  child: Text(
                    'Wrong account? Sign out',
                    style: TextStyle(
                      color: plaza.textSecondary,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildRoleCard({
    required String title,
    required String subtitle,
    required String badge,
    required IconData icon,
    required String role,
    required Color accentColor,
    required bool isDark,
    required List<String> features,
  }) {
    final isSelected = _selectedRole == role;

    return GestureDetector(
      onTap: () {
        HapticFeedback.selectionClick();
        setState(() => _selectedRole = role);
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: isSelected
              ? accentColor.withValues(alpha: isDark ? 0.15 : 0.06)
              : (isDark ? Colors.white.withValues(alpha: 0.04) : Colors.white),
          borderRadius: BorderRadius.circular(22),
          border: Border.all(
            color: isSelected
                ? accentColor
                : (isDark ? Colors.white12 : Colors.black12),
            width: isSelected ? 2.5 : 1,
          ),
          boxShadow: isDark
              ? []
              : [
                  BoxShadow(
                    color: isSelected
                        ? accentColor.withValues(alpha: 0.12)
                        : Colors.black.withValues(alpha: 0.03),
                    blurRadius: isSelected ? 16 : 8,
                    offset: const Offset(0, 4),
                  ),
                ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: isSelected
                        ? accentColor
                        : accentColor.withValues(alpha: 0.15),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    icon,
                    color: isSelected ? Colors.white : accentColor,
                    size: 26,
                  ),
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
                              title,
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 16,
                              ),
                            ),
                          ),
                          if (isSelected)
                            Icon(
                              Icons.check_circle_rounded,
                              color: accentColor,
                              size: 22,
                            ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: accentColor.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          badge,
                          style: TextStyle(
                            color: accentColor,
                            fontWeight: FontWeight.w800,
                            fontSize: 10,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Text(
              subtitle,
              style: TextStyle(
                color: context.plaza.textSecondary,
                fontSize: 13,
                fontWeight: FontWeight.w500,
              ),
            ),
            const Divider(height: 24),
            // Feature bullet points
            ...features.map(
              (f) => Padding(
                padding: const EdgeInsets.only(bottom: 6.0),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      Icons.check_rounded,
                      size: 16,
                      color: isSelected ? accentColor : Colors.grey,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        f,
                        style: TextStyle(
                          fontSize: 12,
                          color: isSelected
                              ? (isDark ? Colors.white70 : Colors.black87)
                              : context.plaza.textSecondary,
                          height: 1.3,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
