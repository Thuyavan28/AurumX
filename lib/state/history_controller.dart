import 'package:flutter/foundation.dart';

import '../models/historical_price.dart';
import '../models/metal.dart';
import '../services/api_client.dart';
import '../services/market_service.dart';
import 'settings_controller.dart';

/// Loads and caches chart series per (metal, range, currency).
class HistoryController extends ChangeNotifier {
  HistoryController({
    required MarketService service,
    required SettingsController settings,
  })  : _service = service,
        _settings = settings;

  final MarketService _service;
  final SettingsController _settings;

  final Map<String, HistorySeries> _series = {};
  final Map<String, String> _errors = {};
  final Set<String> _loading = {};

  String _key(Metal metal, HistoryRange range, String currency) =>
      '${metal.name}.${range.name}.$currency';

  HistorySeries? seriesFor(Metal metal, HistoryRange range, [String? currency]) =>
      _series[_key(metal, range, currency ?? _settings.currency)];

  bool isLoading(Metal metal, HistoryRange range, [String? currency]) =>
      _loading.contains(_key(metal, range, currency ?? _settings.currency));

  String? errorFor(Metal metal, HistoryRange range, [String? currency]) =>
      _errors[_key(metal, range, currency ?? _settings.currency)];

  /// Loads a series for display, converting to the selected currency and
  /// aligning it to the live spot price.
  Future<HistorySeries?> load({
    required Metal metal,
    required HistoryRange range,
    String? currency,
    bool force = false,
  }) async {
    final code = currency ?? _settings.currency;
    final key = _key(metal, range, code);
    if (_loading.contains(key)) return _series[key];
    final spot = _spotFor(metal);
    if (spot == null) {
      _errors[key] = 'Waiting for a live price before loading history.';
      notifyListeners();
      return _series[key];
    }

    final rate = code == 'USD' ? 1.0 : (_rateFor(code) ?? 1.0);
    _loading.add(key);
    _errors.remove(key);
    notifyListeners();

    try {
      final series = await _service.loadHistory(
        metal: metal,
        range: range,
        currency: code,
        spotUsdPerOunce: spot,
        currentRate: rate,
        force: force,
      );
      _series[key] = series;
      return series;
    } on ApiException catch (error) {
      _errors[key] = error.message;
      return _series[key];
    } finally {
      _loading.remove(key);
      notifyListeners();
    }
  }

  /// Fetches a USD series for models without touching the display currency.
  Future<HistorySeries?> loadUsd(
    Metal metal,
    HistoryRange range, {
    bool force = false,
  }) async {
    final key = _key(metal, range, 'USD');
    if (_loading.contains(key)) return _series[key];
    final spot = _spotFor(metal);
    if (spot == null) return _series[key];

    _loading.add(key);
    notifyListeners();
    try {
      final series = await _service.loadHistory(
        metal: metal,
        range: range,
        currency: 'USD',
        spotUsdPerOunce: spot,
        currentRate: 1,
        force: force,
      );
      _series[key] = series;
      return series;
    } on ApiException catch (error) {
      _errors[key] = error.message;
      return _series[key];
    } finally {
      _loading.remove(key);
      notifyListeners();
    }
  }

  double? _spotFor(Metal metal) {
    final snapshot = _service.lastSnapshot;
    if (snapshot == null) return null;
    return snapshot.quoteFor(metal).usdPerOunce;
  }

  /// Latest live spot in USD per ounce, exposed to the model controllers.
  double? lastSpot(Metal metal) => _spotFor(metal);

  double? _rateFor(String currency) => _service.lastSnapshot?.fx.rateFor(currency);

  void clear() {
    _series.clear();
    _errors.clear();
    notifyListeners();
  }
}
