import 'package:flutter/material.dart';
import 'package:wave/wave.dart';

import '../../constants/app_colors.dart';
import '../../models/education_article.dart';
import '../../services/api_service.dart';
import '../../theme/app_theme.dart';
import '../../widgets/educational_slogan_card.dart';
import '../../widgets/ocean_widgets.dart';
import '../../widgets/water_campaign_carousel.dart';
import 'article_detail_view.dart';
import 'widgets/home_content_widgets.dart';

const _heroHeaderRadius = 28.0;
const _oceanBlue = AppColors.primary;
const _deepOceanBlue = AppColors.primaryDark;
const _paleBlue = AppColors.softBlue;
const _homeBodyFontFamily = AppTheme.bodyFontFamily;

class HomeView extends StatefulWidget {
  const HomeView({
    super.key,
    required this.apiService,
    required this.greetingName,
    required this.onOpenReports,
    required this.onOpenTracking,
  });

  final ApiService apiService;
  final String greetingName;
  final VoidCallback onOpenReports;
  final VoidCallback onOpenTracking;

  @override
  State<HomeView> createState() => _HomeViewState();
}

class _HomeViewState extends State<HomeView> {
  static const _articlesPerPage = 3;
  final _articlesSectionKey = GlobalKey();
  late Future<List<EducationArticle>> _articlesFuture;
  int _currentArticlePage = 0;

  @override
  void initState() {
    super.initState();
    _articlesFuture = widget.apiService.getArticles();
  }

  @override
  Widget build(BuildContext context) {
    final isCompact = MediaQuery.sizeOf(context).width < 380;
    final inheritedTheme = Theme.of(context);
    return Theme(
      data: inheritedTheme.copyWith(
        textTheme: inheritedTheme.textTheme.apply(
          fontFamily: _homeBodyFontFamily,
        ),
        primaryTextTheme: inheritedTheme.primaryTextTheme.apply(
          fontFamily: _homeBodyFontFamily,
        ),
      ),
      child: Scaffold(
        backgroundColor: AppColors.canvas,
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 720),
              child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(
                  parent: BouncingScrollPhysics(),
                ),
                padding: EdgeInsets.fromLTRB(
                  isCompact ? 12 : 18,
                  12,
                  isCompact ? 12 : 18,
                  120 + MediaQuery.viewPaddingOf(context).bottom,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _buildHeaderAndGreeting(),
                    const SizedBox(height: 18),
                    _buildHighlights(),
                    const SizedBox(height: 28),
                    _buildSectionHeading(
                      'Layanan',
                      subtitle: 'Akses cepat untuk kebutuhan sanitasi Anda',
                    ),
                    const SizedBox(height: 12),
                    _buildQuickActions(),
                    const SizedBox(height: 22),
                    const WaterCampaignCarousel(),
                    const SizedBox(height: 18),
                    const EducationalSloganCard(),
                    const SizedBox(height: 28),
                    Container(
                      key: _articlesSectionKey,
                      child: FutureBuilder<List<EducationArticle>>(
                        future: _articlesFuture,
                        builder: (context, snapshot) {
                          if (snapshot.connectionState ==
                              ConnectionState.waiting) {
                            return const Padding(
                              padding: EdgeInsets.symmetric(vertical: 40),
                              child: Center(child: WaterLoadingIndicator()),
                            );
                          }

                          if (snapshot.hasError) {
                            return EducationLoadError(
                              message: 'Gagal memuat data: ${snapshot.error}',
                              onRetry: () async {
                                setState(() {
                                  _currentArticlePage = 0;
                                  _articlesFuture = widget.apiService
                                      .getArticles();
                                });
                              },
                            );
                          }

                          final articles = snapshot.data ?? [];
                          if (articles.isEmpty) {
                            return const EmptyEducationArticles();
                          }

                          final totalPages =
                              (articles.length + _articlesPerPage - 1) ~/
                              _articlesPerPage;
                          final currentPage = _currentArticlePage
                              .clamp(0, totalPages - 1)
                              .toInt();
                          final firstArticleIndex =
                              currentPage * _articlesPerPage;
                          final pageArticles = articles
                              .skip(firstArticleIndex)
                              .take(_articlesPerPage)
                              .toList(growable: false);
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _buildSectionHeading(
                                'Artikel Edukasi',
                                subtitle:
                                    'Wawasan praktis untuk hidup lebih sehat',
                              ),
                              const SizedBox(height: 12),
                              AnimatedSwitcher(
                                duration: const Duration(milliseconds: 220),
                                switchInCurve: Curves.easeOut,
                                switchOutCurve: Curves.easeIn,
                                transitionBuilder: (child, animation) =>
                                    FadeTransition(
                                      opacity: animation,
                                      child: child,
                                    ),
                                child: SizedBox(
                                  key: Key(
                                    'education_article_page_area_$currentPage',
                                  ),
                                  height: EducationArticleTile.cardHeight,
                                  child: SingleChildScrollView(
                                    scrollDirection: Axis.horizontal,
                                    physics:
                                        const AlwaysScrollableScrollPhysics(
                                          parent: BouncingScrollPhysics(),
                                        ),
                                    child: Row(
                                      children: [
                                        for (final article in pageArticles)
                                          Padding(
                                            padding: const EdgeInsets.only(
                                              right: 12,
                                            ),
                                            child: EducationArticleTile(
                                              imageUrl: article.imageUrl,
                                              category: article.category,
                                              title: article.title,
                                              subtitle: article.excerpt,
                                              onTap: () => Navigator.of(context)
                                                  .push(
                                                    MaterialPageRoute<void>(
                                                      builder: (_) =>
                                                          ArticleDetailView(
                                                            article: article,
                                                          ),
                                                    ),
                                                  ),
                                            ),
                                          ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                              if (totalPages > 1) ...[
                                const SizedBox(height: 4),
                                EducationPagination(
                                  currentPage: currentPage,
                                  totalPages: totalPages,
                                  onPageChanged: (page) => setState(
                                    () => _currentArticlePage = page,
                                  ),
                                ),
                              ],
                            ],
                          );
                        },
                      ),
                    ),
                    const SizedBox(height: 22),
                    const Center(
                      child: Text(
                        'Klinik Sanitasi - Puskesmas Sumbersari',
                        style: TextStyle(
                          fontFamily: _homeBodyFontFamily,
                          color: AppColors.muted,
                          fontSize: 11,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeaderAndGreeting() {
    return Container(
      height: 374,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(_heroHeaderRadius),
        boxShadow: [
          BoxShadow(
            color: _deepOceanBlue.withValues(alpha: 0.2),
            blurRadius: 28,
            offset: const Offset(0, 14),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(_heroHeaderRadius),
        child: Stack(
          fit: StackFit.expand,
          children: [
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    Color(0xFF003B67),
                    Color(0xFF0277BD),
                    Color(0xFF06B6D4),
                  ],
                ),
              ),
            ),
            Positioned.fill(
              child: ClipRRect(
                key: const Key('home_hero_wave_clip'),
                borderRadius: BorderRadius.circular(_heroHeaderRadius),
                child: WaveWidget(
                  config: CustomConfig(
                    colors: const [
                      Color(0x3306B6D4),
                      Color(0x4D06B6D4),
                      Color(0x6606B6D4),
                    ],
                    durations: const [12000, 9000, 7000],
                    heightPercentages: const [0.42, 0.54, 0.66],
                  ),
                  size: Size.infinite,
                  waveAmplitude: 24,
                  waveFrequency: 1.4,
                ),
              ),
            ),
            Positioned(
              top: -34,
              right: -22,
              child: Icon(
                Icons.water_drop_rounded,
                size: 220,
                color: Colors.white.withValues(alpha: 0.08),
              ),
            ),
            const Positioned(top: 44, right: 36, child: _HeroBubble(size: 66)),
            const Positioned(
              top: 118,
              right: 112,
              child: _HeroBubble(size: 24),
            ),
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.centerLeft,
                  end: Alignment.centerRight,
                  colors: [Color(0xAA002B4A), Color(0x00002B4A)],
                ),
              ),
            ),
            Padding(
              padding: EdgeInsets.fromLTRB(
                MediaQuery.sizeOf(context).width < 380 ? 16 : 22,
                20,
                MediaQuery.sizeOf(context).width < 380 ? 16 : 22,
                20,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 38,
                        height: 38,
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.16),
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.32),
                          ),
                        ),
                        child: const Icon(
                          Icons.health_and_safety_outlined,
                          size: 20,
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'KLINIK SANITASI',
                              style: TextStyle(
                                fontFamily: _homeBodyFontFamily,
                                color: Colors.white.withValues(alpha: 0.82),
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 1.1,
                              ),
                            ),
                            Text(
                              'Halo, ${widget.greetingName}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontFamily: _homeBodyFontFamily,
                                color: Colors.white,
                                fontSize: 13,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const Spacer(),
                  const Text(
                    'Sanitasi sehat,\nkeluarga kuat.',
                    style: TextStyle(
                      fontFamily: AppTheme.headlineFontFamily,
                      color: Colors.white,
                      fontSize: 29,
                      height: 1.12,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.5,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'Bersama wujudkan lingkungan bersih dan bebas penyakit.',
                    style: TextStyle(
                      fontFamily: _homeBodyFontFamily,
                      color: Colors.white.withValues(alpha: 0.88),
                      fontSize: 12,
                      height: 1.45,
                    ),
                  ),
                  const SizedBox(height: 18),
                  Row(
                    children: [
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: widget.onOpenReports,
                          icon: const Icon(Icons.add_rounded, size: 18),
                          label: const Text('Buat laporan'),
                          style: FilledButton.styleFrom(
                            backgroundColor: Colors.white,
                            foregroundColor: _deepOceanBlue,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 12,
                            ),
                            textStyle: const TextStyle(
                              fontFamily: _homeBodyFontFamily,
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                            ),
                            shape: const StadiumBorder(),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: widget.onOpenTracking,
                          icon: const Icon(Icons.search_rounded, size: 17),
                          label: const Text('Lacak laporan'),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: Colors.white,
                            side: BorderSide(
                              color: Colors.white.withValues(alpha: 0.68),
                            ),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 12,
                            ),
                            textStyle: const TextStyle(
                              fontFamily: _homeBodyFontFamily,
                              fontSize: 10,
                              fontWeight: FontWeight.w600,
                            ),
                            shape: const StadiumBorder(),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHighlights() {
    return Row(
      children: [
        Expanded(
          child: _HighlightCard(
            icon: Icons.water_drop_outlined,
            value: '05',
            label: 'Pilar STBM',
            tint: const Color(0xFFE0F2FE),
            iconColor: const Color(0xFF0284C7),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: _HighlightCard(
            icon: Icons.grid_view_rounded,
            value: '03',
            label: 'Akses layanan',
            tint: const Color(0xFFDCFCE7),
            iconColor: const Color(0xFF15803D),
          ),
        ),
      ],
    );
  }

  Widget _buildSectionHeading(String title, {required String subtitle}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(
            fontFamily: AppTheme.headlineFontFamily,
            fontSize: 18,
            fontWeight: FontWeight.w500,
            color: Color(0xFF0F172A),
          ),
        ),
        const SizedBox(height: 3),
        Text(
          subtitle,
          style: const TextStyle(
            fontFamily: _homeBodyFontFamily,
            color: AppColors.muted,
            fontSize: 11,
            height: 1.4,
          ),
        ),
      ],
    );
  }

  Widget _buildQuickActions() {
    final items = [
      (
        icon: Icons.add_location_alt_outlined,
        label: 'Lapor Pengaduan',
        description: 'Sampaikan masalah sanitasi di lingkungan Anda.',
        onTap: widget.onOpenReports,
      ),
      (
        icon: Icons.assignment_outlined,
        label: 'Laporan Saya',
        description: 'Pantau perkembangan laporan yang sudah dikirim.',
        onTap: widget.onOpenTracking,
      ),
      (
        icon: Icons.menu_book_outlined,
        label: 'Artikel STBM',
        description: 'Baca panduan praktis sanitasi dan kesehatan.',
        onTap: _showAllArticles,
      ),
    ];

    return Column(
      children: [
        for (final item in items)
          Padding(
            padding: const EdgeInsets.only(bottom: 9),
            child: Material(
              color: const Color(0xFFF8FAFC),
              borderRadius: BorderRadius.circular(19),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: item.onTap,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: _paleBlue,
                          borderRadius: BorderRadius.circular(15),
                        ),
                        child: Icon(item.icon, color: _oceanBlue, size: 22),
                      ),
                      const SizedBox(width: 13),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              item.label,
                              style: const TextStyle(
                                fontFamily: AppTheme.headlineFontFamily,
                                color: AppColors.ink,
                                fontSize: 13,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              item.description,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontFamily: _homeBodyFontFamily,
                                color: AppColors.muted,
                                fontSize: 10,
                                height: 1.4,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      const Icon(
                        Icons.arrow_forward_ios_rounded,
                        size: 15,
                        color: Color(0xFF94A3B8),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }

  void _showAllArticles() {
    final sectionContext = _articlesSectionKey.currentContext;
    if (sectionContext == null) return;
    Scrollable.ensureVisible(
      sectionContext,
      duration: const Duration(milliseconds: 400),
      curve: Curves.easeInOut,
    );
  }
}

class _HeroBubble extends StatelessWidget {
  const _HeroBubble({required this.size});

  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: Colors.white.withValues(alpha: 0.1),
        border: Border.all(color: Colors.white.withValues(alpha: 0.28)),
      ),
    );
  }
}

class _HighlightCard extends StatelessWidget {
  const _HighlightCard({
    required this.icon,
    required this.value,
    required this.label,
    required this.tint,
    required this.iconColor,
  });

  final IconData icon;
  final String value;
  final String label;
  final Color tint;
  final Color iconColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF0F172A).withValues(alpha: 0.045),
            blurRadius: 16,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(color: tint, shape: BoxShape.circle),
            child: Icon(icon, size: 19, color: iconColor),
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  value,
                  style: const TextStyle(
                    fontFamily: AppTheme.headlineFontFamily,
                    color: Color(0xFF0F172A),
                    fontSize: 17,
                    height: 1.15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontFamily: _homeBodyFontFamily,
                    color: AppColors.muted,
                    fontSize: 9,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ===========================================================
