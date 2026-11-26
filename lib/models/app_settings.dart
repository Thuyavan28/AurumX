import 'package:material_ui/material_ui.dart';

import '../utils/constants.dart';
import 'metal.dart';

enum PriceUnit {
  gram(
    label: 'Gram (1g)',
    short: 'g',
    pillLabel: 'per gram',
    gramsPerUnit: 1.0,
  ),
  carat(
    label: 'Carat (8g)',
    short: 'ct',
    pillLabel: 'per carat (8g)',
    gramsPerUnit: AppConstants.caratGrams,
  ),
  troyOunce(
    label: 'Troy Ounce',
    short: 'oz',
    pillLabel: 'per troy oz',
    gramsPerUnit: AppConstants.troyOunceGrams,
  );

  const PriceUnit({
    required this.label,
    required this.short,
    required this.pillLabel,
    required this.gramsPerUnit,
  });

  final String label;
  final String short;
  final String pillLabel;
  final double gramsPerUnit;

  bool get isGram => this == PriceUnit.gram;
  bool get isCarat => this == PriceUnit.carat;

  /// Converts a per-troy-ounce value into this weight unit.
  double convertFromOunce(double perOunce) =>
      perOunce * gramsPerUnit / AppConstants.troyOunceGrams;
}

enum AppThemeChoice {
  aurumDark(label: 'Aurum Dark', description: 'Deep black with metallic gold'),
  midnight(label: 'Midnight', description: 'Pure-black OLED finish'),
  light(label: 'Daylight', description: 'Warm ivory with gold accents');

  const AppThemeChoice({required this.label, required this.description});

  final String label;
  final String description;
}

class AppSettings {
  const AppSettings({
    this.countryCode = 'IN',
    this.currency = 'INR',
    this.preferredMetal = Metal.gold,
    this.unit = PriceUnit.gram,
    this.theme = AppThemeChoice.aurumDark,
    this.refreshSeconds = 60,
    this.notificationsEnabled = true,
    this.showRetailEstimate = true,
    this.showBothGramAndCarat = true,
    this.backendUrl = '',
  });

  final String countryCode;
  final String currency;
  final Metal preferredMetal;
  final PriceUnit unit;
  final AppThemeChoice theme;
  final int refreshSeconds;
  final bool notificationsEnabled;
  final bool showRetailEstimate;
  final bool showBothGramAndCarat;
  final String backendUrl;

  bool get isDark => theme != AppThemeChoice.light;

  AppSettings copyWith({
    String? countryCode,
    String? currency,
    Metal? preferredMetal,
    PriceUnit? unit,
    AppThemeChoice? theme,
    int? refreshSeconds,
    bool? notificationsEnabled,
    bool? showRetailEstimate,
    bool? showBothGramAndCarat,
    String? backendUrl,
  }) {
    return AppSettings(
      countryCode: countryCode ?? this.countryCode,
      currency: currency ?? this.currency,
      preferredMetal: preferredMetal ?? this.preferredMetal,
      unit: unit ?? this.unit,
      theme: theme ?? this.theme,
      refreshSeconds: refreshSeconds ?? this.refreshSeconds,
      notificationsEnabled: notificationsEnabled ?? this.notificationsEnabled,
      showRetailEstimate: showRetailEstimate ?? this.showRetailEstimate,
      showBothGramAndCarat:
          showBothGramAndCarat ?? this.showBothGramAndCarat,
      backendUrl: backendUrl ?? this.backendUrl,
    );
  }

  Map<String, dynamic> toJson() => {
        'countryCode': countryCode,
        'currency': currency,
        'preferredMetal': preferredMetal.name,
        'unit': unit.name,
        'theme': theme.name,
        'refreshSeconds': refreshSeconds,
        'notificationsEnabled': notificationsEnabled,
        'showRetailEstimate': showRetailEstimate,
        'showBothGramAndCarat': showBothGramAndCarat,
        'backendUrl': backendUrl,
      };

  factory AppSettings.fromJson(Map<String, dynamic> json) {
    return AppSettings(
      countryCode: _string(json['countryCode'], 'IN'),
      currency: _string(json['currency'], 'INR'),
      preferredMetal: Metal.fromName(_string(json['preferredMetal'], 'gold')),
      unit: PriceUnit.values.firstWhere(
        (unit) => unit.name == json['unit'],
        orElse: () => PriceUnit.gram,
      ),
      theme: AppThemeChoice.values.firstWhere(
        (theme) => theme.name == json['theme'],
        orElse: () => AppThemeChoice.aurumDark,
      ),
      refreshSeconds: _int(json['refreshSeconds'], 60),
      notificationsEnabled: _bool(json['notificationsEnabled'], true),
      showRetailEstimate: _bool(json['showRetailEstimate'], true),
      showBothGramAndCarat: _bool(json['showBothGramAndCarat'], true),
      backendUrl: _string(json['backendUrl'], ''),
    );
  }

  static String _string(Object? value, String fallback) =>
      value is String ? value : fallback;

  static int _int(Object? value, int fallback) {
    if (value is num) return value.toInt();
    if (value is String) return int.tryParse(value) ?? fallback;
    return fallback;
  }

  static bool _bool(Object? value, bool fallback) {
    if (value is bool) return value;
    if (value is String) return value.toLowerCase() == 'true';
    return fallback;
  }

  String get refreshLabel {
    if (refreshSeconds <= 0) return 'Off';
    if (refreshSeconds < 60) return '${refreshSeconds}s';
    return '${refreshSeconds ~/ 60} min';
  }

  ThemeMode get themeMode {
    switch (theme) {
      case AppThemeChoice.light:
        return ThemeMode.light;
      case AppThemeChoice.aurumDark:
      case AppThemeChoice.midnight:
        return ThemeMode.dark;
    }
  }
}
