import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/app_settings.dart';
import '../models/market_snapshot.dart';
import '../models/metal.dart';
import '../models/price_alert.dart';
import '../services/alert_database.dart';
import '../services/notification_service.dart';
import '../utils/price_formatter.dart';
import 'settings_controller.dart';

/// Creates, stores, and evaluates price alerts.
///
/// Alerts are only evaluated when the app refreshes market data. Android may
/// pause the app in the background, so closed-app delivery is not guaranteed.
class AlertsController extends ChangeNotifier {
  AlertsController({
    required AlertDatabase database,
    required NotificationService notifications,
    required SettingsController settings,
  })  : _database = database,
        _notifications = notifications,
        _settings = settings;

  final AlertDatabase _database;
  final NotificationService _notifications;
  final SettingsController _settings;

  List<PriceAlert> _alerts = const [];
  List<AlertEvent> _events = const [];
  bool _loading = true;
  String? _error;
  bool _permissionRequested = false;

  List<PriceAlert> get alerts => _alerts;
  List<AlertEvent> get events => _events;
  bool get loading => _loading;
  String? get error => _error;
  int get activeCount => _alerts.where((alert) => alert.enabled).length;

  Future<void> initialize() async {
    _loading = true;
    notifyListeners();
    try {
      await _notifications.initialize();
      _alerts = await _database.loadAlerts();
      _events = await _database.recentEvents();
      _error = null;
    } catch (error) {
      _error = 'Could not load saved alerts.';
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  Future<bool> ensurePermission() async {
    if (!_settings.settings.notificationsEnabled) return false;
    if (_permissionRequested) return true;
    _permissionRequested = true;
    return _notifications.requestPermission();
  }

  Future<void> add(PriceAlert alert) async {
    await _database.upsertAlert(alert);
    _alerts = [alert, ..._alerts];
    notifyListeners();
  }

  Future<void> updateAlert(PriceAlert alert) async {
    await _database.upsertAlert(alert);
    _alerts = [
      for (final item in _alerts) item.id == alert.id ? alert : item,
    ];
    notifyListeners();
  }

  Future<void> remove(String id) async {
    await _database.deleteAlert(id);
    _alerts = _alerts.where((alert) => alert.id != id).toList();
    _events = _events.where((event) => event.alertId != id).toList();
    notifyListeners();
  }

  Future<void> toggle(PriceAlert alert, bool enabled) =>
      updateAlert(alert.copyWith(enabled: enabled));

  /// Called after every successful market refresh.
  Future<void> evaluate(MarketSnapshot snapshot, AppSettings settings) async {
    if (_alerts.isEmpty) return;
    final now = DateTime.now();
    var changed = false;
    final updated = <PriceAlert>[];

    for (final alert in _alerts) {
      if (!alert.enabled) {
        updated.add(alert);
        continue;
      }
      final quote = snapshot.quoteFor(alert.metal);
      final rate = snapshot.fx.rateFor(alert.currency);
      if (rate == null) {
        updated.add(alert.copyWith(lastCheckedAt: now));
        continue;
      }
      final perGram = quote.usdPerOunce * rate / 31.1034768;
      final dailyChangePct = _dailyChangePct(alert, snapshot);

      final triggered = switch (alert.condition) {
        AlertCondition.priceAbove => perGram >= alert.threshold,
        AlertCondition.priceBelow => perGram <= alert.threshold,
        AlertCondition.percentUp => dailyChangePct >= alert.threshold,
        AlertCondition.percentDown => dailyChangePct <= -alert.threshold.abs(),
      };

      if (triggered && _canRetrigger(alert, now)) {
        final message = alert.condition.isPercent
            ? '${alert.metal.label} moved '
                '${PriceFormatter.percent(dailyChangePct)} today.'
            : '${alert.metal.label} is now '
                '${PriceFormatter.money(perGram, alert.currency)} per gram.';
        await _database.recordEvent(
          alertId: alert.id,
          triggeredAt: now,
          price: perGram,
          message: message,
        );
        if (settings.notificationsEnabled) {
          await _notifications.showAlert(
            id: alert.id.hashCode & 0x7fffffff,
            title: 'AurumX alert · ${alert.metal.label}',
            body: message,
          );
        }
        updated.add(
          alert.copyWith(lastTriggeredAt: now, lastCheckedAt: now),
        );
        changed = true;
        await _database.upsertAlert(
          alert.copyWith(lastTriggeredAt: now, lastCheckedAt: now),
        );
      } else {
        updated.add(alert.copyWith(lastCheckedAt: now));
      }
    }

    if (changed) {
      _alerts = updated;
      _events = await _database.recentEvents();
      notifyListeners();
    }
  }

  /// Uses the cached daily history to estimate today's move when available.
  double _dailyChangePct(PriceAlert alert, MarketSnapshot snapshot) {
    final quote = snapshot.quoteFor(alert.metal);
    // Without history we cannot claim a percent move; return 0 so the alert
    // does not fire on invented data.
    final reference = _referencePrices[alert.metal];
    if (reference == null || reference <= 0) return 0;
    return (quote.usdPerOunce - reference) / reference * 100;
  }

  final Map<Metal, double> _referencePrices = {};

  /// Set from the history controller once a daily series is available.
  void setReferencePrice(Metal metal, double? previousClose) {
    if (previousClose == null || previousClose <= 0) return;
    _referencePrices[metal] = previousClose;
  }

  bool _canRetrigger(PriceAlert alert, DateTime now) {
    final last = alert.lastTriggeredAt;
    if (last == null) return true;
    return now.difference(last) >= const Duration(hours: 6);
  }

  Future<void> clearHistory() async {
    await _database.clearEvents();
    _events = const [];
    notifyListeners();
  }
}
