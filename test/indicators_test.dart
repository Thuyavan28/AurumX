import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';

import 'package:aurumx/models/historical_price.dart';
import 'package:aurumx/models/metal.dart';
import 'package:aurumx/utils/indicators.dart';
import 'package:aurumx/utils/past_rates.dart';

void main() {
  group('Indicators', () {
    test('SMA uses the trailing window', () {
      expect(Indicators.sma([1, 2, 3, 4, 5], 3), 4);
      expect(Indicators.sma([1, 2], 3), isNull);
    });

    test('SMA series aligns with values', () {
      final series = Indicators.smaSeries([1, 2, 3, 4, 5], 3);
      expect(series[0], isNull);
      expect(series[1], isNull);
      expect(series[2], 2);
      expect(series[4], 4);
    });

    test('RSI stays inside 0..100 and flags a pure uptrend as high', () {
      final rising = List<double>.generate(40, (i) => 100 + i.toDouble());
      final rsi = Indicators.rsi(rising);
      expect(rsi, isNotNull);
      expect(rsi, inInclusiveRange(0, 100));
      expect(rsi, greaterThan(70));

      final falling = List<double>.generate(40, (i) => 100 - i.toDouble());
      expect(Indicators.rsi(falling), lessThan(30));
    });

    test('RSI returns null when there is not enough data', () {
      expect(Indicators.rsi([1, 2, 3]), isNull);
    });

    test('percentile rank maps min and max to the edges', () {
      final values = [10.0, 20.0, 30.0, 40.0];
      expect(Indicators.percentileRank(values, 5), 0);
      expect(Indicators.percentileRank(values, 45), 100);
      expect(Indicators.percentileRank(values, 30), 75);
    });

    test('max drawdown is zero or negative', () {
      final closes = [100.0, 120.0, 90.0, 95.0, 130.0, 65.0];
      final drawdown = Indicators.maxDrawdownPct(closes);
      expect(drawdown, closeTo((65 - 130) / 130 * 100, 1e-9));
      expect(drawdown, lessThanOrEqualTo(0));
    });

    test('annualised volatility is positive for noisy data', () {
      final random = math.Random(9);
      final closes = <double>[];
      var price = 100.0;
      for (var i = 0; i < 60; i++) {
        price *= 1 + (random.nextDouble() - 0.5) * 0.02;
        closes.add(price);
      }
      final volatility = Indicators.annualizedVolatility(closes);
      expect(volatility, isNotNull);
      expect(volatility, greaterThan(0));
    });

    test('ratio series joins matching calendar days', () {
      final start = DateTime(2026, 1, 1);
      final gold = [
        for (var i = 0; i < 3; i++)
          Candle(
            time: start.add(Duration(days: i)),
            open: 100,
            high: 100,
            low: 100,
            close: 100 + i.toDouble(),
          ),
      ];
      final silver = [
        for (var i = 0; i < 3; i++)
          Candle(
            time: start.add(Duration(days: i)),
            open: 10,
            high: 10,
            low: 10,
            close: 10 + i.toDouble(),
          ),
      ];
      final ratios = Indicators.ratioSeries(gold, silver);
      expect(ratios, hasLength(3));
      expect(ratios.first, 10);
      expect(ratios.last, closeTo(102 / 12, 1e-9));
    });
  });

  group('HistorySeries', () {
    HistorySeries build(List<double> closes) {
      final start = DateTime(2025, 1, 1);
      return HistorySeries(
        metal: Metal.gold,
        range: HistoryRange.month,
        points: [
          for (var i = 0; i < closes.length; i++)
            Candle(
              time: start.add(Duration(days: i)),
              open: closes[i],
              high: closes[i] * 1.01,
              low: closes[i] * 0.99,
              close: closes[i],
            ),
        ],
        currency: 'USD',
        fetchedAt: DateTime(2026, 1, 1),
      );
    }

    test('scaling to spot keeps percentage changes unchanged', () {
      final series = build([100, 105, 110]);
      final scaled = series.scaledTo(220);

      expect(scaled.lastClose, closeTo(220, 1e-9));
      expect(scaled.changePct, closeTo(series.changePct!, 1e-9));
      expect(scaled.alignedToSpot, isTrue);
      expect(scaled.points.first.close, closeTo(200, 1e-9));
    });

    test('currency conversion multiplies every point', () {
      final series = build([100, 105]);
      final converted = series.convertedTo(83.5, 'INR');
      expect(converted.currency, 'INR');
      expect(converted.points.first.close, closeTo(8350, 1e-9));
      expect(converted.changePct, closeTo(series.changePct!, 1e-9));
    });

    test('tail keeps the newest points', () {
      final series = build([1, 2, 3, 4, 5]);
      expect(series.tail(2).points.map((c) => c.close), [4, 5]);
      expect(series.tail(10).points.length, 5);
    });

    test('json round-trip preserves data', () {
      final series = build([100, 101, 102]);
      final restored = HistorySeries.fromJson(series.toJson());
      expect(restored.metal, series.metal);
      expect(restored.range, series.range);
      expect(restored.points.length, series.points.length);
      expect(restored.points.last.close, closeTo(102, 1e-9));
    });
  });

  group('computePastYearRates', () {
    test('extracts descending yearly closes and YoY percent change', () {
      HistorySeries buildAnnual(Metal metal, Map<int, double> prices) {
        return HistorySeries(
          metal: metal,
          range: HistoryRange.max,
          points: [
            for (final entry in prices.entries)
              Candle(
                time: DateTime(entry.key, 12, 1),
                open: entry.value,
                high: entry.value,
                low: entry.value,
                close: entry.value,
              ),
          ],
          currency: 'USD',
          fetchedAt: DateTime(2026),
        );
      }

      final gold = buildAnnual(Metal.gold, {2024: 2000, 2025: 2500, 2026: 3000});
      final silver = buildAnnual(Metal.silver, {2024: 24, 2025: 30, 2026: 36});
      final rows = computePastYearRates(gold: gold, silver: silver);

      expect(rows.map((r) => r.year).toList(), [2026, 2025, 2024]);
      expect(rows.first.goldPerOunce, 3000);
      expect(rows.first.silverPerOunce, 36);
      expect(rows.first.goldChangePct, closeTo(20.0, 1e-9));
      expect(rows[1].goldChangePct, closeTo(25.0, 1e-9));
      expect(rows.last.goldChangePct, isNull);
    });
  });
}
