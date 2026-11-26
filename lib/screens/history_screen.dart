import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../data/countries.dart';
import '../models/app_settings.dart';
import '../models/historical_price.dart';
import '../models/metal.dart';
import '../state/history_controller.dart';
import '../state/market_controller.dart';
import '../state/settings_controller.dart';
import '../utils/app_colors.dart';
import '../utils/constants.dart';
import '../utils/indicators.dart';
import '../utils/past_rates.dart';
import '../utils/price_formatter.dart';
import '../widgets/aurum_card.dart';
import '../widgets/price_chart.dart';
import '../widgets/section_header.dart';
import '../widgets/status_badge.dart';

class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key});

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  Metal _metal = Metal.gold;
  HistoryRange _range = HistoryRange.month;
  bool _requested = false;
  bool _requestedPastYears = false;
  String? _pastYearsCurrency;
  bool _showAllYears = false;

  @override
  void initState() {
    super.initState();
    _metal = context.read<SettingsController>().metal;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _load();
      _loadPastYears();
    });
  }

  void _load({bool force = false}) {
    if (!mounted) return;
    final market = context.read<MarketController>();
    if (market.snapshot == null) return;
    _requested = true;
    final settings = context.read<SettingsController>();
    context.read<HistoryController>().load(
          metal: _metal,
          range: _range,
          currency: settings.currency,
          force: force,
        );
  }

  void _loadPastYears({bool force = false}) {
    if (!mounted) return;
    final market = context.read<MarketController>();
    if (market.snapshot == null) return;
    final currency = context.read<SettingsController>().currency;
    if (!force && _requestedPastYears && _pastYearsCurrency == currency) return;
    _requestedPastYears = true;
    _pastYearsCurrency = currency;
    final history = context.read<HistoryController>();
    history.load(metal: Metal.gold, range: HistoryRange.max, currency: currency, force: force);
    history.load(metal: Metal.silver, range: HistoryRange.max, currency: currency, force: force);
  }

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsController>();
    final market = context.watch<MarketController>();
    final history = context.watch<HistoryController>();
    final series = history.seriesFor(_metal, _range, settings.currency);
    final loading = history.isLoading(_metal, _range, settings.currency);
    final error = history.errorFor(_metal, _range, settings.currency);
    final goldMax = history.seriesFor(Metal.gold, HistoryRange.max, settings.currency);
    final silverMax = history.seriesFor(Metal.silver, HistoryRange.max, settings.currency);
    final goldColor = AppColors.accentGold(Theme.of(context).brightness);
    final accent = _metal == Metal.gold ? goldColor : AppColors.silver;

    if (market.snapshot != null) {
      if (!_requested && !loading && series == null && error == null) {
        WidgetsBinding.instance.addPostFrameCallback((_) => _load());
      }
      if (!_requestedPastYears || _pastYearsCurrency != settings.currency) {
        WidgetsBinding.instance.addPostFrameCallback((_) => _loadPastYears());
      }
    }

    final pastRates = computePastYearRates(gold: goldMax, silver: silverMax);

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: AurumPageFrame(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 24, 20, 112),
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'PRICE HISTORY',
                          style:
                              Theme.of(context).textTheme.labelSmall?.copyWith(
                                    letterSpacing: 2.2,
                                    color: accent,
                                  ),
                        ),
                        const SizedBox(height: 5),
                        Text(
                          '${_metal.label} & past years',
                          style: Theme.of(context).textTheme.displaySmall,
                        ),
                      ],
                    ),
                  ),
                  _CurrencyButton(
                    currency: settings.currency,
                    onChanged: (value) {
                      settings.setCurrency(value);
                      _load(force: false);
                      _loadPastYears(force: false);
                    },
                  ),
                ],
              ),
              const SizedBox(height: 18),
              Row(
                children: [
                  PillSelector<Metal>(
                    options: Metal.values,
                    selected: _metal,
                    accent: _metal == Metal.gold
                        ? AppColors.gold
                        : AppColors.silver,
                    compact: true,
                    labelBuilder: (metal) => metal.label,
                    onSelected: (metal) {
                      setState(() => _metal = metal);
                      _load();
                    },
                  ),
                  const Spacer(),
                  UnitSelectorPill(
                    unit: settings.unit,
                    onSelected: settings.setUnit,
                  ),
                ],
              ),
              const SizedBox(height: 12),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: PillSelector<HistoryRange>(
                  options: HistoryRange.values,
                  selected: _range,
                  accent:
                      _metal == Metal.gold ? AppColors.gold : AppColors.silver,
                  compact: true,
                  labelBuilder: (range) => range.label,
                  onSelected: (range) {
                    setState(() => _range = range);
                    _load();
                  },
                ),
              ),
              const SizedBox(height: 18),
              _ChartCard(
                series: series,
                loading: loading,
                error: error,
                metal: _metal,
                currency: settings.currency,
                unit: settings.unit,
                range: _range,
                onRetry: () => _load(force: true),
              ),
              const SizedBox(height: 20),
              if (series != null && !series.isEmpty) ...[
                _StatsCard(
                  series: series,
                  currency: settings.currency,
                  unit: settings.unit,
                ),
                const SizedBox(height: 22),
              ],
              _PastYearsSection(
                rows: pastRates,
                currency: settings.currency,
                unit: settings.unit,
                loading: history.isLoading(
                        Metal.gold, HistoryRange.max, settings.currency) ||
                    history.isLoading(
                        Metal.silver, HistoryRange.max, settings.currency),
                showAll: _showAllYears,
                onToggleShowAll: () =>
                    setState(() => _showAllYears = !_showAllYears),
              ),
              if (market.error != null) ...[
                const SizedBox(height: 14),
                DisclaimerBox(text: market.error!),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _PastYearsSection extends StatelessWidget {
  const _PastYearsSection({
    required this.rows,
    required this.currency,
    required this.unit,
    required this.loading,
    required this.showAll,
    required this.onToggleShowAll,
  });

  final List<PastYearRate> rows;
  final String currency;
  final PriceUnit unit;
  final bool loading;
  final bool showAll;
  final VoidCallback onToggleShowAll;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isLight = theme.brightness == Brightness.light;
    final goldColor = AppColors.accentGold(theme.brightness);
    final visible = showAll ? rows : rows.take(8).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionHeader(
          title: 'Past years rates · Gold & Silver',
          subtitle: 'Annual prices (${unit.pillLabel}) from ${rows.isEmpty ? '2000' : rows.last.year} to present',
          accent: goldColor,
        ),
        if (loading && rows.isEmpty)
          const AurumCard(
            child: SizedBox(
              height: 140,
              child: Center(
                child: Text('Loading past years gold & silver rates…'),
              ),
            ),
          )
        else if (rows.isEmpty)
          const AurumCard(
            child: Center(
              child: Padding(
                padding: EdgeInsets.symmetric(vertical: 20),
                child: Text('Past year rates will appear once history loads.'),
              ),
            ),
          )
        else
          AurumCard(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Column(
              children: [
                Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  child: Row(
                    children: [
                      Expanded(
                        flex: 2,
                        child: Text('Year', style: theme.textTheme.labelSmall),
                      ),
                      Expanded(
                        flex: 3,
                        child: Text(
                          'Gold /${unit.short}',
                          textAlign: TextAlign.right,
                          style: theme.textTheme.labelSmall
                              ?.copyWith(color: goldColor),
                        ),
                      ),
                      Expanded(
                        flex: 3,
                        child: Text(
                          'Silver /${unit.short}',
                          textAlign: TextAlign.right,
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: isLight
                                ? AppColors.darkSilver
                                : AppColors.silver,
                          ),
                        ),
                      ),
                      Expanded(
                        flex: 2,
                        child: Text(
                          'Gold YoY',
                          textAlign: TextAlign.right,
                          style: theme.textTheme.labelSmall,
                        ),
                      ),
                    ],
                  ),
                ),
                for (var i = 0; i < visible.length; i++) ...[
                  Builder(
                    builder: (context) {
                      final row = visible[i];
                      final gVal = row.goldInUnit(unit);
                      final sVal = row.silverInUnit(unit);
                      final yoy = row.goldChangePct;
                      final positive = (yoy ?? 0) >= 0;
                      final yoyColor = yoy == null
                          ? theme.colorScheme.onSurface.withValues(alpha: 0.45)
                          : (positive ? AppColors.success : AppColors.danger);
                      final isLatest = i == 0;

                      return Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 11,
                        ),
                        decoration: BoxDecoration(
                          color: isLatest
                              ? AppColors.goldCardSurface(theme.brightness)
                              : Colors.transparent,
                          border: Border(
                            top: BorderSide(
                              color: theme.colorScheme.onSurface
                                  .withValues(alpha: 0.06),
                            ),
                          ),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              flex: 2,
                              child: Row(
                                children: [
                                  Text(
                                    '${row.year}',
                                    style: theme.textTheme.bodyMedium?.copyWith(
                                      fontWeight: isLatest
                                          ? FontWeight.w800
                                          : FontWeight.w700,
                                      color: isLatest
                                          ? goldColor
                                          : theme.colorScheme.onSurface,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Expanded(
                              flex: 3,
                              child: Text(
                                gVal == null
                                    ? '—'
                                    : PriceFormatter.money(gVal, currency),
                                textAlign: TextAlign.right,
                                style: theme.textTheme.bodySmall?.copyWith(
                                  fontWeight: FontWeight.w700,
                                  color: theme.colorScheme.onSurface,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                            ),
                            Expanded(
                              flex: 3,
                              child: Text(
                                sVal == null
                                    ? '—'
                                    : PriceFormatter.money(sVal, currency),
                                textAlign: TextAlign.right,
                                style: theme.textTheme.bodySmall?.copyWith(
                                  fontWeight: FontWeight.w600,
                                  color: theme.colorScheme.onSurface
                                      .withValues(alpha: 0.85),
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                            ),
                            Expanded(
                              flex: 2,
                              child: Text(
                                yoy == null ? '—' : PriceFormatter.percent(yoy, decimals: 1),
                                textAlign: TextAlign.right,
                                style: theme.textTheme.bodySmall?.copyWith(
                                  fontWeight: FontWeight.w800,
                                  color: yoyColor,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ],
                if (rows.length > 8)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
                    child: SizedBox(
                      width: double.infinity,
                      child: TextButton(
                        onPressed: onToggleShowAll,
                        child: Text(
                          showAll
                              ? 'Show recent 8 years'
                              : 'Show all ${rows.length} years (${rows.last.year}–${rows.first.year})',
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

class _CurrencyButton extends StatelessWidget {
  const _CurrencyButton({required this.currency, required this.onChanged});

  final String currency;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return GestureDetector(
      onTap: () async {
        final selected = await showModalBottomSheet<String>(
          context: context,
          backgroundColor: Colors.transparent,
          builder: (context) => _CurrencySheet(selected: currency),
        );
        if (selected != null && selected != currency) onChanged(selected);
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: theme.colorScheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: theme.brightness == Brightness.light
                ? AppColors.lightBorder
                : AppColors.border,
          ),
        ),
        child: Row(
          children: [
            Text(
              currency,
              style: theme.textTheme.bodySmall?.copyWith(
                fontWeight: FontWeight.w800,
                color: theme.colorScheme.onSurface,
              ),
            ),
            const SizedBox(width: 3),
            Icon(
              Icons.expand_more_rounded,
              size: 15,
              color: theme.colorScheme.onSurface.withValues(alpha: 0.55),
            ),
          ],
        ),
      ),
    );
  }
}

class _CurrencySheet extends StatelessWidget {
  const _CurrencySheet({required this.selected});

  final String selected;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final codes = <String>{
      ...AppConstants.supportedCurrencies,
      ...kCountries.map((c) => c.currency),
    }.toList();

    return Container(
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
        border: Border.all(
          color: theme.brightness == Brightness.light
              ? AppColors.lightBorder
              : AppColors.border,
        ),
      ),
      child: SafeArea(
        top: false,
        child: Container(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(context).size.height * 0.72,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(height: 10),
              Container(
                width: 38,
                height: 4,
                decoration: BoxDecoration(
                  color: theme.colorScheme.onSurface.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
              const SizedBox(height: 14),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Row(
                  children: [
                    Text('Display currency', style: theme.textTheme.titleLarge),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              Flexible(
                child: ListView(
                  shrinkWrap: true,
                  children: [
                    for (final code in codes)
                      ListTile(
                        onTap: () => Navigator.of(context).pop(code),
                        leading: Container(
                          width: 40,
                          height: 40,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: AppColors.gold.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            PriceFormatter.symbolFor(code).trim(),
                            style: TextStyle(
                              color: AppColors.accentGold(theme.brightness),
                              fontWeight: FontWeight.w800,
                              fontSize: 13,
                            ),
                          ),
                        ),
                        title: Text(code, style: theme.textTheme.titleMedium),
                        subtitle: Text(
                          AppConstants.currencyNames[code] ??
                              countryByCurrency(code).name,
                          style: theme.textTheme.bodySmall,
                        ),
                        trailing: code == selected
                            ? Icon(
                                Icons.check_rounded,
                                color: AppColors.accentGold(theme.brightness),
                              )
                            : null,
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
            ],
          ),
        ),
      ),
    );
  }
}

class _ChartCard extends StatelessWidget {
  const _ChartCard({
    required this.series,
    required this.loading,
    required this.error,
    required this.metal,
    required this.currency,
    required this.unit,
    required this.range,
    required this.onRetry,
  });

  final HistorySeries? series;
  final bool loading;
  final String? error;
  final Metal metal;
  final String currency;
  final PriceUnit unit;
  final HistoryRange range;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final accent = metal == Metal.gold
        ? AppColors.accentGold(theme.brightness)
        : AppColors.silver;
    final change = series?.changePct;
    final lastOunce = series?.lastClose;
    final lastDisplay =
        lastOunce == null ? null : unit.convertFromOunce(lastOunce);
    final positive = (change ?? 0) >= 0;
    final changeColor = change == null
        ? theme.colorScheme.onSurface.withValues(alpha: 0.5)
        : (positive ? AppColors.success : AppColors.danger);

    final points = <ChartPoint>[
      if (series != null)
        for (final candle in series!.points)
          ChartPoint(candle.time, candle.close),
    ];

    return AurumCard(
      padding: const EdgeInsets.fromLTRB(16, 16, 10, 12),
      accent: metal == Metal.gold ? AppColors.gold : AppColors.silver,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${metal.label.toUpperCase()} · ${range.label}',
                      style: theme.textTheme.labelSmall,
                    ),
                    const SizedBox(height: 6),
                    Text(
                      lastDisplay == null
                          ? '—'
                          : '${PriceFormatter.money(lastDisplay, currency)} /${unit.short}',
                      style: theme.textTheme.displaySmall?.copyWith(
                        fontSize: 27,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        if (change != null) ...[
                          Icon(
                            positive
                                ? Icons.north_east_rounded
                                : Icons.south_east_rounded,
                            size: 13,
                            color: changeColor,
                          ),
                          const SizedBox(width: 3),
                          Text(
                            PriceFormatter.percent(change),
                            style: TextStyle(
                              color: changeColor,
                              fontWeight: FontWeight.w800,
                              fontSize: 12,
                            ),
                          ),
                          const SizedBox(width: 6),
                        ],
                        Text(
                          'over ${range.label}',
                          style: theme.textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              if (series?.alignedToSpot == true)
                const StatusBadge(
                  label: 'Spot-aligned',
                  tone: BadgeTone.gold,
                  icon: Icons.bolt_rounded,
                ),
            ],
          ),
          const SizedBox(height: 10),
          if (loading && series == null)
            SizedBox(
              height: 250,
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SizedBox(
                      width: 24,
                      height: 24,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: accent,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      'Loading ${range.label} history…',
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
            )
          else if (error != null && (series == null || series!.isEmpty))
            SizedBox(
              height: 220,
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.query_stats_rounded,
                      size: 30,
                      color: AppColors.gold,
                    ),
                    const SizedBox(height: 10),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 24),
                      child: Text(
                        error!,
                        textAlign: TextAlign.center,
                        style: theme.textTheme.bodySmall,
                      ),
                    ),
                    const SizedBox(height: 12),
                    OutlinedButton(
                      onPressed: onRetry,
                      child: const Text('Try again'),
                    ),
                  ],
                ),
              ),
            )
          else
            PriceChart(
              series: [
                ChartSeries(points: points, color: accent, area: true),
              ],
              band: null,
              currency: currency,
              unit: unit,
              intraday: range.intraday,
              height: 255,
            ),
        ],
      ),
    );
  }
}

class _StatsCard extends StatelessWidget {
  const _StatsCard({
    required this.series,
    required this.currency,
    required this.unit,
  });

  final HistorySeries series;
  final String currency;
  final PriceUnit unit;

  @override
  Widget build(BuildContext context) {
    final closes = series.closes;
    final volatility = Indicators.annualizedVolatility(closes);
    final drawdown = Indicators.maxDrawdownPct(closes);
    final average = series.average;
    final high = series.high;
    final low = series.low;

    String fmt(double? value) => value == null
        ? '—'
        : PriceFormatter.money(unit.convertFromOunce(value), currency);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionHeader(
          title: 'Range statistics',
          subtitle: 'Calculated from the displayed series (${unit.pillLabel})',
        ),
        AurumCard(
          child: Column(
            children: [
              Row(
                children: [
                  Expanded(
                    child: _Stat(label: 'Open', value: fmt(series.firstClose)),
                  ),
                  Expanded(child: _Stat(label: 'High', value: fmt(high))),
                  Expanded(child: _Stat(label: 'Low', value: fmt(low))),
                ],
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(child: _Stat(label: 'Average', value: fmt(average))),
                  Expanded(
                    child: _Stat(
                      label: 'Volatility',
                      value: volatility == null
                          ? '—'
                          : '${volatility.toStringAsFixed(1)}%',
                    ),
                  ),
                  Expanded(
                    child: _Stat(
                      label: 'Max drawdown',
                      value: '${drawdown.toStringAsFixed(1)}%',
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: theme.textTheme.bodySmall),
        const SizedBox(height: 3),
        Text(
          value,
          style: theme.textTheme.bodyMedium?.copyWith(
            fontWeight: FontWeight.w800,
            color: theme.colorScheme.onSurface,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }
}
