import 'dart:ui';

import 'package:flutter/material.dart';

import '../../../constants/app_colors.dart';
import '../../../models/officer_dashboard_data.dart';
import '../../../models/risk_score.dart';
import '../../../models/visit_schedule.dart';
import '../../../services/officer_api_service.dart';
import '../../../theme/app_theme.dart';
import '../../../widgets/ocean_widgets.dart';
import 'visit_card_widget.dart';

bool _isPending(String status) {
  final normalized = status
      .trim()
      .toLowerCase()
      .replaceAll('-', '_')
      .replaceAll(' ', '_');
  return const [
    'pending',
    'menunggu',
    'dikirim',
    'diproses',
    'menunggu_verifikasi',
    'belum_diverifikasi',
    'terjadwal',
    'dijadwalkan',
  ].contains(normalized);
}

class DashboardHeaderBubble extends StatelessWidget {
  const DashboardHeaderBubble({super.key, required this.size});

  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: Colors.white.withValues(alpha: 0.06),
        border: Border.all(color: Colors.white.withValues(alpha: 0.16)),
      ),
    );
  }
}

class DashboardStat extends StatelessWidget {
  const DashboardStat({
    super.key,
    required this.icon,
    required this.count,
    required this.label,
  });

  final IconData icon;
  final int count;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2),
      child: Column(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: const BoxDecoration(
              color: AppColors.softBlue,
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: AppColors.primary, size: 19),
          ),
          const SizedBox(height: 7),
          Text(
            '$count',
            style: const TextStyle(
              fontFamily: AppTheme.headlineFontFamily,
              color: AppColors.ink,
              fontSize: 20,
              height: 1.1,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: AppColors.muted,
              fontSize: 9,
              height: 1.25,
            ),
          ),
        ],
      ),
    );
  }
}

class DashboardHeroActionButton extends StatelessWidget {
  const DashboardHeroActionButton({
    super.key,
    required this.label,
    required this.icon,
    required this.onPressed,
    this.outlined = false,
  });

  final String label;
  final IconData icon;
  final VoidCallback onPressed;
  final bool outlined;

  @override
  Widget build(BuildContext context) {
    final foreground = outlined ? Colors.white : AppColors.primary;
    return Material(
      color: outlined ? Colors.white.withValues(alpha: 0.13) : Colors.white,
      shape: StadiumBorder(
        side: BorderSide(
          color: outlined ? Colors.white.withValues(alpha: 0.48) : Colors.white,
        ),
      ),
      child: InkWell(
        onTap: onPressed,
        customBorder: const StadiumBorder(),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                label,
                style: TextStyle(
                  color: foreground,
                  fontSize: 11,
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(width: 6),
              Icon(icon, color: foreground, size: 15),
            ],
          ),
        ),
      ),
    );
  }
}

class InspectionTaskCard extends StatelessWidget {
  const InspectionTaskCard({
    super.key,
    required this.schedule,
    required this.onTap,
    this.showQuickAction = false,
  });

  final VisitSchedule schedule;
  final VoidCallback onTap;
  final bool showQuickAction;

  @override
  Widget build(BuildContext context) {
    final riskLabel = RiskScore.label(schedule.riskCategory);
    final riskColor = switch (riskLabel) {
      'Aman' => AppColors.green,
      'Sedang' => AppColors.orange,
      'Tinggi' => const Color(0xFFDC2626),
      _ => Colors.white,
    };
    final title = schedule.reporterName == '-'
        ? schedule.category
        : schedule.reporterName;
    final address = [
      if (schedule.address != '-') schedule.address,
      if (schedule.village != '-') schedule.village,
    ].join(', ');

    return SizedBox(
      width: 246,
      child: Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        elevation: 3,
        shadowColor: AppColors.primary.withValues(alpha: 0.16),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(22),
          child: Ink(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(22),
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFF38BDF8), Color(0xFF0369A1)],
              ),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(22),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  const CustomPaint(painter: WaterMapPainter()),
                  Positioned(
                    top: 44,
                    right: 74,
                    child: Icon(
                      Icons.water_drop_rounded,
                      size: 72,
                      color: Colors.white.withValues(alpha: 0.15),
                    ),
                  ),
                  Positioned(
                    top: 64,
                    right: 96,
                    child: Icon(
                      Icons.location_on_rounded,
                      size: 35,
                      color: Colors.white.withValues(alpha: 0.94),
                    ),
                  ),
                  const DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        stops: [0.25, 1],
                        colors: [Colors.transparent, Color(0xE600172A)],
                      ),
                    ),
                  ),
                  Positioned(
                    top: 12,
                    left: 12,
                    child: DashboardGlassLabel(
                      label: 'JADWAL IKL',
                      color: Colors.white,
                    ),
                  ),
                  Positioned(
                    top: 12,
                    right: 12,
                    child: DashboardGlassLabel(
                      label: riskLabel,
                      color: riskColor,
                    ),
                  ),
                  Positioned(
                    left: 15,
                    right: 15,
                    bottom: 14,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontFamily: AppTheme.headlineFontFamily,
                            color: Colors.white,
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          address.isEmpty ? schedule.category : address,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Color(0xEFFFFFFF),
                            fontSize: 10,
                          ),
                        ),
                        const SizedBox(height: 7),
                        Row(
                          children: [
                            const Icon(
                              Icons.calendar_today_outlined,
                              color: Colors.white,
                              size: 12,
                            ),
                            const SizedBox(width: 5),
                            Expanded(
                              child: Text(
                                schedule.visitDate == '-'
                                    ? 'Tanggal belum ditentukan'
                                    : schedule.visitDate,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 10,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                            const Icon(
                              Icons.arrow_forward_rounded,
                              color: Colors.white,
                              size: 16,
                            ),
                          ],
                        ),
                        if (showQuickAction) ...[
                          const SizedBox(height: 4),
                          Align(
                            alignment: Alignment.centerRight,
                            child: TextButton.icon(
                              onPressed: onTap,
                              style: TextButton.styleFrom(
                                foregroundColor: Colors.white,
                                visualDensity: VisualDensity.compact,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 4,
                                ),
                              ),
                              icon: const Icon(
                                Icons.navigation_rounded,
                                size: 14,
                              ),
                              label: const Text(
                                'Mulai Kunjungan Terdekat',
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class DashboardGlassLabel extends StatelessWidget {
  const DashboardGlassLabel({
    super.key,
    required this.label,
    required this.color,
  });

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(30),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 8, sigmaY: 8),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.2),
            border: Border.all(color: Colors.white.withValues(alpha: 0.42)),
            borderRadius: BorderRadius.circular(30),
          ),
          child: Text(
            label,
            style: TextStyle(
              color: color,
              fontSize: 9,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
      ),
    );
  }
}

class ReportCalloutCard extends StatelessWidget {
  const ReportCalloutCard({
    super.key,
    required this.reportCount,
    required this.onTap,
  });

  final int reportCount;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 174,
      height: 195,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [AppColors.primary, AppColors.primaryLight],
        ),
        borderRadius: BorderRadius.circular(22),
        boxShadow: [
          BoxShadow(
            color: AppColors.primary.withValues(alpha: 0.18),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Stack(
        children: [
          Positioned(
            right: -16,
            top: -17,
            child: Icon(
              Icons.water_drop_rounded,
              size: 76,
              color: Colors.white.withValues(alpha: 0.13),
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(
                Icons.mark_email_unread_outlined,
                color: Colors.white,
                size: 20,
              ),
              const Spacer(),
              const Text(
                'Laporan Warga Masuk',
                style: TextStyle(
                  fontFamily: AppTheme.headlineFontFamily,
                  color: Colors.white,
                  fontSize: 14,
                  height: 1.2,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                '$reportCount menunggu verifikasi',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: Color(0xEFFFFFFF), fontSize: 10),
              ),
              const SizedBox(height: 10),
              Material(
                color: Colors.white,
                shape: const StadiumBorder(),
                child: InkWell(
                  onTap: onTap,
                  customBorder: const StadiumBorder(),
                  child: const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    child: Text(
                      'Lihat Semua  ›',
                      style: TextStyle(
                        color: AppColors.primary,
                        fontSize: 10,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class DashboardReportSummaryCard extends StatelessWidget {
  const DashboardReportSummaryCard({
    super.key,
    required this.schedule,
    required this.onTap,
    required this.onVerify,
  });

  final VisitSchedule schedule;
  final VoidCallback onTap;
  final VoidCallback? onVerify;

  @override
  Widget build(BuildContext context) {
    final title = schedule.reporterName == '-'
        ? schedule.category
        : schedule.reporterName;
    return SizedBox(
      width: 218,
      child: Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(22),
          child: Container(
            height: 195,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: AppColors.line.withValues(alpha: 0.75)),
              boxShadow: [
                BoxShadow(
                  color: AppColors.primary.withValues(alpha: 0.06),
                  blurRadius: 14,
                  offset: const Offset(0, 5),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 34,
                      height: 34,
                      decoration: const BoxDecoration(
                        color: AppColors.softBlue,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.report_problem_outlined,
                        color: AppColors.primary,
                        size: 18,
                      ),
                    ),
                    const Spacer(),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: _isPending(schedule.status)
                            ? AppColors.orange.withValues(alpha: 0.1)
                            : AppColors.softBlue,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        _isPending(schedule.status)
                            ? 'Pending'
                            : schedule.status,
                        style: TextStyle(
                          color: _isPending(schedule.status)
                              ? AppColors.orange
                              : AppColors.primary,
                          fontSize: 9,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontFamily: AppTheme.headlineFontFamily,
                    color: AppColors.ink,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  formatKategoriLaporan(schedule.category),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: AppColors.muted, fontSize: 10),
                ),
                const Spacer(),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        schedule.village,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: AppColors.muted,
                          fontSize: 9,
                        ),
                      ),
                    ),
                    if (onVerify != null)
                      TextButton(
                        onPressed: onVerify,
                        style: TextButton.styleFrom(
                          foregroundColor: AppColors.primary,
                          padding: const EdgeInsets.symmetric(horizontal: 7),
                          minimumSize: const Size(0, 30),
                        ),
                        child: const Text(
                          'Verifikasi',
                          style: TextStyle(
                            fontSize: 9,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class DashboardEmptyCard extends StatelessWidget {
  const DashboardEmptyCard({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
    required this.height,
  });

  final IconData icon;
  final String title;
  final String message;
  final double height;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: height,
      padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: AppColors.line.withValues(alpha: 0.7)),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, color: AppColors.primary, size: 30),
          const SizedBox(height: 8),
          Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontFamily: AppTheme.headlineFontFamily,
              color: AppColors.ink,
              fontSize: 13,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            message,
            textAlign: TextAlign.center,
            style: const TextStyle(color: AppColors.muted, fontSize: 10),
          ),
        ],
      ),
    );
  }
}

class WaterMapPainter extends CustomPainter {
  const WaterMapPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.white.withValues(alpha: 0.13)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;
    for (var index = 0; index < 5; index++) {
      final path = Path()
        ..moveTo(size.width * (0.25 + index * 0.1), -size.height * 0.12)
        ..cubicTo(
          size.width * (0.1 + index * 0.12),
          size.height * 0.28,
          size.width * (0.9 - index * 0.08),
          size.height * 0.32,
          size.width * (0.62 + index * 0.1),
          size.height * 1.08,
        );
      canvas.drawPath(path, paint);
    }
    final stream = Path()
      ..moveTo(-size.width * 0.05, size.height * 0.72)
      ..cubicTo(
        size.width * 0.28,
        size.height * 0.48,
        size.width * 0.65,
        size.height * 0.94,
        size.width * 1.08,
        size.height * 0.56,
      );
    canvas.drawPath(stream, paint..strokeWidth = 2);
  }

  @override
  bool shouldRepaint(covariant WaterMapPainter oldDelegate) => false;
}

class OfficerPageHeader extends StatelessWidget {
  const OfficerPageHeader({
    super.key,
    required this.title,
    required this.description,
    this.onRefresh,
  });

  final String title;
  final String description;
  final Future<void> Function()? onRefresh;

  @override
  Widget build(BuildContext context) {
    return DynamicWaterHeader(
      height: 154,
      padding: const EdgeInsets.fromLTRB(20, 12, 12, 34),
      child: Row(
        children: [
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.end,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontFamily: AppTheme.headlineFontFamily,
                    color: Colors.white,
                    fontSize: 19,
                    fontWeight: FontWeight.w400,
                  ).asHeading,
                ),
                const SizedBox(height: 4),
                Text(
                  description,
                  style: const TextStyle(color: Colors.white70, fontSize: 12),
                ),
              ],
            ),
          ),
          if (onRefresh != null)
            IconButton(
              tooltip: 'Muat ulang',
              onPressed: onRefresh,
              icon: const Icon(Icons.refresh_rounded, color: Colors.white),
            ),
        ],
      ),
    );
  }
}

class StbmDesaSheet extends StatefulWidget {
  const StbmDesaSheet({
    super.key,
    required this.apiService,
    required this.token,
  });

  final OfficerApiService apiService;
  final String token;

  @override
  State<StbmDesaSheet> createState() => _StbmDesaSheetState();
}

class _StbmDesaSheetState extends State<StbmDesaSheet> {
  late final Future<List<StbmDesa>> _villages = widget.apiService.getStbmDesa(
    widget.token,
  );

  @override
  Widget build(BuildContext context) {
    return Container(
      height: MediaQuery.sizeOf(context).height * 0.72,
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
      decoration: const BoxDecoration(
        color: AppColors.canvas,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: Container(
              height: 4,
              width: 42,
              decoration: BoxDecoration(
                color: AppColors.line,
                borderRadius: BorderRadius.circular(10),
              ),
            ),
          ),
          const SizedBox(height: 18),
          const Text(
            'Capaian STBM Desa',
            style: TextStyle(
              color: AppColors.ink,
              fontSize: 19,
              fontWeight: FontWeight.w400,
            ),
          ),
          const SizedBox(height: 4),
          const Text(
            'Ringkasan sanitasi dan risiko sumber air.',
            style: TextStyle(color: AppColors.muted, fontSize: 12),
          ),
          const SizedBox(height: 12),
          Expanded(
            child: FutureBuilder<List<StbmDesa>>(
              future: _villages,
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return Center(
                    child: Text(
                      'Data STBM gagal dimuat: ${snapshot.error}',
                      textAlign: TextAlign.center,
                    ),
                  );
                }
                if (!snapshot.hasData) {
                  return const Center(child: WaterLoadingIndicator());
                }
                final villages = snapshot.data!;
                if (villages.isEmpty) {
                  return const WaterEmptyState(
                    icon: Icons.insights_outlined,
                    title: 'Belum ada data STBM',
                    message: 'Data capaian sanitasi desa belum tersedia.',
                  );
                }
                return ListView.separated(
                  physics: const AlwaysScrollableScrollPhysics(
                    parent: BouncingScrollPhysics(),
                  ),
                  padding: const EdgeInsets.only(bottom: 24),
                  itemCount: villages.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (context, index) {
                    final village = villages[index];
                    return Container(
                      padding: const EdgeInsets.all(15),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        border: Border.all(color: AppColors.line),
                        borderRadius: BorderRadius.circular(15),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            village.name,
                            style: const TextStyle(
                              fontWeight: FontWeight.w400,
                              color: AppColors.ink,
                            ),
                          ),
                          const SizedBox(height: 9),
                          Text(
                            'Capaian STBM: ${village.stbmAchievement}%  •  Rumah terdata: ${village.verifiedHouseholds}',
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppColors.muted,
                            ),
                          ),
                          const SizedBox(height: 5),
                          Text(
                            'Risiko air: ${village.riskLabel} (${village.waterRiskCount})',
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppColors.primary,
                              fontWeight: FontWeight.w400,
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
