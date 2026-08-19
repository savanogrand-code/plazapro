import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:plaza/core/theme/app_theme.dart';
import '../../auth/models/user_profile.dart';

class ProfileShareDialog extends StatelessWidget {
  final UserProfile profile;

  const ProfileShareDialog({super.key, required this.profile});

  static Future<void> show(BuildContext context, UserProfile profile) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => ProfileShareDialog(profile: profile),
    );
  }

  String get _profileUrl {
    final handle = (profile.fullName ?? 'student')
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]'), '_');
    return 'https://plaza.app/u/$handle';
  }

  Future<void> _shareToWhatsApp(BuildContext context) async {
    final text = Uri.encodeComponent(
      'Check out ${profile.fullName}\'s verified campus profile on Plaza: $_profileUrl',
    );
    final uri = Uri.parse('https://wa.me/?text=$text');
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  Future<void> _shareToTelegram(BuildContext context) async {
    final url = Uri.encodeComponent(_profileUrl);
    final text = Uri.encodeComponent(
      'Check out ${profile.fullName}\'s profile on Plaza',
    );
    final uri = Uri.parse('https://t.me/share/url?url=$url&text=$text');
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  Future<void> _shareToTwitter(BuildContext context) async {
    final text = Uri.encodeComponent(
      'Connect with me on Plaza — FULAFIA Campus Hub: $_profileUrl',
    );
    final uri = Uri.parse('https://twitter.com/intent/tweet?text=$text');
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final plaza = context.plaza;
    final isDark = theme.brightness == Brightness.dark;

    final displayName = profile.fullName ?? 'Campus Student';
    final handle = '@${displayName.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '_')}';

    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E1E2C) : Colors.white,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Handle bar
            Container(
              width: 40,
              height: 4,
              margin: const EdgeInsets.only(bottom: 20),
              decoration: BoxDecoration(
                color: Colors.grey.withValues(alpha: 0.3),
                borderRadius: BorderRadius.circular(2),
              ),
            ),

            // Profile Header
            Row(
              children: [
                CircleAvatar(
                  radius: 26,
                  backgroundColor: plaza.accent.withValues(alpha: 0.15),
                  backgroundImage:
                      profile.avatarUrl != null ? NetworkImage(profile.avatarUrl!) : null,
                  child: profile.avatarUrl == null
                      ? Text(
                          displayName.substring(0, 1).toUpperCase(),
                          style: TextStyle(
                            color: plaza.accent,
                            fontWeight: FontWeight.w900,
                            fontSize: 20,
                          ),
                        )
                      : null,
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              displayName,
                              style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 17),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          if (profile.isVerified) ...[
                            const SizedBox(width: 4),
                            const Icon(Icons.verified_rounded, size: 16, color: Colors.blue),
                          ],
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        handle,
                        style: TextStyle(
                          fontSize: 13,
                          color: plaza.textSecondary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),

            // ── Simulated Digital QR Code ──
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(20),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.08),
                    blurRadius: 16,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Column(
                children: [
                  _buildSimulatedQr(plaza),
                  const SizedBox(height: 12),
                  const Text(
                    'Scan with any camera or Plaza app to view profile',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: Colors.black54,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),

            // ── Profile URL Box & Copy Button ──
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: isDark ? Colors.white.withValues(alpha: 0.05) : Colors.black.withValues(alpha: 0.04),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.06),
                ),
              ),
              child: Row(
                children: [
                  Icon(Icons.link_rounded, size: 20, color: plaza.accent),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      _profileUrl,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: plaza.accent,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(width: 8),
                  ElevatedButton(
                    onPressed: () {
                      HapticFeedback.lightImpact();
                      Clipboard.setData(ClipboardData(text: _profileUrl));
                      Navigator.pop(context);
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Profile link copied to clipboard'),
                          behavior: SnackBarBehavior.floating,
                        ),
                      );
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: plaza.accent,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                    ),
                    child: const Text('Copy', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),

            // ── Multi-App Social Share Row ──
            const Text(
              'Share directly to:',
              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
            ),
            const SizedBox(height: 12),

            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                _buildSocialButton(
                  icon: Icons.chat_bubble_rounded,
                  label: 'WhatsApp',
                  color: const Color(0xFF25D366),
                  onTap: () => _shareToWhatsApp(context),
                ),
                _buildSocialButton(
                  icon: Icons.send_rounded,
                  label: 'Telegram',
                  color: const Color(0xFF0088CC),
                  onTap: () => _shareToTelegram(context),
                ),
                _buildSocialButton(
                  icon: Icons.alternate_email_rounded,
                  label: 'Twitter / X',
                  color: Colors.black87,
                  onTap: () => _shareToTwitter(context),
                ),
              ],
            ),
            const SizedBox(height: 10),
          ],
        ),
      ),
    );
  }

  Widget _buildSocialButton({
    required IconData icon,
    required String label,
    required Color color,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: () {
        HapticFeedback.lightImpact();
        onTap();
      },
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.15),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, size: 22, color: color),
            ),
            const SizedBox(height: 6),
            Text(label, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
          ],
        ),
      ),
    );
  }

  Widget _buildSimulatedQr(PlazaThemeExtension plaza) {
    return Container(
      width: 160,
      height: 160,
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.black12),
      ),
      child: CustomPaint(
        painter: _QrPatternPainter(),
      ),
    );
  }
}

class _QrPatternPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.black
      ..style = PaintingStyle.fill;

    // Corner Target 1 (Top Left)
    _drawTarget(canvas, 10, 10, 36, paint);
    // Corner Target 2 (Top Right)
    _drawTarget(canvas, size.width - 46, 10, 36, paint);
    // Corner Target 3 (Bottom Left)
    _drawTarget(canvas, 10, size.height - 46, 36, paint);

    // Decorative Data Matrix Grid Elements
    for (int r = 0; r < 9; r++) {
      for (int c = 0; c < 9; c++) {
        if ((r < 3 && c < 3) || (r < 3 && c > 5) || (r > 5 && c < 3)) continue;
        if ((r + c * 3) % 2 == 0 || (r * c) % 3 == 0) {
          canvas.drawRect(
            Rect.fromLTWH(
              16 + c * (size.width - 32) / 9,
              16 + r * (size.height - 32) / 9,
              8,
              8,
            ),
            paint,
          );
        }
      }
    }
  }

  void _drawTarget(Canvas canvas, double x, double y, double s, Paint p) {
    canvas.drawRect(Rect.fromLTWH(x, y, s, s), p);
    final whitePaint = Paint()..color = Colors.white;
    canvas.drawRect(Rect.fromLTWH(x + 6, y + 6, s - 12, s - 12), whitePaint);
    canvas.drawRect(Rect.fromLTWH(x + 12, y + 12, s - 24, s - 24), p);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
