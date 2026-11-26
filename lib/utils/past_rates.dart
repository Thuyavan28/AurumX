import '../models/app_settings.dart';
import '../models/historical_price.dart';

/// Yearly snapshot of Gold and Silver prices for historical comparison.
class PastYearRate {
  const PastYearRate({
    required this.year,
    required this.goldPerOunce,
    required this.silverPerOunce,
    required this.goldChangePct,
    required this.silverChangePct,
  });

  final int year;
  final double? goldPerOunce;
  final double? silverPerOunce;
  final double? goldChangePct;
  final double? silverChangePct;

  double? goldInUnit(PriceUnit unit) =>
      goldPerOunce == null ? null : unit.convertFromOunce(goldPerOunce!);

  double? silverInUnit(PriceUnit unit) =>
      silverPerOunce == null ? null : unit.convertFromOunce(silverPerOunce!);
}

/// Builds a descending year-by-year table from MAX history series.
List<PastYearRate> computePastYearRates({
  required HistorySeries? gold,
  required HistorySeries? silver,
}) {
  final goldByYear = _latestClosePerYear(gold);
  final silverByYear = _latestClosePerYear(silver);
  final years = <int>{...goldByYear.keys, ...silverByYear.keys}.toList()
    ..sort((a, b) => b.compareTo(a));

  final rows = <PastYearRate>[];
  for (var i = 0; i < years.length; i++) {
    final year = years[i];
    final prevYear = year - 1;
    final g = goldByYear[year];
    final s = silverByYear[year];
    final gPrev = goldByYear[prevYear];
    final sPrev = silverByYear[prevYear];

    rows.add(
      PastYearRate(
        year: year,
        goldPerOunce: g,
        silverPerOunce: s,
        goldChangePct: (g != null && gPrev != null && gPrev > 0)
            ? (g - gPrev) / gPrev * 100
            : null,
        silverChangePct: (s != null && sPrev != null && sPrev > 0)
            ? (s - sPrev) / sPrev * 100
            : null,
      ),
    );
  }
  return rows;
}

Map<int, double> _latestClosePerYear(HistorySeries? series) {
  if (series == null || series.points.isEmpty) return const {};
  final byYear = <int, Candle>{};
  for (final candle in series.points) {
    if (candle.close <= 0) continue;
    final year = candle.time.year;
    final existing = byYear[year];
    if (existing == null || candle.time.isAfter(existing.time)) {
      byYear[year] = candle;
    }
  }
  return {
    for (final entry in byYear.entries) entry.key: entry.value.close,
  };
}
