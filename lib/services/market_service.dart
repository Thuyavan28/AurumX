import 'dart:async';

import '../models/app_settings.dart';
import '../models/historical_price.dart';
import '../models/market_snapshot.dart';
import '../models/metal.dart';
import '../utils/constants.dart';
import '../utils/indicators.dart';
import 'api_client.dart';
import 'cache_service.dart';
import 'historical_fx_service.dart';
import 'live_market_api.dart';

/// Orchestrates spot prices, FX, and history.
///
/// Rules:
///  * Never invent a price. If every source fails, the cached snapshot is
///    returned and flagged `stale`.
///  * History is always aligned to the live spot so the chart's last point
///    matches the price shown on Home.
///  * Retail estimates are clearly labelled and never presented as quotes.
class MarketService {
  MarketService({
    required CacheService cache,
    LiveMarketApi? api,
    HistoricalFxService? fx,
  })  : _cache = cache,
        _api = api ?? LiveMarketApi(),
        _fx = fx ?? HistoricalFxService(cache: cache);

  final CacheService _cache;
  final LiveMarketApi _api;
  final HistoricalFxService _fx;

  DateTime? _lastSnapshotAttempt;
  MarketSnapshot? _memorySnapshot;

  MarketSnapshot? get lastSnapshot => _memorySnapshot;

  Future<MarketSnapshot> loadSnapshot({bool force = false}) async {
    if (!force &&
        _memorySnapshot != null &&
        _lastSnapshotAttempt != null &&
        DateTime.now().difference(_lastSnapshotAttempt!) <
            ApiConfig.liveCacheTtl) {
      return _memorySnapshot!;
    }
    _lastSnapshotAttempt = DateTime.now();

    final warnings = <String>[];
    MetalQuote? gold;
    MetalQuote? silver;
    FxRates? fx;

    // 1. Live spot from gold-api.com (fast, no key).
    final spotResults = await Future.wait([
      _api.fetchGoldApiQuote(Metal.gold).then<MetalQuote?>((q) => q).catchError(
            (Object error) {
              warnings.add('Gold spot: ${_short(error)}');
              return null;
            },
          ),
      _api.fetchGoldApiQuote(Metal.silver).then<MetalQuote?>((q) => q).catchError(
            (Object error) {
              warnings.add('Silver spot: ${_short(error)}');
              return null;
            },
          ),
    ]);
    gold = spotResults[0];
    silver = spotResults[1];

    // 2. FX + ratio + backup spot from XAUS.
    try {
      final xaus = await _api.fetchXausSpot();
      if (xaus.fxRates.length > 1) {
        fx = FxRates(
          rates: xaus.fxRates,
          updatedAt: xaus.updatedAt,
          source: 'xaus.com',
          stale: xaus.fxStale,
        );
      }
      gold ??= xaus.goldUsdPerOunce == null
          ? null
          : MetalQuote(
              metal: Metal.gold,
              usdPerOunce: xaus.goldUsdPerOunce!,
              updatedAt: xaus.updatedAt,
              fetchedAt: DateTime.now().toUtc(),
              source: 'xaus.com',
            );
      silver ??= xaus.silverUsdPerOunce == null
          ? null
          : MetalQuote(
              metal: Metal.silver,
              usdPerOunce: xaus.silverUsdPerOunce!,
              updatedAt: xaus.updatedAt,
              fetchedAt: DateTime.now().toUtc(),
              source: 'xaus.com',
            );
    } on ApiException catch (error) {
      warnings.add('FX: ${error.message}');
    }

    // 3. Independent FX fallback covering AED, SAR, and 160+ global currencies.
    if (fx == null ||
        fx.rates.length < 100 ||
        fx.rateFor('AED') == null ||
        fx.rateFor('SAR') == null) {
      try {
        final fallback = await _api.fetchFallbackFx();
        final merged = <String, double>{
          ...fallback.rates,
          ...?fx?.rates,
        };
        fx = FxRates(
          rates: merged,
          updatedAt: fallback.updatedAt,
          source: fx == null ? 'exchangerate-api.com' : 'xaus + exchangerate',
          stale: fx?.stale ?? false,
        );
      } on ApiException catch (error) {
        warnings.add('Exchange rates: ${error.message}');
      }
    }

    if (gold != null && silver != null && fx != null) {
      final snapshot = MarketSnapshot(
        gold: gold,
        silver: silver,
        fx: fx,
        fetchedAt: DateTime.now().toUtc(),
        warnings: warnings,
      );
      _memorySnapshot = snapshot;
      await _cache.saveSnapshot(snapshot.toJson());
      return snapshot;
    }

    // 4. Partial success: keep what worked, fill the rest from cache.
    final cached = _cachedSnapshot();
    if (cached != null) {
      final merged = MarketSnapshot(
        gold: gold ??
            cached.gold.copyStale(),
        silver: silver ??
            cached.silver.copyStale(),
        fx: fx ??
            cached.fx.copyStale(),
        fetchedAt: cached.fetchedAt,
        warnings: [
          ...warnings,
          'Some prices are from the last saved update.',
        ],
      );
      _memorySnapshot = merged;
      return merged;
    }

    if (gold != null && silver != null) {
      // FX missing entirely: USD still works.
      final usdOnly = FxRates(
        rates: const {'USD': 1},
        updatedAt: DateTime.now().toUtc(),
        source: 'USD only',
        stale: true,
      );
      final snapshot = MarketSnapshot(
        gold: gold,
        silver: silver,
        fx: usdOnly,
        fetchedAt: DateTime.now().toUtc(),
        warnings: [...warnings, 'Exchange rates unavailable; USD only.'],
      );
      _memorySnapshot = snapshot;
      await _cache.saveSnapshot(snapshot.toJson());
      return snapshot;
    }

    throw ApiException(
      'No market data available. Check your internet connection and try again.',
    );
  }

  MarketSnapshot? cachedSnapshot() => _cachedSnapshot();

  /// Adopts a previously cached snapshot so history and models can still be
  /// aligned to the last known price when the network is unavailable.
  void adoptCachedSnapshot(MarketSnapshot snapshot) {
    _memorySnapshot ??= snapshot;
  }

  MarketSnapshot? _cachedSnapshot() {
    final json = _cache.readSnapshot();
    if (json == null) return null;
    try {
      return MarketSnapshot.fromJson(json);
    } catch (_) {
      return null;
    }
  }

  /// Loads history, converts to [currency], and aligns it to [spotUsdPerOunce].
  Future<HistorySeries> loadHistory({
    required Metal metal,
    required HistoryRange range,
    required String currency,
    required double spotUsdPerOunce,
    required double currentRate,
    bool force = false,
  }) async {
    final ttl = range.intraday
        ? ApiConfig.intradayHistoryTtl
        : ApiConfig.dailyHistoryTtl;

    // The cache always holds the raw USD benchmark series. Conversion and
    // spot alignment are applied afterwards, so a cached series can be reused
    // across currencies and re-anchored to the current live spot.
    final cachedEntry = _cachedHistory(metal, range, 'USD');
    final cached = cachedEntry?.series;
    if (!force && cachedEntry != null) {
      final age = DateTime.now().toUtc().difference(cachedEntry.cachedAt);
      if (age < ttl) {
        return _prepare(cached!, currency, currentRate, spotUsdPerOunce);
      }
    }

    HistorySeries series;
    try {
      series = await _api.fetchChart(metal, range);
      series = series.convertedTo(1, 'USD');
      await _cache.saveHistory(
        metal.name,
        range.name,
        'USD',
        {
          ...series.toJson(),
          'cachedAt': DateTime.now().toUtc().toIso8601String(),
        },
      );
    } on ApiException {
      if (cached != null) {
        // Fall back to whatever we have, still re-aligned to today's spot.
        return _prepare(cached, currency, currentRate, spotUsdPerOunce);
      }
      rethrow;
    }

    return _prepare(series, currency, currentRate, spotUsdPerOunce);
  }

  Future<HistorySeries> _prepare(
    HistorySeries usdSeries,
    String currency,
    double currentRate,
    double spotUsdPerOunce,
  ) async {
    var series = usdSeries;

    if (currency != 'USD' && usdSeries.points.isNotEmpty) {
      final start = usdSeries.points.first.time;
      final end = usdSeries.points.last.time;
      final rates = await _fx.ratesForRange(
        currency,
        start,
        end,
        currentRate,
      );
      final converted = <Candle>[];
      for (final candle in usdSeries.points) {
        final rate = HistoricalFxService.rateFor(rates, candle.time) ?? currentRate;
        converted.add(candle.converted(rate));
      }
      series = HistorySeries(
        metal: usdSeries.metal,
        range: usdSeries.range,
        points: converted,
        currency: currency,
        fetchedAt: usdSeries.fetchedAt,
        alignedToSpot: usdSeries.alignedToSpot,
        sourceLabel: usdSeries.sourceLabel,
        coverageNote: usdSeries.coverageNote,
      );
    }

    final target = spotUsdPerOunce * currentRate;
    if (target > 0 && series.points.isNotEmpty) {
      series = series.scaledTo(target);
    }
    return series;
  }

  ({HistorySeries series, DateTime cachedAt})? _cachedHistory(
    Metal metal,
    HistoryRange range,
    String currency,
  ) {
    final json = _cache.readHistory(metal.name, range.name, currency);
    if (json == null) return null;
    try {
      final series = HistorySeries.fromJson(json);
      final cachedAt = DateTime.tryParse(json['cachedAt'] as String? ?? '');
      return (series: series, cachedAt: cachedAt ?? series.fetchedAt);
    } catch (_) {
      return null;
    }
  }

  /// Spot price in [currency] per gram or ounce.
  double convert(
    double usdPerOunce,
    FxRates fx,
    String currency,
    bool grams,
  ) =>
      convertUnit(
        usdPerOunce,
        fx,
        currency,
        grams ? PriceUnit.gram : PriceUnit.troyOunce,
      );

  /// Spot price in [currency] for any [PriceUnit] (1g, 8g carat, or troy oz).
  double convertUnit(
    double usdPerOunce,
    FxRates fx,
    String currency,
    PriceUnit unit,
  ) {
    final rate = fx.rateFor(currency) ?? 1;
    final perOunce = usdPerOunce * rate;
    return unit.convertFromOunce(perOunce);
  }

  /// Purity-adjusted value: 22K gold is 22/24 of the 24K price.
  double purityAdjusted(double price, int karat) {
    if (karat >= 24) return price;
    return price * karat / 24;
  }

  /// Indicative retail estimate: spot + approximate local premium/tax.
  double retailEstimate(double price, double premiumPct) =>
      price * (1 + premiumPct / 100);

  /// Simple support/resistance from the last [days] of closes.
  ({double support, double resistance})? levels(
    List<Candle> candles, {
    int days = 30,
  }) {
    if (candles.isEmpty) return null;
    final cutoff = candles.last.time.subtract(Duration(days: days));
    final window = candles.where((candle) => candle.time.isAfter(cutoff));
    if (window.isEmpty) return null;
    final lows = window.map((candle) => candle.low).toList();
    final highs = window.map((candle) => candle.high).toList();
    final support = lows.reduce((a, b) => a < b ? a : b);
    final resistance = highs.reduce((a, b) => a > b ? a : b);
    if (!support.isFinite || !resistance.isFinite) return null;
    return (support: support, resistance: resistance);
  }

  /// Gold/silver ratio series from two daily histories.
  List<double> ratioSeries(HistorySeries gold, HistorySeries silver) =>
      Indicators.ratioSeries(gold.points, silver.points);

  String _short(Object error) {
    final text = error is ApiException ? error.message : error.toString();
    return text.length > 70 ? '${text.substring(0, 70)}…' : text;
  }

  void dispose() => _api.close();
}

extension on MetalQuote {
  MetalQuote copyStale() => MetalQuote(
        metal: metal,
        usdPerOunce: usdPerOunce,
        updatedAt: updatedAt,
        fetchedAt: fetchedAt,
        source: source,
        stale: true,
      );
}

extension on FxRates {
  FxRates copyStale() => FxRates(
        rates: rates,
        updatedAt: updatedAt,
        source: source,
        stale: true,
      );
}
