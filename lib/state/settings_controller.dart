import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/countries.dart';
import '../models/app_settings.dart';
import '../models/country.dart';
import '../models/metal.dart';

/// Owns the user's preferences and persists them locally.
class SettingsController extends ChangeNotifier {
  SettingsController(this._prefs) {
    _load();
  }

  final SharedPreferences _prefs;
  static const String _key = 'aurumx.settings.v1';

  AppSettings _settings = const AppSettings();
  AppSettings get settings => _settings;

  Country get country => countryByCode(_settings.countryCode);
  String get currency => _settings.currency;
  Metal get metal => _settings.preferredMetal;
  PriceUnit get unit => _settings.unit;
  bool get grams => _settings.unit.isGram;
  bool get showBothGramAndCarat => _settings.showBothGramAndCarat;
  AppThemeChoice get theme => _settings.theme;

  void _load() {
    final raw = _prefs.getString(_key);
    if (raw == null || raw.isEmpty) return;
    try {
      final json = jsonDecode(raw);
      if (json is Map) {
        _settings = AppSettings.fromJson(Map<String, dynamic>.from(json));
      }
    } catch (_) {
      // Ignore corrupt preferences and keep defaults.
    }
  }

  Future<void> _persist() async {
    await _prefs.setString(_key, jsonEncode(_settings.toJson()));
  }

  Future<void> update(AppSettings next) async {
    _settings = next;
    notifyListeners();
    await _persist();
  }

  Future<void> setCountry(String code) async {
    final selected = countryByCode(code);
    await update(
      _settings.copyWith(
        countryCode: selected.code,
        currency: selected.currency,
      ),
    );
  }

  Future<void> setCurrency(String currency) async {
    // Currency is a display choice only. Changing it must not silently change
    // the selected country (which drives retail premiums and tax notes).
    await update(_settings.copyWith(currency: currency.toUpperCase()));
  }

  Future<void> setMetal(Metal metal) =>
      update(_settings.copyWith(preferredMetal: metal));

  Future<void> setUnit(PriceUnit unit) =>
      update(_settings.copyWith(unit: unit));

  Future<void> setTheme(AppThemeChoice theme) =>
      update(_settings.copyWith(theme: theme));

  Future<void> setRefreshSeconds(int seconds) =>
      update(_settings.copyWith(refreshSeconds: seconds));

  Future<void> setNotificationsEnabled(bool enabled) =>
      update(_settings.copyWith(notificationsEnabled: enabled));

  Future<void> setShowRetailEstimate(bool show) =>
      update(_settings.copyWith(showRetailEstimate: show));

  Future<void> setShowBothGramAndCarat(bool show) =>
      update(_settings.copyWith(showBothGramAndCarat: show));

  Future<void> setBackendUrl(String url) =>
      update(_settings.copyWith(backendUrl: url.trim()));

  Future<void> toggleUnit() {
    final next = switch (_settings.unit) {
      PriceUnit.gram => PriceUnit.carat,
      PriceUnit.carat => PriceUnit.troyOunce,
      PriceUnit.troyOunce => PriceUnit.gram,
    };
    return setUnit(next);
  }

  Future<void> reset() async {
    _settings = const AppSettings();
    notifyListeners();
    await _persist();
  }
}
