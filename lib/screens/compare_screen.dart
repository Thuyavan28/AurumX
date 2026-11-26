import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/historical_price.dart';
import '../models/metal.dart';
import '../state/history_controller.dart';
import '../state/market_controller.dart';
import '../state/settings_controller.dart';
import '../utils/app_colors.dart';
import '../utils/indicators.dart';
import '../utils/price_formatter.dart';
import '../widgets/aurum_card.dart';
import '../widgets/price_chart.dart';
import '../widgets/section_header.dart';
import '../widgets/status_badge.dart';

class CompareScreen extends StatefulWidget {
  const CompareScreen({super.key});

  @override
  State<CompareScreen> createState() => _CompareScreenState();
}

class _CompareScreenState extends State<CompareScreen> {
  HistoryRange _range = HistoryRange.year;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  void _load({bool force = false}) {
    if (!mounted) return;
    final market = context.read<MarketController>();
    if (market.snapshot == null) return;
    final settings = context.read<SettingsController>();
    final history = context.read<HistoryController>();
    history.load(
      metal: Metal.gold,
      range: _range,
      currency: settings.currency,
      force: force,
    );
    history.load(
      metal: Metal.silver,
      range: _range,
      currency: settings.currency,
      force: force,
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final settings = context.watch<SettingsController>();
    final market = context.watch<MarketController>();
    final history = context.watch<HistoryController>();

    final gold = history.seriesFor(Metal.gold, _range, settings.currency);
    final silver = history.seriesFor(Metal.silver, _range, settings.currency);
    final loading = history.isLoading(Metal.gold, _range, settings.currency) ||
        history.isLoading(Metal.silver, _range, settings.currency);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Gold vs Silver'),
        actions: [
          IconButton(
            onPressed: () => _load(force: true),
            icon: const Icon(Icons.refresh_rounded, size: 20),
          ),
        ],
      ),
      body: AurumPageFrame(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 36),
          children: [
          Text(
            'Both metals are rebased to 0% at the start of the range, so their '
            'relative performance is directly comparable.',
            style: theme.textTheme.bodySmall,
          ),
          const SizedBox(height: 14),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: PillSelector<HistoryRange>(
              options: const [
                HistoryRange.month,
                HistoryRange.threeMonths,
                HistoryRange.sixMonths,
                HistoryRange.year,
                HistoryRange.fiveYears,
                HistoryRange.max,
              ],
              selected: _range,
              compact: true,
              labelBuilder: (range) => range.label,
              onSelected: (range) {
                setState(() => _range = range);
                _load();
              },
            ),
          ),
          const SizedBox(height: 18),
          if (loading && (gold == null || silver == null))
            const AurumCard(
              child: SizedBox(
                height: 240,
                child: Center(child: Text('Loading both series…')),
              ),
            )
          else ...[
            _CompareChart(gold: gold, silver: silver, range: _range),
            const SizedBox(height: 16),
            _PerformanceRow(gold: gold, silver: silver),
            const SizedBox(height: 16),
            _RatioCard(
              gold: gold,
              silver: silver,
              ratio: market.goldSilverRatio,
            ),
            const SizedBox(height: 16),
            ],
          ],
        ),
      ),
    );
  }
}

class _CompareChart extends StatelessWidget {
  const _CompareChart({
    required this.gold,
    required this.silver,
    required this.range,
  });

  final HistorySeries? gold;
  final HistorySeries? silver;
  final HistoryRange range;

  List<ChartPoint> _normalized(HistorySeries? series) {
    if (series == null || series.points.length < 2) return const [];
    final first = series.points.first.close;
    if (first <= 0) return const [];
    return [
      for (final candle in series.points)
        ChartPoint(candle.time, (candle.close - first) / first * 100),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final goldPoints = _normalized(gold);
    final silverPoints = _normalized(silver);
    final theme = Theme.of(context);

    return AurumCard(
      padding: const EdgeInsets.fromLTRB(14, 16, 10, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _Legend(color: AppColors.gold, label: 'Gold'),
              const SizedBox(width: 14),
              _Legend(color: AppColors.silver, label: 'Silver'),
              const Spacer(),
              StatusBadge(
                label: range.label,
                tone: BadgeTone.neutral,
              ),
            ],
          ),
          const SizedBox(height: 14),
          if (goldPoints.isEmpty && silverPoints.isEmpty)
            SizedBox(
              height: 240,
              child: Center(
                child: Text(
                  'No comparison data available.',
                  style: theme.textTheme.bodySmall,
                ),
              ),
            )
          else
            PriceChart(
              series: [
                ChartSeries(points: goldPoints, color: AppColors.gold, width: 2),
                ChartSeries(
                  points: silverPoints,
                  color: AppColors.silver,
                  width: 2,
                ),
              ],
              currency: 'USD',
              grams: false,
              percent: true,
              height: 250,
              intraday: range.intraday,
            ),
        ],
      ),
    );
  }
}

class _Legend extends StatelessWidget {
  const _Legend({required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 5),
        Text(
          label,
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                fontWeight: FontWeight.w700,
                fontSize: 11,
              ),
        ),
      ],
    );
  }
}

class _PerformanceRow extends StatelessWidget {
  const _PerformanceRow({required this.gold, required this.silver});

  final HistorySeries? gold;
  final HistorySeries? silver;

  @override
  Widget build(BuildContext context) {
    final goldChange = gold?.changePct;
    final silverChange = silver?.changePct;
    final leader = (goldChange ?? 0) == (silverChange ?? 0)
        ? null
        : ((goldChange ?? 0) > (silverChange ?? 0) ? 'Gold' : 'Silver');

    return Row(
      children: [
        Expanded(
          child: _PerfCard(
            label: 'Gold',
            change: goldChange,
            color: AppColors.gold,
            leading: leader == 'Gold',
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _PerfCard(
            label: 'Silver',
            change: silverChange,
            color: AppColors.silver,
            leading: leader == 'Silver',
          ),
        ),
      ],
    );
  }
}

class _PerfCard extends StatelessWidget {
  const _PerfCard({
    required this.label,
    required this.change,
    required this.color,
    required this.leading,
  });

  final String label;
  final double? change;
  final Color color;
  final bool leading;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final positive = (change ?? 0) >= 0;
    return AurumCard(
      accent: color,
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(label, style: theme.textTheme.titleMedium),
              const Spacer(),
              if (leading)
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(5),
                  ),
                  child: Text(
                    'LEADER',
                    style: TextStyle(
                      fontSize: 7.5,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 0.5,
                      color: color,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            change == null ? '—' : PriceFormatter.percent(change!),
            style: theme.textTheme.titleLarge?.copyWith(
              fontSize: 20,
              color: change == null
                  ? theme.colorScheme.onSurface.withValues(alpha: 0.5)
                  : (positive ? AppColors.success : AppColors.danger),
            ),
          ),
          Text(
            'over the range',
            style: theme.textTheme.bodySmall?.copyWith(fontSize: 9.5),
          ),
        ],
      ),
    );
  }
}

class _RatioCard extends StatelessWidget {
  const _RatioCard({
    required this.gold,
    required this.silver,
    required this.ratio,
  });

  final HistorySeries? gold;
  final HistorySeries? silver;
  final double? ratio;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final ratios = (gold != null && silver != null)
        ? Indicators.ratioSeries(gold!.points, silver!.points)
        : <double>[];
    final average = ratios.isEmpty
        ? null
        : ratios.reduce((a, b) => a + b) / ratios.length;
    final min = ratios.isEmpty ? null : ratios.reduce((a, b) => a < b ? a : b);
    final max = ratios.isEmpty ? null : ratios.reduce((a, b) => a > b ? a : b);

    return AurumCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.balance_rounded, size: 15, color: AppColors.gold),
              const SizedBox(width: 6),
              Text(
                'Gold / silver ratio',
                style: theme.textTheme.titleMedium,
              ),
              const Spacer(),
              Text(
                ratio == null ? '—' : ratio!.toStringAsFixed(2),
                style: theme.textTheme.titleLarge?.copyWith(
                  color: AppColors.gold,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'A ratio of ${ratio?.toStringAsFixed(1) ?? '—'} means one ounce of '
            'gold buys that many ounces of silver. Higher readings mean silver '
            'is relatively cheap versus gold.',
            style: theme.textTheme.bodySmall?.copyWith(fontSize: 10.5),
          ),
          if (average != null) ...[
            const SizedBox(height: 12),
            const Divider(),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: _MiniStat(
                    label: 'Range average',
                    value: average.toStringAsFixed(2),
                  ),
                ),
                Expanded(
                  child: _MiniStat(
                    label: 'Range low',
                    value: min!.toStringAsFixed(2),
                  ),
                ),
                Expanded(
                  child: _MiniStat(
                    label: 'Range high',
                    value: max!.toStringAsFixed(2),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _MiniStat extends StatelessWidget {
  const _MiniStat({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: theme.textTheme.bodySmall?.copyWith(fontSize: 9)),
        const SizedBox(height: 2),
        Text(
          value,
          style: theme.textTheme.bodyMedium?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }
}
