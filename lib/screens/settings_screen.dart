import 'package:material_ui/material_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/app_settings.dart';
import '../models/metal.dart';
import '../services/cache_service.dart';
import '../state/alerts_controller.dart';
import '../state/history_controller.dart';
import '../state/market_controller.dart';
import '../state/prediction_controller.dart';
import '../state/settings_controller.dart';
import '../utils/app_colors.dart';
import '../utils/constants.dart';
import '../utils/price_formatter.dart';
import '../widgets/aurum_card.dart';
import '../widgets/section_header.dart';
import '../widgets/status_badge.dart';
import 'alerts_screen.dart';
import 'country_screen.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  String _version = '';

  @override
  void initState() {
    super.initState();
    PackageInfo.fromPlatform().then((info) {
      if (mounted) {
        setState(() => _version = '${info.version} (${info.buildNumber})');
      }
    }).catchError((_) {});
  }

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsController>();
    final market = context.watch<MarketController>();
    final alerts = context.watch<AlertsController>();
    final theme = Theme.of(context);
    final cache = context.read<CacheService>();
    final goldColor = AppColors.accentGold(theme.brightness);

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: AurumPageFrame(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 24, 20, 112),
            children: [
              Text(
                'PREFERENCES',
                style: theme.textTheme.labelSmall?.copyWith(
                  letterSpacing: 2.2,
                  color: goldColor,
                ),
              ),
              const SizedBox(height: 5),
              Text('Settings', style: theme.textTheme.displaySmall),
              const SizedBox(height: 24),

              // ------------------------------------------------------- theme
              const SectionHeader(title: 'Appearance'),
              AurumCard(
                padding: const EdgeInsets.all(12),
                child: Column(
                  children: [
                    for (final choice in AppThemeChoice.values) ...[
                      _ThemeTile(
                        choice: choice,
                        selected: settings.theme == choice,
                        onTap: () => settings.setTheme(choice),
                      ),
                      if (choice != AppThemeChoice.values.last)
                        const SizedBox(height: 8),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 24),

              // ------------------------------------------------------ market
              const SectionHeader(
                title: 'Market',
                subtitle: 'Country, currency, unit and refresh rate',
              ),
              AurumCard(
                padding:
                    const EdgeInsets.symmetric(horizontal: 15, vertical: 4),
                child: Column(
                  children: [
                    _SettingTile(
                      icon: Icons.public_rounded,
                      title: 'Market country',
                      value:
                          '${settings.country.flag} ${settings.country.name}',
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => const CountryScreen(),
                        ),
                      ),
                    ),
                    const Divider(),
                    _SettingTile(
                      icon: Icons.currency_exchange_rounded,
                      title: 'Display currency',
                      value:
                          '${settings.currency} · ${PriceFormatter.symbolFor(settings.currency).trim()}',
                      onTap: () => _pickCurrency(context, settings),
                    ),
                    const Divider(),
                    _SettingTile(
                      icon: Icons.diamond_outlined,
                      title: 'Default metal',
                      value: settings.metal.label,
                      onTap: () => _pickMetal(context, settings),
                    ),
                    const Divider(),
                    _SettingTile(
                      icon: Icons.straighten_rounded,
                      title: 'Price unit',
                      value: settings.unit.label,
                      onTap: () => _pickUnit(context, settings),
                    ),
                    const Divider(),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      value: settings.showBothGramAndCarat,
                      onChanged: settings.setShowBothGramAndCarat,
                      title: Text(
                        'Show gram & carat (8g) together',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                          color: theme.colorScheme.onSurface,
                        ),
                      ),
                      subtitle: Text(
                        'Displays both 1g and 1 carat (8g) rates side by side.',
                        style: theme.textTheme.bodySmall,
                      ),
                    ),
                    const Divider(),
                    _SettingTile(
                      icon: Icons.sync_rounded,
                      title: 'Auto refresh',
                      value: settings.settings.refreshLabel,
                      onTap: () => _pickRefresh(context, settings),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),

              // -------------------------------------------------- estimates
              const SectionHeader(
                title: 'Estimates',
                subtitle: 'Spot prices are always displayed separately',
              ),
              AurumCard(
                padding:
                    const EdgeInsets.symmetric(horizontal: 15, vertical: 6),
                child: SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  value: settings.settings.showRetailEstimate,
                  onChanged: settings.setShowRetailEstimate,
                  title: Text(
                    'Show retail estimates',
                    style: theme.textTheme.titleMedium,
                  ),
                  subtitle: Text(
                    'Adds approximate local tax and dealer premium.',
                    style: theme.textTheme.bodySmall,
                  ),
                ),
              ),
              const SizedBox(height: 24),

              // ----------------------------------------------------- alerts
              const SectionHeader(title: 'Alerts'),
              AurumCard(
                padding:
                    const EdgeInsets.symmetric(horizontal: 15, vertical: 6),
                child: Column(
                  children: [
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      value: settings.settings.notificationsEnabled,
                      onChanged: (value) async {
                        await settings.setNotificationsEnabled(value);
                        if (value) {
                          await alerts.ensurePermission();
                        }
                      },
                      title: Text(
                        'Price notifications',
                        style: theme.textTheme.titleMedium,
                      ),
                      subtitle: Text(
                        AppConstants.alertsNote,
                        style: theme.textTheme.bodySmall,
                      ),
                    ),
                    const Divider(),
                    _SettingTile(
                      icon: Icons.notifications_active_outlined,
                      title: 'Manage alerts',
                      value: '${alerts.activeCount} active',
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute(builder: (_) => const AlertsScreen()),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),

              // ------------------------------------------------------- data
              const SectionHeader(title: 'Data & cache'),
              AurumCard(
                padding:
                    const EdgeInsets.symmetric(horizontal: 15, vertical: 4),
                child: Column(
                  children: [
                    _SettingTile(
                      icon: Icons.schedule_rounded,
                      title: 'Last price update',
                      value: market.quoteUpdatedAt == null
                          ? 'Not yet'
                          : PriceFormatter.timeAgo(market.quoteUpdatedAt),
                      trailing: StatusBadge(
                        label: market.isStale ? 'Cached' : 'Live',
                        tone: market.isStale ? BadgeTone.cached : BadgeTone.live,
                      ),
                    ),
                    const Divider(),
                    _SettingTile(
                      icon: Icons.cleaning_services_outlined,
                      title: 'Clear price cache',
                      value: 'Keeps alerts and settings',
                      onTap: () async {
                        await cache.clearAll();
                        if (!context.mounted) return;
                        context.read<HistoryController>().clear();
                        context.read<PredictionController>().invalidate();
                        await market.refresh();
                        if (!context.mounted) return;
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Price cache cleared')),
                        );
                      },
                    ),
                    const Divider(),
                    _SettingTile(
                      icon: Icons.restart_alt_rounded,
                      title: 'Reset preferences',
                      value: 'Default theme, India, INR, gram',
                      onTap: () => _confirmReset(context, settings),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),

              // ------------------------------------------------------ about
              const SectionHeader(title: 'About AurumX'),
              AurumCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          AppConstants.appName,
                          style: theme.textTheme.titleLarge?.copyWith(
                            fontFamily: 'Cinzel',
                            letterSpacing: 2,
                            color: goldColor,
                          ),
                        ),
                        const Spacer(),
                        Text(
                          _version.isEmpty ? 'v1.0.0' : 'v$_version',
                          style: theme.textTheme.bodySmall,
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      AppConstants.tagline,
                      style: theme.textTheme.labelSmall,
                    ),
                    const SizedBox(height: 14),
                    const Divider(),
                    const SizedBox(height: 10),
                    const _AboutRow(
                      label: 'Live spot feed',
                      value: 'gold-api.com',
                      url: 'https://gold-api.com',
                    ),
                    const _AboutRow(
                      label: 'Charts & ratio feed',
                      value: 'xaus.com',
                      url: 'https://xaus.com',
                    ),
                    const _AboutRow(
                      label: 'Global FX rates',
                      value: 'open.er-api.com',
                      url: 'https://www.exchangerate-api.com',
                    ),
                    const _AboutRow(
                      label: 'Historical FX',
                      value: 'frankfurter.dev',
                      url: 'https://frankfurter.dev',
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              const DisclaimerBox(
                text: AppConstants.disclaimer,
                icon: Icons.info_outline_rounded,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _pickCurrency(
    BuildContext context,
    SettingsController settings,
  ) async {
    final code = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (context) => _OptionSheet(
        title: 'Display currency',
        options: [
          for (final currency in AppConstants.supportedCurrencies)
            (
              currency,
              '$currency · ${AppConstants.currencyNames[currency] ?? currency}',
              currency == settings.currency,
            ),
        ],
      ),
    );
    if (code != null) await settings.setCurrency(code);
  }

  Future<void> _pickMetal(
    BuildContext context,
    SettingsController settings,
  ) async {
    final name = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (context) => _OptionSheet(
        title: 'Default metal',
        options: [
          for (final metal in Metal.values)
            (metal.name, metal.label, metal == settings.metal),
        ],
      ),
    );
    if (name != null) await settings.setMetal(Metal.fromName(name));
  }

  Future<void> _pickUnit(
    BuildContext context,
    SettingsController settings,
  ) async {
    final name = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (context) => _OptionSheet(
        title: 'Price unit (1 carat = 8g)',
        options: [
          for (final unit in PriceUnit.values)
            (
              unit.name,
              unit == PriceUnit.troyOunce
                  ? 'Troy Ounce (31.10g)'
                  : unit.label,
              unit == settings.unit,
            ),
        ],
      ),
    );
    if (name != null) {
      final selected = PriceUnit.values.firstWhere(
        (unit) => unit.name == name,
        orElse: () => PriceUnit.gram,
      );
      await settings.setUnit(selected);
    }
  }

  Future<void> _pickRefresh(
    BuildContext context,
    SettingsController settings,
  ) async {
    final selected = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (context) => _OptionSheet(
        title: 'Auto refresh',
        options: [
          for (final seconds in AppConstants.refreshChoices)
            (
              '$seconds',
              seconds == 0
                  ? 'Off (manual only)'
                  : (seconds < 60
                      ? '$seconds seconds'
                      : '${seconds ~/ 60} minutes'),
              seconds == settings.settings.refreshSeconds,
            ),
        ],
      ),
    );
    final seconds = int.tryParse(selected ?? '');
    if (seconds != null) await settings.setRefreshSeconds(seconds);
  }

  Future<void> _confirmReset(
    BuildContext context,
    SettingsController settings,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Reset preferences?'),
        content: const Text(
          'This restores the default theme, India/INR and gram pricing. '
          'Your alerts are kept.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Reset'),
          ),
        ],
      ),
    );
    if (confirmed == true) await settings.reset();
  }
}

class _ThemeTile extends StatelessWidget {
  const _ThemeTile({
    required this.choice,
    required this.selected,
    required this.onTap,
  });

  final AppThemeChoice choice;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isLight = theme.brightness == Brightness.light;
    final goldColor = AppColors.accentGold(theme.brightness);
    final swatches = switch (choice) {
      AppThemeChoice.aurumDark => [
          AppColors.background,
          AppColors.card,
          AppColors.gold,
        ],
      AppThemeChoice.midnight => [
          AppColors.midnight,
          AppColors.midnightCard,
          AppColors.brightGold,
        ],
      AppThemeChoice.light => [
          AppColors.lightBackground,
          Colors.white,
          AppColors.darkGold,
        ],
    };

    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: selected
              ? AppColors.goldCardSurface(theme.brightness)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: selected
                ? goldColor.withValues(alpha: 0.7)
                : (isLight ? AppColors.lightBorder : AppColors.border),
            width: selected ? 1.3 : 1,
          ),
        ),
        child: Row(
          children: [
            Row(
              children: [
                for (var i = 0; i < swatches.length; i++)
                  Container(
                    width: 18,
                    height: 26,
                    margin:
                        EdgeInsets.only(right: i == swatches.length - 1 ? 0 : 3),
                    decoration: BoxDecoration(
                      color: swatches[i],
                      borderRadius: BorderRadius.circular(5),
                      border: Border.all(
                        color: theme.colorScheme.onSurface.withValues(alpha: 0.16),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(choice.label, style: theme.textTheme.titleMedium),
                  Text(choice.description, style: theme.textTheme.bodySmall),
                ],
              ),
            ),
            if (selected)
              Icon(Icons.check_circle_rounded, size: 20, color: goldColor),
          ],
        ),
      ),
    );
  }
}

class _SettingTile extends StatelessWidget {
  const _SettingTile({
    required this.icon,
    required this.title,
    required this.value,
    this.onTap,
    this.trailing,
  });

  final IconData icon;
  final String title;
  final String value;
  final VoidCallback? onTap;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 13, horizontal: 2),
        child: Row(
          children: [
            Icon(
              icon,
              size: 19,
              color: theme.colorScheme.onSurface.withValues(alpha: 0.65),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                title,
                style: theme.textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                  color: theme.colorScheme.onSurface,
                ),
              ),
            ),
            if (trailing != null)
              trailing!
            else
              Flexible(
                child: Text(
                  value,
                  textAlign: TextAlign.right,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall?.copyWith(fontSize: 12.5),
                ),
              ),
            if (onTap != null)
              Padding(
                padding: const EdgeInsets.only(left: 6),
                child: Icon(
                  Icons.chevron_right_rounded,
                  size: 18,
                  color: theme.colorScheme.onSurface.withValues(alpha: 0.35),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _AboutRow extends StatelessWidget {
  const _AboutRow({
    required this.label,
    required this.value,
    this.url,
  });

  final String label;
  final String value;
  final String? url;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final goldColor = AppColors.accentGold(theme.brightness);
    return InkWell(
      onTap: url == null
          ? null
          : () async {
              final uri = Uri.parse(url!);
              await launchUrl(uri, mode: LaunchMode.externalApplication);
            },
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          children: [
            Text(label, style: theme.textTheme.bodySmall),
            const Spacer(),
            Text(
              value,
              style: theme.textTheme.bodySmall?.copyWith(
                fontWeight: FontWeight.w700,
                color: url == null ? null : goldColor,
              ),
            ),
            if (url != null)
              Padding(
                padding: const EdgeInsets.only(left: 4),
                child: Icon(
                  Icons.open_in_new_rounded,
                  size: 12,
                  color: goldColor,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _OptionSheet extends StatelessWidget {
  const _OptionSheet({required this.title, required this.options});

  final String title;
  final List<(String, String, bool)> options;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isLight = theme.brightness == Brightness.light;
    final goldColor = AppColors.accentGold(theme.brightness);
    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.75,
      ),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
        border: Border.all(
          color: isLight ? AppColors.lightBorder : AppColors.border,
        ),
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 12),
            Container(
              width: 38,
              height: 4,
              decoration: BoxDecoration(
                color: theme.colorScheme.onSurface.withValues(alpha: 0.16),
                borderRadius: BorderRadius.circular(4),
              ),
            ),
            const SizedBox(height: 16),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Row(
                children: [Text(title, style: theme.textTheme.titleLarge)],
              ),
            ),
            const SizedBox(height: 8),
            Flexible(
              child: ListView(
                shrinkWrap: true,
                children: [
                  for (final option in options)
                    ListTile(
                      onTap: () => Navigator.of(context).pop(option.$1),
                      title: Text(
                        option.$2,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: theme.colorScheme.onSurface,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      trailing: option.$3
                          ? Icon(Icons.check_rounded, size: 20, color: goldColor)
                          : null,
                    ),
                ],
              ),
            ),
            const SizedBox(height: 10),
          ],
        ),
      ),
    );
  }
}
