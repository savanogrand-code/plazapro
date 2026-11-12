import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:plaza/core/theme/campus_colors.dart';
import 'package:plaza/core/theme/campus_spacing.dart';
import 'package:plaza/core/theme/campus_typography.dart';
import 'package:plaza/core/utils/currency_helper.dart';
import 'package:plaza/shared/widgets/campus_button.dart';
import '../models/roommate_model.dart';

class RoommateAgreementSheet extends StatelessWidget {
  final RoommateHandshake handshake;
  final RoommateRequest request;

  const RoommateAgreementSheet({
    super.key,
    required this.handshake,
    required this.request,
  });

  static Future<void> show(
    BuildContext context, {
    required RoommateHandshake handshake,
    required RoommateRequest request,
  }) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => RoommateAgreementSheet(
        handshake: handshake,
        request: request,
      ),
    );
  }

  Future<void> _shareAgreement(BuildContext context) async {
    HapticFeedback.lightImpact();
    final dateStr = DateFormat('MMMM d, yyyy').format(DateTime.now());
    final senderName = handshake.senderName ?? 'Roommate 1';
    final receiverName = handshake.receiverName ?? request.userName;

    final summaryText = '📜 *OFFICIAL CAMPUS CO-TENANCY AGREEMENT*\n'
        'Issued by Plaza Student Living • $dateStr\n\n'
        '🤝 *Parties:* $senderName & $receiverName\n'
        '🏠 *Lodge:* ${request.preferredLocation}\n'
        '💰 *Rent Split:* ${PlazaCurrency.format(request.rentSplit)} / student\n'
        '🌙 *Quiet Hours:* 10:00 PM – 6:00 AM daily\n'
        '💡 *Utilities:* NEPA tokens & water levies shared equally (50/50)\n'
        '👥 *Visitors:* ${request.habits.visitorsLabel}\n'
        '🍲 *Cooking:* ${request.habits.cookingLabel}\n\n'
        '✅ *Status:* Mutually Agreed & Digitally Signed on Plaza';

    final uri = Uri.parse('https://wa.me/?text=${Uri.encodeComponent(summaryText)}');
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textPrimary = isDark ? CampusColors.textPrimaryDark : CampusColors.textPrimary;
    final textSecondary = isDark ? CampusColors.textSecondaryDark : CampusColors.textSecondary;
    final paperBg = isDark ? const Color(0xFF1E293B) : const Color(0xFFFFFBEB);
    final borderColor = isDark ? Colors.white12 : const Color(0xFFFDE68A);

    final senderName = handshake.senderName ?? 'Roommate A';
    final receiverName = handshake.receiverName ?? request.userName;
    final dateStr = DateFormat('MMMM d, yyyy').format(handshake.acceptedAt ?? DateTime.now());

    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.9,
      ),
      padding: const EdgeInsets.all(CampusSpacing.xl),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF0F172A) : Colors.white,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: Column(
        children: [
          // Header
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  const Icon(Icons.verified_user_rounded, color: CampusColors.amber, size: 24),
                  const SizedBox(width: CampusSpacing.sm),
                  Text(
                    'Campus Roommate Agreement',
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
            'Official mutual co-tenancy & living guidelines agreement',
            style: CampusTextStyles.bodySM(color: textSecondary),
          ),
          const SizedBox(height: CampusSpacing.lg),

          // Paper Document View
          Expanded(
            child: Container(
              padding: const EdgeInsets.all(CampusSpacing.xl),
              decoration: BoxDecoration(
                color: paperBg,
                borderRadius: BorderRadius.circular(CampusRadius.xl),
                border: Border.all(color: borderColor, width: 1.5),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.05),
                    blurRadius: 16,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: ListView(
                children: [
                  Center(
                    child: Column(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                          decoration: BoxDecoration(
                            color: CampusColors.amber.withValues(alpha: 0.2),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: const Text(
                            'PLAZA STUDENT CO-TENANCY ACCORD',
                            style: TextStyle(
                              color: Color(0xFFB45309),
                              fontWeight: FontWeight.w900,
                              fontSize: 11,
                              letterSpacing: 1.0,
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Mutual Roommate Covenant',
                          style: TextStyle(
                            fontWeight: FontWeight.w900,
                            fontSize: 18,
                            color: isDark ? Colors.white : const Color(0xFF1C1917),
                          ),
                        ),
                        Text(
                          'Executed on $dateStr',
                          style: const TextStyle(fontSize: 12, color: Colors.grey),
                        ),
                      ],
                    ),
                  ),
                  const Divider(height: 32),

                  // Section 1: Parties
                  _buildSectionTitle('1. PARTIES & TENANCY DETAILS'),
                  _buildClause(
                    'This co-tenancy accord is entered into by and between $senderName and $receiverName for sharing accommodation at:',
                  ),
                  const SizedBox(height: 6),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: isDark ? Colors.black26 : Colors.white,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: borderColor),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Lodge Location: ${request.preferredLocation}', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                        const SizedBox(height: 4),
                        Text('Room Type: ${request.roomType} • Split Rent: ${PlazaCurrency.format(request.rentSplit)} each', style: const TextStyle(color: CampusColors.amber, fontWeight: FontWeight.bold, fontSize: 13)),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Section 2: Financials & Utilities
                  _buildSectionTitle('2. UTILITY BILLS & FINANCIAL SPLIT'),
                  _buildClause('• NEPA / PHCN pre-paid meter units shall be recharged on an equal (50/50) split between both co-tenants.'),
                  _buildClause('• Water pumping diesel/generator levy and compound waste management sanitation dues shall be contributed equally on due dates.'),
                  _buildClause('• Neither roommate shall make unauthorized major lodge alterations without mutual consent.'),
                  const SizedBox(height: 16),

                  // Section 3: Study & Quiet Hours
                  _buildSectionTitle('3. QUIET STUDY HOURS & SLEEP'),
                  _buildClause('• Designated Quiet Hours are observed daily from 10:00 PM until 6:00 AM.'),
                  _buildClause('• Both roommates commit to: ${request.habits.studyLabel} and ${request.habits.sleepLabel}.'),
                  const SizedBox(height: 16),

                  // Section 4: Visitation & Guests
                  _buildSectionTitle('4. VISITORS & OVERNIGHT GUESTS'),
                  _buildClause('• Visitation policy agreed: ${request.habits.visitorsLabel}.'),
                  _buildClause('• Overnight guests require prior heads-up and mutual agreement to preserve privacy and safety.'),
                  const SizedBox(height: 16),

                  // Section 5: Signatures
                  _buildSectionTitle('5. DIGITAL SIGNATURES & VERIFICATION'),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: isDark ? Colors.black26 : Colors.white,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: borderColor),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(senderName, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 13)),
                              const SizedBox(height: 4),
                              const Text('Co-Tenant A (Signed ✅)', style: TextStyle(color: CampusColors.emerald, fontSize: 11, fontWeight: FontWeight.bold)),
                              Text(dateStr, style: const TextStyle(fontSize: 10, color: Colors.grey)),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: isDark ? Colors.black26 : Colors.white,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: borderColor),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(receiverName, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 13)),
                              const SizedBox(height: 4),
                              const Text('Co-Tenant B (Signed ✅)', style: TextStyle(color: CampusColors.emerald, fontSize: 11, fontWeight: FontWeight.bold)),
                              Text(dateStr, style: const TextStyle(fontSize: 10, color: Colors.grey)),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: CampusSpacing.lg),

          // Bottom Action
          CampusButton(
            label: 'Share Official Accord on WhatsApp 📲',
            onTap: () => _shareAgreement(context),
          ),
        ],
      ),
    );
  }

  Widget _buildSectionTitle(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Text(
        text,
        style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 12, letterSpacing: 0.5),
      ),
    );
  }

  Widget _buildClause(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Text(
        text,
        style: const TextStyle(fontSize: 12, height: 1.4),
      ),
    );
  }
}
