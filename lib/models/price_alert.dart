import '../utils/price_formatter.dart';
import 'metal.dart';

enum AlertCondition {
  priceAbove(label: 'Price rises above', short: 'Above'),
  priceBelow(label: 'Price falls below', short: 'Below'),
  percentUp(label: 'Daily change rises by', short: '% up'),
  percentDown(label: 'Daily change falls by', short: '% down');

  const AlertCondition({required this.label, required this.short});

  final String label;
  final String short;

  bool get isPercent =>
      this == AlertCondition.percentUp || this == AlertCondition.percentDown;

  static AlertCondition fromName(String name) =>
      AlertCondition.values.firstWhere(
        (condition) => condition.name == name,
        orElse: () => AlertCondition.priceBelow,
      );
}

class PriceAlert {
  const PriceAlert({
    required this.id,
    required this.metal,
    required this.condition,
    required this.threshold,
    required this.currency,
    required this.createdAt,
    this.enabled = true,
    this.lastTriggeredAt,
    this.lastCheckedAt,
    this.note = '',
  });

  final String id;
  final Metal metal;
  final AlertCondition condition;

  /// Price alerts are per gram in [currency]; percent alerts are percentages.
  final double threshold;
  final String currency;
  final bool enabled;
  final DateTime createdAt;
  final DateTime? lastTriggeredAt;
  final DateTime? lastCheckedAt;
  final String note;

  String describe() {
    if (condition.isPercent) {
      return '${metal.label} ${condition.label.toLowerCase()} '
          '${threshold.abs().toStringAsFixed(1)}%';
    }
    return '${metal.label} ${condition.label.toLowerCase()} '
        '${PriceFormatter.money(threshold, currency)} /g';
  }

  PriceAlert copyWith({
    Metal? metal,
    AlertCondition? condition,
    double? threshold,
    String? currency,
    bool? enabled,
    DateTime? lastTriggeredAt,
    DateTime? lastCheckedAt,
    String? note,
  }) {
    return PriceAlert(
      id: id,
      metal: metal ?? this.metal,
      condition: condition ?? this.condition,
      threshold: threshold ?? this.threshold,
      currency: currency ?? this.currency,
      enabled: enabled ?? this.enabled,
      createdAt: createdAt,
      lastTriggeredAt: lastTriggeredAt ?? this.lastTriggeredAt,
      lastCheckedAt: lastCheckedAt ?? this.lastCheckedAt,
      note: note ?? this.note,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'metal': metal.name,
        'condition': condition.name,
        'threshold': threshold,
        'currency': currency,
        'enabled': enabled,
        'createdAt': createdAt.toIso8601String(),
        'lastTriggeredAt': lastTriggeredAt?.toIso8601String(),
        'lastCheckedAt': lastCheckedAt?.toIso8601String(),
        'note': note,
      };

  factory PriceAlert.fromJson(Map<String, dynamic> json) {
    return PriceAlert(
      id: json['id'] as String? ?? DateTime.now().microsecondsSinceEpoch.toString(),
      metal: Metal.fromName(json['metal'] as String? ?? 'gold'),
      condition: AlertCondition.fromName(json['condition'] as String? ?? 'priceBelow'),
      threshold: (json['threshold'] as num?)?.toDouble() ?? 0,
      currency: json['currency'] as String? ?? 'INR',
      enabled: json['enabled'] as bool? ?? true,
      createdAt: DateTime.tryParse(json['createdAt'] as String? ?? '') ??
          DateTime.now().toUtc(),
      lastTriggeredAt: DateTime.tryParse(json['lastTriggeredAt'] as String? ?? ''),
      lastCheckedAt: DateTime.tryParse(json['lastCheckedAt'] as String? ?? ''),
      note: json['note'] as String? ?? '',
    );
  }
}
