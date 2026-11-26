import '../utils/constants.dart';
import 'metal.dart';

class MetalQuote {
  const MetalQuote({
    required this.metal,
    required this.usdPerOunce,
    required this.updatedAt,
    required this.fetchedAt,
    required this.source,
    this.stale = false,
  });

  final Metal metal;

  /// Always stored in USD per troy ounce, the market convention.
  final double usdPerOunce;
  final DateTime updatedAt;
  final DateTime fetchedAt;
  final String source;
  final bool stale;

  double get usdPerGram => usdPerOunce / AppConstants.troyOunceGrams;

  Map<String, dynamic> toJson() => {
        'metal': metal.name,
        'usdPerOunce': usdPerOunce,
        'updatedAt': updatedAt.toIso8601String(),
        'fetchedAt': fetchedAt.toIso8601String(),
        'source': source,
        'stale': stale,
      };

  factory MetalQuote.fromJson(Map<String, dynamic> json) {
    return MetalQuote(
      metal: Metal.fromName(json['metal'] as String? ?? 'gold'),
      usdPerOunce: (json['usdPerOunce'] as num?)?.toDouble() ?? 0,
      updatedAt: DateTime.tryParse(json['updatedAt'] as String? ?? '') ??
          DateTime.now().toUtc(),
      fetchedAt: DateTime.tryParse(json['fetchedAt'] as String? ?? '') ??
          DateTime.now().toUtc(),
      source: json['source'] as String? ?? 'cache',
      stale: json['stale'] as bool? ?? true,
    );
  }
}

class FxRates {
  const FxRates({
    required this.rates,
    required this.updatedAt,
    required this.source,
    this.stale = false,
  });

  /// USD -> currency multipliers.
  final Map<String, double> rates;
  final DateTime updatedAt;
  final String source;
  final bool stale;

  double? rateFor(String currency) {
    if (currency.toUpperCase() == 'USD') return 1;
    final rate = rates[currency.toUpperCase()];
    if (rate == null || rate <= 0) return null;
    return rate;
  }

  Map<String, dynamic> toJson() => {
        'rates': rates,
        'updatedAt': updatedAt.toIso8601String(),
        'source': source,
        'stale': stale,
      };

  factory FxRates.fromJson(Map<String, dynamic> json) {
    final raw = json['rates'] as Map? ?? const {};
    return FxRates(
      rates: raw.map(
        (key, value) => MapEntry(key.toString(), (value as num).toDouble()),
      ),
      updatedAt: DateTime.tryParse(json['updatedAt'] as String? ?? '') ??
          DateTime.now().toUtc(),
      source: json['source'] as String? ?? 'cache',
      stale: json['stale'] as bool? ?? true,
    );
  }
}

class MarketSnapshot {
  const MarketSnapshot({
    required this.gold,
    required this.silver,
    required this.fx,
    required this.fetchedAt,
    this.warnings = const [],
  });

  final MetalQuote gold;
  final MetalQuote silver;
  final FxRates fx;
  final DateTime fetchedAt;
  final List<String> warnings;

  MetalQuote quoteFor(Metal metal) => metal == Metal.gold ? gold : silver;

  double get goldSilverRatio {
    if (silver.usdPerOunce <= 0) return 0;
    return gold.usdPerOunce / silver.usdPerOunce;
  }

  bool get isStale => gold.stale || silver.stale || fx.stale;

  Map<String, dynamic> toJson() => {
        'gold': gold.toJson(),
        'silver': silver.toJson(),
        'fx': fx.toJson(),
        'fetchedAt': fetchedAt.toIso8601String(),
        'warnings': warnings,
      };

  factory MarketSnapshot.fromJson(Map<String, dynamic> json) {
    return MarketSnapshot(
      gold: MetalQuote.fromJson(
        Map<String, dynamic>.from(json['gold'] as Map? ?? const {}),
      ),
      silver: MetalQuote.fromJson(
        Map<String, dynamic>.from(json['silver'] as Map? ?? const {}),
      ),
      fx: FxRates.fromJson(
        Map<String, dynamic>.from(json['fx'] as Map? ?? const {}),
      ),
      fetchedAt: DateTime.tryParse(json['fetchedAt'] as String? ?? '') ??
          DateTime.now().toUtc(),
      warnings: (json['warnings'] as List?)?.cast<String>() ?? const [],
    );
  }
}
