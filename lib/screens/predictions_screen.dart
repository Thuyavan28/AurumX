import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/app_settings.dart';
import '../models/historical_price.dart';
import '../models/metal.dart';
import '../models/prediction.dart';
import '../state/history_controller.dart';
import '../state/market_controller.dart';
import '../state/prediction_controller.dart';
import '../state/settings_controller.dart';
import '../utils/app_colors.dart';
import '../utils/price_formatter.dart';
import '../widgets/aurum_card.dart';
import '../widgets/price_chart.dart';
import '../widgets/section_header.dart';

class PredictionsScreen extends StatefulWidget {
  const PredictionsScreen({super.key});

  @override
  State<PredictionsScreen> createState() => _PredictionsScreenState();
}

class _PredictionsScreenState extends State<PredictionsScreen> {
  Metal _metal = Metal.gold;
  ForecastHorizon _horizon = ForecastHorizon.month;
  bool _requested = false;

  @override
  void initState() {
    super.initState();
    _metal = context.read<SettingsController>().metal;
    WidgetsBinding.instance.addPostFrameCallback((_) => _generate());
  }

  void _generate({bool force = false}) {
    if (!mounted) return;
    final market = context.read<MarketController>();
    if (market.snapshot == null) return;
    _requested = true;
    context.read<PredictionController>().generateAll(
          metal: _metal,
          force: force,
        );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final settings = context.watch<SettingsController>();
    final market = context.watch<MarketController>();
    final predictions = context.watch<PredictionController>();
    final history = context.watch<HistoryController>();
    final result = predictions.resultFor(_metal, _horizon);
    final loading = predictions.isLoading(_metal, _horizon);
    final error = predictions.errorFor(_metal, _horizon);
    final goldAccent = AppColors.accentGold(theme.brightness);
    final accent = _metal == Metal.gold ? goldAccent : AppColors.silver;

    if (market.snapshot != null && !_requested && !loading && result == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _generate());
    }

    final currency = settings.currency;
    final rate = market.rateFor(currency) ?? 1;
    final unit = settings.unit;

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: AurumPageFrame(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 24, 20, 112),
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'PRICE FORECAST',
                          style: theme.textTheme.labelSmall?.copyWith(
                            letterSpacing: 2.2,
                            color: accent,
                          ),
                        ),
                        const SizedBox(height: 5),
                        Text(
                          '${_metal.label} outlook',
                          style: theme.textTheme.displaySmall,
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: loading ? null : () => _generate(force: true),
                    icon: const Icon(Icons.refresh_rounded, size: 22),
                    tooltip: 'Recalculate forecast',
                  ),
                ],
              ),
              const SizedBox(height: 16),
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
                      setState(() {
                        _metal = metal;
                        _requested = false;
                      });
                      _generate();
                    },
                  ),
                  const Spacer(),
                  UnitSelectorPill(
                    unit: unit,
                    onSelected: settings.setUnit,
                  ),
                ],
              ),
              const SizedBox(height: 12),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: PillSelector<ForecastHorizon>(
                  options: ForecastHorizon.values,
                  selected: _horizon,
                  accent: _metal == Metal.gold
                      ? AppColors.gold
                      : AppColors.silver,
                  compact: true,
                  labelBuilder: (horizon) => horizon.label,
                  onSelected: (horizon) {
                    setState(() => _horizon = horizon);
                  },
                ),
              ),
              const SizedBox(height: 20),
              if (loading && result == null)
                _LoadingCard(accent: accent)
              else if (error != null && result == null)
                _ErrorCard(
                  message: error,
                  onRetry: () => _generate(force: true),
                )
              else if (result != null) ...[
                _TargetCard(
                  result: result,
                  currency: currency,
                  unit: unit,
                  showBothGramAndCarat: settings.showBothGramAndCarat,
                  rate: rate,
                ),
                const SizedBox(height: 20),
                _HorizonBreakdownCard(
                  metal: _metal,
                  selectedHorizon: _horizon,
                  predictions: predictions,
                  currency: currency,
                  unit: unit,
                  rate: rate,
                  onSelect: (horizon) => setState(() => _horizon = horizon),
                ),
                const SizedBox(height: 20),
                _ForecastChartCard(
                  result: result,
                  series: history.seriesFor(
                    _metal,
                    HistoryRange.year,
                    'USD',
                  ),
                  currency: currency,
                  unit: unit,
                  rate: rate,
                  accent: accent,
                ),
                const SizedBox(height: 20),
                _MetricsCard(
                  result: result,
                  currency: currency,
                  unit: unit,
                  rate: rate,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _LoadingCard extends StatelessWidget {
  const _LoadingCard({required this.accent});

  final Color accent;

  @override
  Widget build(BuildContext context) {
    return AurumCard(
      child: SizedBox(
        height: 200,
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                width: 28,
                height: 28,
                child: CircularProgressIndicator(
                  strokeWidth: 2.4,
                  color: accent,
                ),
              ),
              const SizedBox(height: 14),
              Text(
                'Calculating forecast & expected price rates…',
                style: Theme.of(context).textTheme.bodyMedium,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ErrorCard extends StatelessWidget {
  const _ErrorCard({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return AurumCard(
      child: Column(
        children: [
          const Icon(
            Icons.auto_graph_rounded,
            size: 32,
            color: AppColors.gold,
          ),
          const SizedBox(height: 10),
          Text(
            message,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          const SizedBox(height: 14),
          OutlinedButton(
            onPressed: onRetry,
            child: const Text('Try again'),
          ),
        ],
      ),
    );
  }
}

class _TargetCard extends StatelessWidget {
  const _TargetCard({
    required this.result,
    required this.currency,
    required this.unit,
    required this.showBothGramAndCarat,
    required this.rate,
  });

  final PredictionResult result;
  final String currency;
  final PriceUnit unit;
  final bool showBothGramAndCarat;
  final double rate;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isLight = theme.brightness == Brightness.light;
    final goldColor = AppColors.accentGold(theme.brightness);
    double display(double usd) => unit.convertFromOunce(usd * rate);

    final current = display(result.currentPriceUsdPerOz);
    final target = display(result.targetPriceUsdPerOz);
    final lower = display(result.lowerUsdPerOz);
    final upper = display(result.upperUsdPerOz);
    final priceDelta = target - current;

    final isUp = result.trend == ForecastTrend.up;
    final isDown = result.trend == ForecastTrend.down;
    final directionColor =
        isUp ? AppColors.success : (isDown ? AppColors.danger : goldColor);
    final directionTitle = isUp
        ? 'EXPECTED INCREASE'
        : (isDown ? 'EXPECTED DECREASE' : 'SIDEWAYS OUTLOOK');
    final directionIcon = isUp
        ? Icons.north_east_rounded
        : (isDown ? Icons.south_east_rounded : Icons.east_rounded);

    return AurumCard(
      padding: const EdgeInsets.all(20),
      accent: AppColors.gold,
      backgroundColor: AppColors.goldCardSurface(theme.brightness),
      borderRadius: 24,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                '${result.metal.label.toUpperCase()} · IN ${result.horizon.label.toUpperCase()}',
                style: theme.textTheme.labelSmall?.copyWith(color: goldColor),
              ),
              const Spacer(),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: directionColor.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(999),
                  border:
                      Border.all(color: directionColor.withValues(alpha: 0.4)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(directionIcon, size: 13, color: directionColor),
                    const SizedBox(width: 5),
                    Text(
                      directionTitle,
                      style: TextStyle(
                        color: directionColor,
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.5,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Text('Projected price', style: theme.textTheme.bodySmall),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  PriceFormatter.money(target, currency),
                  style: theme.textTheme.displayLarge?.copyWith(
                    fontSize: 38,
                    letterSpacing: -0.4,
                    color: theme.colorScheme.onSurface,
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.only(bottom: 7, left: 6),
                  child: Text(
                    '/${unit.short}',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'From current spot ${PriceFormatter.money(current, currency)} /${unit.short}',
            style: theme.textTheme.bodySmall,
          ),
          if (showBothGramAndCarat) ...[
            const SizedBox(height: 8),
            Text(
              '1g target: ${PriceFormatter.money(PriceUnit.gram.convertFromOunce(result.targetPriceUsdPerOz * rate), currency)}'
              ' · 1 carat (8g) target: ${PriceFormatter.money(PriceUnit.carat.convertFromOunce(result.targetPriceUsdPerOz * rate), currency)}',
              style: theme.textTheme.bodySmall?.copyWith(
                color: goldColor,
                fontWeight: FontWeight.w700,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ],
          const SizedBox(height: 18),
          Row(
            children: [
              Expanded(
                child: _DeltaTile(
                  label: priceDelta >= 0 ? 'Price increase' : 'Price decrease',
                  value: PriceFormatter.signedMoney(priceDelta, currency),
                  color: directionColor,
                  icon: directionIcon,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _DeltaTile(
                  label:
                      result.changePct >= 0 ? 'Increase rate' : 'Decrease rate',
                  value: PriceFormatter.percent(result.changePct),
                  color: directionColor,
                  icon: Icons.percent_rounded,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: isLight
                  ? Colors.white
                  : theme.colorScheme.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: isLight ? AppColors.lightBorder : AppColors.border,
              ),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Expected low', style: theme.textTheme.bodySmall),
                      const SizedBox(height: 2),
                      Text(
                        PriceFormatter.money(lower, currency),
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  width: 1,
                  height: 30,
                  color: isLight ? AppColors.lightBorder : AppColors.border,
                ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text('Expected high', style: theme.textTheme.bodySmall),
                      const SizedBox(height: 2),
                      Text(
                        PriceFormatter.money(upper, currency),
                        style: theme.textTheme.titleMedium?.copyWith(
                          color: goldColor,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _DeltaTile extends StatelessWidget {
  const _DeltaTile({
    required this.label,
    required this.value,
    required this.color,
    required this.icon,
  });

  final String label;
  final String value;
  final Color color;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withValues(alpha: 0.30)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 13, color: color),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  label,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall?.copyWith(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: color,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 5),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              style: theme.textTheme.titleLarge?.copyWith(
                color: color,
                fontWeight: FontWeight.w800,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _HorizonBreakdownCard extends StatelessWidget {
  const _HorizonBreakdownCard({
    required this.metal,
    required this.selectedHorizon,
    required this.predictions,
    required this.currency,
    required this.unit,
    required this.rate,
    required this.onSelect,
  });

  final Metal metal;
  final ForecastHorizon selectedHorizon;
  final PredictionController predictions;
  final String currency;
  final PriceUnit unit;
  final double rate;
  final ValueChanged<ForecastHorizon> onSelect;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isLight = theme.brightness == Brightness.light;
    final goldColor = AppColors.accentGold(theme.brightness);

    double display(double usd) => unit.convertFromOunce(usd * rate);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SectionHeader(
          title: 'Price & rate forecast by horizon',
          subtitle: 'Expected price change and percentage move across timeframes',
        ),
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
                      child: Text('Horizon', style: theme.textTheme.labelSmall),
                    ),
                    Expanded(
                      flex: 3,
                      child: Text(
                        'Target',
                        textAlign: TextAlign.right,
                        style: theme.textTheme.labelSmall,
                      ),
                    ),
                    Expanded(
                      flex: 3,
                      child: Text(
                        'Change',
                        textAlign: TextAlign.right,
                        style: theme.textTheme.labelSmall,
                      ),
                    ),
                    Expanded(
                      flex: 2,
                      child: Text(
                        'Rate',
                        textAlign: TextAlign.right,
                        style: theme.textTheme.labelSmall,
                      ),
                    ),
                  ],
                ),
              ),
              for (final horizon in ForecastHorizon.values)
                Builder(
                  builder: (context) {
                    final item = predictions.resultFor(metal, horizon);
                    final active = horizon == selectedHorizon;
                    if (item == null) {
                      return const SizedBox.shrink();
                    }
                    final current = display(item.currentPriceUsdPerOz);
                    final target = display(item.targetPriceUsdPerOz);
                    final delta = target - current;
                    final positive = item.changePct >= 0;
                    final color = positive ? AppColors.success : AppColors.danger;

                    return InkWell(
                      onTap: () => onSelect(horizon),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 12,
                        ),
                        decoration: BoxDecoration(
                          color: active
                              ? (isLight
                                  ? AppColors.goldSoft
                                  : AppColors.gold.withValues(alpha: 0.12))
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
                                  if (active)
                                    Container(
                                      width: 4,
                                      height: 16,
                                      margin: const EdgeInsets.only(right: 6),
                                      decoration: BoxDecoration(
                                        color: goldColor,
                                        borderRadius: BorderRadius.circular(2),
                                      ),
                                    ),
                                  Flexible(
                                    child: Text(
                                      horizon.label,
                                      style:
                                          theme.textTheme.bodySmall?.copyWith(
                                        fontWeight: active
                                            ? FontWeight.w800
                                            : FontWeight.w600,
                                        color: active
                                            ? goldColor
                                            : theme.colorScheme.onSurface,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Expanded(
                              flex: 3,
                              child: Text(
                                PriceFormatter.money(target, currency),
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
                                PriceFormatter.signedMoney(delta, currency),
                                textAlign: TextAlign.right,
                                style: theme.textTheme.bodySmall?.copyWith(
                                  fontWeight: FontWeight.w700,
                                  color: color,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                            ),
                            Expanded(
                              flex: 2,
                              child: Align(
                                alignment: Alignment.centerRight,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 7,
                                    vertical: 3,
                                  ),
                                  decoration: BoxDecoration(
                                    color: color.withValues(alpha: 0.12),
                                    borderRadius: BorderRadius.circular(7),
                                  ),
                                  child: Text(
                                    PriceFormatter.percent(item.changePct),
                                    style: TextStyle(
                                      color: color,
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w800,
                                      fontFeatures: const [
                                        FontFeature.tabularFigures(),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _ForecastChartCard extends StatelessWidget {
  const _ForecastChartCard({
    required this.result,
    required this.series,
    required this.currency,
    required this.unit,
    required this.rate,
    required this.accent,
  });

  final PredictionResult result;
  final HistorySeries? series;
  final String currency;
  final PriceUnit unit;
  final double rate;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    final historyPoints = <ChartPoint>[];
    if (series != null) {
      final tail = series!.points.length > 120
          ? series!.points.sublist(series!.points.length - 120)
          : series!.points;
      for (final candle in tail) {
        historyPoints.add(ChartPoint(candle.time, candle.close * rate));
      }
    }

    final forecastPoints = <ChartPoint>[];
    final lowerPoints = <ChartPoint>[];
    final upperPoints = <ChartPoint>[];
    for (final point in result.forecastPoints) {
      forecastPoints.add(ChartPoint(point.time, point.price * rate));
      lowerPoints.add(ChartPoint(point.time, point.lower * rate));
      upperPoints.add(ChartPoint(point.time, point.upper * rate));
    }

    if (historyPoints.length > 1 && forecastPoints.isNotEmpty) {
      forecastPoints.insert(
        0,
        ChartPoint(historyPoints.last.time, historyPoints.last.value),
      );
      lowerPoints.insert(
        0,
        ChartPoint(historyPoints.last.time, historyPoints.last.value),
      );
      upperPoints.insert(
        0,
        ChartPoint(historyPoints.last.time, historyPoints.last.value),
      );
    }

    final forecastColor =
        result.changePct >= 0 ? AppColors.success : AppColors.danger;

    return AurumCard(
      padding: const EdgeInsets.fromLTRB(16, 18, 12, 14),
      accent: AppColors.gold,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text('Projection path', style: theme.textTheme.titleMedium),
              const Spacer(),
              _LegendDot(color: accent, label: 'History'),
              const SizedBox(width: 12),
              _LegendDot(color: forecastColor, label: 'Forecast'),
            ],
          ),
          const SizedBox(height: 14),
          PriceChart(
            series: [
              ChartSeries(points: historyPoints, color: accent, width: 1.8),
              ChartSeries(
                points: forecastPoints,
                color: forecastColor,
                width: 2.4,
                dashed: true,
              ),
            ],
            band: lowerPoints.length > 1
                ? ChartBand(lower: lowerPoints, upper: upperPoints)
                : null,
            currency: currency,
            unit: unit,
            height: 245,
          ),
        ],
      ),
    );
  }
}

class _LegendDot extends StatelessWidget {
  const _LegendDot({required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 12,
          height: 3,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        const SizedBox(width: 5),
        Text(label, style: Theme.of(context).textTheme.bodySmall),
      ],
    );
  }
}

class _MetricsCard extends StatelessWidget {
  const _MetricsCard({
    required this.result,
    required this.currency,
    required this.unit,
    required this.rate,
  });

  final PredictionResult result;
  final String currency;
  final PriceUnit unit;
  final double rate;

  @override
  Widget build(BuildContext context) {
    final metrics = result.metrics;
    final factor = unit.convertFromOunce(rate);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SectionHeader(
          title: 'Forecast accuracy',
          subtitle: 'Measured against recent market movements',
        ),
        AurumCard(
          child: Column(
            children: [
              Row(
                children: [
                  Expanded(
                    child: _MetricTile(
                      label: 'Avg % Error',
                      value: metrics.mapeLabel,
                      hint: 'Historical variance',
                    ),
                  ),
                  Expanded(
                    child: _MetricTile(
                      label: 'Trend Hit Rate',
                      value: metrics.directionLabel,
                      hint: 'Direction accuracy',
                    ),
                  ),
                  Expanded(
                    child: _MetricTile(
                      label: 'Avg Price Error',
                      value: PriceFormatter.money(
                        metrics.mae * factor,
                        currency,
                      ),
                      hint: 'Per ${unit.short}',
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              const Divider(),
              const SizedBox(height: 10),
              _KeyValue(
                label: 'History analyzed',
                value: '${result.dataPoints} daily closes',
              ),
              _KeyValue(
                label: 'Typical spread (RMSE)',
                value: PriceFormatter.money(metrics.rmse * factor, currency),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _MetricTile extends StatelessWidget {
  const _MetricTile({
    required this.label,
    required this.value,
    required this.hint,
  });

  final String label;
  final String value;
  final String hint;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final goldColor = AppColors.accentGold(theme.brightness);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label.toUpperCase(), style: theme.textTheme.labelSmall),
        const SizedBox(height: 4),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            value,
            style: theme.textTheme.titleLarge?.copyWith(
              color: goldColor,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
        Text(hint, style: theme.textTheme.bodySmall),
      ],
    );
  }
}

class _KeyValue extends StatelessWidget {
  const _KeyValue({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Text(label, style: theme.textTheme.bodySmall),
          const Spacer(),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: theme.textTheme.bodySmall?.copyWith(
                fontWeight: FontWeight.w700,
                color: theme.colorScheme.onSurface,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
