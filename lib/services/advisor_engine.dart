import 'dart:math' as math;

import '../models/advisor.dart';
import '../models/historical_price.dart';
import '../models/metal.dart';
import '../models/prediction.dart';
import '../utils/indicators.dart';

/// Explainable buy-timing heuristic.
///
/// It is deliberately simple and fully documented: every indicator has a
/// weight, and the final category is derived from the weighted score. It is
/// NOT a recommendation to trade.
class AdvisorEngine {
  const AdvisorEngine();

  AdvisorInsight analyze({
    required Metal metal,
    required HistorySeries series,
    required double currentUsdPerOz,
  }) {
    final closes = series.closes.where((value) => value > 0).toList();
    if (closes.length < 30) {
      throw PredictionException(
        'At least 30 daily prices are needed for the buy advisor.',
        dataPoints: closes.length,
      );
    }

    final percentile = Indicators.percentileRank(closes, currentUsdPerOz);
    final rsi = Indicators.rsi(closes, period: 14) ?? 50;
    final sma50 = Indicators.sma(closes, 50) ?? Indicators.sma(closes, 20);
    final smaDeviation = sma50 == null || sma50 <= 0
        ? 0.0
        : (currentUsdPerOz - sma50) / sma50 * 100;

    final momentumWindow = math.min(30, closes.length - 1);
    final past = closes[closes.length - 1 - momentumWindow];
    final momentum = past > 0
        ? (currentUsdPerOz - past) / past * 100
        : 0.0;

    // --- score components, each 0 (cheap) .. 100 (expensive) ---------------
    final percentileScore = percentile;

    final rsiScore = Indicators.clamp(rsi, 0, 100);

    // 50-day average: -10% below -> 0, +10% above -> 100.
    final smaScore = Indicators.clamp(50 + smaDeviation * 5, 0, 100);

    // 30-day momentum: -10% -> 0, +10% -> 100.
    final momentumScore = Indicators.clamp(50 + momentum * 5, 0, 100);

    final volatility = Indicators.annualizedVolatility(closes);
    final drawdown = Indicators.maxDrawdownPct(closes);

    final score = percentileScore * 0.40 +
        rsiScore * 0.25 +
        smaScore * 0.20 +
        momentumScore * 0.15;

    final category = score < 38
        ? AdvisorCategory.opportunity
        : (score > 62 ? AdvisorCategory.elevated : AdvisorCategory.wait);

    // Agreement between components raises confidence.
    final components = [percentileScore, rsiScore, smaScore, momentumScore];
    final mean = components.reduce((a, b) => a + b) / components.length;
    final spread = math.sqrt(
      components.fold<double>(0, (sum, value) => sum + math.pow(value - mean, 2)) /
          components.length,
    );
    ConfidenceLevel confidence;
    if (closes.length >= 180 && spread < 18) {
      confidence = ConfidenceLevel.high;
    } else if (closes.length >= 90 && spread < 30) {
      confidence = ConfidenceLevel.medium;
    } else {
      confidence = ConfidenceLevel.low;
    }

    final levels = _levels(series.points, currentUsdPerOz);
    final bandHalf = math.max(currentUsdPerOz * 0.012, (levels.resistance - levels.support) * 0.25);

    final reasons = <String>[
      _percentileReason(percentile),
      _rsiReason(rsi),
      _smaReason(smaDeviation, sma50),
      _momentumReason(momentum, momentumWindow),
      if (volatility != null)
        'Annualised volatility is about ${volatility.toStringAsFixed(1)}% '
            '${volatility > 25 ? '— swings have been large.' : '— moves have been relatively contained.'}',
      'Worst peak-to-trough decline in this window was '
          '${drawdown.toStringAsFixed(1)}%.',
    ];

    final summary = _summary(category, score, metal);

    return AdvisorInsight(
      metal: metal,
      category: category,
      score: score,
      confidence: confidence,
      summary: summary,
      reasons: reasons,
      indicators: [
        AdvisorIndicator(
          label: 'Price percentile',
          value: '${percentile.toStringAsFixed(0)}th of range',
          score: percentileScore,
          note: 'Where today sits between the lowest and highest close.',
        ),
        AdvisorIndicator(
          label: 'RSI (14 days)',
          value: rsi.toStringAsFixed(0),
          score: rsiScore,
          note: rsi > 70
              ? 'Above 70 is often called overbought.'
              : (rsi < 30
                  ? 'Below 30 is often called oversold.'
                  : 'Between 30 and 70 is neutral.'),
        ),
        AdvisorIndicator(
          label: 'vs 50-day average',
          value: '${smaDeviation >= 0 ? '+' : ''}${smaDeviation.toStringAsFixed(1)}%',
          score: smaScore,
          note: 'Distance from the 50-day simple moving average.',
        ),
        AdvisorIndicator(
          label: '30-day momentum',
          value: '${momentum >= 0 ? '+' : ''}${momentum.toStringAsFixed(1)}%',
          score: momentumScore,
          note: 'Change over roughly the last month.',
        ),
      ],
      monitoringLowUsdPerOz: math.max(0, currentUsdPerOz - bandHalf),
      monitoringHighUsdPerOz: currentUsdPerOz + bandHalf,
      supportUsdPerOz: levels.support,
      resistanceUsdPerOz: levels.resistance,
      pricePercentile: percentile,
      lastAnalyzed: DateTime.now(),
      dataPoints: closes.length,
    );
  }

  ({double support, double resistance}) _levels(
    List<Candle> candles,
    double current,
  ) {
    final cutoff = candles.last.time.subtract(const Duration(days: 30));
    final window = candles.where((candle) => candle.time.isAfter(cutoff));
    if (window.isEmpty) {
      return (
        support: current * 0.97,
        resistance: current * 1.03,
      );
    }
    var support = window.map((candle) => candle.low).reduce(math.min);
    var resistance = window.map((candle) => candle.high).reduce(math.max);
    if (support >= current) support = current * 0.98;
    if (resistance <= current) resistance = current * 1.02;
    return (support: support, resistance: resistance);
  }

  String _percentileReason(double percentile) {
    if (percentile < 20) {
      return 'Today is in the cheapest ${percentile.toStringAsFixed(0)}% of '
          'the last year of closes.';
    }
    if (percentile > 80) {
      return 'Today is in the most expensive '
          '${(100 - percentile).toStringAsFixed(0)}% of the last year of closes.';
    }
    return 'Today sits near the middle of the last year of closes '
        '(${percentile.toStringAsFixed(0)}th percentile).';
  }

  String _rsiReason(double rsi) {
    if (rsi >= 70) return 'RSI ${rsi.toStringAsFixed(0)} — momentum is stretched.';
    if (rsi <= 30) return 'RSI ${rsi.toStringAsFixed(0)} — selling pressure has been heavy.';
    return 'RSI ${rsi.toStringAsFixed(0)} — momentum is neither stretched nor washed out.';
  }

  String _smaReason(double deviation, double? sma50) {
    if (sma50 == null) return 'Not enough data for a 50-day average.';
    if (deviation > 2) {
      return 'Price is ${deviation.toStringAsFixed(1)}% above its 50-day average.';
    }
    if (deviation < -2) {
      return 'Price is ${deviation.abs().toStringAsFixed(1)}% below its 50-day average.';
    }
    return 'Price is close to its 50-day average.';
  }

  String _momentumReason(double momentum, int window) {
    final direction = momentum >= 0 ? 'gained' : 'lost';
    return 'Over the last $window sessions it has $direction '
        '${momentum.abs().toStringAsFixed(1)}%.';
  }

  String _summary(AdvisorCategory category, double score, Metal metal) {
    switch (category) {
      case AdvisorCategory.opportunity:
        return '${metal.label} looks relatively inexpensive versus its own '
            'recent history. A staged purchase — rather than one large buy — '
            'is a common way to limit timing risk.';
      case AdvisorCategory.elevated:
        return '${metal.label} looks relatively expensive versus its own '
            'recent history. Waiting for a pullback is reasonable, but prices '
            'can keep rising, so this is not a prediction.';
      case AdvisorCategory.wait:
        return '${metal.label} is mid-range on most measures. There is no '
            'strong timing signal in either direction right now.';
    }
  }
}
