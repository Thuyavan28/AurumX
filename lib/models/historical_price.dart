import 'metal.dart';

/// Ranges map to the provider's verified chart parameters.
enum HistoryRange {
  day(label: '1D', apiRange: '1d', apiInterval: '5m', days: 1, intraday: true),
  week(label: '1W', apiRange: '5d', apiInterval: '15m', days: 7, intraday: true),
  month(label: '1M', apiRange: '1mo', apiInterval: '1d', days: 30, intraday: false),
  threeMonths(
      label: '3M', apiRange: '3mo', apiInterval: '1d', days: 90, intraday: false),
  sixMonths(
      label: '6M', apiRange: '6mo', apiInterval: '1d', days: 180, intraday: false),
  year(label: '1Y', apiRange: '1y', apiInterval: '1d', days: 365, intraday: false),
  fiveYears(
      label: '5Y', apiRange: '5y', apiInterval: '1d', days: 1825, intraday: false),
  max(label: 'MAX', apiRange: 'max', apiInterval: '1d', days: 3650, intraday: false);

  const HistoryRange({
    required this.label,
    required this.apiRange,
    required this.apiInterval,
    required this.days,
    required this.intraday,
  });

  final String label;
  final String apiRange;
  final String apiInterval;
  final int days;
  final bool intraday;

  static HistoryRange fromName(String name) => HistoryRange.values.firstWhere(
        (range) => range.name == name,
        orElse: () => HistoryRange.month,
      );
}

class Candle {
  const Candle({
    required this.time,
    required this.open,
    required this.high,
    required this.low,
    required this.close,
    this.volume = 0,
  });

  final DateTime time;
  final double open;
  final double high;
  final double low;
  final double close;
  final double volume;

  String get dayKey =>
      '${time.year.toString().padLeft(4, '0')}-'
      '${time.month.toString().padLeft(2, '0')}-'
      '${time.day.toString().padLeft(2, '0')}';

  Candle scaled(double factor) => Candle(
        time: time,
        open: open * factor,
        high: high * factor,
        low: low * factor,
        close: close * factor,
        volume: volume,
      );

  Candle converted(double rate) => Candle(
        time: time,
        open: open * rate,
        high: high * rate,
        low: low * rate,
        close: close * rate,
        volume: volume,
      );

  Map<String, dynamic> toJson() => {
        't': time.millisecondsSinceEpoch ~/ 1000,
        'o': open,
        'h': high,
        'l': low,
        'c': close,
        'v': volume,
      };

  factory Candle.fromJson(Map<String, dynamic> json) {
    return Candle(
      time: DateTime.fromMillisecondsSinceEpoch(
        ((json['t'] as num?)?.toInt() ?? 0) * 1000,
        isUtc: true,
      ).toLocal(),
      open: (json['o'] as num?)?.toDouble() ?? 0,
      high: (json['h'] as num?)?.toDouble() ?? 0,
      low: (json['l'] as num?)?.toDouble() ?? 0,
      close: (json['c'] as num?)?.toDouble() ?? 0,
      volume: (json['v'] as num?)?.toDouble() ?? 0,
    );
  }
}

class HistorySeries {
  const HistorySeries({
    required this.metal,
    required this.range,
    required this.points,
    required this.currency,
    required this.fetchedAt,
    this.alignedToSpot = false,
    this.sourceLabel = 'COMEX benchmark',
    this.coverageNote,
  });

  final Metal metal;
  final HistoryRange range;
  final List<Candle> points;

  /// Display currency. Points are converted before they reach the UI.
  final String currency;
  final DateTime fetchedAt;
  final bool alignedToSpot;
  final String sourceLabel;
  final String? coverageNote;

  bool get isEmpty => points.isEmpty;

  List<double> get closes => points.map((point) => point.close).toList();

  List<DateTime> get times => points.map((point) => point.time).toList();

  double? get firstClose => points.isEmpty ? null : points.first.close;

  double? get lastClose => points.isEmpty ? null : points.last.close;

  double? get high {
    if (points.isEmpty) return null;
    return points.map((point) => point.high).reduce((a, b) => a > b ? a : b);
  }

  double? get low {
    if (points.isEmpty) return null;
    return points.map((point) => point.low).reduce((a, b) => a < b ? a : b);
  }

  double? get average {
    if (points.isEmpty) return null;
    final sum = points.fold<double>(0, (total, point) => total + point.close);
    return sum / points.length;
  }

  double? get changeAbs {
    final first = firstClose;
    final last = lastClose;
    if (first == null || last == null) return null;
    return last - first;
  }

  double? get changePct {
    final first = firstClose;
    final last = lastClose;
    if (first == null || last == null || first == 0) return null;
    return (last - first) / first * 100;
  }

  /// Scale a benchmark series onto the live spot price.
  HistorySeries scaledTo(double target) {
    final last = lastClose;
    if (last == null || last <= 0 || target <= 0) return this;
    final factor = target / last;
    return HistorySeries(
      metal: metal,
      range: range,
      points: points.map((point) => point.scaled(factor)).toList(),
      currency: currency,
      fetchedAt: fetchedAt,
      alignedToSpot: true,
      sourceLabel: sourceLabel,
      coverageNote: coverageNote,
    );
  }

  HistorySeries convertedTo(double rate, String currency) {
    if (rate == 1 && currency == this.currency) return this;
    return HistorySeries(
      metal: metal,
      range: range,
      points: points.map((point) => point.converted(rate)).toList(),
      currency: currency,
      fetchedAt: fetchedAt,
      alignedToSpot: alignedToSpot,
      sourceLabel: sourceLabel,
      coverageNote: coverageNote,
    );
  }

  HistorySeries withCoverageNote(String? note) => HistorySeries(
        metal: metal,
        range: range,
        points: points,
        currency: currency,
        fetchedAt: fetchedAt,
        alignedToSpot: alignedToSpot,
        sourceLabel: sourceLabel,
        coverageNote: note,
      );

  HistorySeries tail(int count) {
    if (points.length <= count) return this;
    return HistorySeries(
      metal: metal,
      range: range,
      points: points.sublist(points.length - count),
      currency: currency,
      fetchedAt: fetchedAt,
      alignedToSpot: alignedToSpot,
      sourceLabel: sourceLabel,
      coverageNote: coverageNote,
    );
  }

  Map<String, dynamic> toJson() => {
        'metal': metal.name,
        'range': range.name,
        'points': points.map((point) => point.toJson()).toList(),
        'currency': currency,
        'fetchedAt': fetchedAt.toIso8601String(),
        'alignedToSpot': alignedToSpot,
        'sourceLabel': sourceLabel,
        'coverageNote': coverageNote,
      };

  factory HistorySeries.fromJson(Map<String, dynamic> json) {
    final rawPoints = (json['points'] as List?) ?? const [];
    return HistorySeries(
      metal: Metal.fromName(json['metal'] as String? ?? 'gold'),
      range: HistoryRange.fromName(json['range'] as String? ?? 'month'),
      points: rawPoints
          .map((point) =>
              Candle.fromJson(Map<String, dynamic>.from(point as Map)))
          .toList(),
      currency: json['currency'] as String? ?? 'USD',
      fetchedAt: DateTime.tryParse(json['fetchedAt'] as String? ?? '') ??
          DateTime.now().toUtc(),
      alignedToSpot: json['alignedToSpot'] as bool? ?? false,
      sourceLabel: json['sourceLabel'] as String? ?? 'COMEX benchmark',
      coverageNote: json['coverageNote'] as String?,
    );
  }
}
