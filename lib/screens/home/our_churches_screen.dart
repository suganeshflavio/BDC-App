import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/constants/app_colors.dart';
import '../../core/services/api_service.dart';
import '../../models/about_us.dart';
import '../../widgets/skeleton_loaders.dart';

class OurChurchesScreen extends StatefulWidget {
  final AboutUs? initialAboutUs;
  final ApiService? apiService;

  const OurChurchesScreen({
    super.key,
    this.initialAboutUs,
    this.apiService,
  });

  @override
  State<OurChurchesScreen> createState() => _OurChurchesScreenState();
}

class _OurChurchesScreenState extends State<OurChurchesScreen> {
  late final ApiService _apiService;
  AboutUs? _aboutUs;
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _apiService = widget.apiService ?? ApiService();
    _aboutUs = widget.initialAboutUs;
    if (_aboutUs == null) {
      _loadChurches();
    }
  }

  Future<void> _loadChurches({bool forceRefresh = false}) async {
    if (_aboutUs == null) {
      setState(() => _isLoading = true);
    }
    try {
      final info = await _apiService.fetchAboutUs(forceRefresh: forceRefresh);
      if (mounted && info != null) {
        setState(() {
          _aboutUs = info;
        });
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _callPhone(String phone) async {
    final cleaned = phone.replaceAll(RegExp(r'[^0-9+]'), '');
    if (cleaned.isEmpty) return;
    final uri = Uri.parse('tel:$cleaned');
    try {
      await launchUrl(uri);
    } catch (e) {
      debugPrint('Could not launch phone: $e');
    }
  }

  Future<void> _openMap(String mapUrl) async {
    final uri = Uri.tryParse(mapUrl.trim());
    if (uri == null) return;
    try {
      final launched = await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (!launched) {
        await launchUrl(uri, mode: LaunchMode.platformDefault);
      }
    } catch (e) {
      debugPrint('Could not open map URL: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final branches = _aboutUs?.branches ?? const <ChurchBranch>[];

    return Scaffold(
      backgroundColor: AppColors.scaffoldBackground,
      appBar: AppBar(
        backgroundColor: AppColors.primaryDark,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded, color: Colors.white),
          onPressed: () => Navigator.of(context).pop(),
        ),
        titleSpacing: 0,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Our Churches',
              style: GoogleFonts.poppins(
                fontSize: 18,
                fontWeight: FontWeight.w600,
                color: Colors.white,
              ),
            ),
            Text(
              'எங்கள் சபைகள் • ${branches.length} Branches',
              style: GoogleFonts.hindMadurai(
                fontSize: 12,
                fontWeight: FontWeight.w400,
                color: AppColors.amberGlow.withValues(alpha: 0.9),
              ),
            ),
          ],
        ),
      ),
      body: RefreshIndicator(
        color: AppColors.sunriseGold,
        onRefresh: () => _loadChurches(forceRefresh: true),
        child: _isLoading && _aboutUs == null
            ? const AboutUsSkeleton()
            : ListView(
                physics: const AlwaysScrollableScrollPhysics(
                  parent: BouncingScrollPhysics(),
                ),
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
                children: [
                  if (_aboutUs != null) _buildHeaderSummaryCard(_aboutUs!),
                  if (_aboutUs != null) const SizedBox(height: 16),
                  if (branches.isEmpty)
                    _buildEmptyState()
                  else
                    ...branches.map(_buildBranchDetailCard),
                ],
              ),
      ),
    );
  }

  Widget _buildHeaderSummaryCard(AboutUs info) {
    final churchName = info.churchName.isNotEmpty
        ? info.churchName
        : 'Bethesda Deliverance Church';
    final ministryName = info.ministryName.isNotEmpty
        ? info.ministryName
        : 'The Feet of Heavenly Father Ministries';

    return Container(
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
                child: const Icon(
                  Icons.church_rounded,
                  color: AppColors.amberGlow,
                  size: 24,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      churchName,
                      style: GoogleFonts.poppins(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      ministryName,
                      style: GoogleFonts.poppins(
                        fontSize: 11.5,
                        color: AppColors.amberGlow.withValues(alpha: 0.9),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (info.contactNumber.isNotEmpty) ...[
            const SizedBox(height: 14),
            InkWell(
              onTap: () => _callPhone(info.contactNumber),
              borderRadius: BorderRadius.circular(12),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: AppColors.sunriseGold.withValues(alpha: 0.35),
                  ),
                ),
                child: Text(
                  info.contactNumber,
                  style: GoogleFonts.poppins(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildBranchDetailCard(ChurchBranch branch) {
    final fullAddress = branch.fullAddress;
    final phone = branch.effectivePhone;
    final title = branch.title.isNotEmpty ? branch.title : 'Church Branch';
    final showLocationLine = branch.locationLine.isNotEmpty &&
        branch.locationLine.toLowerCase() != title.toLowerCase();

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.cardBackground,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: branch.isMain
              ? AppColors.sunriseGold.withValues(alpha: 0.7)
              : AppColors.cardBorder,
          width: branch.isMain ? 1.3 : 0.9,
        ),
        boxShadow: [
          BoxShadow(
            color: AppColors.primaryDark.withValues(alpha: 0.05),
            blurRadius: 10,
            offset: const Offset(0, 3),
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
                  color: AppColors.sunriseGold.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  Icons.church_outlined,
                  color: AppColors.primaryDark,
                  size: 22,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: GoogleFonts.hindMadurai(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: AppColors.primaryDark,
                      ),
                    ),
                    if (showLocationLine)
                      Text(
                        branch.locationLine,
                        style: GoogleFonts.poppins(
                          fontSize: 12,
                          color: AppColors.textSecondary,
                        ),
                      ),
                  ],
                ),
              ),
              if (branch.isMain)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.sunriseGold.withValues(alpha: 0.22),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: AppColors.sunriseGold.withValues(alpha: 0.6),
                    ),
                  ),
                  child: Text(
                    'Main Branch',
                    style: GoogleFonts.poppins(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      color: AppColors.primaryDark,
                    ),
                  ),
                ),
            ],
          ),
          if (fullAddress.isNotEmpty) ...[
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.scaffoldBackground,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.cardBorder),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Overview',
                    style: GoogleFonts.poppins(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textMuted,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    fullAddress,
                    style: GoogleFonts.poppins(
                      fontSize: 13,
                      color: AppColors.textPrimary,
                      height: 1.4,
                    ),
                  ),
                ],
              ),
            ),
          ],
          if (phone.isNotEmpty || branch.mapUrl.isNotEmpty) ...[
            const SizedBox(height: 14),
            Row(
              children: [
                if (phone.isNotEmpty)
                  Expanded(
                    child: ElevatedButton(
                      onPressed: () => _callPhone(phone),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primaryDark,
                        foregroundColor: AppColors.amberGlow,
                        elevation: 0,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: Text(
                        phone,
                        style: GoogleFonts.poppins(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                if (phone.isNotEmpty && branch.mapUrl.isNotEmpty)
                  const SizedBox(width: 10),
                if (branch.mapUrl.isNotEmpty)
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => _openMap(branch.mapUrl),
                      icon: const Icon(Icons.map_outlined, size: 16),
                      label: Text(
                        'View Map',
                        style: GoogleFonts.poppins(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.primaryDark,
                        side: BorderSide(
                          color: AppColors.sunriseGold.withValues(alpha: 0.8),
                        ),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildEmptyState() {
    return Container(
      padding: const EdgeInsets.all(28),
      decoration: BoxDecoration(
        color: AppColors.cardBackground,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.cardBorder),
      ),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.sunriseGold.withValues(alpha: 0.14),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.church_outlined,
              size: 40,
              color: AppColors.primaryDark,
            ),
          ),
          const SizedBox(height: 14),
          Text(
            'சபை கிளைகள் விவரம் இல்லை',
            style: GoogleFonts.hindMadurai(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: AppColors.primaryDark,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Pull down to refresh church branch details.',
            style: GoogleFonts.poppins(
              fontSize: 12,
              color: AppColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}
