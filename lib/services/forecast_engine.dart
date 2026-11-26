import 'dart:math' as math;

import '../models/historical_price.dart';
import '../models/metal.dart';
import '../models/prediction.dart';
import '../utils/constants.dart';

/// On-device forecasting. No network, no API keys.
///
/// Two classical models are fitted and back-tested; the one with the lower
/// out-of-sample error is used. Predictions are always anchored to the live
/// spot price, and the uncertainty band widens with the horizon.
class ForecastEngine {
  const ForecastEngine();

  PredictionResult forecast({
    required Metal metal,
    required ForecastHorizon horizon,
    required List<double> closes,
    required double spotUsdPerOz,
    ForecastModelChoice choice = ForecastModelChoice.auto,
  }) {
    final clean = closes.where((value) => value.isFinite && value > 0).toList();
    if (clean.length < AppConstants.minPredictionPoints) {
      throw PredictionException(
        'Not enough price history to build a forecast yet.',
        dataPoints: clean.length,
      );
    }
    if (spotUsdPerOz <= 0) {
      throw PredictionException('A live spot price is required to forecast.');
    }

    final linear = _LinearModel.fit(clean);
    final holt = _HoltModel.fit(clean);

    final linearBacktest = _backtest(linear, clean, horizon.days);
    final holtBacktest = _backtest(holt, clean, horizon.days);

    _Model model;
    _Backtest backtest;
    switch (choice) {
      case ForecastModelChoice.linear:
        model = linear;
        backtest = linearBacktest;
      case ForecastModelChoice.holt:
        model = holt;
        backtest = holtBacktest;
      case ForecastModelChoice.auto:
      case ForecastModelChoice.backend:
        if (holtBacktest.mape <= linearBacktest.mape) {
          model = holt;
          backtest = holtBacktest;
        } else {
          model = linear;
          backtest = linearBacktest;
        }
    }

    final days = horizon.days;
    final path = <double>[];
    for (var step = 0; step <= days; step++) {
      path.add(model.predict(step));
    }

    // Anchor the whole path to the live spot so day 0 matches Home exactly.
    // The model's own day-zero value differs from the last close because both
    // models smooth, so shift relative to the model value, not the raw close.
    final modelAtZero = model.predict(0);
    final factor = modelAtZero > 0 ? spotUsdPerOz / modelAtZero : 1.0;
    final anchored = path.map((value) => value * factor).toList();

    // Uncertainty: model residual volatility scaled by sqrt(h).
    final sigma = backtest.relativeRmse.clamp(0.0005, 0.25);
    final bandScale = 1.2816; // ~80% two-sided band
    final points = <ForecastPoint>[];
    for (var step = 0; step <= days; step++) {
      final centre = anchored[step];
      final spread = centre * sigma * math.sqrt(step) * bandScale;
      points.add(
        ForecastPoint(
          time: _dayStart(DateTime.now()).add(Duration(days: step)),
          price: centre,
          lower: math.max(0, centre - spread),
          upper: centre + spread,
        ),
      );
    }

    final target = points.last.price;
    final changePct = (target - spotUsdPerOz) / spotUsdPerOz * 100;
    final trend = changePct > 0.35
        ? ForecastTrend.up
        : (changePct < -0.35 ? ForecastTrend.down : ForecastTrend.flat);

    final metrics = ValidationMetrics(
      mae: backtest.mae,
      rmse: backtest.rmse,
      mape: backtest.mape,
      directionAccuracy: backtest.directionAccuracy,
      testPoints: backtest.testPoints,
    );

    return PredictionResult(
      metal: metal,
      horizon: horizon,
      currentPriceUsdPerOz: spotUsdPerOz,
      targetPriceUsdPerOz: target,
      lowerUsdPerOz: points.last.lower,
      upperUsdPerOz: points.last.upper,
      changePct: changePct,
      trend: trend,
      modelName: model.name,
      metrics: metrics,
      trainedAt: DateTime.now(),
      dataPoints: clean.length,
      forecastPoints: points,
      warnings: [
        'Statistical projection from past prices only. '
            'It cannot account for news, policy or demand shocks.',
        if (backtest.mape > 5)
          'Back-tested error is high (${backtest.mape.toStringAsFixed(1)}%); '
              'treat the central estimate with caution.',
      ],
    );
  }

  /// Builds a forecast from a daily [HistorySeries] already in USD.
  PredictionResult fromSeries({
    required HistorySeries series,
    required ForecastHorizon horizon,
    required double spotUsdPerOz,
    ForecastModelChoice choice = ForecastModelChoice.auto,
  }) {
    final closes = <double>[];
    for (final candle in series.points) {
      if (candle.close > 0) closes.add(candle.close);
    }
    return forecast(
      metal: series.metal,
      horizon: horizon,
      closes: closes,
      spotUsdPerOz: spotUsdPerOz,
      choice: choice,
    );
  }

  _Backtest _backtest(_Model model, List<double> closes, int horizonDays) {
    final testSize = math.min(
      closes.length - 20,
      horizonDays.clamp(10, 60),
    );
    if (testSize < 5) {
      return const _Backtest(
        mae: 0,
        rmse: 0,
        mape: 0,
        directionAccuracy: 0.5,
        testPoints: 0,
        relativeRmse: 0.02,
      );
    }
    final train = closes.sublist(0, closes.length - testSize);
    final actual = closes.sublist(closes.length - testSize);
    final fitted = model.refit(train);

    var absError = 0.0;
    var sqError = 0.0;
    var pctError = 0.0;
    var correctDirection = 0;
    var directionChecks = 0;

    var previousPredicted = fitted.predict(0);
    var previousActual = train.last;
    for (var i = 0; i < actual.length; i++) {
      final predicted = fitted.predict(i + 1);
      final error = predicted - actual[i];
      absError += error.abs();
      sqError += error * error;
      if (actual[i] > 0) pctError += (error.abs() / actual[i]) * 100;

      if (i > 0) {
        final predictedMove = predicted - previousPredicted;
        final actualMove = actual[i] - previousActual;
        if (predictedMove.abs() > 1e-9 && actualMove.abs() > 1e-9) {
          directionChecks++;
          if (predictedMove.sign == actualMove.sign) correctDirection++;
        }
      }
      previousPredicted = predicted;
      previousActual = actual[i];
    }

    final mae = absError / actual.length;
    final rmse = math.sqrt(sqError / actual.length);
    final meanActual = actual.reduce((a, b) => a + b) / actual.length;
    return _Backtest(
      mae: mae,
      rmse: rmse,
      mape: pctError / actual.length,
      directionAccuracy:
          directionChecks == 0 ? 0.5 : correctDirection / directionChecks,
      testPoints: actual.length,
      relativeRmse: meanActual > 0 ? rmse / meanActual : 0.02,
    );
  }

  static DateTime _dayStart(DateTime time) =>
      DateTime(time.year, time.month, time.day);
}

abstract class _Model {
  String get name;
  double predict(int stepsAhead);
  _Model refit(List<double> closes);
}

/// Ordinary least squares on log price against time.
class _LinearModel implements _Model {
  _LinearModel(this._intercept, this._slope, this._lastIndex);

  final double _intercept;
  final double _slope;
  final int _lastIndex;

  @override
  String get name => 'Linear regression (log price)';

  @override
  double predict(int stepsAhead) {
    final value = _intercept + _slope * (_lastIndex + stepsAhead);
    return math.exp(value);
  }

  @override
  _Model refit(List<double> closes) => _LinearModel.fit(closes);

  static _LinearModel fit(List<double> closes) {
    final window = closes.length > 365
        ? closes.sublist(closes.length - 365)
        : closes;
    final n = window.length;
    var sumX = 0.0;
    var sumY = 0.0;
    var sumXY = 0.0;
    var sumXX = 0.0;
    for (var i = 0; i < n; i++) {
      final x = i.toDouble();
      final y = math.log(window[i]);
      sumX += x;
      sumY += y;
      sumXY += x * y;
      sumXX += x * x;
    }
    final denominator = n * sumXX - sumX * sumX;
    final rawSlope = denominator.abs() < 1e-12
        ? 0.0
        : (n * sumXY - sumX * sumY) / denominator;
    // Guard against absurd extrapolation from a short, noisy window, then
    // recompute the intercept so the line still passes through the data.
    final slope = rawSlope.clamp(-0.004, 0.004);
    final intercept = (sumY - slope * sumX) / n;
    return _LinearModel(intercept, slope, n - 1);
  }
}

/// Holt's linear exponential smoothing on log price.
class _HoltModel implements _Model {
  _HoltModel(this._level, this._trend);

  final double _level;
  final double _trend;

  static const double _alpha = 0.30;
  static const double _beta = 0.04;

  @override
  String get name => 'Holt linear smoothing';

  @override
  double predict(int stepsAhead) =>
      math.exp(_level + _trend * stepsAhead);

  @override
  _Model refit(List<double> closes) => _HoltModel.fit(closes);

  static _HoltModel fit(List<double> closes) {
    final window = closes.length > 365
        ? closes.sublist(closes.length - 365)
        : closes;
    var level = math.log(window.first);
    var trend = window.length > 1
        ? math.log(window[1] / window.first)
        : 0.0;
    for (var i = 1; i < window.length; i++) {
      final value = math.log(window[i]);
      final previousLevel = level;
      level = _alpha * value + (1 - _alpha) * (level + trend);
      trend = _beta * (level - previousLevel) + (1 - _beta) * trend;
    }
    return _HoltModel(level, trend.clamp(-0.004, 0.004));
  }
}

class _Backtest {
  const _Backtest({
    required this.mae,
    required this.rmse,
    required this.mape,
    required this.directionAccuracy,
    required this.testPoints,
    required this.relativeRmse,
  });

  final double mae;
  final double rmse;
  final double mape;
  final double directionAccuracy;
  final int testPoints;
  final double relativeRmse;
}
