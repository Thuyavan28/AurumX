import 'package:fl_chart/fl_chart.dart';
import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';

import '../models/app_settings.dart';
import '../utils/app_colors.dart';
import '../utils/price_formatter.dart';

class ChartPoint {
  const ChartPoint(this.time, this.value);

  final DateTime time;
  final double value;
}

class ChartSeries {
  const ChartSeries({
    required this.points,
    required this.color,
    this.width = 2.2,
    this.dashed = false,
    this.area = false,
    this.dots = false,
  });

  final List<ChartPoint> points;
  final Color color;
  final double width;
  final bool dashed;
  final bool area;
  final bool dots;
}

class ChartBand {
  const ChartBand({required this.lower, required this.upper});

  final List<ChartPoint> lower;
  final List<ChartPoint> upper;
}

/// Shared line chart with touch tooltips and horizontal pinch-zoom.
class PriceChart extends StatelessWidget {
  const PriceChart({
    super.key,
    required this.series,
    required this.currency,
    this.unit = PriceUnit.gram,
    this.grams,
    this.band,
    this.height = 260,
    this.intraday = false,
    this.showAxes = true,
    this.animate = true,
    this.percent = false,
  });

  final List<ChartSeries> series;
  final String currency;
  final PriceUnit unit;
  final bool? grams;
  final ChartBand? band;
  final double height;
  final bool intraday;
  final bool showAxes;
  final bool animate;
  final bool percent;

  PriceUnit get _effectiveUnit =>
      grams == null ? unit : (grams! ? PriceUnit.gram : PriceUnit.troyOunce);

  double _convert(double value) =>
      percent ? value : _effectiveUnit.convertFromOunce(value);

  String _axisLabel(double value) => percent
      ? '${value.toStringAsFixed(1)}%'
      : PriceFormatter.compact(value, currency);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isLight = theme.brightness == Brightness.light;
    final all = <double>[];
    var minX = double.infinity;
    var maxX = -double.infinity;

    final bars = <LineChartBarData>[];
    for (final item in series) {
      if (item.points.length < 2) {
        bars.add(
          LineChartBarData(
            spots: const [FlSpot(0, 0)],
            show: false,
          ),
        );
        continue;
      }
      final spots = <FlSpot>[];
      for (final point in item.points) {
        final x = point.time.millisecondsSinceEpoch.toDouble();
        final y = _convert(point.value);
        if (!y.isFinite) continue;
        spots.add(FlSpot(x, y));
        all.add(y);
        if (x < minX) minX = x;
        if (x > maxX) maxX = x;
      }
      bars.add(
        LineChartBarData(
          spots: spots,
          isCurved: spots.length > 3 && spots.length < 400,
          curveSmoothness: 0.12,
          preventCurveOverShooting: true,
          color: item.dashed ? item.color.withValues(alpha: 0.8) : item.color,
          barWidth: item.width,
          dashArray: item.dashed ? const [5, 4] : null,
          isStrokeCapRound: true,
          dotData: FlDotData(
            show: item.dots,
            getDotPainter: (spot, percent, bar, index) => FlDotCirclePainter(
              radius: 2.6,
              color: item.color,
              strokeWidth: 1,
              strokeColor: theme.colorScheme.surface,
            ),
          ),
          belowBarData: BarAreaData(
            show: item.area,
            color: item.color.withValues(alpha: isLight ? 0.13 : 0.15),
          ),
        ),
      );
    }

    if (band != null) {
      final lowerSpots = <FlSpot>[];
      final upperSpots = <FlSpot>[];
      for (final point in band!.lower) {
        final y = _convert(point.value);
        if (!y.isFinite) continue;
        lowerSpots.add(
          FlSpot(point.time.millisecondsSinceEpoch.toDouble(), y),
        );
        all.add(y);
      }
      for (final point in band!.upper) {
        final y = _convert(point.value);
        if (!y.isFinite) continue;
        upperSpots.add(
          FlSpot(point.time.millisecondsSinceEpoch.toDouble(), y),
        );
        all.add(y);
      }
      if (lowerSpots.length > 1 && upperSpots.length > 1) {
        bars.add(
          LineChartBarData(
            spots: lowerSpots,
            color: Colors.transparent,
            barWidth: 0,
            dotData: const FlDotData(show: false),
          ),
        );
        bars.add(
          LineChartBarData(
            spots: upperSpots,
            color: series.isEmpty
                ? AppColors.gold.withValues(alpha: 0.5)
                : series.first.color.withValues(alpha: 0.55),
            barWidth: 1,
            dashArray: const [3, 4],
            dotData: const FlDotData(show: false),
          ),
        );
      }
    }

    if (all.isEmpty || !minX.isFinite || !maxX.isFinite || maxX <= minX) {
      return SizedBox(
        height: height,
        child: Center(
          child: Text(
            'No chart data available',
            style: theme.textTheme.bodySmall,
          ),
        ),
      );
    }

    var minY = all.reduce((a, b) => a < b ? a : b);
    var maxY = all.reduce((a, b) => a > b ? a : b);
    final padding = (maxY - minY).abs() < 1e-9
        ? (maxY.abs() * 0.02 + 1)
        : (maxY - minY) * 0.10;
    minY -= padding;
    maxY += padding;

    final accent = series.isNotEmpty ? series.first.color : AppColors.gold;
    final labelStyle = theme.textTheme.bodySmall?.copyWith(
      fontSize: 9,
      color: theme.colorScheme.onSurface.withValues(alpha: 0.5),
    );

    final xInterval = (maxX - minX) / 4;

    return SizedBox(
      height: height,
      child: LineChart(
        LineChartData(
          minX: minX,
          maxX: maxX,
          minY: minY,
          maxY: maxY,
          clipData: const FlClipData.all(),
          lineBarsData: bars,
          betweenBarsData: band != null && bars.length >= 2
              ? [
                  BetweenBarsData(
                    fromIndex: bars.length - 2,
                    toIndex: bars.length - 1,
                    color: accent.withValues(alpha: 0.14),
                  ),
                ]
              : const [],
          gridData: FlGridData(
            show: true,
            drawVerticalLine: false,
            horizontalInterval: (maxY - minY) / 4,
            getDrawingHorizontalLine: (value) => FlLine(
              color: theme.colorScheme.onSurface.withValues(alpha: 0.055),
              strokeWidth: 1,
            ),
          ),
          borderData: FlBorderData(show: false),
          titlesData: FlTitlesData(
            show: showAxes,
            topTitles: const AxisTitles(
              sideTitles: SideTitles(showTitles: false),
            ),
            rightTitles: const AxisTitles(
              sideTitles: SideTitles(showTitles: false),
            ),
            leftTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: showAxes,
                reservedSize: 46,
                interval: (maxY - minY) / 4,
                getTitlesWidget: (value, meta) {
                  if (value <= minY || value >= maxY) {
                    return const SizedBox.shrink();
                  }
                  return Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: Text(
                      _axisLabel(value),
                      textAlign: TextAlign.right,
                      style: labelStyle,
                    ),
                  );
                },
              ),
            ),
            bottomTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: showAxes,
                reservedSize: 26,
                interval: xInterval,
                getTitlesWidget: (value, meta) {
                  if (value < minX || value > maxX) {
                    return const SizedBox.shrink();
                  }
                  final time = DateTime.fromMillisecondsSinceEpoch(
                    value.toInt(),
                  );
                  final label = intraday
                      ? DateFormat('HH:mm').format(time)
                      : (maxX - minX > 1000 * 60 * 60 * 24 * 400
                          ? DateFormat('MMM yy').format(time)
                          : DateFormat('d MMM').format(time));
                  return Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(label, style: labelStyle),
                  );
                },
              ),
            ),
          ),
          lineTouchData: LineTouchData(
            enabled: true,
            touchTooltipData: LineTouchTooltipData(
              fitInsideHorizontally: true,
              fitInsideVertically: true,
              maxContentWidth: 170,
              tooltipBorderRadius: BorderRadius.circular(12),
              tooltipPadding:
                  const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              getTooltipColor: (spot) => isLight
                  ? Colors.white
                  : const Color(0xFF1B2028),
              getTooltipItems: (touchedSpots) {
                return touchedSpots.map((spot) {
                  if (spot.barIndex != 0) return null;
                  final time = DateTime.fromMillisecondsSinceEpoch(
                    spot.x.toInt(),
                  );
                  final dateLabel = intraday
                      ? PriceFormatter.dateTime(time)
                      : PriceFormatter.date(time);
                  final valueLabel = percent
                      ? PriceFormatter.percent(spot.y)
                      : PriceFormatter.money(spot.y, currency);
                  return LineTooltipItem(
                    '$valueLabel\n',
                    TextStyle(
                      color: accent,
                      fontWeight: FontWeight.w800,
                      fontSize: 13,
                    ),
                    children: [
                      TextSpan(
                        text: percent
                            ? dateLabel
                            : '$dateLabel · ${_effectiveUnit.pillLabel}',
                        style: TextStyle(
                          color: theme.colorScheme.onSurface
                              .withValues(alpha: 0.6),
                          fontWeight: FontWeight.w500,
                          fontSize: 10,
                        ),
                      ),
                    ],
                  );
                }).toList();
              },
            ),
            getTouchedSpotIndicator: (barData, spotIndexes) {
              return spotIndexes.map((index) {
                return TouchedSpotIndicatorData(
                  FlLine(
                    color: accent.withValues(alpha: 0.35),
                    strokeWidth: 1,
                    dashArray: const [4, 4],
                  ),
                  FlDotData(
                    getDotPainter: (spot, percent, bar, i) =>
                        FlDotCirclePainter(
                      radius: 4,
                      color: accent,
                      strokeWidth: 2,
                      strokeColor: theme.colorScheme.surface,
                    ),
                  ),
                );
              }).toList();
            },
          ),
        ),
        duration: animate ? const Duration(milliseconds: 350) : Duration.zero,
        transformationConfig: const FlTransformationConfig(
          scaleAxis: FlScaleAxis.horizontal,
          minScale: 1,
          maxScale: 12,
          panEnabled: true,
          scaleEnabled: true,
        ),
      ),
    );
  }
}
