import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:plaza/core/theme/app_theme.dart';
import 'package:plaza/features/auth/models/user_profile.dart';

class VerifiedBadgeSheet extends StatelessWidget {
  final UserProfile profile;

  const VerifiedBadgeSheet({super.key, required this.profile});

  static void show(BuildContext context, {required UserProfile profile}) {
    HapticFeedback.lightImpact();
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (_) => VerifiedBadgeSheet(profile: profile),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final plaza = context.plaza;
    final isDark = theme.brightness == Brightness.dark;
    final isVerified = profile.isVerified;
    final role = profile.role ?? 'student';
    final isLandlord = role == 'landlord' || role == 'both';

    return Container(
      padding: const EdgeInsets.fromLTRB(24, 16, 24, 32),
      decoration: BoxDecoration(
        color: plaza.surfaceColor,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        border: Border(top: BorderSide(color: plaza.borderColor)),
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Handle
            Container(
              width: 38,
              height: 4,
              decoration: BoxDecoration(
                color: isDark ? Colors.white24 : Colors.black12,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: 20),

            // Shield Icon
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: (isVerified ? const Color(0xFF10B981) : Colors.amber).withValues(alpha: 0.12),
                shape: BoxShape.circle,
                border: Border.all(
                  color: (isVerified ? const Color(0xFF10B981) : Colors.amber).withValues(alpha: 0.3),
                  width: 2,
                ),
              ),
              child: Icon(
                isVerified ? Icons.verified_rounded : Icons.shield_outlined,
                size: 42,
                color: isVerified ? const Color(0xFF10B981) : Colors.amber.shade800,
              ),
            ),
            const SizedBox(height: 14),

            // Title
            Text(
              isVerified
                  ? (isLandlord ? 'Verified Property Host' : 'Verified Campus Student')
                  : 'Verification Incomplete',
              style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 18),
            ),
            const SizedBox(height: 6),
            Text(
              isVerified
                  ? '${profile.fullName ?? "User"} has verified their official campus identity on Plaza with genuine student and biometric records.'
                  : 'Identity documents have not been fully confirmed yet.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13, color: plaza.textSecondary, height: 1.4),
            ),
            const SizedBox(height: 20),

            // Proof points
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: isDark ? Colors.white.withValues(alpha: 0.04) : Colors.black.withValues(alpha: 0.02),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: plaza.borderColor),
              ),
              child: Column(
                children: [
                  _buildProofRow(
                    icon: Icons.badge_outlined,
                    label: isLandlord ? 'NIN / Identity Slip' : 'Student Matric Card',
                    status: isVerified ? 'Confirmed' : 'Pending',
                    color: isVerified ? const Color(0xFF10B981) : Colors.amber,
                  ),
                  const Divider(height: 20),
                  _buildProofRow(
                    icon: Icons.face_rounded,
                    label: 'Biometric Face Match',
                    status: isVerified ? 'Matched' : 'Pending',
                    color: isVerified ? const Color(0xFF10B981) : Colors.amber,
                  ),
                  const Divider(height: 20),
                  _buildProofRow(
                    icon: Icons.security_rounded,
                    label: 'Campus Escrow & Safe Trade',
                    status: 'Protected',
                    color: const Color(0xFF0D9488),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),

            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: () => Navigator.pop(context),
                style: ElevatedButton.styleFrom(
                  backgroundColor: plaza.accent,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                ),
                child: const Text('Close Details', style: TextStyle(fontWeight: FontWeight.bold)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildProofRow({
    required IconData icon,
    required String label,
    required String status,
    required Color color,
  }) {
    return Row(
      children: [
        Icon(icon, size: 18, color: color),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            label,
            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
          ),
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Text(
            status,
            style: TextStyle(
              color: color,
              fontWeight: FontWeight.w800,
              fontSize: 11,
            ),
          ),
        ),
      ],
    );
  }
}
