import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../data/countries.dart';
import '../models/app_settings.dart';
import '../models/country.dart';
import '../models/metal.dart';
import '../state/market_controller.dart';
import '../state/settings_controller.dart';
import '../utils/app_colors.dart';
import '../utils/price_formatter.dart';
import '../widgets/aurum_card.dart';
import '../widgets/section_header.dart';
import '../widgets/status_badge.dart';

class MarketsScreen extends StatefulWidget {
  const MarketsScreen({super.key});

  @override
  State<MarketsScreen> createState() => _MarketsScreenState();
}

class _MarketsScreenState extends State<MarketsScreen> {
  final TextEditingController _searchController = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsController>();
    final market = context.watch<MarketController>();
    final theme = Theme.of(context);
    final goldColor = AppColors.accentGold(theme.brightness);
    final filtered = searchCountries(_query);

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
                            'GLOBAL MARKETS',
                            style: theme.textTheme.labelSmall?.copyWith(
                              letterSpacing: 2.2,
                              color: goldColor,
                            ),
                          ),
                          const SizedBox(height: 5),
                          Text(
                            'Local prices',
                            style: theme.textTheme.displaySmall,
                          ),
                        ],
                      ),
                    ),
                  StatusBadge.live(market.lastUpdated),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  const Spacer(),
                  UnitSelectorPill(
                    unit: settings.unit,
                    onSelected: settings.setUnit,
                  ),
                ],
              ),
              const SizedBox(height: 14),
              _GoldSilverStrip(market: market, settings: settings),
                const SizedBox(height: 24),
                SectionHeader(
                  title: '${kCountries.length} global markets',
                  subtitle: _query.isEmpty
                      ? 'Search or tap any country for purity pricing'
                      : '${filtered.length} matching markets',
                ),
                TextField(
                  controller: _searchController,
                  onChanged: (value) => setState(() => _query = value),
                  textInputAction: TextInputAction.search,
                  decoration: InputDecoration(
                    hintText: 'Search country, code, or currency…',
                    prefixIcon: Icon(
                      Icons.search_rounded,
                      size: 20,
                      color: goldColor,
                    ),
                    suffixIcon: _query.isNotEmpty
                        ? IconButton(
                            onPressed: () {
                              _searchController.clear();
                              setState(() => _query = '');
                            },
                            icon: const Icon(Icons.close_rounded, size: 18),
                            tooltip: 'Clear search',
                          )
                        : null,
                  ),
                ),
                const SizedBox(height: 14),
                if (filtered.isEmpty)
                  AurumCard(
                    child: Center(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 24),
                        child: Text(
                          'No market matches "$_query".',
                          style: theme.textTheme.bodyMedium,
                        ),
                      ),
                    ),
                  )
                else
                  for (final country in filtered) ...[
                    _MarketRow(
                      country: country,
                      market: market,
                      settings: settings,
                      selected: settings.settings.countryCode == country.code,
                    ),
                    const SizedBox(height: 10),
                  ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _GoldSilverStrip extends StatelessWidget {
  const _GoldSilverStrip({required this.market, required this.settings});

  final MarketController market;
  final SettingsController settings;

  @override
  Widget build(BuildContext context) {
    final currency = settings.currency;
    final gold = market.price(Metal.gold);
    final goldCarat = market.price(Metal.gold, unit: PriceUnit.carat);
    final silver = market.price(Metal.silver);
    final silverCarat = market.price(Metal.silver, unit: PriceUnit.carat);
    final theme = Theme.of(context);
    final goldColor = AppColors.accentGold(theme.brightness);

    return Row(
      children: [
        Expanded(
          child: AurumCard(
            padding: const EdgeInsets.all(15),
            accent: AppColors.gold,
            backgroundColor: AppColors.goldCardSurface(theme.brightness),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: goldColor,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      'GOLD 24K',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: goldColor,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  gold == null
                      ? '—'
                      : PriceFormatter.money(gold, currency),
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontSize: 20,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  settings.unit.pillLabel,
                  style: theme.textTheme.bodySmall,
                ),
                if (settings.showBothGramAndCarat && goldCarat != null) ...[
                  const SizedBox(height: 4),
                  Text(
                    '1ct (8g): ${PriceFormatter.money(goldCarat, currency)}',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: goldColor,
                      fontWeight: FontWeight.w700,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: AurumCard(
            padding: const EdgeInsets.all(15),
            accent: AppColors.silver,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const ContainerDot(color: AppColors.silver),
                    const SizedBox(width: 6),
                    Text('SILVER 999', style: theme.textTheme.labelSmall),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  silver == null
                      ? '—'
                      : PriceFormatter.money(silver, currency),
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontSize: 20,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  settings.unit.pillLabel,
                  style: theme.textTheme.bodySmall,
                ),
                if (settings.showBothGramAndCarat && silverCarat != null) ...[
                  const SizedBox(height: 4),
                  Text(
                    '1ct (8g): ${PriceFormatter.money(silverCarat, currency)}',
                    style: theme.textTheme.bodySmall?.copyWith(
                      fontWeight: FontWeight.w700,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class ContainerDot extends StatelessWidget {
  const ContainerDot({super.key, required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 8,
      height: 8,
      decoration: BoxDecoration(color: color, shape: BoxShape.circle),
    );
  }
}

class _MarketRow extends StatelessWidget {
  const _MarketRow({
    required this.country,
    required this.market,
    required this.settings,
    required this.selected,
  });

  final Country country;
  final MarketController market;
  final SettingsController settings;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isLight = theme.brightness == Brightness.light;
    final goldColor = AppColors.accentGold(theme.brightness);
    final snapshot = market.snapshot;
    final rate = snapshot?.fx.rateFor(country.currency);
    final unit = settings.unit;

    double? localPrice(Metal metal) {
      if (snapshot == null || rate == null) return null;
      final perOunce = snapshot.quoteFor(metal).usdPerOunce * rate;
      return unit.convertFromOunce(perOunce);
    }

    final gold = localPrice(Metal.gold);
    final goldCarat = snapshot == null || rate == null
        ? null
        : PriceUnit.carat.convertFromOunce(snapshot.gold.usdPerOunce * rate);
    final silver = localPrice(Metal.silver);

    return AurumCard(
      padding: const EdgeInsets.fromLTRB(15, 13, 14, 13),
      accent: selected ? AppColors.gold : null,
      backgroundColor: selected ? AppColors.goldCardSurface(theme.brightness) : null,
      onTap: () => _showCountrySheet(context, country, market),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: theme.colorScheme.onSurface.withValues(alpha: 0.04),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: isLight ? AppColors.lightBorder : AppColors.border,
              ),
            ),
            child: Text(country.flag, style: const TextStyle(fontSize: 22)),
          ),
          const SizedBox(width: 13),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        country.name,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleMedium,
                      ),
                    ),
                    if (selected) ...[
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.gold,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: const Text(
                          'ACTIVE',
                          style: TextStyle(
                            fontSize: 9,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 0.6,
                            color: AppColors.background,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 3),
                Text(
                  '${country.currency} · ${country.code}',
                  style: theme.textTheme.bodySmall,
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                gold == null
                    ? '—'
                    : PriceFormatter.money(gold, country.currency),
                style: theme.textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                  color: theme.colorScheme.onSurface,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              const SizedBox(height: 2),
              Text(
                settings.showBothGramAndCarat && goldCarat != null
                    ? '1ct (8g) ${PriceFormatter.money(goldCarat, country.currency)}'
                    : (silver == null
                        ? 'Au · Ag'
                        : 'Ag ${PriceFormatter.money(silver, country.currency)}'),
                style: theme.textTheme.bodySmall?.copyWith(
                  color: goldColor,
                  fontWeight: FontWeight.w600,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
          const SizedBox(width: 6),
          Icon(
            Icons.chevron_right_rounded,
            size: 18,
            color: theme.colorScheme.onSurface.withValues(alpha: 0.35),
          ),
        ],
      ),
    );
  }
}

void _showCountrySheet(
  BuildContext context,
  Country country,
  MarketController market,
) {
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => ChangeNotifierProvider.value(
      value: market,
      child: _CountrySheet(country: country),
    ),
  );
}

class _CountrySheet extends StatelessWidget {
  const _CountrySheet({required this.country});

  final Country country;

  @override
  Widget build(BuildContext context) {
    final market = context.watch<MarketController>();
    final settings = context.watch<SettingsController>();
    final theme = Theme.of(context);
    final isLight = theme.brightness == Brightness.light;
    final goldColor = AppColors.accentGold(theme.brightness);
    final currency = country.currency;
    final unit = settings.unit;

    double? spot(int karat) {
      final snapshot = market.snapshot;
      final rate = snapshot?.fx.rateFor(currency);
      if (snapshot == null || rate == null) return null;
      final perUnit = unit.convertFromOunce(snapshot.gold.usdPerOunce * rate);
      return perUnit * karat / 24;
    }

    double? retail(int karat) {
      final value = spot(karat);
      if (value == null) return null;
      return value * (1 + country.goldRetailPremiumPct / 100);
    }

    final silverSpot = () {
      final snapshot = market.snapshot;
      final rate = snapshot?.fx.rateFor(currency);
      if (snapshot == null || rate == null) return null;
      return unit.convertFromOunce(snapshot.silver.usdPerOunce * rate);
    }();

    return Container(
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
        border: Border.all(
          color: isLight ? AppColors.lightBorder : AppColors.border,
        ),
      ),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 26),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 38,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 18),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.onSurface.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
              Row(
                children: [
                  Text(country.flag, style: const TextStyle(fontSize: 28)),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(country.name, style: theme.textTheme.headlineSmall),
                        Text(
                          'Prices in ${PriceFormatter.symbolFor(currency).trim()} $currency · ${unit.pillLabel}',
                          style: theme.textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              Text(
                'GOLD BY PURITY',
                style: theme.textTheme.labelSmall?.copyWith(color: goldColor),
              ),
              const SizedBox(height: 10),
              AurumCard(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 9,
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            flex: 2,
                            child: Text('Purity', style: theme.textTheme.labelSmall),
                          ),
                          Expanded(
                            flex: 3,
                            child: Text(
                              'Spot',
                              textAlign: TextAlign.right,
                              style: theme.textTheme.labelSmall,
                            ),
                          ),
                          Expanded(
                            flex: 3,
                            child: Text(
                              'Est. Retail',
                              textAlign: TextAlign.right,
                              style: theme.textTheme.labelSmall,
                            ),
                          ),
                        ],
                      ),
                    ),
                    for (final karat in const [24, 22, 18, 14])
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 11,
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
                                '${karat}K',
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  fontWeight: FontWeight.w800,
                                  color: karat == 24
                                      ? goldColor
                                      : theme.colorScheme.onSurface,
                                ),
                              ),
                            ),
                            Expanded(
                              flex: 3,
                              child: Text(
                                spot(karat) == null
                                    ? '—'
                                    : PriceFormatter.money(
                                        spot(karat)!,
                                        currency,
                                      ),
                                textAlign: TextAlign.right,
                                style: theme.textTheme.bodySmall?.copyWith(
                                  fontWeight: FontWeight.w600,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                            ),
                            Expanded(
                              flex: 3,
                              child: Text(
                                retail(karat) == null
                                    ? '—'
                                    : PriceFormatter.money(
                                        retail(karat)!,
                                        currency,
                                      ),
                                textAlign: TextAlign.right,
                                style: theme.textTheme.bodySmall?.copyWith(
                                  fontWeight: FontWeight.w800,
                                  color: goldColor,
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
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: _SheetStat(
                      label: 'Silver 999 spot',
                      value: silverSpot == null
                          ? '—'
                          : PriceFormatter.money(silverSpot, currency),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _SheetStat(
                      label: 'Silver est. retail',
                      value: silverSpot == null
                          ? '—'
                          : PriceFormatter.money(
                              silverSpot *
                                  (1 + country.silverRetailPremiumPct / 100),
                              currency,
                            ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              DisclaimerBox(
                text: 'Approx. premium: ${country.goldRetailPremiumPct.toStringAsFixed(0)}% gold / '
                    '${country.silverRetailPremiumPct.toStringAsFixed(0)}% silver. ${country.taxNote}',
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: () {
                    settings.setCountry(country.code);
                    Navigator.of(context).pop();
                  },
                  child: Text(
                    settings.settings.countryCode == country.code
                        ? '${country.name} is your active market'
                        : 'Set ${country.name} as active market',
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

class _SheetStat extends StatelessWidget {
  const _SheetStat({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isLight = theme.brightness == Brightness.light;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest,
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
            style: theme.textTheme.bodyMedium?.copyWith(
              fontWeight: FontWeight.w800,
              color: theme.colorScheme.onSurface,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}
