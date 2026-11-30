import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/constants/app_colors.dart';
import '../../core/services/api_service.dart';
import '../../core/services/storage_service.dart';
import '../../models/about_us.dart';
import '../../models/announcement.dart';
import '../../providers/song_provider.dart';
import '../../providers/favorite_provider.dart';
import '../../providers/settings_provider.dart';
import '../prayer_request/prayer_requests_screen.dart';
import '../settings/settings_screen.dart';
import 'all_songs_screen.dart';
import 'our_churches_screen.dart';
import '../../widgets/skeleton_loaders.dart';

class AnnouncementBannerSlide {
  final Announcement announcement;
  final String? imageUrl;
  final int imageIndex;
  final int totalImagesForAnnouncement;

  AnnouncementBannerSlide({
    required this.announcement,
    this.imageUrl,
    this.imageIndex = 0,
    this.totalImagesForAnnouncement = 1,
  });
}

class HomeScreen extends StatefulWidget {
  final SongProvider songProvider;
  final FavoriteProvider favoriteProvider;
  final SettingsProvider settingsProvider;
  final VoidCallback? onNavigateToSongs;
  final VoidCallback? onNavigateToPrayer;
  final ApiService? apiService;

  const HomeScreen({
    super.key,
    required this.songProvider,
    required this.favoriteProvider,
    required this.settingsProvider,
    this.onNavigateToSongs,
    this.onNavigateToPrayer,
    this.apiService,
  });

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  late final PageController _bannerController;
  late final ApiService _apiService;
  AboutUs? _aboutUs;
  bool _isLoadingAboutUs = true;
  List<AnnouncementBannerSlide> _bannerSlides = [];
  bool _isLoadingAnnouncements = true;
  int _currentBannerIndex = 0;
  Timer? _bannerTimer;

  @override
  void initState() {
    super.initState();
    _apiService = widget.apiService ?? ApiService();
    _bannerController = PageController();
    _loadAboutUs();
    _loadAnnouncements();
  }

  Future<void> _loadAboutUs({bool forceRefresh = false}) async {
    if (_aboutUs == null) {
      setState(() => _isLoadingAboutUs = true);
    }
    try {
      final info = await _apiService.fetchAboutUs(forceRefresh: forceRefresh);
      if (mounted) {
        setState(() {
          if (info != null) {
            _aboutUs = info;
          }
          _isLoadingAboutUs = false;
        });
      }
    } catch (e) {
      debugPrint('HomeScreen._loadAboutUs error: $e');
      if (mounted) {
        setState(() => _isLoadingAboutUs = false);
      }
    }
  }

  Future<void> _loadAnnouncements({bool forceRefresh = false}) async {
    try {
      final list = await _apiService.fetchAnnouncements();
      if (!mounted) return;

      final List<AnnouncementBannerSlide> slides = [];
      for (final a in list) {
        if (a.bannerImages.isNotEmpty) {
          for (int i = 0; i < a.bannerImages.length; i++) {
            slides.add(AnnouncementBannerSlide(
              announcement: a,
              imageUrl: a.bannerImages[i],
              imageIndex: i,
              totalImagesForAnnouncement: a.bannerImages.length,
            ));
          }
        } else {
          slides.add(AnnouncementBannerSlide(
            announcement: a,
            imageUrl: null,
          ));
        }
      }

      setState(() {
        _bannerSlides = slides;
        _isLoadingAnnouncements = false;
        if (_currentBannerIndex >= slides.length) {
          _currentBannerIndex = 0;
        }
      });
      _startBannerAutoScroll();
    } catch (e) {
      debugPrint('HomeScreen._loadAnnouncements error: $e');
      if (mounted) {
        setState(() => _isLoadingAnnouncements = false);
      }
    }
  }

  void _startBannerAutoScroll() {
    _bannerTimer?.cancel();
    if (_bannerSlides.length <= 1) return;
    _bannerTimer = Timer.periodic(const Duration(seconds: 4), (timer) {
      if (!mounted || !_bannerController.hasClients || _bannerSlides.isEmpty) {
        return;
      }
      final nextPage = (_currentBannerIndex + 1) % _bannerSlides.length;
      _bannerController.animateToPage(
        nextPage,
        duration: const Duration(milliseconds: 600),
        curve: Curves.easeInOutCubic,
      );
    });
  }

  String _resolveImageUrl(String url) {
    if (url.startsWith('http://') || url.startsWith('https://')) {
      return url;
    }
    final uri = Uri.tryParse(_apiService.baseUrl);
    if (uri != null && uri.hasScheme && uri.hasAuthority) {
      final origin = '${uri.scheme}://${uri.authority}';
      return origin + (url.startsWith('/') ? url : '/$url');
    }
    return url;
  }

  @override
  void dispose() {
    _bannerTimer?.cancel();
    _bannerController.dispose();
    super.dispose();
  }

  void _openSongs() {
    if (widget.onNavigateToSongs != null) {
      widget.onNavigateToSongs!();
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => AllSongsScreen(
          songProvider: widget.songProvider,
          favoriteProvider: widget.favoriteProvider,
          settingsProvider: widget.settingsProvider,
        ),
      ),
    );
  }

  void _openPrayerRequests() {
    if (widget.onNavigateToPrayer != null) {
      widget.onNavigateToPrayer!();
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => const PrayerRequestsScreen(),
      ),
    );
  }

  void _openAllChurches() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => OurChurchesScreen(
          initialAboutUs: _aboutUs,
          apiService: _apiService,
        ),
      ),
    );
  }

  Future<void> _callPhone(String phone) async {
    final cleaned = phone.replaceAll(RegExp(r'[^0-9+]'), '');
    if (cleaned.isEmpty) return;
    final uri = Uri.parse('tel:$cleaned');
    try {
      await launchUrl(uri);
    } catch (e) {
      debugPrint('Could not call: $e');
    }
  }

  Future<void> _openMapUrl(String mapUrl) async {
    final uri = Uri.tryParse(mapUrl.trim());
    if (uri == null) return;
    try {
      final launched = await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (!launched) {
        await launchUrl(uri, mode: LaunchMode.platformDefault);
      }
    } catch (e) {
      debugPrint('Could not open map url: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.scaffoldBackground,
      appBar: AppBar(
        backgroundColor: AppColors.primaryDark,
        elevation: 0,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'BDC Family',
              style: GoogleFonts.hindMadurai(
                fontSize: 20,
                fontWeight: FontWeight.w700,
                color: Colors.white,
                letterSpacing: 0.3,
              ),
            ),
            Text(
              'To Bring Healing',
              style: GoogleFonts.hindMadurai(
                fontSize: 12,
                fontWeight: FontWeight.w400,
                color: AppColors.amberGlow.withValues(alpha: 0.9),
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.settings_outlined, color: Colors.white),
            tooltip: 'Settings & Preferences',
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => SettingsScreen(
                    settingsProvider: widget.settingsProvider,
                  ),
                ),
              );
            },
          ),
          const SizedBox(width: 6),
        ],
      ),
      body: RefreshIndicator(
        color: AppColors.sunriseGold,
        onRefresh: () => Future.wait([
          _loadAboutUs(forceRefresh: true),
          _loadAnnouncements(forceRefresh: true),
        ]),
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(
            parent: BouncingScrollPhysics(),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // 1. SIMPLE WELCOME TEXT HEADER
              _buildWelcomeText(),

              const SizedBox(height: 10),

              // 2. HORIZONTAL BANNER IMAGE SCROLL CAROUSEL
              _buildBannerCarousel(),

              const SizedBox(height: 20),

              // 3. OUR CHURCHES SECTION (FROM ABOUT US API BRANCHES)
              _buildOurChurchesSection(),

              const SizedBox(height: 18),

              // 4. TWO STATIC BANNERS: SONGS & PRAYER REQUEST
              _buildQuickActionBanners(),

              const SizedBox(height: 28),
            ],
          ),
        ),
      ),
    );
  }

  /// 1. Simple Welcome Text Header
  Widget _buildWelcomeText() {
    final userName = StorageService.getUserName();
    final hasName = userName != null && userName.trim().isNotEmpty;

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            hasName ? 'Welcome, ${userName.trim()}' : 'Welcome to BDC Family',
            style: GoogleFonts.poppins(
              fontSize: 20,
              fontWeight: FontWeight.w700,
              color: AppColors.primaryDark,
              letterSpacing: -0.3,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            _aboutUs?.ministryName.isNotEmpty == true
                ? _aboutUs!.ministryName
                : 'The Feet of Heavenly Father Ministries',
            style: GoogleFonts.hindMadurai(
              fontSize: 13,
              fontWeight: FontWeight.w500,
              color: AppColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }

  /// 2. Horizontal Banner Image Scroll Option (Dynamic Announcements Carousel)
  Widget _buildBannerCarousel() {
    if (_isLoadingAnnouncements) {
      return const BannerCarouselSkeleton();
    }

    if (_bannerSlides.isEmpty) {
      return const SizedBox.shrink();
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 4),
        LayoutBuilder(
          builder: (context, constraints) {
            final bannerHeight = constraints.maxWidth * 9 / 16;
            return SizedBox(
              height: bannerHeight,
              child: PageView.builder(
                controller: _bannerController,
                onPageChanged: (index) {
                  setState(() => _currentBannerIndex = index);
                },
                itemCount: _bannerSlides.length,
                itemBuilder: (context, index) {
                  final slide = _bannerSlides[index];

                  return GestureDetector(
                    onTap: () =>
                        _showAnnouncementDetail(slide.announcement, slide.imageUrl),
                    child: Container(
                      margin: const EdgeInsets.symmetric(horizontal: 16),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: AppColors.cardBorder),
                        boxShadow: [
                          BoxShadow(
                            color: AppColors.primaryDark.withValues(alpha: 0.08),
                            blurRadius: 10,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(18),
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            _buildBannerImage(slide.imageUrl, slide.announcement),
                            Positioned(
                              left: 0,
                              right: 0,
                              bottom: 0,
                              child: Container(
                                height: 36,
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(
                                    begin: Alignment.bottomCenter,
                                    end: Alignment.topCenter,
                                    colors: [
                                      Colors.black.withValues(alpha: 0.35),
                                      Colors.transparent,
                                    ],
                                  ),
                                ),
                              ),
                            ),
                            if (slide.totalImagesForAnnouncement > 1)
                              Positioned(
                                top: 10,
                                right: 12,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 3,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Colors.black.withValues(alpha: 0.65),
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Text(
                                    '${slide.imageIndex + 1}/${slide.totalImagesForAnnouncement}',
                                    style: GoogleFonts.poppins(
                                      fontSize: 10,
                                      fontWeight: FontWeight.w600,
                                      color: Colors.white,
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
            );
          },
        ),
        if (_bannerSlides.length > 1) ...[
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: List.generate(_bannerSlides.length, (index) {
              final isSelected = _currentBannerIndex == index;
              return AnimatedContainer(
                duration: const Duration(milliseconds: 300),
                margin: const EdgeInsets.symmetric(horizontal: 3),
                width: isSelected ? 20 : 6,
                height: 6,
                decoration: BoxDecoration(
                  color: isSelected
                      ? AppColors.sunriseGold
                      : AppColors.primaryLight.withValues(alpha: 0.25),
                  borderRadius: BorderRadius.circular(3),
                ),
              );
            }),
          ),
        ],
      ],
    );
  }

  Widget _buildBannerImage(String? imageUrl, Announcement announcement) {
    if (imageUrl == null || imageUrl.trim().isEmpty) {
      return _buildFallbackBannerCard(announcement);
    }

    final trimmed = imageUrl.trim();

    if (trimmed.startsWith('data:image/') && trimmed.contains('base64,')) {
      try {
        final base64String = trimmed.split('base64,').last.trim();
        final bytes = base64Decode(base64String);
        return Image.memory(
          bytes,
          fit: BoxFit.cover,
          errorBuilder: (_, _, _) => _buildFallbackBannerCard(announcement),
        );
      } catch (e) {
        debugPrint('Base64 banner image decode error: $e');
        return _buildFallbackBannerCard(announcement);
      }
    }

    return Image.network(
      _resolveImageUrl(trimmed),
      fit: BoxFit.cover,
      loadingBuilder: (context, child, progress) {
        if (progress == null) return child;
        return const BannerImageSkeleton();
      },
      errorBuilder: (context, error, stackTrace) {
        debugPrint('Network banner image load error: $error');
        return _buildFallbackBannerCard(announcement);
      },
    );
  }

  Widget _buildDetailImage(String? imageUrl) {
    if (imageUrl == null || imageUrl.trim().isEmpty) {
      return const SizedBox.shrink();
    }
    final trimmed = imageUrl.trim();
    if (trimmed.startsWith('data:image/') && trimmed.contains('base64,')) {
      try {
        final base64String = trimmed.split('base64,').last.trim();
        final bytes = base64Decode(base64String);
        return Image.memory(
          bytes,
          fit: BoxFit.cover,
          errorBuilder: (_, _, _) => const SizedBox.shrink(),
        );
      } catch (_) {
        return const SizedBox.shrink();
      }
    }
    return Image.network(
      _resolveImageUrl(trimmed),
      fit: BoxFit.cover,
      loadingBuilder: (context, child, progress) {
        if (progress == null) return child;
        return const BannerImageSkeleton();
      },
      errorBuilder: (_, _, _) => const SizedBox.shrink(),
    );
  }

  Widget _buildFallbackBannerCard(Announcement announcement) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [
            AppColors.primaryDark,
            AppColors.celestialBlue,
            AppColors.primaryLight,
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Row(
        children: [
          const Spacer(),
          Container(
            width: 50,
            height: 50,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.15),
              shape: BoxShape.circle,
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.3),
              ),
            ),
            child: const Icon(
              Icons.campaign_rounded,
              color: AppColors.sunriseGold,
              size: 26,
            ),
          ),
        ],
      ),
    );
  }

  void _showAnnouncementDetail(Announcement announcement, String? imageUrl) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.grey.shade300,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              if (imageUrl != null && imageUrl.isNotEmpty) ...[
                ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: AspectRatio(
                    aspectRatio: 16 / 9,
                    child: _buildDetailImage(imageUrl),
                  ),
                ),
                const SizedBox(height: 16),
              ],
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () => Navigator.of(ctx).pop(),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primaryDark,
                    foregroundColor: AppColors.sunriseGold,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  child: const Text('Close'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// 3. Our Churches Section (populated from /about_us branches)
  Widget _buildOurChurchesSection() {
    if (_isLoadingAboutUs && _aboutUs == null) {
      return const OurChurchesSkeleton();
    }

    final branches = _aboutUs?.branches ?? const <ChurchBranch>[];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: AppColors.sunriseGold.withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Icons.church_rounded,
                  color: AppColors.sunriseAmber,
                  size: 18,
                ),
              ),
              const SizedBox(width: 8),
              Text(
                'Our Churches',
                style: GoogleFonts.poppins(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: AppColors.primaryDark,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Container(
                  height: 1.5,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        AppColors.sunriseGold.withValues(alpha: 0.75),
                        AppColors.sunriseGold.withValues(alpha: 0.0),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              InkWell(
                onTap: _openAllChurches,
                borderRadius: BorderRadius.circular(10),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'View All',
                        style: GoogleFonts.poppins(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: AppColors.primaryDark,
                        ),
                      ),
                      const SizedBox(width: 2),
                      const Icon(
                        Icons.chevron_right_rounded,
                        size: 18,
                        color: AppColors.primaryDark,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        if (branches.isEmpty)
          _buildSingleChurchFallbackCard()
        else if (branches.length <= 2)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: List.generate(branches.length, (index) {
                return Expanded(
                  child: Padding(
                    padding: EdgeInsets.only(
                      right: index < branches.length - 1 ? 10 : 0,
                    ),
                    child: _buildChurchBranchCard(branches[index]),
                  ),
                );
              }),
            ),
          )
        else
          LayoutBuilder(
            builder: (context, constraints) {
              final availableWidth = constraints.maxWidth - 32;
              final cardWidth = ((availableWidth - 20) / 3).clamp(112.0, 148.0);
              return SizedBox(
                height: 136,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  physics: const BouncingScrollPhysics(),
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  itemCount: branches.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 10),
                  itemBuilder: (context, index) => SizedBox(
                    width: cardWidth,
                    child: _buildChurchBranchCard(branches[index]),
                  ),
                ),
              );
            },
          ),
      ],
    );
  }

  Widget _buildSingleChurchFallbackCard() {
    final churchName = _aboutUs?.churchName.isNotEmpty == true
        ? _aboutUs!.churchName
        : 'Bethesda Deliverance Church';
    final contact = _aboutUs?.contactNumber ?? '';

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: _buildChurchCardContainer(
        isMain: true,
        onTap: _openAllChurches,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 20),
          child: Row(
            children: [
              const Icon(
                Icons.church_outlined,
                color: AppColors.primaryDark,
                size: 32,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      churchName,
                      style: GoogleFonts.hindMadurai(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: AppColors.primaryDark,
                      ),
                    ),
                    if (contact.isNotEmpty)
                      Text(
                        contact,
                        style: GoogleFonts.poppins(
                          fontSize: 12,
                          color: AppColors.textSecondary,
                        ),
                      ),
                  ],
                ),
              ),
              const Icon(
                Icons.chevron_right_rounded,
                color: AppColors.primaryDark,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildChurchBranchCard(ChurchBranch branch) {
    final title = branch.title.isNotEmpty ? branch.title : 'Church';
    final city = branch.city;
    final showCity =
        city.isNotEmpty && city.toLowerCase() != title.toLowerCase();

    return SizedBox(
      height: 136,
      child: _buildChurchCardContainer(
        isMain: branch.isMain,
        onTap: () => _showBranchDetailsSheet(branch),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(10, 20, 10, 20),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.church_outlined,
                color: AppColors.primaryDark,
                size: 28,
              ),
              const SizedBox(height: 6),
              Text(
                title,
                textAlign: TextAlign.center,
                style: GoogleFonts.hindMadurai(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                  color: AppColors.primaryDark,
                  height: 1.15,
                ),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              if (showCity) ...[
                const SizedBox(height: 3),
                Text(
                  city,
                  textAlign: TextAlign.center,
                  style: GoogleFonts.poppins(
                    fontSize: 10,
                    fontWeight: FontWeight.w500,
                    color: AppColors.textSecondary,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildChurchCardContainer({
    required bool isMain,
    required VoidCallback onTap,
    required Widget child,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.cardBackground,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isMain
              ? AppColors.sunriseGold.withValues(alpha: 0.65)
              : AppColors.cardBorder,
          width: isMain ? 1.2 : 0.9,
        ),
        boxShadow: [
          BoxShadow(
            color: AppColors.primaryDark.withValues(alpha: 0.06),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(15),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onTap,
            splashColor: AppColors.sunriseGold.withValues(alpha: 0.16),
            highlightColor: AppColors.sunriseGold.withValues(alpha: 0.08),
            child: Stack(
              children: [
                // Subtle top ivory tint
                Positioned.fill(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          AppColors.cardSubtle,
                          AppColors.cardBackground,
                        ],
                      ),
                    ),
                  ),
                ),

                // Subtle church silhouette watermark in top-right
                Positioned(
                  top: 4,
                  right: 6,
                  child: Icon(
                    Icons.church_rounded,
                    size: 46,
                    color: AppColors.primaryDark.withValues(alpha: 0.045),
                  ),
                ),

                // Decorative bottom wave in app palette colors
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  height: 18,
                  child: CustomPaint(
                    painter: _ChurchCardWavePainter(),
                  ),
                ),

                // Optional Main branch indicator dot/pill
                if (isMain)
                  Positioned(
                    top: 6,
                    left: 8,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.sunriseGold.withValues(alpha: 0.24),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        'Main',
                        style: GoogleFonts.poppins(
                          fontSize: 8.5,
                          fontWeight: FontWeight.w700,
                          color: AppColors.primaryDark,
                        ),
                      ),
                    ),
                  ),

                // Main foreground content
                Center(child: child),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _showBranchDetailsSheet(ChurchBranch branch) {
    final fullAddress = branch.fullAddress;
    final phone = branch.effectivePhone;

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) => Container(
        decoration: const BoxDecoration(
          color: AppColors.cardBackground,
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.cardBorder,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppColors.sunriseGold.withValues(alpha: 0.18),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: const Icon(
                    Icons.church_rounded,
                    color: AppColors.primaryDark,
                    size: 24,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        branch.title.isNotEmpty
                            ? branch.title
                            : 'Church Branch',
                        style: GoogleFonts.hindMadurai(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                          color: AppColors.primaryDark,
                        ),
                      ),
                      if (branch.locationLine.isNotEmpty)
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
                    ),
                    child: Text(
                      'Main',
                      style: GoogleFonts.poppins(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: AppColors.primaryDark,
                      ),
                    ),
                  ),
              ],
            ),
            if (fullAddress.isNotEmpty) ...[
              const SizedBox(height: 16),
              _buildBranchInfoRow(
                icon: Icons.location_on_outlined,
                label: 'Address',
                value: fullAddress,
              ),
            ],
            if (phone.isNotEmpty) ...[
              const SizedBox(height: 12),
              _buildBranchInfoRow(
                icon: Icons.phone_outlined,
                label: 'Contact Number',
                value: phone,
              ),
            ],
            const SizedBox(height: 20),
            Row(
              children: [
                if (phone.isNotEmpty)
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: () {
                        Navigator.of(ctx).pop();
                        _callPhone(phone);
                      },
                      icon: const Icon(Icons.phone_in_talk_rounded, size: 18),
                      label: Text(
                        'Call Church',
                        style: GoogleFonts.poppins(
                          fontWeight: FontWeight.w600,
                          fontSize: 13,
                        ),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primaryDark,
                        foregroundColor: AppColors.amberGlow,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                    ),
                  ),
                if (phone.isNotEmpty && branch.mapUrl.isNotEmpty)
                  const SizedBox(width: 10),
                if (branch.mapUrl.isNotEmpty)
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () {
                        Navigator.of(ctx).pop();
                        _openMapUrl(branch.mapUrl);
                      },
                      icon: const Icon(Icons.map_outlined, size: 18),
                      label: Text(
                        'Open Map',
                        style: GoogleFonts.poppins(
                          fontWeight: FontWeight.w600,
                          fontSize: 13,
                        ),
                      ),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.primaryDark,
                        side: const BorderSide(color: AppColors.sunriseGold),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                    ),
                  ),
                if (phone.isEmpty && branch.mapUrl.isEmpty)
                  Expanded(
                    child: ElevatedButton(
                      onPressed: () => Navigator.of(ctx).pop(),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primaryDark,
                        foregroundColor: AppColors.sunriseGold,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      child: const Text('Close'),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBranchInfoRow({
    required IconData icon,
    required String label,
    required String value,
  }) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.scaffoldBackground,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.cardBorder),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: AppColors.sunriseAmber),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: GoogleFonts.poppins(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textMuted,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  style: GoogleFonts.poppins(
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                    color: AppColors.textPrimary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// 4. Two Static Quick-Navigation Banners: Songs & Prayer Request
  Widget _buildQuickActionBanners() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        children: [
          Expanded(
            child: _buildSongsStaticBanner(),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: _buildPrayerStaticBanner(),
          ),
        ],
      ),
    );
  }

  Widget _buildSongsStaticBanner() {
    return SizedBox(
      height: 122,
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: AppColors.sunriseGold.withValues(alpha: 0.45),
            width: 1,
          ),
          boxShadow: [
            BoxShadow(
              color: AppColors.primaryDark.withValues(alpha: 0.16),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(17),
          child: Stack(
            fit: StackFit.expand,
            children: [
              Image.asset(
                'assets/images/banner_songs.jpg',
                fit: BoxFit.cover,
              ),
              DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.centerLeft,
                    end: Alignment.centerRight,
                    colors: [
                      Colors.transparent,
                      AppColors.primaryDark.withValues(alpha: 0.55),
                    ],
                  ),
                ),
              ),
              Positioned(
                top: 12,
                left: 12,
                child: Icon(
                  Icons.music_note_rounded,
                  color: AppColors.sunriseGold,
                  size: 24,
                ),
              ),
              Positioned(
                top: 12,
                right: 12,
                left: 44,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'பரமனின்\nகீதங்கள்',
                      textAlign: TextAlign.right,
                      style: GoogleFonts.hindMadurai(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                        height: 1.15,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Songs',
                      style: GoogleFonts.poppins(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w500,
                        color: AppColors.amberGlow,
                      ),
                    ),
                  ],
                ),
              ),
              Positioned(
                right: 10,
                bottom: 10,
                child: Container(
                  width: 30,
                  height: 30,
                  decoration: BoxDecoration(
                    color: AppColors.primaryDark.withValues(alpha: 0.85),
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: AppColors.amberGlow.withValues(alpha: 0.75),
                      width: 1.2,
                    ),
                  ),
                  child: const Icon(
                    Icons.chevron_right_rounded,
                    color: Colors.white,
                    size: 20,
                  ),
                ),
              ),
              Material(
                color: Colors.transparent,
                child: InkWell(
                  key: const Key('songs_banner'),
                  onTap: _openSongs,
                  splashColor: AppColors.sunriseGold.withValues(alpha: 0.2),
                  highlightColor: AppColors.sunriseGold.withValues(alpha: 0.1),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPrayerStaticBanner() {
    return SizedBox(
      height: 122,
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: AppColors.sunriseGold.withValues(alpha: 0.55),
            width: 1,
          ),
          boxShadow: [
            BoxShadow(
              color: AppColors.primaryDark.withValues(alpha: 0.08),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(17),
          child: Stack(
            fit: StackFit.expand,
            children: [
              Image.asset(
                'assets/images/banner_prayer.jpg',
                fit: BoxFit.cover,
                alignment: Alignment.centerLeft,
              ),
              DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.centerLeft,
                    end: Alignment.centerRight,
                    stops: const [0.0, 0.42, 1.0],
                    colors: [
                      Colors.transparent,
                      AppColors.cardSubtle.withValues(alpha: 0.55),
                      AppColors.cardSubtle.withValues(alpha: 0.92),
                    ],
                  ),
                ),
              ),
              Positioned(
                top: 14,
                right: 12,
                left: 52,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'ஜெப\nவிண்ணப்பம்',
                      textAlign: TextAlign.right,
                      style: GoogleFonts.hindMadurai(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        color: AppColors.primaryDark,
                        height: 1.12,
                      ),
                    ),
                    const SizedBox(height: 3),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerRight,
                      child: Text(
                        'Prayer Request',
                        textAlign: TextAlign.right,
                        style: GoogleFonts.poppins(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w600,
                          color: AppColors.primary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Positioned(
                right: 10,
                bottom: 10,
                child: Container(
                  width: 30,
                  height: 30,
                  decoration: const BoxDecoration(
                    color: AppColors.primaryDark,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.chevron_right_rounded,
                    color: Colors.white,
                    size: 20,
                  ),
                ),
              ),
              Material(
                color: Colors.transparent,
                child: InkWell(
                  key: const Key('prayer_banner'),
                  onTap: _openPrayerRequests,
                  splashColor: AppColors.sunriseGold.withValues(alpha: 0.2),
                  highlightColor: AppColors.sunriseGold.withValues(alpha: 0.1),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Decorative dual-tone bottom wave painter for church branch cards matching AppColors.
class _ChurchCardWavePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final goldPaint = Paint()
      ..shader = LinearGradient(
        colors: [
          AppColors.amberGlow,
          AppColors.sunriseGold,
          AppColors.sunriseAmber,
        ],
      ).createShader(Rect.fromLTWH(0, 0, size.width, size.height));

    final goldPath = Path()
      ..moveTo(0, size.height * 0.45)
      ..quadraticBezierTo(
        size.width * 0.28,
        size.height * 0.92,
        size.width * 0.62,
        size.height * 0.35,
      )
      ..quadraticBezierTo(
        size.width * 0.85,
        0,
        size.width,
        size.height * 0.28,
      )
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();

    canvas.drawPath(goldPath, goldPaint);

    final indigoPaint = Paint()
      ..shader = const LinearGradient(
        colors: [
          AppColors.primaryDark,
          AppColors.primary,
          AppColors.celestialBlue,
        ],
      ).createShader(Rect.fromLTWH(0, 0, size.width, size.height));

    final indigoPath = Path()
      ..moveTo(0, size.height * 0.78)
      ..quadraticBezierTo(
        size.width * 0.32,
        size.height * 0.48,
        size.width * 0.68,
        size.height * 0.78,
      )
      ..quadraticBezierTo(
        size.width * 0.88,
        size.height * 0.92,
        size.width,
        size.height * 0.35,
      )
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();

    canvas.drawPath(indigoPath, indigoPaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
