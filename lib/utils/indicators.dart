import 'dart:math' as math;

import '../models/historical_price.dart';

/// Small, dependency-free market statistics used by the advisor and charts.
class Indicators {
  Indicators._();

  static double clamp(double value, double min, double max) =>
      value < min ? min : (value > max ? max : value);

  /// Latest simple moving average of [period] closes ending at [endIndex].
  static double? sma(List<double> values, int period, {int? endIndex}) {
    if (values.isEmpty || period <= 0) return null;
    final end = endIndex ?? values.length - 1;
    if (end < period - 1) return null;
    var sum = 0.0;
    for (var i = end - period + 1; i <= end; i++) {
      sum += values[i];
    }
    return sum / period;
  }

  static List<double?> smaSeries(List<double> values, int period) {
    final result = List<double?>.filled(values.length, null);
    if (period <= 0) return result;
    var sum = 0.0;
    for (var i = 0; i < values.length; i++) {
      sum += values[i];
      if (i >= period) sum -= values[i - period];
      if (i >= period - 1) result[i] = sum / period;
    }
    return result;
  }

  /// Wilder's RSI, 0..100. Returns null when there is not enough data.
  static double? rsi(List<double> closes, {int period = 14}) {
    if (closes.length <= period) return null;
    var gains = 0.0;
    var losses = 0.0;
    for (var i = 1; i <= period; i++) {
      final change = closes[i] - closes[i - 1];
      if (change >= 0) {
        gains += change;
      } else {
        losses -= change;
      }
    }
    var avgGain = gains / period;
    var avgLoss = losses / period;
    for (var i = period + 1; i < closes.length; i++) {
      final change = closes[i] - closes[i - 1];
      final gain = change > 0 ? change : 0.0;
      final loss = change < 0 ? -change : 0.0;
      avgGain = (avgGain * (period - 1) + gain) / period;
      avgLoss = (avgLoss * (period - 1) + loss) / period;
    }
    if (avgLoss == 0) return 100;
    final rs = avgGain / avgLoss;
    return 100 - (100 / (1 + rs));
  }

  /// Percentile (0..100) of [value] within [values].
  static double percentileRank(List<double> values, double value) {
    if (values.isEmpty) return 50;
    final below = values.where((item) => item <= value).length;
    return below / values.length * 100;
  }

  static double stdDev(List<double> values) {
    if (values.length < 2) return 0;
    final mean = values.reduce((a, b) => a + b) / values.length;
    final variance = values.fold<double>(
          0,
          (total, value) => total + math.pow(value - mean, 2).toDouble(),
        ) /
        (values.length - 1);
    return math.sqrt(variance);
  }

  static List<double> logReturns(List<double> closes) {
    final returns = <double>[];
    for (var i = 1; i < closes.length; i++) {
      if (closes[i - 1] > 0 && closes[i] > 0) {
        returns.add(math.log(closes[i] / closes[i - 1]));
      }
    }
    return returns;
  }

  /// Annualised volatility in percent, from the last [window] daily closes.
  static double? annualizedVolatility(List<double> closes, {int window = 30}) {
    if (closes.length < 3) return null;
    final tail = closes.length > window + 1
        ? closes.sublist(closes.length - window - 1)
        : closes;
    final returns = logReturns(tail);
    if (returns.length < 2) return null;
    return stdDev(returns) * math.sqrt(252) * 100;
  }

  /// Maximum drawdown from a running peak, in percent (<= 0).
  static double maxDrawdownPct(List<double> closes) {
    if (closes.isEmpty) return 0;
    var peak = closes.first;
    var worst = 0.0;
    for (final close in closes) {
      if (close > peak) peak = close;
      if (peak > 0) {
        final drawdown = (close - peak) / peak * 100;
        if (drawdown < worst) worst = drawdown;
      }
    }
    return worst;
  }

  static double? swingLow(List<Candle> candles, {int days = 30}) {
    if (candles.isEmpty) return null;
    final cutoff = candles.last.time.subtract(Duration(days: days));
    final window = candles.where((candle) => candle.time.isAfter(cutoff));
    if (window.isEmpty) return null;
    return window.map((candle) => candle.low).reduce(math.min);
  }

  static double? swingHigh(List<Candle> candles, {int days = 30}) {
    if (candles.isEmpty) return null;
    final cutoff = candles.last.time.subtract(Duration(days: days));
    final window = candles.where((candle) => candle.time.isAfter(cutoff));
    if (window.isEmpty) return null;
    return window.map((candle) => candle.high).reduce(math.max);
  }

  /// Join two series by calendar day and return gold/silver ratios.
  static List<double> ratioSeries(
    List<Candle> gold,
    List<Candle> silver,
  ) {
    final silverByDay = <String, double>{
      for (final candle in silver) candle.dayKey: candle.close,
    };
    final ratios = <double>[];
    for (final candle in gold) {
      final silverClose = silverByDay[candle.dayKey];
      if (silverClose != null && silverClose > 0 && candle.close > 0) {
        ratios.add(candle.close / silverClose);
      }
    }
    return ratios;
  }
}
