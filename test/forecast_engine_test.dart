import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';

import 'package:aurumx/models/historical_price.dart';
import 'package:aurumx/models/metal.dart';
import 'package:aurumx/models/prediction.dart';
import 'package:aurumx/services/forecast_engine.dart';

List<double> trending({
  int count = 240,
  double start = 1800,
  double dailyDrift = 0.0012,
  double noise = 0.002,
  int seed = 11,
}) {
  final random = math.Random(seed);
  var price = start;
  final values = <double>[];
  for (var i = 0; i < count; i++) {
    price *= math.exp(dailyDrift + (random.nextDouble() - 0.5) * noise);
    values.add(price);
  }
  return values;
}

HistorySeries seriesFrom(List<double> closes, {Metal metal = Metal.gold}) {
  final start = DateTime(2024, 1, 1);
  return HistorySeries(
    metal: metal,
    range: HistoryRange.year,
    points: [
      for (var i = 0; i < closes.length; i++)
        Candle(
          time: start.add(Duration(days: i)),
          open: closes[i],
          high: closes[i] * 1.004,
          low: closes[i] * 0.996,
          close: closes[i],
        ),
    ],
    currency: 'USD',
    fetchedAt: DateTime(2026, 1, 1),
  );
}

void main() {
  const engine = ForecastEngine();

  group('ForecastEngine', () {
    test('returns a complete, ordered forecast', () {
      final closes = trending();
      final result = engine.forecast(
        metal: Metal.gold,
        horizon: ForecastHorizon.month,
        closes: closes,
        spotUsdPerOz: 3570.20,
      );

      expect(result.forecastPoints.length, ForecastHorizon.month.days + 1);
      expect(result.forecastPoints.first.price, closeTo(3570.20, 1e-6));
      expect(result.targetPriceUsdPerOz, greaterThan(0));
      expect(result.lowerUsdPerOz, lessThanOrEqualTo(result.targetPriceUsdPerOz));
      expect(result.upperUsdPerOz, greaterThanOrEqualTo(result.targetPriceUsdPerOz));
      expect(result.dataPoints, closes.length);
      expect(result.metrics.testPoints, greaterThan(0));
      expect(result.metrics.mape, greaterThanOrEqualTo(0));
      expect(result.metrics.directionAccuracy, inInclusiveRange(0, 1));
      expect(result.warnings, isNotEmpty);
      expect(result.trend, ForecastTrend.up);
    });

    test('anchors day zero to the live spot even if history ends elsewhere', () {
      final closes = trending(start: 2000);
      final result = engine.forecast(
        metal: Metal.silver,
        horizon: ForecastHorizon.week,
        closes: closes,
        spotUsdPerOz: 41.18,
      );
      expect(result.forecastPoints.first.price, closeTo(41.18, 1e-9));
      expect(result.forecastPoints.last.time.isAfter(DateTime.now()), isTrue);
    });

    test('uncertainty band widens with the horizon', () {
      final result = engine.forecast(
        metal: Metal.gold,
        horizon: ForecastHorizon.halfYear,
        closes: trending(count: 300),
        spotUsdPerOz: 3570,
      );
      double width(ForecastPoint point) => point.upper - point.lower;

      expect(width(result.forecastPoints[1]), lessThan(width(result.forecastPoints[30])));
      expect(width(result.forecastPoints[30]), lessThan(width(result.forecastPoints[180])));
      expect(result.forecastPoints[0].lower, closeTo(3570, 1e-6));
    });

    test('throws when history is too short', () {
      expect(
        () => engine.forecast(
          metal: Metal.gold,
          horizon: ForecastHorizon.month,
          closes: List<double>.filled(20, 1000),
          spotUsdPerOz: 3570,
        ),
        throwsA(isA<PredictionException>()),
      );
    });

    test('flat series produces a sideways forecast with tiny change', () {
      final closes = List<double>.generate(200, (index) => 2500 + (index % 2) * 0.5);
      final result = engine.forecast(
        metal: Metal.gold,
        horizon: ForecastHorizon.month,
        closes: closes,
        spotUsdPerOz: 2500,
      );
      expect(result.changePct.abs(), lessThan(1));
      expect(result.trend, ForecastTrend.flat);
    });

    test('fromSeries uses daily closes', () {
      final series = seriesFrom(trending());
      final result = engine.fromSeries(
        series: series,
        horizon: ForecastHorizon.week,
        spotUsdPerOz: series.lastClose!,
      );
      expect(result.forecastPoints.length, 8);
      expect(result.metal, Metal.gold);
    });
  });
}
