import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:aurumx/data/countries.dart';
import 'package:aurumx/models/app_settings.dart';
import 'package:aurumx/models/historical_price.dart';
import 'package:aurumx/models/market_snapshot.dart';
import 'package:aurumx/models/metal.dart';
import 'package:aurumx/services/cache_service.dart';
import 'package:aurumx/services/market_service.dart';
import 'package:aurumx/utils/constants.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('MarketService math', () {
    late MarketService service;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      service = MarketService(cache: CacheService(prefs));
    });

    test('converts USD per ounce into local currency per gram', () {
      final fx = FxRates(
        rates: const {'USD': 1, 'INR': 92.3376},
        updatedAt: DateTime.utc(2026),
        source: 'test',
      );
      final result = service.convert(3570.20, fx, 'INR', true);
      final expected = 3570.20 * 92.3376 / AppConstants.troyOunceGrams;
      expect(result, closeTo(expected, 1e-6));
    });

    test('converts into local currency per troy ounce', () {
      final fx = FxRates(
        rates: const {'USD': 1, 'EUR': 0.92},
        updatedAt: DateTime.utc(2026),
        source: 'test',
      );
      expect(service.convert(100, fx, 'EUR', false), closeTo(92, 1e-9));
    });

    test('converts 1 carat as 8 grams accurately', () {
      final fx = FxRates(
        rates: const {'USD': 1, 'INR': 90.0},
        updatedAt: DateTime.utc(2026),
        source: 'test',
      );
      final perGram = service.convertUnit(3110.34768, fx, 'INR', PriceUnit.gram);
      final perCarat = service.convertUnit(3110.34768, fx, 'INR', PriceUnit.carat);
      expect(perGram, closeTo(9000, 1e-4));
      expect(perCarat, closeTo(perGram * 8.0, 1e-6));
      expect(PriceUnit.carat.gramsPerUnit, 8.0);
    });

    test('purity adjustment uses karat over 24', () {
      expect(service.purityAdjusted(2400, 24), 2400);
      expect(service.purityAdjusted(2400, 22), closeTo(2200, 1e-9));
      expect(service.purityAdjusted(2400, 18), closeTo(1800, 1e-9));
      expect(service.purityAdjusted(2400, 14), closeTo(1400, 1e-9));
    });

    test('retail estimate adds the premium percentage', () {
      expect(service.retailEstimate(1000, 8), closeTo(1080, 1e-9));
      expect(service.retailEstimate(1000, 0), 1000);
    });

    test('levels use the recent swing low and high', () {
      final now = DateTime(2026, 1, 1);
      final candles = [
        for (var i = 0; i < 10; i++)
          Candle(
            time: now.add(Duration(days: i)),
            open: 100,
            high: 110 + i.toDouble(),
            low: 90 - i.toDouble(),
            close: 100,
          ),
      ];
      final levels = service.levels(candles, days: 30);
      expect(levels, isNotNull);
      expect(levels!.support, 81);
      expect(levels.resistance, 119);
    });
  });

  group('FxRates', () {
    test('USD always resolves to one', () {
      final fx = FxRates(rates: const {}, updatedAt: DateTime.utc(2026), source: 'test');
      expect(fx.rateFor('USD'), 1);
      expect(fx.rateFor('INR'), isNull);
    });

    test('rejects zero or negative rates', () {
      final fx = FxRates(
        rates: const {'AED': 0, 'SAR': -1, 'GBP': 0.79},
        updatedAt: DateTime(2026),
        source: 'test',
      );
      expect(fx.rateFor('AED'), isNull);
      expect(fx.rateFor('SAR'), isNull);
      expect(fx.rateFor('GBP'), 0.79);
    });
  });

  group('AppSettings', () {
    test('json round-trip preserves choices', () {
      const settings = AppSettings(
        countryCode: 'AE',
        currency: 'AED',
        preferredMetal: Metal.silver,
        unit: PriceUnit.troyOunce,
        theme: AppThemeChoice.midnight,
        refreshSeconds: 300,
        notificationsEnabled: false,
        showRetailEstimate: false,
        showBothGramAndCarat: false,
        backendUrl: 'http://10.0.2.2:8000',
      );
      final restored = AppSettings.fromJson(settings.toJson());

      expect(restored.countryCode, 'AE');
      expect(restored.currency, 'AED');
      expect(restored.preferredMetal, Metal.silver);
      expect(restored.unit, PriceUnit.troyOunce);
      expect(restored.theme, AppThemeChoice.midnight);
      expect(restored.refreshSeconds, 300);
      expect(restored.notificationsEnabled, isFalse);
      expect(restored.showRetailEstimate, isFalse);
      expect(restored.showBothGramAndCarat, isFalse);
      expect(restored.backendUrl, 'http://10.0.2.2:8000');
    });

    test('unknown values fall back safely', () {
      final restored = AppSettings.fromJson({
        'theme': 'unknown',
        'unit': 'unknown',
        'preferredMetal': 'platinum',
        'refreshSeconds': 'fast',
      });
      expect(restored.theme, AppThemeChoice.aurumDark);
      expect(restored.unit, PriceUnit.gram);
      expect(restored.preferredMetal, Metal.gold);
      expect(restored.refreshSeconds, 60);
    });
  });

  group('CacheService', () {
    test('stores and reloads a snapshot', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final cache = CacheService(prefs);

      final snapshot = MarketSnapshot(
        gold: MetalQuote(
          metal: Metal.gold,
          usdPerOunce: 3570.2,
          updatedAt: DateTime.utc(2026, 11, 26, 10),
          fetchedAt: DateTime.utc(2026, 11, 26, 10),
          source: 'test',
        ),
        silver: MetalQuote(
          metal: Metal.silver,
          usdPerOunce: 41.18,
          updatedAt: DateTime.utc(2026, 11, 26, 10),
          fetchedAt: DateTime.utc(2026, 11, 26, 10),
          source: 'test',
        ),
        fx: FxRates(
          rates: const {'USD': 1, 'INR': 92.3},
          updatedAt: DateTime.utc(2026, 11, 26, 10),
          source: 'test',
        ),
        fetchedAt: DateTime.utc(2026, 11, 26, 10),
      );

      await cache.saveSnapshot(snapshot.toJson());
      final restored = MarketSnapshot.fromJson(cache.readSnapshot()!);

      expect(restored.gold.usdPerOunce, closeTo(3570.2, 1e-9));
      expect(restored.silver.usdPerOunce, closeTo(41.18, 1e-9));
      expect(restored.fx.rateFor('INR'), closeTo(92.3, 1e-9));
    });

    test('corrupt json is dropped instead of throwing', () async {
      SharedPreferences.setMockInitialValues({
        'cache.market.snapshot': '{not json',
      });
      final prefs = await SharedPreferences.getInstance();
      final cache = CacheService(prefs);
      expect(cache.readSnapshot(), isNull);
    });
  });

  group('Countries catalog', () {
    test('includes more than 100 unique countries', () {
      expect(kCountries.length, greaterThanOrEqualTo(100));
      final codes = kCountries.map((c) => c.code).toSet();
      expect(codes.length, kCountries.length);
    });

    test('searchCountries matches by name, code, and currency', () {
      expect(searchCountries('').length, kCountries.length);
      expect(searchCountries('india').any((c) => c.code == 'IN'), isTrue);
      expect(searchCountries('CHF').any((c) => c.code == 'CH'), isTrue);
      expect(searchCountries('SG').any((c) => c.code == 'SG'), isTrue);
      expect(searchCountries('zz-nonexistent'), isEmpty);
    });
  });
}
