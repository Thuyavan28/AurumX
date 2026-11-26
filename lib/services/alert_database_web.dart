import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/price_alert.dart';
import 'alert_database_store.dart';

/// Opens a SharedPreferences-backed alert store for Flutter Web.
Future<AlertStore> openAlertStore({String? path}) async {
  final prefs = await SharedPreferences.getInstance();
  return _WebAlertStore(prefs);
}

class _WebAlertStore implements AlertStore {
  _WebAlertStore(this._prefs);

  final SharedPreferences _prefs;

  static const String _alertsKey = 'aurumx.web.alerts.v1';
  static const String _eventsKey = 'aurumx.web.alert_events.v1';

  List<Map<String, dynamic>> _readList(String key) {
    final raw = _prefs.getString(key);
    if (raw == null || raw.isEmpty) return [];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is List) {
        return decoded
            .whereType<Map>()
            .map((item) => Map<String, dynamic>.from(item))
            .toList();
      }
    } on FormatException {
      _prefs.remove(key);
    }
    return [];
  }

  Future<void> _writeList(String key, List<Map<String, dynamic>> items) =>
      _prefs.setString(key, jsonEncode(items));

  @override
  Future<List<PriceAlert>> loadAlerts() async {
    final alerts = _readList(_alertsKey).map(PriceAlert.fromJson).toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return alerts;
  }

  @override
  Future<void> upsertAlert(PriceAlert alert) async {
    final alerts = await loadAlerts();
    final idx = alerts.indexWhere((item) => item.id == alert.id);
    if (idx >= 0) {
      alerts[idx] = alert;
    } else {
      alerts.insert(0, alert);
    }
    await _writeList(
      _alertsKey,
      alerts.map((item) => item.toJson()).toList(),
    );
  }

  @override
  Future<void> deleteAlert(String id) async {
    final alerts = (await loadAlerts()).where((item) => item.id != id).toList();
    await _writeList(
      _alertsKey,
      alerts.map((item) => item.toJson()).toList(),
    );
    final events = _readList(_eventsKey)
        .map(AlertEvent.fromJson)
        .where((event) => event.alertId != id)
        .toList();
    await _writeList(
      _eventsKey,
      events.map((event) => event.toJson()).toList(),
    );
  }

  @override
  Future<void> recordEvent({
    required String alertId,
    required DateTime triggeredAt,
    required double price,
    required String message,
  }) async {
    final events = _readList(_eventsKey).map(AlertEvent.fromJson).toList();
    final nextId = events.isEmpty
        ? 1
        : events.map((e) => e.id).reduce((a, b) => a > b ? a : b) + 1;
    events.insert(
      0,
      AlertEvent(
        id: nextId,
        alertId: alertId,
        triggeredAt: triggeredAt,
        price: price,
        message: message,
      ),
    );
    await _writeList(
      _eventsKey,
      events.take(200).map((event) => event.toJson()).toList(),
    );
  }

  @override
  Future<List<AlertEvent>> recentEvents({int limit = 50}) async {
    final events = _readList(_eventsKey).map(AlertEvent.fromJson).toList()
      ..sort((a, b) => b.triggeredAt.compareTo(a.triggeredAt));
    return events.take(limit).toList();
  }

  @override
  Future<void> clearEvents() => _prefs.remove(_eventsKey);

  @override
  Future<void> close() async {}
}
