import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:plaza/core/providers/campus_provider.dart';
import 'package:plaza/core/theme/app_colors.dart';
import 'package:plaza/core/theme/app_theme.dart';

class LegalTermsSheet extends ConsumerStatefulWidget {
  final int initialTab;

  const LegalTermsSheet({super.key, this.initialTab = 0});

  static Future<void> show(BuildContext context, {int initialTab = 0}) {
    HapticFeedback.lightImpact();
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => LegalTermsSheet(initialTab: initialTab),
    );
  }

  @override
  ConsumerState<LegalTermsSheet> createState() => _LegalTermsSheetState();
}

class _LegalTermsSheetState extends ConsumerState<LegalTermsSheet>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(
      length: 3,
      vsync: this,
      initialIndex: widget.initialTab,
    );
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final plaza = context.plaza;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final activeCampus = ref.watch(activeCampusProvider);

    return Container(
      height: MediaQuery.of(context).size.height * 0.88,
      decoration: BoxDecoration(
        color: plaza.bg,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.2),
            blurRadius: 24,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Column(
          children: [
            const SizedBox(height: 12),
            // Drag handle
            Center(
              child: Container(
                width: 44,
                height: 4,
                decoration: BoxDecoration(
                  color: isDark ? Colors.white24 : Colors.black12,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 16),

            // Header Lockup
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Row(
                children: [
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: plaza.accent.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: plaza.accent.withValues(alpha: 0.3),
                      ),
                    ),
                    child: Center(
                      child: Icon(
                        Icons.gavel_rounded,
                        color: plaza.accent,
                        size: 20,
                      ),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Legal & Trust Framework',
                          style: GoogleFonts.instrumentSerif(
                            fontSize: 22,
                            fontWeight: FontWeight.w600,
                            color: isDark ? Colors.white : AppColors.lightTextPrimary,
                          ),
                        ),
                        Text(
                          'BT-LINKS CYBER VENTURES • ${activeCampus.shortName}',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.6,
                            color: plaza.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close_rounded),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),

            // Tab bar
            Container(
              margin: const EdgeInsets.symmetric(horizontal: 20),
              decoration: BoxDecoration(
                color: plaza.surfaceColor,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: plaza.borderColor),
              ),
              child: TabBar(
                controller: _tabController,
                indicatorSize: TabBarIndicatorSize.tab,
                dividerColor: Colors.transparent,
                indicator: BoxDecoration(
                  color: plaza.accent,
                  borderRadius: BorderRadius.circular(12),
                ),
                labelColor: Colors.white,
                unselectedLabelColor: plaza.textSecondary,
                labelStyle: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.bold,
                ),
                tabs: const [
                  Tab(text: 'Terms of Service'),
                  Tab(text: 'Privacy Policy'),
                  Tab(text: 'Corporate Info'),
                ],
              ),
            ),
            const SizedBox(height: 10),

            // Tab Content
            Expanded(
              child: TabBarView(
                controller: _tabController,
                children: [
                  _buildTermsTab(plaza, isDark, activeCampus.shortName),
                  _buildPrivacyTab(plaza, isDark, activeCampus.shortName),
                  _buildCorporateTab(plaza, isDark, activeCampus.name),
                ],
              ),
            ),

            // Bottom Ack Button
            Padding(
              padding: const EdgeInsets.all(20),
              child: SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () {
                    HapticFeedback.lightImpact();
                    Navigator.pop(context);
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: plaza.accent,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 15),
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                  child: const Text(
                    'I Understand and Agree',
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTermsTab(PlazaThemeExtension plaza, bool isDark, String campusShort) {
    return ListView(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
      children: [
        _buildSectionTitle('1. Acceptance of Terms', plaza),
        _buildParagraph(
          'By accessing or using Plaza, you agree to be legally bound by these Terms of Service. '
          'Plaza is operated by BT-LINKS CYBER VENTURES (RC/BN: 8626419) as a campus marketplace '
          'and community platform for $campusShort and participating universities.',
          plaza,
        ),
        _buildSectionTitle('2. User Conduct & Verification', plaza),
        _buildParagraph(
          'Users must provide truthful identity information during registration and verification. '
          'Impersonation of students, university staff, or licensed property managers is strictly forbidden '
          'and will result in immediate termination of access and potential referral to campus security.',
          plaza,
        ),
        _buildSectionTitle('3. Accommodation & Lodges', plaza),
        _buildParagraph(
          'All accommodation listings must accurately represent the condition, amenities, and pricing of the lodge. '
          'Landlords and property managers are prohibited from requesting unverified non-refundable booking fees outside of '
          'official verification channels.',
          plaza,
        ),
        _buildSectionTitle('4. Marketplace Trades & Prohibited Items', plaza),
        _buildParagraph(
          'Users may only trade legal, genuine goods. Banned items include weapons, counterfeit academic certificates, '
          'substances, stolen property, and hazardous materials. We strongly recommend completing in-person trades at '
          'designated safe meetup zones.',
          plaza,
        ),
        _buildSectionTitle('5. Events & Ticket Sales', plaza),
        _buildParagraph(
          'Event organizers are responsible for adhering to safety guidelines and honoring digital tickets generated '
          'through the Plaza ticketing system. Ticket fraud is subject to legal investigation.',
          plaza,
        ),
        const SizedBox(height: 16),
      ],
    );
  }

  Widget _buildPrivacyTab(PlazaThemeExtension plaza, bool isDark, String campusShort) {
    return ListView(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
      children: [
        _buildSectionTitle('1. Information We Collect', plaza),
        _buildParagraph(
          'We collect student identification details, contact information, device identifiers, and location '
          'coordinates strictly required to deliver relevant campus services and ensure transaction integrity.',
          plaza,
        ),
        _buildSectionTitle('2. Document Security & Student Verification', plaza),
        _buildParagraph(
          'Student ID cards, NIN slips, and authorization documents submitted for identity verification are '
          'kept in private storage. Only you and Plaza administrators can open them, and they are never sold. '
          'Once a decision is made, you can ask us to delete them at compliance@plazapro.shop.',
          plaza,
        ),
        _buildSectionTitle('3. Contact Visibility', plaza),
        _buildParagraph(
          'Your phone number and direct messaging channels remain private until you choose to interact with a seller, '
          'landlord, or verified student peer.',
          plaza,
        ),
        _buildSectionTitle('4. Data Deletion Rights', plaza),
        _buildParagraph(
          'You may request deletion of your account and personal history at any time through the Settings menu or '
          'by contacting privacy@plazapro.shop.',
          plaza,
        ),
        const SizedBox(height: 16),
      ],
    );
  }

  Widget _buildCorporateTab(PlazaThemeExtension plaza, bool isDark, String campusName) {
    return ListView(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
      children: [
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: plaza.surfaceColor,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: plaza.borderColor),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(Icons.business_rounded, color: plaza.accent, size: 22),
                  const SizedBox(width: 10),
                  const Text(
                    'Corporate Identity',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              _buildCorporateRow('Operating Entity', 'BT-LINKS CYBER VENTURES', plaza),
              _buildCorporateRow('Corporate Status', 'Registered Business Name (CAC Nigeria)', plaza),
              _buildCorporateRow('Registration No (RC/BN)', '8626419', plaza),
              _buildCorporateRow('Tax ID Number (TIN)', '33363106-0001', plaza),
              _buildCorporateRow('Campus Operating Hub', campusName, plaza),
              _buildCorporateRow('Official Domain', 'https://plazapro.shop', plaza),
              _buildCorporateRow('Support Desk', 'customer@plazapro.shop', plaza),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: plaza.accent.withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: plaza.accent.withValues(alpha: 0.2)),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.verified_rounded, color: plaza.accent, size: 24),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  'Plaza operates strictly under Nigerian regulatory frameworks and complies with student data safety '
                  'and consumer protection guidelines.',
                  style: TextStyle(
                    fontSize: 12.5,
                    height: 1.45,
                    color: isDark ? Colors.white70 : const Color(0xFF1C1917),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
      ],
    );
  }

  Widget _buildSectionTitle(String title, PlazaThemeExtension plaza) {
    return Padding(
      padding: const EdgeInsets.only(top: 14, bottom: 6),
      child: Text(
        title,
        style: TextStyle(
          fontSize: 14.5,
          fontWeight: FontWeight.w800,
          color: plaza.accent,
        ),
      ),
    );
  }

  Widget _buildParagraph(String text, PlazaThemeExtension plaza) {
    return Text(
      text,
      style: TextStyle(
        fontSize: 13,
        height: 1.5,
        color: plaza.textSecondary,
      ),
    );
  }

  Widget _buildCorporateRow(String label, String value, PlazaThemeExtension plaza) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 130,
            child: Text(
              label,
              style: TextStyle(
                fontSize: 12,
                color: plaza.textSecondary,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
