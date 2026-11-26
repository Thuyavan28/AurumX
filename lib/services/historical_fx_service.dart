import 'dart:convert';

import '../utils/constants.dart';
import 'api_client.dart';
import 'cache_service.dart';

/// Historical USD -> local currency rates from the ECB via Frankfurter.
///
/// Frankfurter does not publish AED or SAR (both are USD-pegged), so those
/// currencies fall back to the current live rate for every historical day.
class HistoricalFxService {
  HistoricalFxService({required CacheService cache, ApiClient? client})
      : _cache = cache,
        _client = client ?? ApiClient();

  final CacheService _cache;
  final ApiClient _client;

  /// Returns a day -> rate map. Missing days are filled with the closest
  /// earlier rate by [rateFor].
  Future<Map<DateTime, double>> ratesForRange(
    String currency,
    DateTime start,
    DateTime end,
    double fallbackRate,
  ) async {
    final code = currency.toUpperCase();
    if (code == 'USD') {
      return {_dayKey(start): 1};
    }
    if (!AppConstants.historicalFxCurrencies.contains(code)) {
      // Pegged or unsupported: one constant rate is honest and stable.
      return {_dayKey(start): fallbackRate};
    }

    final cacheKey = '$code.${_dayKey(start)}.${_dayKey(end)}';
    final cached = _cache.readJson('cache.fx.range.$cacheKey');
    if (cached != null) {
      final rates = _decode(cached);
      if (rates.isNotEmpty) return rates;
    }

    final url = '${ApiConfig.frankfurterBase}/'
        '${_iso(start)}..${_iso(end)}?base=USD&symbols=$code';
    try {
      final json = await _client.getJson(url);
      if (json is Map) {
        final rates = _decode(Map<String, dynamic>.from(json));
        if (rates.isNotEmpty) {
          await _cache.writeJson('cache.fx.range.$cacheKey', {
            'rates': {
              for (final entry in rates.entries)
                _iso(entry.key): entry.value,
            },
          });
          return rates;
        }
      }
    } on ApiException {
      // Fall through to the constant rate.
    }
    return {_dayKey(start): fallbackRate};
  }

  Map<DateTime, double> _decode(Map<String, dynamic> json) {
    final raw = json['rates'];
    final result = <DateTime, double>{};
    if (raw is Map) {
      for (final entry in raw.entries) {
        final date = DateTime.tryParse(entry.key.toString());
        final value = entry.value;
        if (date == null) continue;
        if (value is num) {
          result[_dayKey(date)] = value.toDouble();
        } else if (value is Map) {
          // Range responses look like {"2024-01-02": {"INR": 83.1}}
          for (final inner in value.values) {
            if (inner is num) {
              result[_dayKey(date)] = inner.toDouble();
              break;
            }
          }
        }
      }
    }
    return result;
  }

  /// Nearest rate at or before [day], else the earliest available rate.
  static double? rateFor(Map<DateTime, double> rates, DateTime day) {
    if (rates.isEmpty) return null;
    final key = _dayKey(day);
    final direct = rates[key];
    if (direct != null) return direct;
    final sorted = rates.keys.toList()..sort();
    double? best;
    for (final candidate in sorted) {
      if (!candidate.isAfter(key)) {
        best = rates[candidate];
      } else {
        break;
      }
    }
    return best ?? rates[sorted.first];
  }

  static DateTime _dayKey(DateTime date) =>
      DateTime.utc(date.year, date.month, date.day);

  static String _iso(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-'
      '${date.month.toString().padLeft(2, '0')}-'
      '${date.day.toString().padLeft(2, '0')}';

  /// Exposed for tests and for the Settings "clear cache" action.
  static String encodeRates(Map<DateTime, double> rates) => jsonEncode({
        for (final entry in rates.entries) _iso(entry.key): entry.value,
      });
}
