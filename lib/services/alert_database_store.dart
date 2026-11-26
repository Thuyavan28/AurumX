import '../models/price_alert.dart';

/// Shared storage contract for alerts across native SQLite and web storage.
abstract interface class AlertStore {
  Future<List<PriceAlert>> loadAlerts();
  Future<void> upsertAlert(PriceAlert alert);
  Future<void> deleteAlert(String id);
  Future<void> recordEvent({
    required String alertId,
    required DateTime triggeredAt,
    required double price,
    required String message,
  });
  Future<List<AlertEvent>> recentEvents({int limit = 50});
  Future<void> clearEvents();
  Future<void> close();
}

/// Recorded alert trigger event shown in the Alerts history panel.
class AlertEvent {
  const AlertEvent({
    required this.id,
    required this.alertId,
    required this.triggeredAt,
    required this.price,
    required this.message,
  });

  final int id;
  final String alertId;
  final DateTime triggeredAt;
  final double price;
  final String message;

  Map<String, dynamic> toJson() => {
        'id': id,
        'alertId': alertId,
        'triggeredAt': triggeredAt.toIso8601String(),
        'price': price,
        'message': message,
      };

  factory AlertEvent.fromJson(Map<String, dynamic> json) => AlertEvent(
        id: (json['id'] as num?)?.toInt() ?? 0,
        alertId: json['alertId'] as String? ?? '',
        triggeredAt:
            DateTime.tryParse(json['triggeredAt'] as String? ?? '') ??
                DateTime.now(),
        price: (json['price'] as num?)?.toDouble() ?? 0,
        message: json['message'] as String? ?? '',
      );
}
