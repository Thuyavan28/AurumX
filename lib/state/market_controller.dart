import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/app_settings.dart';
import '../models/market_snapshot.dart';
import '../models/metal.dart';
import '../services/api_client.dart';
import '../services/market_service.dart';
import 'alerts_controller.dart';
import 'settings_controller.dart';

/// Holds the current market snapshot and drives automatic refresh.
class MarketController extends ChangeNotifier {
  MarketController({
    required MarketService service,
    required SettingsController settings,
    required AlertsController alerts,
  })  : _service = service,
        _settings = settings,
        _alerts = alerts {
    _settings.addListener(_onSettingsChanged);
  }

  final MarketService _service;
  final SettingsController _settings;
  final AlertsController _alerts;

  MarketSnapshot? _snapshot;
  bool _loading = false;
  bool _refreshing = false;
  String? _error;
  DateTime? _lastAttempt;
  Timer? _timer;
  bool _disposed = false;

  MarketSnapshot? get snapshot => _snapshot;
  bool get loading => _loading;
  bool get refreshing => _refreshing;
  String? get error => _error;
  bool get hasData => _snapshot != null;
  bool get isStale => _snapshot?.isStale ?? false;
  DateTime? get lastUpdated => _snapshot?.fetchedAt;

  /// The provider's own quote timestamp (the newest of gold and silver).
  DateTime? get quoteUpdatedAt {
    final snapshot = _snapshot;
    if (snapshot == null) return null;
    return snapshot.gold.updatedAt.isAfter(snapshot.silver.updatedAt)
        ? snapshot.gold.updatedAt
        : snapshot.silver.updatedAt;
  }
  List<String> get warnings => _snapshot?.warnings ?? const [];
  double? get goldSilverRatio => _snapshot?.goldSilverRatio;

  double? get goldUsdPerOz => _snapshot?.gold.usdPerOunce;
  double? get silverUsdPerOz => _snapshot?.silver.usdPerOunce;

  double? rateFor(String currency) => _snapshot?.fx.rateFor(currency);

  /// Price in the display currency for the active or requested [PriceUnit].
  double? price(
    Metal metal, {
    String? currency,
    PriceUnit? unit,
    bool? grams,
    int karat = 24,
  }) {
    final snapshot = _snapshot;
    if (snapshot == null) return null;
    final code = currency ?? _settings.currency;
    final rate = snapshot.fx.rateFor(code);
    if (rate == null) return null;
    final perOunce = snapshot.quoteFor(metal).usdPerOunce * rate;
    final effectiveUnit = unit ??
        (grams == null
            ? _settings.unit
            : (grams ? PriceUnit.gram : PriceUnit.troyOunce));
    final perUnit = effectiveUnit.convertFromOunce(perOunce);
    return _service.purityAdjusted(perUnit, karat);
  }

  /// Indicative retail estimate with the country premium applied.
  double? retailPrice(Metal metal, {int karat = 24}) {
    final spot = price(metal, karat: karat);
    if (spot == null) return null;
    final premium = _settings.country.premiumFor(metal == Metal.gold);
    return _service.retailEstimate(spot, premium);
  }

  /// 24-hour change is derived from the intraday series when available.
  double? changePct(Metal metal) => _changePct[metal];
  final Map<Metal, double?> _changePct = {};

  void setChangePct(Metal metal, double? value) {
    _changePct[metal] = value;
  }

  Future<void> initialize() async {
    if (_snapshot != null || _loading) return;
    await refresh(initial: true);
  }

  Future<void> refresh({bool initial = false}) async {
    if (_loading || _refreshing) return;
    if (initial) {
      _loading = true;
    } else {
      _refreshing = true;
    }
    _lastAttempt = DateTime.now();
    _safeNotify();

    try {
      final snapshot = await _service.loadSnapshot(force: true);
      _snapshot = snapshot;
      _error = null;
      await _alerts.evaluate(snapshot, _settings.settings);
    } on ApiException catch (error) {
      _error = error.message;
      if (_snapshot == null) {
        final cached = _service.cachedSnapshot();
        if (cached != null) {
          _snapshot = cached;
          _service.adoptCachedSnapshot(cached);
        }
      }
    } catch (error) {
      _error = 'Something went wrong while updating prices.';
      if (_snapshot == null) {
        final cached = _service.cachedSnapshot();
        if (cached != null) {
          _snapshot = cached;
          _service.adoptCachedSnapshot(cached);
        }
      }
    } finally {
      _loading = false;
      _refreshing = false;
      _safeNotify();
    }
  }

  void startAutoRefresh() {
    _timer?.cancel();
    final seconds = _settings.settings.refreshSeconds;
    if (seconds <= 0) return;
    _timer = Timer.periodic(Duration(seconds: seconds), (_) {
      if (_disposed) return;
      refresh();
    });
  }

  void stopAutoRefresh() {
    _timer?.cancel();
    _timer = null;
  }

  void _onSettingsChanged() {
    startAutoRefresh();
  }

  /// Call when the app returns to the foreground.
  void onResumed() {
    startAutoRefresh();
    final last = _lastAttempt;
    if (last == null ||
        DateTime.now().difference(last) >= const Duration(seconds: 30)) {
      refresh();
    }
  }

  void onPaused() => stopAutoRefresh();

  void _safeNotify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _timer?.cancel();
    _settings.removeListener(_onSettingsChanged);
    _service.dispose();
    super.dispose();
  }
}
