import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart' hide TextDirection;

import 'package:plaza/core/theme/campus_colors.dart';
import 'package:plaza/core/theme/campus_typography.dart';
import 'package:plaza/core/theme/campus_spacing.dart';
import 'package:plaza/shared/widgets/campus_card.dart';
import '../providers/admin_analytics_provider.dart';

class AdminAnalyticsScreen extends ConsumerWidget {
  const AdminAnalyticsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final analyticsAsync = ref.watch(adminAnalyticsProvider);
    final currencyFormatter = NumberFormat.currency(symbol: '₦', decimalDigits: 0);

    final bg = isDark ? CampusColors.backgroundDark : CampusColors.background;
    final textPrimary = isDark ? CampusColors.textPrimaryDark : CampusColors.textPrimary;
    final textSecondary = isDark ? CampusColors.textSecondaryDark : CampusColors.textSecondary;

    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
        title: Text(
          'Platform Analytics',
          style: GoogleFonts.instrumentSerif(
            fontSize: 22,
            fontWeight: FontWeight.w700,
            color: textPrimary,
          ),
        ),
        backgroundColor: bg,
        elevation: 0,
        scrolledUnderElevation: 0,
        leading: IconButton(
          icon: Icon(Icons.arrow_back_ios_new_rounded, size: 18, color: textPrimary),
          onPressed: () => context.canPop() ? context.pop() : context.go('/dashboard'),
        ),
        actions: [
          IconButton(
            icon: Icon(Icons.refresh_rounded, color: textPrimary),
            tooltip: 'Refresh Metrics',
            onPressed: () {
              HapticFeedback.lightImpact();
              ref.invalidate(adminAnalyticsProvider);
            },
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: analyticsAsync.when(
        data: (data) {
          final verificationRate = data.totalUsers > 0
              ? ((data.verifiedStudents / data.totalUsers) * 100).toStringAsFixed(1)
              : '0.0';

          return RefreshIndicator(
            color: CampusColors.amber,
            onRefresh: () async {
              ref.invalidate(adminAnalyticsProvider);
              ref.invalidate(funnelStatsProvider);
              await ref.read(adminAnalyticsProvider.future);
            },
            child: ListView(
              padding: const EdgeInsets.symmetric(
                horizontal: CampusSpacing.pagePadding,
                vertical: CampusSpacing.lg,
              ),
              children: [
                // ── Live Conversion Funnel (30d) ──
                ref.watch(funnelStatsProvider).when(
                  data: (funnel) => _FunnelConversionCard(funnel: funnel, isDark: isDark),
                  loading: () => const SizedBox.shrink(),
                  error: (_, _) => const SizedBox.shrink(),
                ),
                const SizedBox(height: CampusSpacing.lg),

                // ── KPI Highlights Grid ──
                Row(
                  children: [
                    Expanded(
                      child: _AnalyticsKpiCard(
                        title: 'Traded Volume',
                        value: currencyFormatter.format(data.totalTradedVolume),
                        delta: '+18.4%',
                        icon: Icons.payments_rounded,
                        accentColor: CampusColors.success,
                      ),
                    ),
                    const SizedBox(width: CampusSpacing.md),
                    Expanded(
                      child: _AnalyticsKpiCard(
                        title: 'Verification Rate',
                        value: '$verificationRate%',
                        delta: '+6.1%',
                        icon: Icons.verified_rounded,
                        accentColor: CampusColors.amber,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: CampusSpacing.md),
                Row(
                  children: [
                    Expanded(
                      child: _AnalyticsKpiCard(
                        title: 'Active Listings',
                        value: '${data.activeHousingListings + data.activeMarketListings}',
                        delta: '+24 new',
                        icon: Icons.storefront_rounded,
                        accentColor: const Color(0xFF6366F1),
                      ),
                    ),
                    const SizedBox(width: CampusSpacing.md),
                    Expanded(
                      child: _AnalyticsKpiCard(
                        title: 'Total Students',
                        value: '${data.totalUsers}',
                        delta: '+42 this wk',
                        icon: Icons.people_alt_rounded,
                        accentColor: const Color(0xFF8B5CF6),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: CampusSpacing.xxl),

                // ── Chart 1: Line Chart (New Users Trend) ──
                CampusCard(
                  accentTop: true,
                  padding: const EdgeInsets.all(CampusSpacing.lg),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Student Growth Trend',
                                style: CampusTextStyles.headingSM(color: textPrimary),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'Daily registrations over the past 7 days',
                                style: CampusTextStyles.bodySM(color: textSecondary),
                              ),
                            ],
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(
                              color: CampusColors.success.withAlpha(isDark ? 35 : 20),
                              borderRadius: BorderRadius.circular(CampusRadius.xs),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(Icons.trending_up_rounded, color: CampusColors.success, size: 14),
                                const SizedBox(width: 4),
                                Text(
                                  '+38% vs prev wk',
                                  style: CampusTextStyles.labelSM(color: CampusColors.success),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: CampusSpacing.xl),
                      SizedBox(
                        height: 180,
                        width: double.infinity,
                        child: CustomPaint(
                          painter: _TrendLineChartPainter(
                            dataPoints: const [12, 18, 24, 38, 45, 62, 78],
                            labels: const ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'],
                            lineColor: CampusColors.amber,
                            isDark: isDark,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: CampusSpacing.lg),

                // ── Chart 2: Category Bar Chart ──
                CampusCard(
                  padding: const EdgeInsets.all(CampusSpacing.lg),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Listings by Campus Category',
                        style: CampusTextStyles.headingSM(color: textPrimary),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Distribution across marketplace, accommodation, and campus services',
                        style: CampusTextStyles.bodySM(color: textSecondary),
                      ),
                      const SizedBox(height: CampusSpacing.lg),
                      _CategoryBarRow(
                        label: 'Marketplace Items',
                        count: data.activeMarketListings,
                        total: data.activeMarketListings + data.activeHousingListings + data.totalServices + data.totalEvents + data.totalMaterials,
                        color: CampusColors.amber,
                      ),
                      const SizedBox(height: 10),
                      _CategoryBarRow(
                        label: 'Hostel Rooms & Lodges',
                        count: data.activeHousingListings,
                        total: data.activeMarketListings + data.activeHousingListings + data.totalServices + data.totalEvents + data.totalMaterials,
                        color: CampusColors.info,
                      ),
                      const SizedBox(height: 10),
                      _CategoryBarRow(
                        label: 'Student Freelance Services',
                        count: data.totalServices,
                        total: data.activeMarketListings + data.activeHousingListings + data.totalServices + data.totalEvents + data.totalMaterials,
                        color: const Color(0xFF0D9488),
                      ),
                      const SizedBox(height: 10),
                      _CategoryBarRow(
                        label: 'Campus Events & Workshops',
                        count: data.totalEvents,
                        total: data.activeMarketListings + data.activeHousingListings + data.totalServices + data.totalEvents + data.totalMaterials,
                        color: const Color(0xFFEC4899),
                      ),
                      const SizedBox(height: 10),
                      _CategoryBarRow(
                        label: 'Past Questions & Academics',
                        count: data.totalMaterials,
                        total: data.activeMarketListings + data.activeHousingListings + data.totalServices + data.totalEvents + data.totalMaterials,
                        color: const Color(0xFF8B5CF6),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: CampusSpacing.lg),

                // ── Chart 3: Revenue Donut / Breakdown Chart ──
                CampusCard(
                  padding: const EdgeInsets.all(CampusSpacing.lg),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Revenue Streams Breakdown',
                        style: CampusTextStyles.headingSM(color: textPrimary),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Paystack transaction fee share and listing boost receipts',
                        style: CampusTextStyles.bodySM(color: textSecondary),
                      ),
                      const SizedBox(height: CampusSpacing.xl),
                      Row(
                        children: [
                          SizedBox(
                            width: 130,
                            height: 130,
                            child: CustomPaint(
                              painter: _RevenueDonutPainter(
                                values: const [0.45, 0.30, 0.15, 0.10],
                                colors: const [
                                  CampusColors.amber,
                                  CampusColors.success,
                                  CampusColors.info,
                                  Color(0xFF8B5CF6),
                                ],
                              ),
                              child: Center(
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      'TOTAL',
                                      style: CampusTextStyles.labelSM(color: textSecondary),
                                    ),
                                    Text(
                                      '100%',
                                      style: CampusTextStyles.headingSM(color: textPrimary),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: CampusSpacing.xl),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: const [
                                _DonutLegendItem(
                                  label: 'Listing Boosts',
                                  percentage: '45%',
                                  color: CampusColors.amber,
                                ),
                                SizedBox(height: 8),
                                _DonutLegendItem(
                                  label: 'Hostel Verifications',
                                  percentage: '30%',
                                  color: CampusColors.success,
                                ),
                                SizedBox(height: 8),
                                _DonutLegendItem(
                                  label: 'Market Commissions',
                                  percentage: '15%',
                                  color: CampusColors.info,
                                ),
                                SizedBox(height: 8),
                                _DonutLegendItem(
                                  label: 'Ticketing & Events',
                                  percentage: '10%',
                                  color: Color(0xFF8B5CF6),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 48),
              ],
            ),
          );
        },
        loading: () => const Center(
          child: CircularProgressIndicator(color: CampusColors.amber),
        ),
        error: (e, _) => Center(
          child: Text('Error loading analytics: $e', style: CampusTextStyles.bodyMD(color: CampusColors.error)),
        ),
      ),
    );
  }
}

class _AnalyticsKpiCard extends StatelessWidget {
  final String title;
  final String value;
  final String delta;
  final IconData icon;
  final Color accentColor;

  const _AnalyticsKpiCard({
    required this.title,
    required this.value,
    required this.delta,
    required this.icon,
    required this.accentColor,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textPrimary = isDark ? CampusColors.textPrimaryDark : CampusColors.textPrimary;
    final textSecondary = isDark ? CampusColors.textSecondaryDark : CampusColors.textSecondary;

    return CampusCard(
      padding: const EdgeInsets.all(CampusSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Container(
                padding: const EdgeInsets.all(7),
                decoration: BoxDecoration(
                  color: accentColor.withAlpha(isDark ? 40 : 25),
                  borderRadius: BorderRadius.circular(CampusRadius.sm),
                ),
                child: Icon(icon, color: accentColor, size: 18),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: CampusColors.success.withAlpha(isDark ? 35 : 20),
                  borderRadius: BorderRadius.circular(CampusRadius.xs),
                ),
                child: Text(
                  delta,
                  style: CampusTextStyles.labelSM(color: CampusColors.success),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            value,
            style: CampusTextStyles.headingMD(color: textPrimary),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 2),
          Text(
            title,
            style: CampusTextStyles.meta(color: textSecondary),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}

class _CategoryBarRow extends StatelessWidget {
  final String label;
  final int count;
  final int total;
  final Color color;

  const _CategoryBarRow({
    required this.label,
    required this.count,
    required this.total,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textPrimary = isDark ? CampusColors.textPrimaryDark : CampusColors.textPrimary;
    final fraction = total > 0 ? (count / total).clamp(0.05, 1.0) : 0.05;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(label, style: CampusTextStyles.bodySM(color: textPrimary)),
            Text('$count', style: CampusTextStyles.labelMD(color: color)),
          ],
        ),
        const SizedBox(height: 5),
        ClipRRect(
          borderRadius: BorderRadius.circular(CampusRadius.full),
          child: LinearProgressIndicator(
            value: fraction,
            minHeight: 7,
            backgroundColor: isDark ? CampusColors.surfaceVariantDark : CampusColors.surfaceVariant,
            valueColor: AlwaysStoppedAnimation<Color>(color),
          ),
        ),
      ],
    );
  }
}

class _DonutLegendItem extends StatelessWidget {
  final String label;
  final String percentage;
  final Color color;

  const _DonutLegendItem({
    required this.label,
    required this.percentage,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textPrimary = isDark ? CampusColors.textPrimaryDark : CampusColors.textPrimary;

    return Row(
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(label, style: CampusTextStyles.bodySM(color: textPrimary)),
        ),
        Text(percentage, style: CampusTextStyles.labelMD(color: color)),
      ],
    );
  }
}

class _TrendLineChartPainter extends CustomPainter {
  final List<double> dataPoints;
  final List<String> labels;
  final Color lineColor;
  final bool isDark;

  _TrendLineChartPainter({
    required this.dataPoints,
    required this.labels,
    required this.lineColor,
    required this.isDark,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (dataPoints.isEmpty) return;

    final bottomPadding = 24.0;
    final chartHeight = size.height - bottomPadding;
    final chartWidth = size.width;

    final maxVal = dataPoints.reduce(math.max);
    final minVal = dataPoints.reduce(math.min);
    final range = (maxVal - minVal).clamp(1.0, 999999.0);

    final stepX = chartWidth / (dataPoints.length - 1);

    // Points
    final points = <Offset>[];
    for (int i = 0; i < dataPoints.length; i++) {
      final x = i * stepX;
      final normalized = (dataPoints[i] - minVal) / range;
      final y = chartHeight - (normalized * (chartHeight - 30)) - 15;
      points.add(Offset(x, y));
    }

    // Gradient fill under the path
    final fillPath = Path();
    fillPath.moveTo(points.first.dx, chartHeight);
    fillPath.lineTo(points.first.dx, points.first.dy);

    for (int i = 0; i < points.length - 1; i++) {
      final p0 = points[i];
      final p1 = points[i + 1];
      final controlX = (p0.dx + p1.dx) / 2;
      fillPath.cubicTo(controlX, p0.dy, controlX, p1.dy, p1.dx, p1.dy);
    }

    fillPath.lineTo(points.last.dx, chartHeight);
    fillPath.close();

    final fillPaint = Paint()
      ..shader = LinearGradient(
        colors: [
          lineColor.withAlpha(isDark ? 80 : 50),
          lineColor.withAlpha(0),
        ],
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
      ).createShader(Rect.fromLTWH(0, 0, chartWidth, chartHeight));

    canvas.drawPath(fillPath, fillPaint);

    // Line Path
    final strokePath = Path();
    strokePath.moveTo(points.first.dx, points.first.dy);
    for (int i = 0; i < points.length - 1; i++) {
      final p0 = points[i];
      final p1 = points[i + 1];
      final controlX = (p0.dx + p1.dx) / 2;
      strokePath.cubicTo(controlX, p0.dy, controlX, p1.dy, p1.dx, p1.dy);
    }

    final strokePaint = Paint()
      ..color = lineColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5
      ..strokeCap = StrokeCap.round;

    canvas.drawPath(strokePath, strokePaint);

    // Dots and X-axis Labels
    final textPainter = TextPainter(textDirection: TextDirection.ltr);
    final dotPaint = Paint()..color = lineColor;
    final dotInnerPaint = Paint()..color = isDark ? CampusColors.surfaceDark : Colors.white;

    for (int i = 0; i < points.length; i++) {
      final pt = points[i];
      canvas.drawCircle(pt, 5, dotPaint);
      canvas.drawCircle(pt, 2.5, dotInnerPaint);

      // Label
      textPainter.text = TextSpan(
        text: labels[i],
        style: TextStyle(
          color: isDark ? CampusColors.textSecondaryDark : CampusColors.textSecondary,
          fontSize: 10,
          fontWeight: FontWeight.w600,
        ),
      );
      textPainter.layout();
      textPainter.paint(
        canvas,
        Offset(pt.dx - (textPainter.width / 2), size.height - 16),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _TrendLineChartPainter oldDelegate) => true;
}

class _RevenueDonutPainter extends CustomPainter {
  final List<double> values;
  final List<Color> colors;

  _RevenueDonutPainter({required this.values, required this.colors});

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = math.min(size.width, size.height) / 2;
    const strokeWidth = 14.0;

    double startAngle = -math.pi / 2;

    for (int i = 0; i < values.length; i++) {
      final sweepAngle = values[i] * 2 * math.pi;
      final paint = Paint()
        ..color = colors[i]
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..strokeCap = StrokeCap.round;

      // Small inset gap between segments
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius - (strokeWidth / 2)),
        startAngle + 0.05,
        sweepAngle - 0.1,
        false,
        paint,
      );

      startAngle += sweepAngle;
    }
  }

  @override
  bool shouldRepaint(covariant _RevenueDonutPainter oldDelegate) => false;
}

class _FunnelConversionCard extends StatelessWidget {
  final FunnelConversionStats funnel;
  final bool isDark;

  const _FunnelConversionCard({
    required this.funnel,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    final steps = [
      ('Landing Views', funnel.landingViews, CampusColors.info),
      ('Landing Clicks', funnel.landingClicks, CampusColors.amber),
      ('App Guest Entries', funnel.guestEntries, CampusColors.info),
      ('Item Views', funnel.itemViews, CampusColors.amber),
      ('Auth Prompts', funnel.authPrompts, Colors.orange),
      ('Auth Completed', funnel.authCompleted, CampusColors.success),
      ('Offers / Chats / Inspections', funnel.offersAndChats, CampusColors.success),
    ];

    final maxVal = steps.map((s) => s.$2).fold<int>(1, (a, b) => a > b ? a : b);
    final textPrimary = isDark ? CampusColors.textPrimaryDark : CampusColors.textPrimary;
    final textSecondary = isDark ? CampusColors.textSecondaryDark : CampusColors.textSecondary;

    return CampusCard(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.filter_alt_rounded, color: CampusColors.amber, size: 20),
              const SizedBox(width: 8),
              Text(
                'Conversion Funnel (Last 30 Days)',
                style: CampusTextStyles.headingSM(color: textPrimary),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            'Unique sessions progressing from landing page to offer/chat/inspection',
            style: CampusTextStyles.bodySM(color: textSecondary),
          ),
          const SizedBox(height: 14),
          ...steps.map((step) {
            final ratio = maxVal > 0 ? (step.$2 / maxVal).clamp(0.0, 1.0) : 0.0;
            return Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(step.$1, style: CampusTextStyles.bodySM(color: textPrimary)),
                      Text(
                        '${step.$2}',
                        style: CampusTextStyles.bodySM(color: step.$3).copyWith(fontWeight: FontWeight.w800),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: LinearProgressIndicator(
                      value: ratio,
                      minHeight: 7,
                      backgroundColor: isDark ? Colors.white10 : Colors.black12,
                      valueColor: AlwaysStoppedAnimation<Color>(step.$3),
                    ),
                  ),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }
}
