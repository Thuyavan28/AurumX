import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/advisor.dart';
import '../models/app_settings.dart';
import '../models/metal.dart';
import '../state/advisor_controller.dart';
import '../state/market_controller.dart';
import '../state/settings_controller.dart';
import '../utils/app_colors.dart';
import '../utils/price_formatter.dart';
import '../widgets/aurum_card.dart';
import '../widgets/section_header.dart';
import 'alerts_screen.dart';

class AdvisorScreen extends StatefulWidget {
  const AdvisorScreen({super.key, required this.metal});

  final Metal metal;

  @override
  State<AdvisorScreen> createState() => _AdvisorScreenState();
}

class _AdvisorScreenState extends State<AdvisorScreen> {
  late Metal _metal;
  bool _requested = false;

  @override
  void initState() {
    super.initState();
    _metal = widget.metal;
    WidgetsBinding.instance.addPostFrameCallback((_) => _analyze());
  }

  void _analyze({bool force = false}) {
    if (!mounted) return;
    final market = context.read<MarketController>();
    if (market.snapshot == null) return;
    _requested = true;
    context.read<AdvisorController>().analyzeBoth(force: force);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final settings = context.watch<SettingsController>();
    final market = context.watch<MarketController>();
    final advisor = context.watch<AdvisorController>();

    final goldInsight = advisor.insightFor(Metal.gold);
    final silverInsight = advisor.insightFor(Metal.silver);
    final insight = advisor.insightFor(_metal);
    final loading =
        advisor.isLoading(Metal.gold) || advisor.isLoading(Metal.silver);
    final error = advisor.errorFor(_metal);
    final goldColor = AppColors.accentGold(theme.brightness);
    final accent = _metal == Metal.gold ? goldColor : AppColors.silver;

    if (market.snapshot != null &&
        !_requested &&
        (goldInsight == null || silverInsight == null) &&
        !loading) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _analyze());
    }

    final currency = settings.currency;
    final rate = market.rateFor(currency) ?? 1;
    final unit = settings.unit;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Best Time to Buy'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 6),
            child: Center(
              child: UnitSelectorPill(
                unit: unit,
                onSelected: settings.setUnit,
              ),
            ),
          ),
          IconButton(
            onPressed: loading ? null : () => _analyze(force: true),
            icon: const Icon(Icons.refresh_rounded, size: 21),
            tooltip: 'Refresh timing analysis',
          ),
        ],
      ),
      body: AurumPageFrame(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 40),
          children: [
            if (loading && goldInsight == null && silverInsight == null)
              const AurumCard(
                child: SizedBox(
                  height: 180,
                  child: Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        CircularProgressIndicator(strokeWidth: 2.2),
                        SizedBox(height: 14),
                        Text('Comparing Gold & Silver buying windows…'),
                      ],
                    ),
                  ),
                ),
              )
            else if (error != null && insight == null)
              AurumCard(
                child: Column(
                  children: [
                    const Icon(
                      Icons.psychology_alt_outlined,
                      size: 32,
                      color: AppColors.gold,
                    ),
                    const SizedBox(height: 10),
                    Text(error, textAlign: TextAlign.center),
                    const SizedBox(height: 12),
                    OutlinedButton(
                      onPressed: () => _analyze(force: true),
                      child: const Text('Try again'),
                    ),
                  ],
                ),
              )
            else ...[
              if (goldInsight != null || silverInsight != null) ...[
                _BestBuyHeroCard(
                  gold: goldInsight,
                  silver: silverInsight,
                  market: market,
                  currency: currency,
                  unit: unit,
                  rate: rate,
                  onSetAlert: () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const AlertsScreen()),
                  ),
                ),
                const SizedBox(height: 24),
                const SectionHeader(
                  title: 'Gold vs Silver · Buy Timing Table',
                  subtitle: 'Side-by-side comparison to pick the right time',
                ),
                _GoldSilverComparisonTable(
                  gold: goldInsight,
                  silver: silverInsight,
                  market: market,
                  currency: currency,
                  unit: unit,
                  rate: rate,
                  selectedMetal: _metal,
                  onSelectMetal: (metal) => setState(() => _metal = metal),
                ),
                const SizedBox(height: 24),
              ],
              if (insight != null) ...[
                SectionHeader(
                  title: '${_metal.label} buying guide',
                  subtitle: 'Clear action plan & dip levels (${unit.pillLabel})',
                  accent: accent,
                ),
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
                      onSelected: (metal) => setState(() => _metal = metal),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                _BuyingPlanCard(
                  insight: insight,
                  currency: currency,
                  unit: unit,
                  rate: rate,
                  onSetAlert: () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const AlertsScreen()),
                  ),
                ),
                const SizedBox(height: 22),
                SectionHeader(
                  title: 'Market signals explained',
                  subtitle: 'Simple reading of current price strength',
                  accent: accent,
                ),
                AurumCard(
                  child: Column(
                    children: [
                      for (var i = 0; i < insight.indicators.length; i++) ...[
                        if (i > 0) const SizedBox(height: 16),
                        _IndicatorBar(
                          indicator: insight.indicators[i],
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ],
          ],
        ),
      ),
    );
  }
}

class _BestBuyHeroCard extends StatelessWidget {
  const _BestBuyHeroCard({
    required this.gold,
    required this.silver,
    required this.market,
    required this.currency,
    required this.unit,
    required this.rate,
    required this.onSetAlert,
  });

  final AdvisorInsight? gold;
  final AdvisorInsight? silver;
  final MarketController market;
  final String currency;
  final PriceUnit unit;
  final double rate;
  final VoidCallback onSetAlert;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isLight = theme.brightness == Brightness.light;
    final goldColor = AppColors.accentGold(theme.brightness);

    final betterMetal = _pickBetterMetal(gold, silver);
    final chosen = betterMetal == Metal.gold ? (gold ?? silver!) : (silver ?? gold!);
    final verdictColor = _timingColor(chosen.category, goldColor);
    final spotPrice = market.price(betterMetal, currency: currency, unit: unit);
    final dipTarget = unit.convertFromOunce(chosen.supportUsdPerOz * rate);

    final headline = switch (chosen.category) {
      AdvisorCategory.opportunity => 'Best Time to Buy: ${betterMetal.label} Now',
      AdvisorCategory.wait => 'Buy Gradually: ${betterMetal.label} Offers Better Value',
      AdvisorCategory.elevated => 'Wait for Pullback Before Heavy Buying',
    };

    final advice = switch (chosen.category) {
      AdvisorCategory.opportunity =>
        '${betterMetal.label} is trading near the lower end of its yearly range — '
            'a strong accumulation window for buyers.',
      AdvisorCategory.wait =>
        'Prices sit near mid-range. Splitting your purchase into 2–3 smaller buys '
            'reduces timing risk.',
      AdvisorCategory.elevated =>
        'Both metals are near recent highs. Consider waiting for a dip toward '
            '${PriceFormatter.money(dipTarget, currency)} /${unit.short}.',
    };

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
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: verdictColor.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: verdictColor.withValues(alpha: 0.4)),
                ),
                child: Text(
                  _timingBadgeLabel(chosen.category).toUpperCase(),
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.6,
                    color: verdictColor,
                  ),
                ),
              ),
              const Spacer(),
              Text(
                unit.pillLabel,
                style: theme.textTheme.bodySmall,
              ),
            ],
          ),
          const SizedBox(height: 14),
          Text(headline, style: theme.textTheme.headlineSmall),
          const SizedBox(height: 8),
          Text(
            advice,
            style: theme.textTheme.bodyMedium?.copyWith(height: 1.48),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: _QuickStatBox(
                  label: '${betterMetal.label} today',
                  value: spotPrice == null
                      ? '—'
                      : PriceFormatter.money(spotPrice, currency),
                  color: theme.colorScheme.onSurface,
                  isLight: isLight,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _QuickStatBox(
                  label: 'Dip buy target',
                  value: PriceFormatter.money(dipTarget, currency),
                  color: AppColors.success,
                  isLight: isLight,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: onSetAlert,
              icon: const Icon(Icons.notifications_active_outlined, size: 18),
              label: const Text('Set price alert at dip target'),
            ),
          ),
        ],
      ),
    );
  }
}

class _QuickStatBox extends StatelessWidget {
  const _QuickStatBox({
    required this.label,
    required this.value,
    required this.color,
    required this.isLight,
  });

  final String label;
  final String value;
  final Color color;
  final bool isLight;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: isLight ? Colors.white : theme.colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isLight ? AppColors.lightBorder : AppColors.border,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: theme.textTheme.bodySmall),
          const SizedBox(height: 4),
          Text(
            value,
            style: theme.textTheme.titleMedium?.copyWith(
              color: color,
              fontWeight: FontWeight.w800,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}

class _GoldSilverComparisonTable extends StatelessWidget {
  const _GoldSilverComparisonTable({
    required this.gold,
    required this.silver,
    required this.market,
    required this.currency,
    required this.unit,
    required this.rate,
    required this.selectedMetal,
    required this.onSelectMetal,
  });

  final AdvisorInsight? gold;
  final AdvisorInsight? silver;
  final MarketController market;
  final String currency;
  final PriceUnit unit;
  final double rate;
  final Metal selectedMetal;
  final ValueChanged<Metal> onSelectMetal;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isLight = theme.brightness == Brightness.light;
    final goldColor = AppColors.accentGold(theme.brightness);
    final better = _pickBetterMetal(gold, silver);

    String fmtSpot(Metal metal) {
      final p = market.price(metal, currency: currency, unit: unit);
      return p == null ? '—' : PriceFormatter.money(p, currency);
    }

    String fmtSupport(AdvisorInsight? insight) {
      if (insight == null) return '—';
      return PriceFormatter.money(
        unit.convertFromOunce(insight.supportUsdPerOz * rate),
        currency,
      );
    }

    String rangeZone(AdvisorInsight? insight) {
      if (insight == null) return '—';
      final ind = insight.indicators.firstOrNull;
      if (ind == null) return '—';
      if (ind.score < 35) return 'Low Zone (${ind.value})';
      if (ind.score > 68) return 'High Zone (${ind.value})';
      return 'Mid Zone (${ind.value})';
    }

    String move30D(AdvisorInsight? insight) {
      if (insight == null || insight.indicators.length < 4) return '—';
      return insight.indicators[3].value;
    }

    Widget timingCell(AdvisorInsight? insight) {
      if (insight == null) return const Text('—');
      final color = _timingColor(insight.category, goldColor);
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.13),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text(
          _timingShortLabel(insight.category),
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w800,
            color: color,
          ),
        ),
      );
    }

    return AurumCard(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 10),
            child: Row(
              children: [
                Expanded(
                  flex: 3,
                  child: Text('Factor', style: theme.textTheme.labelSmall),
                ),
                Expanded(
                  flex: 3,
                  child: GestureDetector(
                    onTap: () => onSelectMetal(Metal.gold),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            Text(
                              'GOLD',
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: goldColor,
                              ),
                            ),
                            if (better == Metal.gold) ...[
                              const SizedBox(width: 4),
                              _ValueStar(isLight: isLight),
                            ],
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                Expanded(
                  flex: 3,
                  child: GestureDetector(
                    onTap: () => onSelectMetal(Metal.silver),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        Text(
                          'SILVER',
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: isLight
                                ? AppColors.darkSilver
                                : AppColors.silver,
                          ),
                        ),
                        if (better == Metal.silver) ...[
                          const SizedBox(width: 4),
                          _ValueStar(isLight: isLight),
                        ],
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          _CompareRow(
            label: 'Price /${unit.short}',
            goldText: fmtSpot(Metal.gold),
            silverText: fmtSpot(Metal.silver),
          ),
          _CompareRow(
            label: '1-Year Zone',
            goldText: rangeZone(gold),
            silverText: rangeZone(silver),
          ),
          _CompareRow(
            label: '30D Change',
            goldText: move30D(gold),
            silverText: move30D(silver),
          ),
          _CompareRow(
            label: 'Dip Target',
            goldText: fmtSupport(gold),
            silverText: fmtSupport(silver),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              border: Border(
                top: BorderSide(
                  color: theme.colorScheme.onSurface.withValues(alpha: 0.06),
                ),
              ),
            ),
            child: Row(
              children: [
                Expanded(
                  flex: 3,
                  child: Text(
                    'When to Buy',
                    style: theme.textTheme.bodySmall?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: theme.colorScheme.onSurface,
                    ),
                  ),
                ),
                Expanded(
                  flex: 3,
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: timingCell(gold),
                  ),
                ),
                Expanded(
                  flex: 3,
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: timingCell(silver),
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

class _ValueStar extends StatelessWidget {
  const _ValueStar({required this.isLight});

  final bool isLight;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
      decoration: BoxDecoration(
        color: AppColors.gold,
        borderRadius: BorderRadius.circular(5),
      ),
      child: const Text(
        'BEST',
        style: TextStyle(
          fontSize: 8.5,
          fontWeight: FontWeight.w900,
          color: AppColors.background,
        ),
      ),
    );
  }
}

class _CompareRow extends StatelessWidget {
  const _CompareRow({
    required this.label,
    required this.goldText,
    required this.silverText,
  });

  final String label;
  final String goldText;
  final String silverText;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
      decoration: BoxDecoration(
        border: Border(
          top: BorderSide(
            color: theme.colorScheme.onSurface.withValues(alpha: 0.06),
          ),
        ),
      ),
      child: Row(
        children: [
          Expanded(
            flex: 3,
            child: Text(label, style: theme.textTheme.bodySmall),
          ),
          Expanded(
            flex: 3,
            child: Text(
              goldText,
              textAlign: TextAlign.right,
              style: theme.textTheme.bodySmall?.copyWith(
                fontWeight: FontWeight.w700,
                color: theme.colorScheme.onSurface,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
          Expanded(
            flex: 3,
            child: Text(
              silverText,
              textAlign: TextAlign.right,
              style: theme.textTheme.bodySmall?.copyWith(
                fontWeight: FontWeight.w700,
                color: theme.colorScheme.onSurface,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _BuyingPlanCard extends StatelessWidget {
  const _BuyingPlanCard({
    required this.insight,
    required this.currency,
    required this.unit,
    required this.rate,
    required this.onSetAlert,
  });

  final AdvisorInsight insight;
  final String currency;
  final PriceUnit unit;
  final double rate;
  final VoidCallback onSetAlert;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final goldColor = AppColors.accentGold(theme.brightness);
    double display(double usd) => unit.convertFromOunce(usd * rate);

    final support = display(insight.supportUsdPerOz);
    final resistance = display(insight.resistanceUsdPerOz);

    final strategy = switch (insight.category) {
      AdvisorCategory.opportunity => (
          'Good time to buy',
          'Price is attractive relative to the past year. You can buy now or enter '
              '60% today and keep 40% ready near ${PriceFormatter.money(support, currency)}.',
        ),
      AdvisorCategory.wait => (
          'Buy in small parts (DCA)',
          'Price is neither cheap nor expensive. Buying in 2–3 equal steps over '
              'the next few weeks avoids catching a short-term peak.',
        ),
      AdvisorCategory.elevated => (
          'Wait for a pullback',
          'Price has rallied strongly above recent averages. Set an alert near '
              '${PriceFormatter.money(support, currency)} /${unit.short} instead of chasing highs.',
        ),
    };

    return AurumCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.lightbulb_outline_rounded, size: 18, color: goldColor),
              const SizedBox(width: 8),
              Text(
                strategy.$1,
                style: theme.textTheme.titleMedium?.copyWith(color: goldColor),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            strategy.$2,
            style: theme.textTheme.bodyMedium?.copyWith(height: 1.48),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: _LevelBox(
                  label: 'Good dip buy zone',
                  value: PriceFormatter.money(support, currency),
                  color: AppColors.success,
                  hint: '30-day low',
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _LevelBox(
                  label: 'High resistance',
                  value: PriceFormatter.money(resistance, currency),
                  color: AppColors.danger,
                  hint: '30-day high',
                ),
              ),
            ],
          ),
          if (insight.reasons.isNotEmpty) ...[
            const SizedBox(height: 14),
            const Divider(),
            const SizedBox(height: 12),
            for (final reason in insight.reasons)
              Padding(
                padding: const EdgeInsets.only(bottom: 7),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Container(
                        width: 5,
                        height: 5,
                        decoration: BoxDecoration(
                          color: goldColor,
                          shape: BoxShape.circle,
                        ),
                      ),
                    ),
                    const SizedBox(width: 9),
                    Expanded(
                      child: Text(reason, style: theme.textTheme.bodySmall),
                    ),
                  ],
                ),
              ),
          ],
        ],
      ),
    );
  }
}

class _LevelBox extends StatelessWidget {
  const _LevelBox({
    required this.label,
    required this.value,
    required this.color,
    required this.hint,
  });

  final String label;
  final String value;
  final Color color;
  final String hint;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.25)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: theme.textTheme.bodySmall?.copyWith(
              color: color,
              fontWeight: FontWeight.w800,
              fontSize: 11,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            value,
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w800,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          Text(hint, style: theme.textTheme.bodySmall),
        ],
      ),
    );
  }
}

class _IndicatorBar extends StatelessWidget {
  const _IndicatorBar({required this.indicator});

  final AdvisorIndicator indicator;

  String _friendlyLabel(String raw) {
    if (raw.contains('percentile')) return '1-Year Price Position';
    if (raw.contains('RSI')) return 'Buying Momentum';
    if (raw.contains('50-day')) return 'Distance from 50-Day Average';
    if (raw.contains('30-day')) return '30-Day Price Change';
    return raw;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final goldColor = AppColors.accentGold(theme.brightness);
    final color = indicator.score < 38
        ? AppColors.success
        : (indicator.score > 62 ? AppColors.danger : goldColor);
    final tag = indicator.score < 38
        ? 'Favorable'
        : (indicator.score > 62 ? 'Stretched' : 'Fair');

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                _friendlyLabel(indicator.label),
                style: theme.textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: theme.colorScheme.onSurface,
                ),
              ),
            ),
            Text(
              '${indicator.value} · $tag',
              style: theme.textTheme.bodySmall?.copyWith(
                fontWeight: FontWeight.w800,
                color: color,
              ),
            ),
          ],
        ),
        const SizedBox(height: 7),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(
            value: (indicator.score / 100).clamp(0.0, 1.0),
            minHeight: 6,
            backgroundColor:
                theme.colorScheme.onSurface.withValues(alpha: 0.08),
            valueColor: AlwaysStoppedAnimation(color),
          ),
        ),
        const SizedBox(height: 4),
        Text(indicator.note, style: theme.textTheme.bodySmall),
      ],
    );
  }
}

Metal _pickBetterMetal(AdvisorInsight? gold, AdvisorInsight? silver) {
  if (gold == null) return Metal.silver;
  if (silver == null) return Metal.gold;
  return silver.score < gold.score ? Metal.silver : Metal.gold;
}

Color _timingColor(AdvisorCategory category, Color goldColor) =>
    switch (category) {
      AdvisorCategory.opportunity => AppColors.success,
      AdvisorCategory.wait => goldColor,
      AdvisorCategory.elevated => AppColors.danger,
    };

String _timingBadgeLabel(AdvisorCategory category) => switch (category) {
      AdvisorCategory.opportunity => 'Good Buy Window',
      AdvisorCategory.wait => 'Buy Gradually',
      AdvisorCategory.elevated => 'Wait for Dip',
    };

String _timingShortLabel(AdvisorCategory category) => switch (category) {
      AdvisorCategory.opportunity => 'Buy Now',
      AdvisorCategory.wait => 'Buy Slowly',
      AdvisorCategory.elevated => 'Wait for Dip',
    };
