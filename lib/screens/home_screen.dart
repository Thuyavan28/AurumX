import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/advisor.dart';
import '../models/app_settings.dart';
import '../models/historical_price.dart';
import '../models/metal.dart';
import '../state/advisor_controller.dart';
import '../state/alerts_controller.dart';
import '../state/history_controller.dart';
import '../state/market_controller.dart';
import '../state/settings_controller.dart';
import '../utils/app_colors.dart';
import '../utils/past_rates.dart';
import '../utils/price_formatter.dart';
import '../widgets/aurum_card.dart';
import '../widgets/section_header.dart';
import '../widgets/sparkline.dart';
import '../widgets/status_badge.dart';
import 'advisor_screen.dart';
import 'alerts_screen.dart';
import 'compare_screen.dart';
import 'country_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, this.onSelectTab});

  final ValueChanged<int>? onSelectTab;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  Metal _metal = Metal.gold;
  bool _requested = false;
  String? _loadedCurrency;

  @override
  void initState() {
    super.initState();
    _metal = context.read<SettingsController>().metal;
    WidgetsBinding.instance.addPostFrameCallback((_) => _ensureData());
  }

  void _ensureData() {
    if (!mounted) return;
    final market = context.read<MarketController>();
    if (market.snapshot == null) return;
    final settings = context.read<SettingsController>();
    if (_requested && _loadedCurrency == settings.currency) return;
    _requested = true;
    _loadedCurrency = settings.currency;
    final history = context.read<HistoryController>();
    final alerts = context.read<AlertsController>();
    final advisor = context.read<AdvisorController>();
    for (final metal in Metal.values) {
      history.load(metal: metal, range: HistoryRange.day).then((series) {
        if (series != null && series.points.length > 1) {
          alerts.setReferencePrice(metal, series.firstClose);
          market.setChangePct(metal, series.changePct);
        }
      });
      history.load(
        metal: metal,
        range: HistoryRange.max,
        currency: settings.currency,
      );
    }
    advisor.analyzeBoth();
  }

  @override
  Widget build(BuildContext context) {
    final market = context.watch<MarketController>();
    final settings = context.watch<SettingsController>();
    final history = context.watch<HistoryController>();
    final advisor = context.watch<AdvisorController>();
    final theme = Theme.of(context);
    _metal = settings.metal;

    if (market.snapshot != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _ensureData());
    }

    final quote = market.snapshot?.quoteFor(_metal);
    final price = market.price(_metal);
    final daySeries = history.seriesFor(_metal, HistoryRange.day);
    final change = market.changePct(_metal) ?? daySeries?.changePct;
    final goldColor = AppColors.accentGold(theme.brightness);
    final goldMax =
        history.seriesFor(Metal.gold, HistoryRange.max, settings.currency);
    final silverMax =
        history.seriesFor(Metal.silver, HistoryRange.max, settings.currency);
    final pastRates = computePastYearRates(gold: goldMax, silver: silverMax);

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          color: AppColors.gold,
          backgroundColor: theme.colorScheme.surfaceContainerHighest,
          onRefresh: () => market.refresh(),
          child: AurumPageFrame(
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(
                parent: BouncingScrollPhysics(),
              ),
              padding: const EdgeInsets.fromLTRB(20, 28, 20, 112),
              children: [
                _Header(
                  country: settings.country.flag,
                  countryCode: settings.country.code,
                  currency: settings.currency,
                ),
                const SizedBox(height: 22),
                _HeroCard(
                  metal: _metal,
                  price: price,
                  gramPrice: market.price(_metal, unit: PriceUnit.gram),
                  caratPrice: market.price(_metal, unit: PriceUnit.carat),
                  showBothGramAndCarat: settings.showBothGramAndCarat,
                  changePct: change,
                  unit: settings.unit,
                  currency: settings.currency,
                  updatedAt: market.quoteUpdatedAt ?? market.lastUpdated,
                  stale: market.isStale,
                  loading: market.loading && quote == null,
                  sparkline: daySeries?.closes,
                  onMetalChanged: (metal) {
                    settings.setMetal(metal);
                    setState(() => _metal = metal);
                  },
                  onUnitChanged: settings.setUnit,
                  onToggleDualRate: () => settings
                      .setShowBothGramAndCarat(!settings.showBothGramAndCarat),
                ),
                if (market.error != null) ...[
                  const SizedBox(height: 14),
                  _ErrorBanner(
                    message: market.error!,
                    onRetry: () => market.refresh(),
                  ),
                ],
                const SizedBox(height: 22),
                _QuickActions(
                  onAdvisor: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => AdvisorScreen(metal: _metal),
                    ),
                  ),
                  onCompare: () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const CompareScreen()),
                  ),
                  onAlerts: () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const AlertsScreen()),
                  ),
                  onCountries: () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const CountryScreen()),
                  ),
                ),
                const SizedBox(height: 26),
                SectionHeader(
                  title: 'Market pulse',
                  subtitle: 'Session levels & gold/silver ratio',
                  accent: _metal == Metal.gold ? goldColor : AppColors.silver,
                ),
                _SessionCard(
                  metal: _metal,
                  series: daySeries,
                  price: price,
                  currency: settings.currency,
                  unit: settings.unit,
                  ratio: market.goldSilverRatio,
                ),
                const SizedBox(height: 26),
                if (settings.settings.showRetailEstimate) ...[
                  SectionHeader(
                    title: 'Indicative retail',
                    subtitle: settings.country.name,
                    accent: goldColor,
                  ),
                  _RetailCard(
                    market: market,
                    metal: _metal,
                    settings: settings,
                  ),
                  const SizedBox(height: 26),
                ],
                SectionHeader(
                  title: 'Past years rates',
                  subtitle: 'Historical Gold & Silver (${settings.unit.pillLabel})',
                  accent: goldColor,
                  action: () => widget.onSelectTab?.call(2),
                  actionLabel: 'View all years',
                ),
                _PastRatesPreviewCard(
                  rows: pastRates,
                  currency: settings.currency,
                  unit: settings.unit,
                  onTap: () => widget.onSelectTab?.call(2),
                ),
                const SizedBox(height: 26),
                const SectionHeader(
                  title: 'When to buy & compare',
                  subtitle: 'Gold vs Silver timing guide & comparison',
                ),
                _SmartBuyAdvisorBanner(
                  gold: advisor.insightFor(Metal.gold),
                  silver: advisor.insightFor(Metal.silver),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => AdvisorScreen(metal: _metal),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                _InsightTile(
                  icon: Icons.compare_arrows_rounded,
                  title: 'Gold vs silver chart',
                  subtitle: 'Compare relative performance on one scale.',
                  accent: AppColors.silver,
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const CompareScreen()),
                  ),
                ),
                if (market.warnings.isNotEmpty) ...[
                  const SizedBox(height: 20),
                  _WarningsCard(warnings: market.warnings),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({
    required this.country,
    required this.countryCode,
    required this.currency,
  });

  final String country;
  final String countryCode;
  final String currency;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isLight = theme.brightness == Brightness.light;
    final goldColor = AppColors.accentGold(theme.brightness);
    final now = DateTime.now();
    final alerts = context.watch<AlertsController>();

    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                PriceFormatter.greeting(now).toUpperCase(),
                style: theme.textTheme.labelSmall?.copyWith(
                  letterSpacing: 2.2,
                  color: goldColor,
                ),
              ),
              const SizedBox(height: 5),
              Text(
                PriceFormatter.weekdayDate(now),
                style: theme.textTheme.headlineSmall,
              ),
            ],
          ),
        ),
        MouseRegion(
          cursor: SystemMouseCursors.click,
          child: GestureDetector(
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const CountryScreen()),
            ),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: theme.colorScheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(999),
                border: Border.all(
                  color: isLight ? AppColors.lightBorder : AppColors.border,
                ),
              ),
              child: Row(
                children: [
                  Text(country, style: const TextStyle(fontSize: 16)),
                  const SizedBox(width: 6),
                  Text(
                    currency,
                    style: theme.textTheme.bodySmall?.copyWith(
                      fontWeight: FontWeight.w800,
                      color: theme.colorScheme.onSurface,
                    ),
                  ),
                  const SizedBox(width: 2),
                  Icon(
                    Icons.expand_more_rounded,
                    size: 16,
                    color: theme.colorScheme.onSurface.withValues(alpha: 0.65),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(width: 10),
        _BellButton(
          count: alerts.activeCount,
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => const AlertsScreen()),
          ),
        ),
      ],
    );
  }
}

class _BellButton extends StatelessWidget {
  const _BellButton({required this.count, required this.onTap});

  final int count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isLight = theme.brightness == Brightness.light;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          width: 42,
          height: 42,
          decoration: BoxDecoration(
            color: theme.colorScheme.surfaceContainerHighest,
            shape: BoxShape.circle,
            border: Border.all(
              color: isLight ? AppColors.lightBorder : AppColors.border,
            ),
          ),
          child: Stack(
            alignment: Alignment.center,
            children: [
              Icon(
                Icons.notifications_none_rounded,
                size: 21,
                color: theme.colorScheme.onSurface,
              ),
              if (count > 0)
                Positioned(
                  right: 10,
                  top: 10,
                  child: Container(
                    width: 8,
                    height: 8,
                    decoration: const BoxDecoration(
                      color: AppColors.gold,
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _HeroCard extends StatelessWidget {
  const _HeroCard({
    required this.metal,
    required this.price,
    required this.gramPrice,
    required this.caratPrice,
    required this.showBothGramAndCarat,
    required this.changePct,
    required this.unit,
    required this.currency,
    required this.updatedAt,
    required this.stale,
    required this.loading,
    required this.sparkline,
    required this.onMetalChanged,
    required this.onUnitChanged,
    required this.onToggleDualRate,
  });

  final Metal metal;
  final double? price;
  final double? gramPrice;
  final double? caratPrice;
  final bool showBothGramAndCarat;
  final double? changePct;
  final PriceUnit unit;
  final String currency;
  final DateTime? updatedAt;
  final bool stale;
  final bool loading;
  final List<double>? sparkline;
  final ValueChanged<Metal> onMetalChanged;
  final ValueChanged<PriceUnit> onUnitChanged;
  final VoidCallback onToggleDualRate;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isLight = theme.brightness == Brightness.light;
    final isGold = metal == Metal.gold;
    final accent = isGold
        ? AppColors.accentGold(theme.brightness)
        : (isLight ? AppColors.darkSilver : AppColors.silver);
    final positive = (changePct ?? 0) >= 0;
    final changeColor = changePct == null
        ? theme.colorScheme.onSurface.withValues(alpha: 0.55)
        : (positive ? AppColors.success : AppColors.danger);

    final cardFill = isGold
        ? AppColors.goldCardSurface(theme.brightness)
        : theme.colorScheme.surfaceContainerHighest;

    return AurumCard(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
      accent: isGold ? AppColors.gold : AppColors.silver,
      backgroundColor: cardFill,
      borderRadius: 24,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _MetalPill(
                metal: Metal.gold,
                selected: isGold,
                onTap: () => onMetalChanged(Metal.gold),
              ),
              const SizedBox(width: 8),
              _MetalPill(
                metal: Metal.silver,
                selected: !isGold,
                onTap: () => onMetalChanged(Metal.silver),
              ),
              const Spacer(),
              UnitSelectorPill(
                unit: unit,
                accent: accent,
                onSelected: onUnitChanged,
              ),
            ],
          ),
          const SizedBox(height: 22),
          if (loading || price == null)
            SizedBox(
              height: 48,
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  loading ? 'Fetching live spot price…' : 'Price unavailable',
                  style: theme.textTheme.bodyMedium,
                ),
              ),
            )
          else
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    PriceFormatter.money(price!, currency),
                    style: theme.textTheme.displayLarge?.copyWith(
                      fontSize: 42,
                      letterSpacing: -0.5,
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
          const SizedBox(height: 12),
          Row(
            children: [
              if (changePct != null)
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: changeColor.withValues(alpha: 0.13),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        positive
                            ? Icons.trending_up_rounded
                            : Icons.trending_down_rounded,
                        size: 14,
                        color: changeColor,
                      ),
                      const SizedBox(width: 5),
                      Text(
                        PriceFormatter.percent(changePct!),
                        style: TextStyle(
                          color: changeColor,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                ),
              if (changePct != null)
                Padding(
                  padding: const EdgeInsets.only(left: 8),
                  child: Text('today', style: theme.textTheme.bodySmall),
                ),
              const Spacer(),
              if (stale)
                StatusBadge.cached(updatedAt)
              else
                StatusBadge.live(updatedAt),
            ],
          ),
          if (showBothGramAndCarat &&
              gramPrice != null &&
              caratPrice != null) ...[
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 10),
              decoration: BoxDecoration(
                color: theme.colorScheme.surface,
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
                        Text('1 Gram (1g)', style: theme.textTheme.bodySmall),
                        const SizedBox(height: 2),
                        Text(
                          PriceFormatter.money(gramPrice!, currency),
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w800,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    width: 1,
                    height: 28,
                    color: isLight ? AppColors.lightBorder : AppColors.border,
                  ),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(left: 12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '1 Carat (8g)',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: accent,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            PriceFormatter.money(caratPrice!, currency),
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w800,
                              color: accent,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          if (sparkline != null && sparkline!.length > 2) ...[
            const SizedBox(height: 14),
            Sparkline(values: sparkline!, color: accent),
          ],
          const SizedBox(height: 14),
          Row(
            children: [
              Icon(
                Icons.schedule_rounded,
                size: 13,
                color: theme.colorScheme.onSurface.withValues(alpha: 0.5),
              ),
              const SizedBox(width: 5),
              Expanded(
                child: Text(
                  updatedAt == null
                      ? 'Waiting for update'
                      : 'Updated ${PriceFormatter.dateTime(updatedAt!.toLocal())}',
                  style: theme.textTheme.bodySmall,
                ),
              ),
              MouseRegion(
                cursor: SystemMouseCursors.click,
                child: GestureDetector(
                  onTap: onToggleDualRate,
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                    decoration: BoxDecoration(
                      color: showBothGramAndCarat
                          ? AppColors.gold.withValues(alpha: 0.16)
                          : Colors.transparent,
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(
                        color: showBothGramAndCarat
                            ? accent.withValues(alpha: 0.5)
                            : (isLight
                                ? AppColors.lightBorder
                                : AppColors.border),
                      ),
                    ),
                    child: Text(
                      '1g + 8g',
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w800,
                        color: showBothGramAndCarat
                            ? accent
                            : theme.colorScheme.onSurface
                                .withValues(alpha: 0.65),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _MetalPill extends StatelessWidget {
  const _MetalPill({
    required this.metal,
    required this.selected,
    required this.onTap,
  });

  final Metal metal;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isLight = theme.brightness == Brightness.light;
    final isGold = metal == Metal.gold;
    final activeBg = isGold ? AppColors.gold : AppColors.silver;
    final dotColor =
        isGold ? AppColors.accentGold(theme.brightness) : AppColors.silver;

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
          decoration: BoxDecoration(
            color: selected
                ? activeBg
                : (isLight
                    ? AppColors.lightSurface
                    : theme.colorScheme.surface),
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: selected
                  ? activeBg
                  : (isLight ? AppColors.lightBorder : AppColors.border),
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 7,
                height: 7,
                decoration: BoxDecoration(
                  color: selected ? AppColors.background : dotColor,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 6),
              Text(
                metal.label,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                  color: selected
                      ? AppColors.background
                      : theme.colorScheme.onSurface.withValues(alpha: 0.78),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _QuickActions extends StatelessWidget {
  const _QuickActions({
    required this.onAdvisor,
    required this.onCompare,
    required this.onAlerts,
    required this.onCountries,
  });

  final VoidCallback onAdvisor;
  final VoidCallback onCompare;
  final VoidCallback onAlerts;
  final VoidCallback onCountries;

  @override
  Widget build(BuildContext context) {
    final goldColor = AppColors.accentGold(Theme.of(context).brightness);
    final items = [
      (Icons.psychology_alt_outlined, 'Buy Guide', onAdvisor, goldColor),
      (Icons.compare_arrows_rounded, 'Compare', onCompare, AppColors.silver),
      (Icons.notifications_active_outlined, 'Alerts', onAlerts, goldColor),
      (Icons.public_rounded, 'Markets', onCountries, AppColors.success),
    ];
    return Row(
      children: [
        for (var i = 0; i < items.length; i++) ...[
          if (i > 0) const SizedBox(width: 10),
          Expanded(
            child: _QuickTile(
              icon: items[i].$1,
              label: items[i].$2,
              onTap: items[i].$3,
              accent: items[i].$4,
            ),
          ),
        ],
      ],
    );
  }
}

class _QuickTile extends StatelessWidget {
  const _QuickTile({
    required this.icon,
    required this.label,
    required this.onTap,
    required this.accent,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isLight = theme.brightness == Brightness.light;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 14),
          decoration: BoxDecoration(
            color: theme.colorScheme.surfaceContainerHighest,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: isLight ? AppColors.lightBorder : AppColors.border,
            ),
          ),
          child: Column(
            children: [
              Icon(icon, size: 22, color: accent),
              const SizedBox(height: 7),
              Text(
                label,
                style: theme.textTheme.bodySmall?.copyWith(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: theme.colorScheme.onSurface,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SessionCard extends StatelessWidget {
  const _SessionCard({
    required this.metal,
    required this.series,
    required this.price,
    required this.currency,
    required this.unit,
    required this.ratio,
  });

  final Metal metal;
  final HistorySeries? series;
  final double? price;
  final String currency;
  final PriceUnit unit;
  final double? ratio;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final goldColor = AppColors.accentGold(theme.brightness);
    final high = series?.high;
    final low = series?.low;
    final open = series?.firstClose;
    final last = series?.lastClose ?? price;

    String fmt(double? value) => value == null
        ? '—'
        : PriceFormatter.money(unit.convertFromOunce(value), currency);

    final position = (high != null && low != null && last != null && high > low)
        ? ((last - low) / (high - low)).clamp(0.0, 1.0)
        : 0.5;

    return AurumCard(
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: _Metric(label: 'Session open', value: fmt(open)),
              ),
              Expanded(
                child: _Metric(
                  label: 'Session high',
                  value: fmt(high),
                  align: CrossAxisAlignment.center,
                ),
              ),
              Expanded(
                child: _Metric(
                  label: 'Session low',
                  value: fmt(low),
                  align: CrossAxisAlignment.end,
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          Column(
            children: [
              Stack(
                children: [
                  Container(
                    height: 6,
                    decoration: BoxDecoration(
                      color: theme.colorScheme.onSurface.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                  FractionallySizedBox(
                    widthFactor: position,
                    child: Container(
                      height: 6,
                      decoration: BoxDecoration(
                        color:
                            metal == Metal.gold ? AppColors.gold : AppColors.silver,
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 7),
              Row(
                children: [
                  Text('Low', style: theme.textTheme.bodySmall),
                  const Spacer(),
                  Text('Session range', style: theme.textTheme.bodySmall),
                  const Spacer(),
                  Text('High', style: theme.textTheme.bodySmall),
                ],
              ),
            ],
          ),
          if (ratio != null && ratio! > 0) ...[
            const SizedBox(height: 16),
            const Divider(),
            const SizedBox(height: 14),
            Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: AppColors.gold.withValues(alpha: 0.14),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.balance_rounded,
                    size: 18,
                    color: goldColor,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Gold / silver ratio',
                        style: theme.textTheme.titleMedium,
                      ),
                      Text(
                        'Ounces of silver per ounce of gold',
                        style: theme.textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                Text(
                  ratio!.toStringAsFixed(2),
                  style: theme.textTheme.titleLarge?.copyWith(
                    color: goldColor,
                    fontFeatures: const [FontFeature.tabularFigures()],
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

class _Metric extends StatelessWidget {
  const _Metric({
    required this.label,
    required this.value,
    this.align = CrossAxisAlignment.start,
  });

  final String label;
  final String value;
  final CrossAxisAlignment align;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: align,
      children: [
        Text(label, style: theme.textTheme.bodySmall),
        const SizedBox(height: 4),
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

class _RetailCard extends StatelessWidget {
  const _RetailCard({
    required this.market,
    required this.metal,
    required this.settings,
  });

  final MarketController market;
  final Metal metal;
  final SettingsController settings;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final goldColor = AppColors.accentGold(theme.brightness);
    final currency = settings.currency;
    final isGold = metal == Metal.gold;
    final karats = isGold ? const [24, 22, 18, 14] : const <int>[];
    final dual = settings.showBothGramAndCarat;
    final premium = settings.country.premiumFor(isGold);

    double? retailFor(int karat, PriceUnit unit) {
      final spot = market.price(metal, unit: unit, karat: karat);
      if (spot == null) return null;
      return spot * (1 + premium / 100);
    }

    final rows = isGold
        ? [
            for (final karat in karats)
              (
                '${karat}K',
                dual
                    ? retailFor(karat, PriceUnit.gram)
                    : market.retailPrice(metal, karat: karat),
                dual
                    ? retailFor(karat, PriceUnit.carat)
                    : market.price(metal, karat: karat),
              )
          ]
        : [
            (
              'Silver 999',
              dual
                  ? retailFor(24, PriceUnit.gram)
                  : market.retailPrice(metal),
              dual
                  ? retailFor(24, PriceUnit.carat)
                  : market.price(metal),
            ),
          ];

    return AurumCard(
      accent: AppColors.gold,
      backgroundColor: AppColors.goldCardSurface(theme.brightness),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  dual
                      ? '${metal.label} · ${settings.country.name} (1g & 8g carat)'
                      : '${metal.label} · ${settings.country.name} (${settings.unit.pillLabel})',
                  style: theme.textTheme.titleMedium,
                ),
              ),
              const SizedBox(width: 8),
              StatusBadge.estimate,
            ],
          ),
          const SizedBox(height: 12),
          if (dual)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(
                children: [
                  SizedBox(
                    width: 82,
                    child: Text('Purity', style: theme.textTheme.labelSmall),
                  ),
                  Expanded(
                    child: Text('1 Gram', style: theme.textTheme.labelSmall),
                  ),
                  Text(
                    '1 Carat (8g)',
                    style:
                        theme.textTheme.labelSmall?.copyWith(color: goldColor),
                  ),
                ],
              ),
            ),
          for (final row in rows)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(
                children: [
                  SizedBox(
                    width: 82,
                    child: Text(
                      row.$1,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                        color: goldColor,
                      ),
                    ),
                  ),
                  Expanded(
                    child: Text(
                      row.$2 == null
                          ? '—'
                          : PriceFormatter.money(row.$2!, currency),
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                        color: theme.colorScheme.onSurface,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                  Text(
                    row.$3 == null
                        ? ''
                        : (dual
                            ? PriceFormatter.money(row.$3!, currency)
                            : 'spot ${PriceFormatter.money(row.$3!, currency)}'),
                    style: dual
                        ? theme.textTheme.bodyMedium?.copyWith(
                            fontWeight: FontWeight.w800,
                            color: goldColor,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          )
                        : theme.textTheme.bodySmall,
                  ),
                ],
              ),
            ),
          const SizedBox(height: 10),
          Text(
            'Includes ~${settings.country.premiumFor(isGold).toStringAsFixed(1)}% '
            'local premium/tax estimate. ${settings.country.taxNote}',
            style: theme.textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}

class _PastRatesPreviewCard extends StatelessWidget {
  const _PastRatesPreviewCard({
    required this.rows,
    required this.currency,
    required this.unit,
    required this.onTap,
  });

  final List<PastYearRate> rows;
  final String currency;
  final PriceUnit unit;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isLight = theme.brightness == Brightness.light;
    final goldColor = AppColors.accentGold(theme.brightness);
    final sample = rows.take(4).toList();

    return AurumCard(
      onTap: onTap,
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: sample.isEmpty
          ? const Padding(
              padding: EdgeInsets.symmetric(horizontal: 16, vertical: 16),
              child: Text('Loading past years gold & silver amounts…'),
            )
          : Column(
              children: [
                Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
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
                    ],
                  ),
                ),
                for (final row in sample)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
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
                          child: Text(
                            '${row.year}',
                            style: theme.textTheme.bodyMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                              color: theme.colorScheme.onSurface,
                            ),
                          ),
                        ),
                        Expanded(
                          flex: 3,
                          child: Text(
                            row.goldInUnit(unit) == null
                                ? '—'
                                : PriceFormatter.money(
                                    row.goldInUnit(unit)!,
                                    currency,
                                  ),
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
                            row.silverInUnit(unit) == null
                                ? '—'
                                : PriceFormatter.money(
                                    row.silverInUnit(unit)!,
                                    currency,
                                  ),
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
                      ],
                    ),
                  ),
              ],
            ),
    );
  }
}

class _SmartBuyAdvisorBanner extends StatelessWidget {
  const _SmartBuyAdvisorBanner({
    required this.gold,
    required this.silver,
    required this.onTap,
  });

  final AdvisorInsight? gold;
  final AdvisorInsight? silver;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final goldColor = AppColors.accentGold(theme.brightness);

    String verdictText(AdvisorInsight? insight, String name) {
      if (insight == null) return '$name: Checking…';
      return switch (insight.category) {
        AdvisorCategory.opportunity => '$name: Buy Now',
        AdvisorCategory.wait => '$name: Buy Slowly',
        AdvisorCategory.elevated => '$name: Wait for Dip',
      };
    }

    Color badgeColor(AdvisorCategory? category) => switch (category) {
          AdvisorCategory.opportunity => AppColors.success,
          AdvisorCategory.wait => goldColor,
          AdvisorCategory.elevated => AppColors.danger,
          null => goldColor,
        };

    return AurumCard(
      padding: const EdgeInsets.all(16),
      accent: AppColors.gold,
      backgroundColor: AppColors.goldCardSurface(theme.brightness),
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: AppColors.gold.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: goldColor.withValues(alpha: 0.4)),
                ),
                child: Icon(
                  Icons.psychology_alt_outlined,
                  size: 22,
                  color: goldColor,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Smart Buy Advisor',
                      style: theme.textTheme.titleMedium,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'See when is the best time to buy gold or silver with comparison table',
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.arrow_forward_ios_rounded,
                size: 14,
                color: goldColor,
              ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _TimingChip(
                text: verdictText(gold, 'Gold'),
                color: badgeColor(gold?.category),
              ),
              _TimingChip(
                text: verdictText(silver, 'Silver'),
                color: badgeColor(silver?.category),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _TimingChip extends StatelessWidget {
  const _TimingChip({required this.text, required this.color});

  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w800,
          color: color,
        ),
      ),
    );
  }
}

class _InsightTile extends StatelessWidget {
  const _InsightTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.accent,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final Color accent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AurumCard(
      padding: const EdgeInsets.all(16),
      onTap: onTap,
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: accent.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: accent.withValues(alpha: 0.28)),
            ),
            child: Icon(icon, size: 21, color: accent),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: theme.textTheme.titleMedium),
                const SizedBox(height: 2),
                Text(subtitle, style: theme.textTheme.bodySmall),
              ],
            ),
          ),
          Icon(
            Icons.arrow_forward_ios_rounded,
            size: 14,
            color: theme.colorScheme.onSurface.withValues(alpha: 0.4),
          ),
        ],
      ),
    );
  }
}

class _WarningsCard extends StatelessWidget {
  const _WarningsCard({required this.warnings});

  final List<String> warnings;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final goldColor = AppColors.accentGold(theme.brightness);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.gold.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: goldColor.withValues(alpha: 0.28)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.warning_amber_rounded, size: 16, color: goldColor),
              const SizedBox(width: 6),
              Text(
                'Feed notice',
                style: theme.textTheme.bodySmall?.copyWith(
                  fontWeight: FontWeight.w800,
                  color: goldColor,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          for (final warning in warnings.take(3))
            Padding(
              padding: const EdgeInsets.only(bottom: 3),
              child: Text('• $warning', style: theme.textTheme.bodySmall),
            ),
        ],
      ),
    );
  }
}

class _ErrorBanner extends StatelessWidget {
  const _ErrorBanner({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.danger.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.danger.withValues(alpha: 0.3)),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.cloud_off_rounded,
            size: 18,
            color: AppColors.danger,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(message, style: Theme.of(context).textTheme.bodySmall),
          ),
          TextButton(
            onPressed: onRetry,
            style: TextButton.styleFrom(
              minimumSize: const Size(0, 32),
              padding: const EdgeInsets.symmetric(horizontal: 10),
            ),
            child: const Text('Retry'),
          ),
        ],
      ),
    );
  }
}
