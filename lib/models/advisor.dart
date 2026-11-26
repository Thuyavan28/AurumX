import 'metal.dart';

enum AdvisorCategory {
  opportunity(
    label: 'Potential Buying Opportunity',
    shortLabel: 'Opportunity',
    description:
        'Prices look relatively low compared with recent history. That is not a '
        'guarantee — it simply means the current level is below most of its recent range.',
  ),
  wait(
    label: 'Wait and Monitor',
    shortLabel: 'Wait',
    description:
        'The signals are mixed or the market is in the middle of its range. '
        'Watching for a clearer trend may be more useful than acting now.',
  ),
  elevated(
    label: 'Price Currently Elevated',
    shortLabel: 'Elevated',
    description:
        'Prices look relatively high compared with recent history. Buying now means '
        'paying more than the recent average, so extra caution is reasonable.',
  );

  const AdvisorCategory({
    required this.label,
    required this.shortLabel,
    required this.description,
  });

  final String label;
  final String shortLabel;
  final String description;
}

enum ConfidenceLevel {
  low(label: 'Low confidence'),
  medium(label: 'Medium confidence'),
  high(label: 'High confidence');

  const ConfidenceLevel({required this.label});

  final String label;
}

class AdvisorIndicator {
  const AdvisorIndicator({
    required this.label,
    required this.value,
    required this.score,
    required this.note,
  });

  final String label;
  final String value;

  /// 0 = relatively cheap, 100 = relatively expensive.
  final double score;
  final String note;
}

class AdvisorInsight {
  const AdvisorInsight({
    required this.metal,
    required this.category,
    required this.score,
    required this.confidence,
    required this.summary,
    required this.reasons,
    required this.indicators,
    required this.monitoringLowUsdPerOz,
    required this.monitoringHighUsdPerOz,
    required this.supportUsdPerOz,
    required this.resistanceUsdPerOz,
    required this.pricePercentile,
    required this.lastAnalyzed,
    required this.dataPoints,
  });

  final Metal metal;

  /// 0 = historically cheap, 100 = historically expensive.
  final AdvisorCategory category;
  final double score;
  final ConfidenceLevel confidence;
  final String summary;
  final List<String> reasons;
  final List<AdvisorIndicator> indicators;

  /// Monitoring band in USD per troy ounce.
  final double monitoringLowUsdPerOz;
  final double monitoringHighUsdPerOz;
  final double supportUsdPerOz;
  final double resistanceUsdPerOz;
  final double pricePercentile;
  final DateTime lastAnalyzed;
  final int dataPoints;
}
