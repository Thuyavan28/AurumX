import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../data/countries.dart';
import '../models/country.dart';
import '../state/settings_controller.dart';
import '../utils/app_colors.dart';
import '../utils/price_formatter.dart';
import '../widgets/aurum_card.dart';

class CountryScreen extends StatefulWidget {
  const CountryScreen({super.key});

  @override
  State<CountryScreen> createState() => _CountryScreenState();
}

class _CountryScreenState extends State<CountryScreen> {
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
    final theme = Theme.of(context);
    final isLight = theme.brightness == Brightness.light;
    final goldColor = AppColors.accentGold(theme.brightness);
    final filtered = searchCountries(_query);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Choose your market'),
        actions: [
          Center(
            child: Padding(
              padding: const EdgeInsets.only(right: 18),
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: isLight
                      ? AppColors.goldSoft
                      : AppColors.gold.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: goldColor.withValues(alpha: 0.35)),
                ),
                child: Text(
                  '${filtered.length} markets',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    color: goldColor,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
      body: AurumPageFrame(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 12),
              child: TextField(
                controller: _searchController,
                onChanged: (value) => setState(() => _query = value),
                textInputAction: TextInputAction.search,
                decoration: InputDecoration(
                  hintText: 'Search ${kCountries.length}+ countries or currency (e.g. India, USD, EUR)…',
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
            ),
            Expanded(
              child: filtered.isEmpty
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(32),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.travel_explore_rounded,
                              size: 38,
                              color: goldColor,
                            ),
                            const SizedBox(height: 12),
                            Text(
                              'No matching country found',
                              style: theme.textTheme.titleMedium,
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'Try searching by country name, ISO code, or currency.',
                              textAlign: TextAlign.center,
                              style: theme.textTheme.bodySmall,
                            ),
                          ],
                        ),
                      ),
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.fromLTRB(20, 4, 20, 32),
                      itemCount: filtered.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 10),
                      itemBuilder: (context, index) {
                        final country = filtered[index];
                        return _CountryTile(
                          country: country,
                          selected:
                              settings.settings.countryCode == country.code,
                          onTap: () {
                            settings.setCountry(country.code);
                            Navigator.of(context).maybePop();
                          },
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CountryTile extends StatelessWidget {
  const _CountryTile({
    required this.country,
    required this.selected,
    required this.onTap,
  });

  final Country country;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AurumCard(
      padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 13),
      accent: selected ? AppColors.gold : null,
      backgroundColor:
          selected ? AppColors.goldCardSurface(theme.brightness) : null,
      onTap: onTap,
      child: Row(
        children: [
          Text(country.flag, style: const TextStyle(fontSize: 25)),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(country.name, style: theme.textTheme.titleMedium),
                const SizedBox(height: 2),
                Text(
                  '${country.currency} (${country.code}) · ${PriceFormatter.symbolFor(country.currency).trim()}'
                  ' · est. premium ${country.goldRetailPremiumPct.toStringAsFixed(0)}%',
                  style: theme.textTheme.bodySmall,
                ),
              ],
            ),
          ),
          AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            width: 24,
            height: 24,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: selected ? AppColors.gold : Colors.transparent,
              border: Border.all(
                color: selected
                    ? AppColors.gold
                    : theme.colorScheme.onSurface.withValues(alpha: 0.24),
                width: selected ? 1.5 : 1.1,
              ),
            ),
            child: selected
                ? const Icon(
                    Icons.check_rounded,
                    size: 14,
                    color: AppColors.background,
                  )
                : null,
          ),
        ],
      ),
    );
  }
}
