import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// Thin wrapper over SharedPreferences with JSON helpers.
///
/// Every read is defensive: corrupt or missing data returns the fallback
/// instead of throwing, so a bad cache can never brick the app.
class CacheService {
  CacheService(this._prefs);

  final SharedPreferences _prefs;

  static Future<CacheService> create() async {
    final prefs = await SharedPreferences.getInstance();
    return CacheService(prefs);
  }

  static const String _snapshotKey = 'cache.market.snapshot';
  static const String _historyPrefix = 'cache.history.';
  static const String _historyIndexKey = 'cache.history.index';
  static const String _fxHistoryPrefix = 'cache.fx.history.';

  String? readString(String key) => _prefs.getString(key);

  Future<void> writeString(String key, String value) =>
      _prefs.setString(key, value);

  Future<void> remove(String key) => _prefs.remove(key);

  Map<String, dynamic>? readJson(String key) {
    final raw = _prefs.getString(key);
    if (raw == null || raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map) {
        return Map<String, dynamic>.from(decoded);
      }
    } on FormatException {
      // Corrupt cache: drop it silently.
      _prefs.remove(key);
    }
    return null;
  }

  Future<void> writeJson(String key, Map<String, dynamic> value) =>
      _prefs.setString(key, jsonEncode(value));

  // ---------------------------------------------------------------- snapshot

  Map<String, dynamic>? readSnapshot() => readJson(_snapshotKey);

  Future<void> saveSnapshot(Map<String, dynamic> json) =>
      writeJson(_snapshotKey, json);

  // ----------------------------------------------------------------- history

  String _historyKey(String metal, String range, String currency) =>
      '$_historyPrefix$metal.$range.$currency';

  Map<String, dynamic>? readHistory(String metal, String range, String currency) =>
      readJson(_historyKey(metal, range, currency));

  Future<void> saveHistory(
    String metal,
    String range,
    String currency,
    Map<String, dynamic> json,
  ) async {
    await writeJson(_historyKey(metal, range, currency), json);
    final index = _prefs.getStringList(_historyIndexKey) ?? <String>[];
    final key = _historyKey(metal, range, currency);
    if (!index.contains(key)) {
      index.add(key);
      await _prefs.setStringList(_historyIndexKey, index);
    }
  }

  /// Keeps storage bounded on phones with little free space.
  Future<void> pruneHistory({int keep = 24}) async {
    final index = _prefs.getStringList(_historyIndexKey) ?? <String>[];
    if (index.length <= keep) return;
    final stale = index.sublist(0, index.length - keep);
    for (final key in stale) {
      await _prefs.remove(key);
    }
    await _prefs.setStringList(
      _historyIndexKey,
      index.sublist(index.length - keep),
    );
  }

  // --------------------------------------------------------------------- fx

  Map<String, dynamic>? readHistoricalFx(String currency, String dayKey) =>
      readJson('$_fxHistoryPrefix$currency.$dayKey');

  Future<void> saveHistoricalFx(
    String currency,
    String dayKey,
    Map<String, dynamic> json,
  ) =>
      writeJson('$_fxHistoryPrefix$currency.$dayKey', json);

  Future<void> clearAll() async {
    final keys = _prefs
        .getKeys()
        .where((key) => key.startsWith('cache.'))
        .toList();
    for (final key in keys) {
      await _prefs.remove(key);
    }
  }
}
