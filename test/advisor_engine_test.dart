import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';

import 'package:aurumx/models/advisor.dart';
import 'package:aurumx/models/historical_price.dart';
import 'package:aurumx/models/metal.dart';
import 'package:aurumx/services/advisor_engine.dart';

HistorySeries buildSeries(List<double> closes) {
  final start = DateTime(2025, 1, 1);
  return HistorySeries(
    metal: Metal.gold,
    range: HistoryRange.year,
    points: [
      for (var i = 0; i < closes.length; i++)
        Candle(
          time: start.add(Duration(days: i)),
          open: closes[i],
          high: closes[i] * 1.002,
          low: closes[i] * 0.998,
          close: closes[i],
        ),
    ],
    currency: 'USD',
    fetchedAt: DateTime(2026, 1, 1),
  );
}

void main() {
  const engine = AdvisorEngine();

  test('cheap price at the bottom of the range is an opportunity', () {
    final random = math.Random(3);
    final closes = <double>[];
    var price = 3200.0;
    for (var i = 0; i < 200; i++) {
      price *= 1 + (random.nextDouble() - 0.45) * 0.01;
      closes.add(price);
    }
    final low = closes.reduce(math.min);
    final insight = engine.analyze(
      metal: Metal.gold,
      series: buildSeries(closes),
      currentUsdPerOz: low,
    );

    expect(insight.category, AdvisorCategory.opportunity);
    expect(insight.score, lessThan(38));
    expect(insight.indicators, hasLength(4));
    expect(insight.reasons, isNotEmpty);
    expect(insight.supportUsdPerOz, lessThanOrEqualTo(insight.resistanceUsdPerOz));
    expect(insight.monitoringLowUsdPerOz, lessThan(insight.monitoringHighUsdPerOz));
  });

  test('price at the top of the range is elevated', () {
    final random = math.Random(5);
    final closes = <double>[];
    var price = 3000.0;
    for (var i = 0; i < 200; i++) {
      price *= 1 + (random.nextDouble() - 0.5) * 0.008;
      closes.add(price);
    }
    final high = closes.reduce(math.max);
    final insight = engine.analyze(
      metal: Metal.gold,
      series: buildSeries(closes),
      currentUsdPerOz: high,
    );

    expect(insight.category, AdvisorCategory.elevated);
    expect(insight.score, greaterThan(62));
    expect(insight.confidence, isA<ConfidenceLevel>());
  });

  test('rejects series that are too short', () {
    expect(
      () => engine.analyze(
        metal: Metal.silver,
        series: buildSeries(List<double>.filled(10, 40)),
        currentUsdPerOz: 40,
      ),
      throwsA(isA<Exception>()),
    );
  });
}
