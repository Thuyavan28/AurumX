import '../models/historical_price.dart';
import '../models/market_snapshot.dart';
import '../models/metal.dart';
import '../utils/constants.dart';
import 'api_client.dart';

class XausSpot {
  const XausSpot({
    required this.goldUsdPerOunce,
    required this.silverUsdPerOunce,
    required this.fxRates,
    required this.updatedAt,
    required this.stale,
    required this.fxStale,
    required this.ratio,
    this.status = 'fresh',
  });

  final double? goldUsdPerOunce;
  final double? silverUsdPerOunce;
  final Map<String, double> fxRates;
  final DateTime updatedAt;
  final bool stale;
  final bool fxStale;
  final double? ratio;
  final String status;
}

/// Low-level access to the verified public endpoints.
class LiveMarketApi {
  LiveMarketApi({ApiClient? client}) : _client = client ?? ApiClient();

  final ApiClient _client;

  Future<MetalQuote> fetchGoldApiQuote(Metal metal) async {
    final symbol = metal == Metal.gold ? 'XAU' : 'XAG';
    final json = await _client.getJson('${ApiConfig.goldApiBase}/price/$symbol');
    if (json is! Map) {
      throw ApiException('Unexpected ${metal.label} response.');
    }
    final map = Map<String, dynamic>.from(json);
    final price = (map['price'] as num?)?.toDouble();
    if (price == null || price <= 0) {
      throw ApiException('The ${metal.label} price was missing from the response.');
    }
    final updatedAt = DateTime.tryParse(map['updatedAt'] as String? ?? '') ??
        DateTime.now().toUtc();
    return MetalQuote(
      metal: metal,
      usdPerOunce: price,
      updatedAt: updatedAt.toUtc(),
      fetchedAt: DateTime.now().toUtc(),
      source: 'gold-api.com',
      stale: false,
    );
  }

  Future<XausSpot> fetchXausSpot() async {
    final json = await _client
        .getJson('${ApiConfig.xausBase}/spot?currency=USD&unit=oz');
    if (json is! Map) {
      throw ApiException('Unexpected XAUS spot response.');
    }
    final map = Map<String, dynamic>.from(json);
    final xau = map['xau'];
    final gold = (map['spot_usd_oz'] as num?)?.toDouble() ??
        (xau is Map ? (xau['price'] as num?)?.toDouble() : null);
    final silver = (map['silver_usd_oz'] as num?)?.toDouble();
    final fxRaw = map['fx_rates'];
    final fx = <String, double>{'USD': 1};
    if (fxRaw is Map) {
      for (final entry in fxRaw.entries) {
        final value = (entry.value as num?)?.toDouble();
        if (value != null && value > 0) {
          fx[entry.key.toString()] = value;
        }
      }
    }
    final state = map['data_state'];
    final status = state is Map ? state['status']?.toString() ?? 'fresh' : 'fresh';
    final updatedAt = DateTime.tryParse(map['updated_at'] as String? ?? '') ??
        DateTime.tryParse(map['price_as_of'] as String? ?? '') ??
        DateTime.now().toUtc();

    return XausSpot(
      goldUsdPerOunce: gold != null && gold > 0 ? gold : null,
      silverUsdPerOunce: silver != null && silver > 0 ? silver : null,
      fxRates: fx,
      updatedAt: updatedAt.toUtc(),
      stale: map['stale'] as bool? ?? status != 'fresh',
      fxStale: map['fx_stale'] as bool? ?? false,
      ratio: (map['gold_silver_ratio'] as num?)?.toDouble(),
      status: status,
    );
  }

  Future<FxRates> fetchFallbackFx() async {
    final json = await _client.getJson(ApiConfig.fxFallbackUrl);
    if (json is! Map) {
      throw ApiException('Unexpected exchange-rate response.');
    }
    final map = Map<String, dynamic>.from(json);
    final raw = map['rates'];
    if (raw is! Map) {
      throw ApiException('Exchange rates were missing from the response.');
    }
    final rates = <String, double>{'USD': 1};
    for (final entry in raw.entries) {
      final value = (entry.value as num?)?.toDouble();
      if (value != null && value > 0) {
        rates[entry.key.toString()] = value;
      }
    }
    final unix = (map['time_last_update_unix'] as num?)?.toInt();
    return FxRates(
      rates: rates,
      updatedAt: unix == null
          ? DateTime.now().toUtc()
          : DateTime.fromMillisecondsSinceEpoch(unix * 1000, isUtc: true),
      source: 'exchangerate-api.com',
      stale: false,
    );
  }

  Future<HistorySeries> fetchChart(Metal metal, HistoryRange range) async {
    final symbol = metal == Metal.gold ? 'xau' : 'silver';
    final url = '${ApiConfig.xausBase}/chart'
        '?symbol=$symbol&range=${range.apiRange}&interval=${range.apiInterval}';
    final json = await _client.getJson(url);
    if (json is! Map) {
      throw ApiException('Unexpected history response.');
    }
    final map = Map<String, dynamic>.from(json);
    final rawPoints = map['points'];
    if (rawPoints is! List) {
      throw ApiException('History points were missing from the response.');
    }
    final points = rawPoints
        .whereType<Map>()
        .map((point) => Candle.fromJson(Map<String, dynamic>.from(point)))
        .where((candle) => candle.close > 0)
        .toList()
      ..sort((a, b) => a.time.compareTo(b.time));

    final returnedRange = map['range']?.toString() ?? range.apiRange;
    String? coverage;
    if (metal == Metal.silver && (range == HistoryRange.fiveYears || range == HistoryRange.max)) {
      coverage = AppConstants.silverCoverageNote;
    }
    if (range == HistoryRange.max && returnedRange == 'max' && points.length < 400) {
      coverage =
          'Maximum history is sparse (about monthly points) before the recent period.';
    }

    final updatedAt = DateTime.tryParse(map['updated_at'] as String? ?? '') ??
        DateTime.now().toUtc();

    return HistorySeries(
      metal: metal,
      range: range,
      points: points,
      currency: 'USD',
      fetchedAt: DateTime.now().toUtc(),
      sourceLabel: 'COMEX benchmark · XAUS',
      coverageNote: coverage,
    ).copyWithFetchedAt(updatedAt);
  }

  void close() => _client.close();
}

extension on HistorySeries {
  /// The provider's own update time is more meaningful than "now" for history.
  HistorySeries copyWithFetchedAt(DateTime time) => HistorySeries(
        metal: metal,
        range: range,
        points: points,
        currency: currency,
        fetchedAt: time,
        alignedToSpot: alignedToSpot,
        sourceLabel: sourceLabel,
        coverageNote: coverageNote,
      );
}
