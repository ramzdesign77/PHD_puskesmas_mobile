import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../../constants/app_colors.dart';
import '../../../theme/app_theme.dart';
import '../../../widgets/ocean_widgets.dart';

const _oceanBlue = AppColors.primary;
const _deepOceanBlue = AppColors.primaryDark;
const _paleBlue = AppColors.softBlue;
const _homeBodyFontFamily = AppTheme.bodyFontFamily;

// Card Artikel Edukasi
// ===========================================================
class EducationArticleTile extends StatelessWidget {
  static const cardHeight = 258.0;

  const EducationArticleTile({
    super.key,
    required this.imageUrl,
    required this.category,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final String? imageUrl;
  final String category;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  Widget _imageFallback() {
    return const ColoredBox(
      color: _paleBlue,
      child: Center(
        child: Icon(Icons.water_drop_outlined, color: _oceanBlue, size: 42),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    const borderRadius = BorderRadius.all(Radius.circular(24));

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: borderRadius,
        boxShadow: [
          BoxShadow(
            color: _oceanBlue.withValues(alpha: 0.12),
            blurRadius: 22,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: borderRadius,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: SizedBox(
            width: 224,
            height: cardHeight,
            child: Stack(
              fit: StackFit.expand,
              children: [
                imageUrl == null || imageUrl!.isEmpty
                    ? _imageFallback()
                    : Image.network(
                        imageUrl!,
                        fit: BoxFit.cover,
                        loadingBuilder: (_, child, loadingProgress) {
                          if (loadingProgress == null) return child;
                          final expectedTotalBytes =
                              loadingProgress.expectedTotalBytes;
                          return ColoredBox(
                            color: _paleBlue,
                            child: Center(
                              child: SizedBox(
                                width: 24,
                                height: 24,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: _oceanBlue,
                                  value:
                                      expectedTotalBytes == null ||
                                          expectedTotalBytes <= 0
                                      ? null
                                      : (loadingProgress.cumulativeBytesLoaded /
                                                expectedTotalBytes)
                                            .clamp(0, 1)
                                            .toDouble(),
                                ),
                              ),
                            ),
                          );
                        },
                        errorBuilder: (_, error, _) {
                          if (kDebugMode) {
                            debugPrint(
                              'Education article image failed '
                              '($imageUrl): $error',
                            );
                          }
                          return _imageFallback();
                        },
                      ),
                const DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Color(0x0000213A),
                        Color(0x3300213A),
                        Color(0xE600213A),
                      ],
                      stops: [0, 0.42, 1],
                    ),
                  ),
                ),
                Positioned(
                  top: 12,
                  right: 12,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(20),
                    child: BackdropFilter(
                      filter: ImageFilter.blur(sigmaX: 8, sigmaY: 8),
                      child: Container(
                        constraints: const BoxConstraints(maxWidth: 150),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 11,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.72),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.6),
                          ),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          category,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontFamily: _homeBodyFontFamily,
                            color: _deepOceanBlue,
                            fontSize: 9,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                Positioned(
                  left: 18,
                  right: 18,
                  bottom: 16,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontFamily: AppTheme.headlineFontFamily,
                          color: Colors.white,
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          height: 1.2,
                          shadows: [
                            Shadow(
                              color: Color(0x55000000),
                              blurRadius: 8,
                              offset: Offset(0, 2),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 7),
                      Text(
                        subtitle,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontFamily: _homeBodyFontFamily,
                          fontSize: 10,
                          height: 1.35,
                          color: Color(0xFFEAF8FF),
                        ),
                      ),
                      const SizedBox(height: 9),
                      Row(
                        children: [
                          const Icon(
                            Icons.menu_book_outlined,
                            size: 14,
                            color: Color(0xFFD8F3FF),
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              category,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontFamily: _homeBodyFontFamily,
                                fontSize: 9,
                                color: Color(0xFFEAF8FF),
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          const Icon(
                            Icons.arrow_outward_rounded,
                            size: 15,
                            color: Color(0xFFEAF8FF),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ===========================================================
// State kosong & error
// ===========================================================
class EmptyEducationArticles extends StatelessWidget {
  const EmptyEducationArticles({super.key});

  @override
  Widget build(BuildContext context) {
    return const WaterEmptyState(
      icon: Icons.menu_book_outlined,
      title: 'Belum ada artikel edukasi',
      message: 'Artikel sanitasi terbaru akan tampil di sini.',
    );
  }
}

class EducationLoadError extends StatelessWidget {
  const EducationLoadError({
    super.key,
    required this.message,
    required this.onRetry,
  });

  final String message;
  final Future<void> Function() onRetry;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.wifi_off, size: 40, color: AppColors.muted),
          const SizedBox(height: 10),
          Text(
            message,
            textAlign: TextAlign.center,
            style: const TextStyle(color: AppColors.muted, fontSize: 13),
          ),
          const SizedBox(height: 12),
          ElevatedButton.icon(
            onPressed: onRetry,
            icon: const Icon(Icons.refresh),
            label: const Text('Coba Lagi'),
            style: ElevatedButton.styleFrom(
              backgroundColor: _oceanBlue,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
