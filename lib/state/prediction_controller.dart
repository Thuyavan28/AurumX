import 'package:flutter/foundation.dart';

import '../models/historical_price.dart';
import '../models/metal.dart';
import '../models/prediction.dart';
import '../services/forecast_engine.dart';
import '../utils/constants.dart';
import 'history_controller.dart';
import 'settings_controller.dart';

/// Produces and caches on-device forecasts for each metal and horizon.
class PredictionController extends ChangeNotifier {
  PredictionController({
    required HistoryController history,
    required SettingsController settings,
    ForecastEngine engine = const ForecastEngine(),
  })  : _history = history,
        _settings = settings,
        _engine = engine;

  final HistoryController _history;
  final SettingsController _settings;
  final ForecastEngine _engine;

  final Map<String, PredictionResult> _results = {};
  final Map<String, String> _errors = {};
  final Set<String> _loading = {};

  String _key(Metal metal, ForecastHorizon horizon) =>
      '${metal.name}.${horizon.name}';

  PredictionResult? resultFor(Metal metal, ForecastHorizon horizon) =>
      _results[_key(metal, horizon)];

  bool isLoading(Metal metal, ForecastHorizon horizon) =>
      _loading.contains(_key(metal, horizon));

  String? errorFor(Metal metal, ForecastHorizon horizon) =>
      _errors[_key(metal, horizon)];

  bool get hasCurrencyContext => _settings.currency.isNotEmpty;

  /// Generates forecasts across all horizons for [metal] from cached/live 1Y history.
  Future<void> generateAll({
    required Metal metal,
    bool force = false,
  }) async {
    final loadingKeys = [
      for (final horizon in ForecastHorizon.values) _key(metal, horizon),
    ];
    final needsWork = force ||
        ForecastHorizon.values.any(
          (horizon) => !_results.containsKey(_key(metal, horizon)),
        );
    if (!needsWork) return;
    if (loadingKeys.any(_loading.contains)) return;

    _loading.addAll(loadingKeys);
    for (final key in loadingKeys) {
      _errors.remove(key);
    }
    notifyListeners();

    try {
      final series = await _history.loadUsd(
        metal,
        HistoryRange.year,
        force: force,
      );
      if (series == null ||
          series.points.length < AppConstants.minPredictionPoints) {
        throw PredictionException(
          'Not enough daily history is available to forecast yet.',
          dataPoints: series?.points.length ?? 0,
        );
      }
      final spot = _history.lastSpot(metal) ?? series.lastClose ?? 0;

      for (final horizon in ForecastHorizon.values) {
        final result = _engine.fromSeries(
          series: series,
          horizon: horizon,
          spotUsdPerOz: spot,
        );
        _results[_key(metal, horizon)] = result;
      }
    } on PredictionException catch (error) {
      for (final key in loadingKeys) {
        _errors[key] = error.message;
      }
    } catch (_) {
      for (final key in loadingKeys) {
        _errors[key] = 'Could not build a forecast right now.';
      }
    } finally {
      _loading.removeAll(loadingKeys);
      notifyListeners();
    }
  }

  Future<PredictionResult?> generate({
    required Metal metal,
    required ForecastHorizon horizon,
    bool force = false,
  }) async {
    await generateAll(metal: metal, force: force);
    return _results[_key(metal, horizon)];
  }

  void invalidate() {
    _results.clear();
    _errors.clear();
    notifyListeners();
  }
}
