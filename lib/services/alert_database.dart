import '../models/price_alert.dart';
import 'alert_database_store.dart';
import 'alert_database_web.dart'
    if (dart.library.io) 'alert_database_io.dart';

export 'alert_database_store.dart' show AlertEvent;

/// Local-only persistence for alerts and their trigger history.
///
/// Uses SQLite on native platforms and SharedPreferences on the web so
/// everything remains local to the device or browser.
class AlertDatabase {
  AlertDatabase._(this._store);

  final AlertStore _store;

  static Future<AlertDatabase> open({String? path}) async {
    final store = await openAlertStore(path: path);
    return AlertDatabase._(store);
  }

  Future<List<PriceAlert>> loadAlerts() => _store.loadAlerts();

  Future<void> upsertAlert(PriceAlert alert) => _store.upsertAlert(alert);

  Future<void> deleteAlert(String id) => _store.deleteAlert(id);

  Future<void> recordEvent({
    required String alertId,
    required DateTime triggeredAt,
    required double price,
    required String message,
  }) =>
      _store.recordEvent(
        alertId: alertId,
        triggeredAt: triggeredAt,
        price: price,
        message: message,
      );

  Future<List<AlertEvent>> recentEvents({int limit = 50}) =>
      _store.recentEvents(limit: limit);

  Future<void> clearEvents() => _store.clearEvents();

  Future<void> close() => _store.close();
}
