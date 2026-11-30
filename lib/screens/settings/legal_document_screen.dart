import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/constants/app_colors.dart';

enum LegalDocumentType {
  privacyPolicy,
  termsAndConditions,
}

class _LegalSection {
  final String number;
  final String title;
  final List<String> paragraphs;
  final List<String> bullets;

  const _LegalSection({
    required this.number,
    required this.title,
    this.paragraphs = const [],
    this.bullets = const [],
  });
}

class LegalDocumentScreen extends StatelessWidget {
  final LegalDocumentType documentType;

  const LegalDocumentScreen({
    super.key,
    required this.documentType,
  });

  const LegalDocumentScreen.privacyPolicy({super.key})
      : documentType = LegalDocumentType.privacyPolicy;

  const LegalDocumentScreen.termsAndConditions({super.key})
      : documentType = LegalDocumentType.termsAndConditions;

  bool get _isPrivacy => documentType == LegalDocumentType.privacyPolicy;

  Future<void> _callHelpline() async {
    final uri = Uri.parse('tel:9443694891');
    try {
      await launchUrl(uri);
    } catch (e) {
      debugPrint('Could not launch helpline: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final title = _isPrivacy ? 'Privacy Policy' : 'Terms & Conditions';
    final subtitle = _isPrivacy
        ? 'தனியுரிமைக் கொள்கை • BDC Family'
        : 'விதிமுறைகள் மற்றும் நிபந்தனைகள் • BDC Family';
    final intro = _isPrivacy
        ? 'Bethesda Deliverance Church ("we", "our", or "us") respects your privacy and is committed to protecting the personal details you share through the BDC Family mobile application.'
        : 'Welcome to BDC Family, the official mobile application of Bethesda Deliverance Church (The Feet of Heavenly Father Ministries). By downloading or using this app, you agree to these Terms & Conditions.';
    final sections = _isPrivacy ? _privacySections : _termsSections;

    return Scaffold(
      backgroundColor: AppColors.scaffoldBackground,
      appBar: AppBar(
        backgroundColor: AppColors.primaryDark,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded, color: Colors.white),
          tooltip: 'Back',
          onPressed: () => Navigator.of(context).pop(),
        ),
        titleSpacing: 0,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: GoogleFonts.poppins(
                fontSize: 18,
                fontWeight: FontWeight.w600,
                color: Colors.white,
              ),
            ),
            Text(
              subtitle,
              style: GoogleFonts.hindMadurai(
                fontSize: 12,
                fontWeight: FontWeight.w400,
                color: AppColors.amberGlow.withValues(alpha: 0.9),
              ),
            ),
          ],
        ),
      ),
      body: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildHeaderCard(title: title, intro: intro),
            const SizedBox(height: 16),
            ...sections.map(_buildSectionCard),
            const SizedBox(height: 8),
            _buildContactCard(),
          ],
        ),
      ),
    );
  }

  Widget _buildHeaderCard({required String title, required String intro}) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [AppColors.primaryDark, AppColors.celestialBlue],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: AppColors.primaryDark.withValues(alpha: 0.16),
            blurRadius: 12,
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
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppColors.sunriseGold.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: AppColors.sunriseGold.withValues(alpha: 0.45),
                  ),
                ),
                child: Icon(
                  _isPrivacy
                      ? Icons.privacy_tip_outlined
                      : Icons.description_outlined,
                  color: AppColors.amberGlow,
                  size: 22,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Bethesda Deliverance Church',
                      style: GoogleFonts.poppins(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                      ),
                    ),
                    Text(
                      'Last Updated: November 30, 2026',
                      style: GoogleFonts.poppins(
                        fontSize: 11,
                        color: AppColors.amberGlow.withValues(alpha: 0.9),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            intro,
            style: GoogleFonts.poppins(
              fontSize: 12.5,
              color: Colors.white.withValues(alpha: 0.92),
              height: 1.55,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSectionCard(_LegalSection section) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.cardBackground,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.cardBorder, width: 0.9),
        boxShadow: [
          BoxShadow(
            color: AppColors.primaryDark.withValues(alpha: 0.04),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                decoration: BoxDecoration(
                  color: AppColors.sunriseGold.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  section.number,
                  style: GoogleFonts.poppins(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: AppColors.primaryDark,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  section.title,
                  style: GoogleFonts.poppins(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.primaryDark,
                  ),
                ),
              ),
            ],
          ),
          if (section.paragraphs.isNotEmpty) ...[
            const SizedBox(height: 10),
            ...section.paragraphs.map(
              (text) => Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Text(
                  text,
                  style: GoogleFonts.poppins(
                    fontSize: 12.5,
                    color: AppColors.textPrimary,
                    height: 1.55,
                  ),
                ),
              ),
            ),
          ],
          if (section.bullets.isNotEmpty) ...[
            const SizedBox(height: 4),
            ...section.bullets.map(
              (item) => Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Container(
                        width: 5,
                        height: 5,
                        decoration: const BoxDecoration(
                          color: AppColors.sunriseAmber,
                          shape: BoxShape.circle,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        item,
                        style: GoogleFonts.poppins(
                          fontSize: 12.5,
                          color: AppColors.textSecondary,
                          height: 1.5,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildContactCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.cardSubtle,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: AppColors.sunriseGold.withValues(alpha: 0.45),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Contact Bethesda Deliverance Church',
            style: GoogleFonts.poppins(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: AppColors.primaryDark,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'For questions regarding this policy, prayer request data removal, or app usage, please contact our ministry office:',
            style: GoogleFonts.poppins(
              fontSize: 12,
              color: AppColors.textSecondary,
              height: 1.5,
            ),
          ),
          const SizedBox(height: 12),
          ElevatedButton.icon(
            onPressed: _callHelpline,
            icon: const Icon(Icons.phone_in_talk_rounded, size: 17),
            label: Text(
              'Call Helpline: 94436-94891',
              style: GoogleFonts.poppins(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
              ),
            ),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primaryDark,
              foregroundColor: AppColors.amberGlow,
              elevation: 0,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          ),
        ],
      ),
    );
  }

  static const List<_LegalSection> _privacySections = [
    _LegalSection(
      number: '01',
      title: 'Information We Collect',
      paragraphs: [
        'BDC Family is designed to be used without creating a traditional password account. We collect only the minimum information required to provide worship songs, church updates, prayer support, and feedback features:',
      ],
      bullets: [
        'Device Identifier & Session Token: A randomly generated app-level device ID stored locally on your device to authenticate API calls and keep your favorites, prayer requests, and feedback associated with your device.',
        'Prayer Request Details: When you voluntarily submit a prayer request, we collect your name, mobile number, location (city/town), prayer description, and an optional voice note link if provided.',
        'Feedback Responses: When you submit convention or worship feedback, we collect your name and written responses.',
        'Local Preferences: Your favorite song selections, lyrics font size preference, read notification status, and saved profile fields are stored locally on your device for quick access.',
      ],
    ),
    _LegalSection(
      number: '02',
      title: 'How We Use Your Information',
      paragraphs: [
        'Information collected through BDC Family is used strictly for church ministry and app functionality:',
      ],
      bullets: [
        'Delivering Tamil and Thanglish worship lyrics, announcements, church branch details, and sermon notifications.',
        'Allowing our pastors and prayer team to pray over and follow up on your submitted prayer requests.',
        'Reviewing congregation feedback to improve church services and conventions.',
        'Syncing your favorite songs and notification read status seamlessly across sessions.',
      ],
    ),
    _LegalSection(
      number: '03',
      title: 'Data Sharing & Third-Party Services',
      paragraphs: [
        'We do not sell, rent, or trade your personal information to advertisers or third parties, and the app contains no third-party advertising trackers.',
      ],
      bullets: [
        'Ministry Access: Prayer requests and feedback are visible only to authorized Bethesda Deliverance Church pastors and administrators.',
        'External Links: Tapping sermon videos (YouTube), church map links, or phone call buttons opens external apps or websites governed by their respective privacy policies.',
      ],
    ),
    _LegalSection(
      number: '04',
      title: 'Permissions & Data Security',
      paragraphs: [
        'The app requests only network access permissions (Internet and Network State) needed to load songs, announcements, and church updates or submit your requests.',
      ],
      bullets: [
        'All API communication uses token-based authentication over encrypted HTTPS connections.',
        'We do not collect background GPS location, contacts, camera, or payment card data.',
      ],
    ),
    _LegalSection(
      number: '05',
      title: 'Your Choices & Data Deletion',
      paragraphs: [
        'You remain in control of the information you share:',
      ],
      bullets: [
        'Pending prayer requests can be deleted directly from the Prayer tab inside the app.',
        'Local preferences and saved profile details can be cleared anytime via your device app storage settings or by uninstalling the app.',
        'You may contact our helpline at 94436-94891 to request removal of previously submitted records.',
      ],
    ),
    _LegalSection(
      number: '06',
      title: 'Policy Updates',
      paragraphs: [
        'We may update this Privacy Policy periodically as new church features are introduced. Any changes will be reflected in this section with an updated effective date.',
      ],
    ),
  ];

  static const List<_LegalSection> _termsSections = [
    _LegalSection(
      number: '01',
      title: 'Acceptance of Terms',
      paragraphs: [
        'By accessing or using the BDC Family mobile application, you agree to comply with these Terms & Conditions and all applicable laws. If you do not agree with any part of these terms, please discontinue use of the app.',
      ],
    ),
    _LegalSection(
      number: '02',
      title: 'Permitted Use & Community Conduct',
      paragraphs: [
        'BDC Family is provided by Bethesda Deliverance Church (The Feet of Heavenly Father Ministries) for spiritual fellowship, worship, and church communication. You agree to:',
      ],
      bullets: [
        'Use the songbook ("பரமனின் கீதங்கள்"), prayer request system, and church resources respectfully and for lawful, non-commercial personal or congregation worship purposes.',
        'Provide accurate details when submitting prayer requests or feedback, and refrain from posting offensive, abusive, spam, or misleading content.',
        'Not attempt to disrupt, reverse-engineer, overload, or gain unauthorized access to the app servers or APIs.',
      ],
    ),
    _LegalSection(
      number: '03',
      title: 'Content & Intellectual Property',
      paragraphs: [
        'All app branding, logos, visual designs, ministry descriptions, and church announcements are the property of Bethesda Deliverance Church and The Feet of Heavenly Father Ministries.',
        'Song lyrics may be viewed and copied using the in-app copy feature for worship, fellowship, and personal devotion. Commercial redistribution or resale of app content is not permitted without written permission.',
      ],
    ),
    _LegalSection(
      number: '04',
      title: 'Prayer Requests & Ministry Disclaimer',
      paragraphs: [
        'Prayer requests submitted through BDC Family are shared with our church prayer team for spiritual intercession and pastoral support.',
        'App content, prayer ministry, and church helplines are provided for spiritual encouragement only and do not constitute medical, legal, financial, or emergency crisis services. In an emergency, please contact local emergency authorities immediately.',
      ],
    ),
    _LegalSection(
      number: '05',
      title: 'External Links & Service Availability',
      paragraphs: [
        'BDC Family may contain links to external services such as YouTube sermon videos, map directions, or phone dialing actions. We are not responsible for the content, availability, or practices of external platforms.',
        'We strive to keep song lyrics and church information accurate and accessible, though the service is provided on an "as is" and "as available" basis and may undergo maintenance or updates.',
      ],
    ),
    _LegalSection(
      number: '06',
      title: 'Changes to Terms',
      paragraphs: [
        'Bethesda Deliverance Church reserves the right to revise these Terms & Conditions at any time. Continued use of the app after updates constitutes acceptance of the revised terms.',
      ],
    ),
  ];
}
