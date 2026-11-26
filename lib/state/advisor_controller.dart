import 'package:flutter/foundation.dart';

import '../models/advisor.dart';
import '../models/historical_price.dart';
import '../models/metal.dart';
import '../models/prediction.dart';
import '../services/advisor_engine.dart';
import 'history_controller.dart';

/// Runs the explainable buy-timing analysis for each metal.
class AdvisorController extends ChangeNotifier {
  AdvisorController({
    required HistoryController history,
    AdvisorEngine engine = const AdvisorEngine(),
  })  : _history = history,
        _engine = engine;

  final HistoryController _history;
  final AdvisorEngine _engine;

  final Map<Metal, AdvisorInsight> _insights = {};
  final Map<Metal, String> _errors = {};
  final Set<Metal> _loading = {};

  AdvisorInsight? insightFor(Metal metal) => _insights[metal];
  bool isLoading(Metal metal) => _loading.contains(metal);
  String? errorFor(Metal metal) => _errors[metal];

  Future<AdvisorInsight?> analyze(Metal metal, {bool force = false}) async {
    if (!force && _insights.containsKey(metal)) return _insights[metal];
    if (_loading.contains(metal)) return _insights[metal];

    _loading.add(metal);
    _errors.remove(metal);
    notifyListeners();

    try {
      final series = await _history.loadUsd(
        metal,
        HistoryRange.year,
        force: force,
      );
      if (series == null || series.points.length < 30) {
        throw PredictionException(
          'Not enough daily history for the advisor yet.',
          dataPoints: series?.points.length ?? 0,
        );
      }
      final spot = _history.lastSpot(metal) ?? series.lastClose ?? 0;
      final insight = _engine.analyze(
        metal: metal,
        series: series,
        currentUsdPerOz: spot,
      );
      _insights[metal] = insight;
      return insight;
    } on PredictionException catch (error) {
      _errors[metal] = error.message;
      return null;
    } catch (error) {
      _errors[metal] = 'Could not analyse the market right now.';
      return null;
    } finally {
      _loading.remove(metal);
      notifyListeners();
    }
  }

  Future<void> analyzeBoth({bool force = false}) async {
    await Future.wait([
      analyze(Metal.gold, force: force),
      analyze(Metal.silver, force: force),
    ]);
  }

  void invalidate() {
    _insights.clear();
    _errors.clear();
    notifyListeners();
  }
}
