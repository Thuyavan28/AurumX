import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../models/metal.dart';
import '../models/price_alert.dart';
import 'alert_database_store.dart';

/// Opens the SQLite-backed alert store for native IO platforms.
Future<AlertStore> openAlertStore({String? path}) async {
  final dbPath = path ?? p.join(await getDatabasesPath(), 'aurumx.db');
  final db = await openDatabase(
    dbPath,
    version: 1,
    onCreate: (database, version) async {
      await database.execute('''
        CREATE TABLE ${_SqliteAlertStore._alertsTable} (
          id TEXT PRIMARY KEY,
          metal TEXT NOT NULL,
          condition TEXT NOT NULL,
          threshold REAL NOT NULL,
          currency TEXT NOT NULL,
          enabled INTEGER NOT NULL,
          created_at TEXT NOT NULL,
          last_triggered_at TEXT,
          last_checked_at TEXT,
          note TEXT
        )
      ''');
      await database.execute('''
        CREATE TABLE ${_SqliteAlertStore._eventsTable} (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          alert_id TEXT NOT NULL,
          triggered_at TEXT NOT NULL,
          price REAL NOT NULL,
          message TEXT NOT NULL
        )
      ''');
      await database.execute(
        'CREATE INDEX idx_events_alert ON ${_SqliteAlertStore._eventsTable} (alert_id)',
      );
    },
  );
  return _SqliteAlertStore(db);
}

class _SqliteAlertStore implements AlertStore {
  _SqliteAlertStore(this._db);

  final Database _db;

  static const String _alertsTable = 'alerts';
  static const String _eventsTable = 'alert_events';

  @override
  Future<List<PriceAlert>> loadAlerts() async {
    final rows = await _db.query(_alertsTable, orderBy: 'created_at DESC');
    return rows.map(_alertFromRow).toList();
  }

  @override
  Future<void> upsertAlert(PriceAlert alert) async {
    await _db.insert(
      _alertsTable,
      _alertToRow(alert),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  @override
  Future<void> deleteAlert(String id) async {
    await _db.delete(_alertsTable, where: 'id = ?', whereArgs: [id]);
    await _db.delete(_eventsTable, where: 'alert_id = ?', whereArgs: [id]);
  }

  @override
  Future<void> recordEvent({
    required String alertId,
    required DateTime triggeredAt,
    required double price,
    required String message,
  }) async {
    await _db.insert(_eventsTable, {
      'alert_id': alertId,
      'triggered_at': triggeredAt.toIso8601String(),
      'price': price,
      'message': message,
    });
  }

  @override
  Future<List<AlertEvent>> recentEvents({int limit = 50}) async {
    final rows = await _db.query(
      _eventsTable,
      orderBy: 'triggered_at DESC',
      limit: limit,
    );
    return rows
        .map(
          (row) => AlertEvent(
            id: row['id'] as int,
            alertId: row['alert_id'] as String,
            triggeredAt:
                DateTime.tryParse(row['triggered_at'] as String? ?? '') ??
                    DateTime.now(),
            price: (row['price'] as num?)?.toDouble() ?? 0,
            message: row['message'] as String? ?? '',
          ),
        )
        .toList();
  }

  @override
  Future<void> clearEvents() => _db.delete(_eventsTable);

  @override
  Future<void> close() => _db.close();

  Map<String, Object?> _alertToRow(PriceAlert alert) => {
        'id': alert.id,
        'metal': alert.metal.name,
        'condition': alert.condition.name,
        'threshold': alert.threshold,
        'currency': alert.currency,
        'enabled': alert.enabled ? 1 : 0,
        'created_at': alert.createdAt.toIso8601String(),
        'last_triggered_at': alert.lastTriggeredAt?.toIso8601String(),
        'last_checked_at': alert.lastCheckedAt?.toIso8601String(),
        'note': alert.note,
      };

  PriceAlert _alertFromRow(Map<String, Object?> row) => PriceAlert(
        id: row['id'] as String,
        metal: (row['metal'] as String?) == 'silver'
            ? Metal.silver
            : Metal.gold,
        condition: AlertCondition.fromName(row['condition'] as String? ?? ''),
        threshold: (row['threshold'] as num?)?.toDouble() ?? 0,
        currency: row['currency'] as String? ?? 'INR',
        enabled: (row['enabled'] as int? ?? 1) == 1,
        createdAt: DateTime.tryParse(row['created_at'] as String? ?? '') ??
            DateTime.now(),
        lastTriggeredAt:
            DateTime.tryParse(row['last_triggered_at'] as String? ?? ''),
        lastCheckedAt:
            DateTime.tryParse(row['last_checked_at'] as String? ?? ''),
        note: row['note'] as String? ?? '',
      );
}
