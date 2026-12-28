import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:intl/intl.dart' hide TextDirection;
import '../core/theme/evolio_colors.dart';
import 'evopace_model.dart';

enum EvoPaceChartMetric { distance, steps }

class EvoPaceProgressChart extends StatefulWidget {
  const EvoPaceProgressChart({
    super.key,
    required this.monthStats,
    required this.todayLocalDate,
  });

  final EvoPaceMonthStats monthStats;
  final String todayLocalDate;

  @override
  State<EvoPaceProgressChart> createState() => _EvoPaceProgressChartState();
}

class _EvoPaceProgressChartState extends State<EvoPaceProgressChart> {
  EvoPaceChartMetric _metric = EvoPaceChartMetric.distance;
  int? _selectedIndex;

  @override
  void didUpdateWidget(covariant EvoPaceProgressChart oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.monthStats.month != widget.monthStats.month ||
        oldWidget.monthStats.year != widget.monthStats.year) {
      _selectedIndex = null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.evolioColors;
    final series = widget.monthStats.dailySeries;
    final delta = widget.monthStats.distanceDeltaPercent;

    int activeIdx = _selectedIndex ?? -1;
    if (activeIdx < 0 && series.isNotEmpty) {
      final todayIdx =
          series.indexWhere((e) => e.localDate == widget.todayLocalDate);
      if (todayIdx >= 0) {
        activeIdx = todayIdx;
      } else {
        for (var i = series.length - 1; i >= 0; i--) {
          if (series[i].distanceMeters > 0 || series[i].steps > 0) {
            activeIdx = i;
            break;
          }
        }
        if (activeIdx < 0) activeIdx = series.length - 1;
      }
    }

    final activePoint =
        (activeIdx >= 0 && activeIdx < series.length) ? series[activeIdx] : null;
    final activeDateLabel = activePoint != null && activePoint.localDate.isNotEmpty
        ? DateFormat('d MMM').format(
            DateTime.tryParse(activePoint.localDate) ?? DateTime.now(),
          )
        : '';

    final deltaPositive = (delta ?? 0) >= 0;
    final deltaText = delta == null
        ? 'No prior month'
        : '${deltaPositive ? '+' : ''}${delta.toStringAsFixed(1)}% vs prev mo';

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: colors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'MONTHLY PROGRESS',
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                            color: colors.mutedText,
                            letterSpacing: 0.9,
                            fontWeight: FontWeight.w700,
                          ),
                    ),
                    const SizedBox(height: 3),
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: delta == null
                                ? colors.elevatedSurface
                                : (deltaPositive
                                    ? colors.success.withValues(alpha: 0.14)
                                    : colors.failure.withValues(alpha: 0.14)),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            deltaText,
                            style: Theme.of(context)
                                .textTheme
                                .labelSmall
                                ?.copyWith(
                                  color: delta == null
                                      ? colors.secondaryText
                                      : (deltaPositive
                                          ? (colors.isDark
                                              ? colors.accent
                                              : colors.success)
                                          : colors.failure),
                                  fontWeight: FontWeight.w700,
                                  fontSize: 10.5,
                                ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(
                  color: colors.elevatedSurface,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: colors.border),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _ChartTogglePill(
                      label: 'km',
                      selected: _metric == EvoPaceChartMetric.distance,
                      onTap: () => setState(
                          () => _metric = EvoPaceChartMetric.distance),
                    ),
                    _ChartTogglePill(
                      label: 'steps',
                      selected: _metric == EvoPaceChartMetric.steps,
                      onTap: () =>
                          setState(() => _metric = EvoPaceChartMetric.steps),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (activePoint != null) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                Text(
                  activeDateLabel,
                  style: Theme.of(context).textTheme.labelMedium?.copyWith(
                        color: colors.secondaryText,
                        fontWeight: FontWeight.w700,
                      ),
                ),
                const SizedBox(width: 8),
                Text(
                  _metric == EvoPaceChartMetric.distance
                      ? '${activePoint.distanceKm.toStringAsFixed(2)} km'
                      : '${StridioFormat.steps(activePoint.steps)} steps',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        color:
                            colors.isDark ? colors.accent : colors.primaryText,
                        fontWeight: FontWeight.w800,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                ),
                const SizedBox(width: 8),
                Text(
                  _metric == EvoPaceChartMetric.distance
                      ? '· ${StridioFormat.steps(activePoint.steps)} steps'
                      : '· ${activePoint.distanceKm.toStringAsFixed(2)} km',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
          ],
          const SizedBox(height: 12),
          if (series.isEmpty)
            SizedBox(
              height: 140,
              child: Center(
                child: Text(
                  'No sessions logged this month.',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
            )
          else
            LayoutBuilder(
              builder: (context, constraints) {
                final width = constraints.maxWidth;
                return GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTapDown: (d) => _selectAtX(d.localPosition.dx, width, series.length),
                  onHorizontalDragUpdate: (d) =>
                      _selectAtX(d.localPosition.dx, width, series.length),
                  child: SizedBox(
                    height: 152,
                    width: double.infinity,
                    child: CustomPaint(
                      painter: _TrendChartPainter(
                        series: series,
                        metric: _metric,
                        selectedIndex: activeIdx,
                        todayLocalDate: widget.todayLocalDate,
                        accentColor: colors.isDark
                            ? EvolioColors.limeGreen
                            : colors.accent,
                        gridColor: colors.border,
                        labelColor: colors.mutedText,
                        mutedBarColor: colors.isDark
                            ? Colors.white.withValues(alpha: 0.12)
                            : colors.neutralCalendar,
                      ),
                    ),
                  ),
                );
              },
            ),
        ],
      ),
    );
  }

  void _selectAtX(double dx, double width, int count) {
    if (count <= 0 || width <= 0) return;
    const leftPad = 34.0;
    final chartW = math.max(1.0, width - leftPad - 6.0);
    final rel = ((dx - leftPad) / chartW).clamp(0.0, 0.9999);
    final idx = (rel * count).floor().clamp(0, count - 1);
    if (_selectedIndex != idx) {
      setState(() => _selectedIndex = idx);
    }
  }
}

class _ChartTogglePill extends StatelessWidget {
  const _ChartTogglePill({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.evolioColors;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: selected ? colors.accent : Colors.transparent,
          borderRadius: BorderRadius.circular(999),
        ),
        child: Text(
          label,
          style: Theme.of(context).textTheme.labelSmall?.copyWith(
                color: selected ? colors.accentText : colors.secondaryText,
                fontWeight: FontWeight.w700,
              ),
        ),
      ),
    );
  }
}

class _TrendChartPainter extends CustomPainter {
  const _TrendChartPainter({
    required this.series,
    required this.metric,
    required this.selectedIndex,
    required this.todayLocalDate,
    required this.accentColor,
    required this.gridColor,
    required this.labelColor,
    required this.mutedBarColor,
  });

  final List<EvoPaceDailyPoint> series;
  final EvoPaceChartMetric metric;
  final int selectedIndex;
  final String todayLocalDate;
  final Color accentColor;
  final Color gridColor;
  final Color labelColor;
  final Color mutedBarColor;

  double _val(EvoPaceDailyPoint p) =>
      metric == EvoPaceChartMetric.distance ? p.distanceKm : p.steps.toDouble();

  @override
  void paint(Canvas canvas, Size size) {
    if (series.isEmpty) return;
    const leftPad = 34.0;
    const rightPad = 6.0;
    const topPad = 10.0;
    const bottomPad = 20.0;

    final chartW = math.max(1.0, size.width - leftPad - rightPad);
    final chartH = math.max(1.0, size.height - topPad - bottomPad);

    var maxVal = 0.0;
    for (final p in series) {
      final v = _val(p);
      if (v > maxVal) maxVal = v;
    }
    if (maxVal <= 0) {
      maxVal = metric == EvoPaceChartMetric.distance ? 5.0 : 5000.0;
    } else {
      maxVal *= 1.15;
    }

    // Horizontal reference grid + axis values
    final gridPaint = Paint()
      ..color = gridColor.withValues(alpha: 0.7)
      ..strokeWidth = 0.8;

    for (var i = 0; i <= 2; i++) {
      final frac = i / 2.0;
      final y = topPad + chartH * (1.0 - frac);
      canvas.drawLine(
        Offset(leftPad, y),
        Offset(size.width - rightPad, y),
        gridPaint,
      );

      final tickVal = maxVal * frac;
      final tickLabel = metric == EvoPaceChartMetric.distance
          ? (tickVal >= 10
              ? tickVal.toStringAsFixed(0)
              : tickVal.toStringAsFixed(1))
          : (tickVal >= 1000
              ? '${(tickVal / 1000).toStringAsFixed(tickVal >= 10000 ? 0 : 1)}k'
              : tickVal.toStringAsFixed(0));

      final tp = TextPainter(
        text: TextSpan(
          text: tickLabel,
          style: TextStyle(
            color: labelColor,
            fontSize: 9.5,
            fontWeight: FontWeight.w600,
          ),
        ),
        textDirection: TextDirection.ltr,
      );
      tp.layout();
      tp.paint(canvas, Offset(0, y - tp.height / 2));
    }

    final n = series.length;
    final slotW = chartW / n;
    final barW = math.max(2.5, math.min(9.0, slotW * 0.56));
    final points = <Offset>[];

    for (var i = 0; i < n; i++) {
      final pt = series[i];
      final v = _val(pt);
      final frac = (v / maxVal).clamp(0.0, 1.0);
      final barH = math.max(v > 0 ? 4.0 : 2.0, frac * chartH);
      final cx = leftPad + slotW * (i + 0.5);
      final topY = topPad + chartH - barH;
      final isSelected = i == selectedIndex;
      final isToday = pt.localDate == todayLocalDate;

      final rrect = RRect.fromRectAndCorners(
        Rect.fromLTWH(cx - barW / 2, topY, barW, barH),
        topLeft: Radius.circular(barW / 2),
        topRight: Radius.circular(barW / 2),
      );

      final barPaint = Paint()
        ..color = isSelected
            ? accentColor
            : (v > 0
                ? accentColor.withValues(alpha: isToday ? 0.85 : 0.42)
                : mutedBarColor);
      canvas.drawRRect(rrect, barPaint);
      points.add(Offset(cx, topPad + chartH - frac * chartH));

      // X-axis day labels on 1, 8, 15, 22, last
      if (pt.day == 1 || pt.day == 8 || pt.day == 15 || pt.day == 22 || i == n - 1) {
        final dayTp = TextPainter(
          text: TextSpan(
            text: '${pt.day}',
            style: TextStyle(
              color: isSelected ? accentColor : labelColor,
              fontSize: 9.5,
              fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        dayTp.paint(
          canvas,
          Offset(cx - dayTp.width / 2, topPad + chartH + 5),
        );
      }
    }

    // Smooth trend line overlay over active values
    if (points.length >= 2) {
      final linePath = Path()..moveTo(points.first.dx, points.first.dy);
      for (var i = 1; i < points.length; i++) {
        final p0 = points[i - 1];
        final p1 = points[i];
        final midX = (p0.dx + p1.dx) / 2;
        linePath.cubicTo(midX, p0.dy, midX, p1.dy, p1.dx, p1.dy);
      }
      canvas.drawPath(
        linePath,
        Paint()
          ..color = accentColor.withValues(alpha: 0.72)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.6
          ..strokeCap = StrokeCap.round,
      );
    }

    if (selectedIndex >= 0 && selectedIndex < points.length) {
      final sel = points[selectedIndex];
      canvas.drawCircle(
        sel,
        4.2,
        Paint()..color = accentColor,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _TrendChartPainter oldDelegate) =>
      oldDelegate.series != series ||
      oldDelegate.metric != metric ||
      oldDelegate.selectedIndex != selectedIndex ||
      oldDelegate.accentColor != accentColor;
}
