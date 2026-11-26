import 'metal.dart';

enum ForecastHorizon {
  tomorrow(label: 'Tomorrow', days: 1),
  week(label: '7 days', days: 7),
  month(label: '30 days', days: 30),
  quarter(label: '3 months', days: 90),
  halfYear(label: '6 months', days: 180);

  const ForecastHorizon({required this.label, required this.days});

  final String label;
  final int days;

  static ForecastHorizon fromName(String name) =>
      ForecastHorizon.values.firstWhere(
        (horizon) => horizon.name == name,
        orElse: () => ForecastHorizon.month,
      );
}

enum ForecastModelChoice {
  auto(label: 'Auto (best fit)'),
  linear(label: 'Linear regression'),
  holt(label: 'Holt smoothing'),
  backend(label: 'Random forest (backend)');

  const ForecastModelChoice({required this.label});

  final String label;
}

enum ForecastTrend {
  up(label: 'Upward', symbol: '↑'),
  down(label: 'Downward', symbol: '↓'),
  flat(label: 'Sideways', symbol: '→');

  const ForecastTrend({required this.label, required this.symbol});

  final String label;
  final String symbol;
}

class ForecastPoint {
  const ForecastPoint({
    required this.time,
    required this.price,
    required this.lower,
    required this.upper,
  });

  final DateTime time;
  final double price;
  final double lower;
  final double upper;

  ForecastPoint converted(double rate) => ForecastPoint(
        time: time,
        price: price * rate,
        lower: lower * rate,
        upper: upper * rate,
      );
}

class ValidationMetrics {
  const ValidationMetrics({
    required this.mae,
    required this.rmse,
    required this.mape,
    required this.directionAccuracy,
    required this.testPoints,
  });

  /// Mean absolute error in the series' native price unit.
  final double mae;
  final double rmse;

  /// Mean absolute percentage error, in percent.
  final double mape;

  /// Share of correctly predicted day-to-day directions, 0..1.
  final double directionAccuracy;
  final int testPoints;

  String get mapeLabel => '${mape.toStringAsFixed(2)}%';
  String get directionLabel => '${(directionAccuracy * 100).toStringAsFixed(0)}%';
}

class PredictionResult {
  const PredictionResult({
    required this.metal,
    required this.horizon,
    required this.currentPriceUsdPerOz,
    required this.targetPriceUsdPerOz,
    required this.lowerUsdPerOz,
    required this.upperUsdPerOz,
    required this.changePct,
    required this.trend,
    required this.modelName,
    required this.metrics,
    required this.trainedAt,
    required this.dataPoints,
    required this.forecastPoints,
    this.usedBackend = false,
    this.warnings = const [],
  });

  final Metal metal;
  final ForecastHorizon horizon;

  /// Anchored to the live spot price in USD per troy ounce.
  final double currentPriceUsdPerOz;
  final double targetPriceUsdPerOz;
  final double lowerUsdPerOz;
  final double upperUsdPerOz;
  final double changePct;
  final ForecastTrend trend;
  final String modelName;
  final ValidationMetrics metrics;
  final DateTime trainedAt;
  final int dataPoints;

  /// USD-per-ounce forecast path, including the anchor at day 0.
  final List<ForecastPoint> forecastPoints;
  final bool usedBackend;
  final List<String> warnings;

  double get rangeWidthPct {
    if (currentPriceUsdPerOz == 0) return 0;
    return (upperUsdPerOz - lowerUsdPerOz) / currentPriceUsdPerOz * 100;
  }

  PredictionResult copyWith({
    double? currentPriceUsdPerOz,
    double? targetPriceUsdPerOz,
    double? lowerUsdPerOz,
    double? upperUsdPerOz,
    List<ForecastPoint>? forecastPoints,
  }) {
    return PredictionResult(
      metal: metal,
      horizon: horizon,
      currentPriceUsdPerOz:
          currentPriceUsdPerOz ?? this.currentPriceUsdPerOz,
      targetPriceUsdPerOz: targetPriceUsdPerOz ?? this.targetPriceUsdPerOz,
      lowerUsdPerOz: lowerUsdPerOz ?? this.lowerUsdPerOz,
      upperUsdPerOz: upperUsdPerOz ?? this.upperUsdPerOz,
      changePct: changePct,
      trend: trend,
      modelName: modelName,
      metrics: metrics,
      trainedAt: trainedAt,
      dataPoints: dataPoints,
      forecastPoints: forecastPoints ?? this.forecastPoints,
      usedBackend: usedBackend,
      warnings: warnings,
    );
  }
}

class PredictionException implements Exception {
  PredictionException(this.message, {this.dataPoints = 0});

  final String message;
  final int dataPoints;

  @override
  String toString() => message;
}
