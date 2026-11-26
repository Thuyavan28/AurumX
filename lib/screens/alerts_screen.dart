import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../models/metal.dart';
import '../models/price_alert.dart';
import '../state/alerts_controller.dart';
import '../state/market_controller.dart';
import '../state/settings_controller.dart';
import '../utils/app_colors.dart';
import '../utils/constants.dart';
import '../utils/price_formatter.dart';
import '../widgets/aurum_card.dart';
import '../widgets/section_header.dart';
import '../widgets/status_badge.dart';

class AlertsScreen extends StatelessWidget {
  const AlertsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final alerts = context.watch<AlertsController>();
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Price Alerts'),
        actions: [
          IconButton(
            onPressed: () => _openEditor(context),
            icon: const Icon(Icons.add_rounded),
            tooltip: 'New alert',
          ),
        ],
      ),
      body: alerts.loading
          ? const Center(child: CircularProgressIndicator())
          : AurumPageFrame(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 14, 20, 36),
                children: [
                Container(
                  padding: const EdgeInsets.all(13),
                  decoration: BoxDecoration(
                    color: AppColors.warning.withValues(alpha: 0.06),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: AppColors.warning.withValues(alpha: 0.2),
                    ),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(
                        Icons.notifications_active_outlined,
                        size: 16,
                        color: AppColors.warning,
                      ),
                      const SizedBox(width: 9),
                      Expanded(
                        child: Text(
                          AppConstants.alertsNote,
                          style:
                              theme.textTheme.bodySmall?.copyWith(fontSize: 10.5),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
                if (alerts.alerts.isEmpty)
                  const EmptyState(
                    title: 'No alerts yet',
                    message:
                        'Create an alert and AurumX will check it every time '
                        'market data refreshes. You can delete or pause alerts '
                        'at any time.',
                    icon: Icons.notifications_none_rounded,
                  )
                else ...[
                  SectionHeader(
                    title: 'Your alerts',
                    subtitle:
                        '${alerts.activeCount} active of ${alerts.alerts.length}',
                  ),
                  for (final alert in alerts.alerts) ...[
                    _AlertCard(
                      alert: alert,
                      onToggle: (value) => alerts.toggle(alert, value),
                      onEdit: () => _openEditor(context, alert: alert),
                      onDelete: () => _confirmDelete(context, alert),
                    ),
                    const SizedBox(height: 10),
                  ],
                ],
                if (alerts.events.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  SectionHeader(
                    title: 'Triggered recently',
                    action: alerts.clearHistory,
                    actionLabel: 'Clear',
                  ),
                  AurumCard(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 8,
                    ),
                    child: Column(
                      children: [
                        for (final event in alerts.events.take(8))
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 7),
                            child: Row(
                              children: [
                                Container(
                                  width: 6,
                                  height: 6,
                                  decoration: const BoxDecoration(
                                    color: AppColors.gold,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                                const SizedBox(width: 9),
                                Expanded(
                                  child: Text(
                                    event.message,
                                    style: theme.textTheme.bodySmall
                                        ?.copyWith(fontSize: 10.5),
                                  ),
                                ),
                                Text(
                                  PriceFormatter.timeAgo(event.triggeredAt),
                                  style: theme.textTheme.bodySmall
                                      ?.copyWith(fontSize: 9),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 18),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: () => _openEditor(context),
                    icon: const Icon(Icons.add_alert_outlined, size: 18),
                    label: const Text('Create an alert'),
                  ),
                ),
              ],
            ),
            ),
    );
  }

  Future<void> _openEditor(BuildContext context, {PriceAlert? alert}) async {
    final result = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _AlertEditor(alert: alert),
    );
    if (result == true && context.mounted) {
      await context.read<AlertsController>().ensurePermission();
    }
  }

  Future<void> _confirmDelete(BuildContext context, PriceAlert alert) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete alert?'),
        content: Text(alert.describe()),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Keep'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed == true && context.mounted) {
      await context.read<AlertsController>().remove(alert.id);
    }
  }
}

class _AlertCard extends StatelessWidget {
  const _AlertCard({
    required this.alert,
    required this.onToggle,
    required this.onEdit,
    required this.onDelete,
  });

  final PriceAlert alert;
  final ValueChanged<bool> onToggle;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final accent = alert.metal == Metal.gold ? AppColors.gold : AppColors.silver;
    final inactive = !alert.enabled;

    return Opacity(
      opacity: inactive ? 0.55 : 1,
      child: AurumCard(
        padding: const EdgeInsets.fromLTRB(14, 12, 8, 12),
        accent: inactive ? null : accent,
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: accent.withValues(alpha: 0.10),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                alert.condition.isPercent
                    ? Icons.percent_rounded
                    : (alert.condition == AlertCondition.priceAbove
                        ? Icons.trending_up_rounded
                        : Icons.trending_down_rounded),
                size: 19,
                color: accent,
              ),
            ),
            const SizedBox(width: 11),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    alert.describe(),
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                      fontSize: 12,
                      decoration: inactive ? TextDecoration.lineThrough : null,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    alert.lastTriggeredAt != null
                        ? 'Last triggered ${PriceFormatter.timeAgo(alert.lastTriggeredAt)}'
                        : (alert.lastCheckedAt != null
                            ? 'Checked ${PriceFormatter.timeAgo(alert.lastCheckedAt)}'
                            : 'Waiting for the next refresh'),
                    style: theme.textTheme.bodySmall?.copyWith(fontSize: 9.5),
                  ),
                  if (alert.note.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Text(
                        alert.note,
                        style: theme.textTheme.bodySmall?.copyWith(
                          fontSize: 9.5,
                          fontStyle: FontStyle.italic,
                        ),
                      ),
                    ),
                ],
              ),
            ),
            Switch(
              value: alert.enabled,
              onChanged: onToggle,
            ),
            PopupMenuButton<String>(
              icon: Icon(
                Icons.more_vert_rounded,
                size: 18,
                color: theme.colorScheme.onSurface.withValues(alpha: 0.5),
              ),
              onSelected: (value) {
                if (value == 'edit') onEdit();
                if (value == 'delete') onDelete();
              },
              itemBuilder: (context) => const [
                PopupMenuItem(value: 'edit', child: Text('Edit')),
                PopupMenuItem(value: 'delete', child: Text('Delete')),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _AlertEditor extends StatefulWidget {
  const _AlertEditor({this.alert});

  final PriceAlert? alert;

  @override
  State<_AlertEditor> createState() => _AlertEditorState();
}

class _AlertEditorState extends State<_AlertEditor> {
  late Metal _metal;
  late AlertCondition _condition;
  late TextEditingController _threshold;
  late TextEditingController _note;
  String _currency = 'INR';
  String? _error;

  @override
  void initState() {
    super.initState();
    final settings = context.read<SettingsController>();
    final market = context.read<MarketController>();
    final existing = widget.alert;
    _metal = existing?.metal ?? settings.metal;
    _condition = existing?.condition ?? AlertCondition.priceBelow;
    _currency = existing?.currency ?? settings.currency;
    _note = TextEditingController(text: existing?.note ?? '');

    final current = market.price(
      _metal,
      currency: _currency,
      grams: true,
    );
    final initial = existing?.threshold ??
        (current == null ? 0 : double.parse(current.toStringAsFixed(2)));
    _threshold = TextEditingController(
      text: initial == 0 ? '' : initial.toString(),
    );
  }

  @override
  void dispose() {
    _threshold.dispose();
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final market = context.watch<MarketController>();
    final current = market.price(_metal, currency: _currency, grams: true);
    final isPercent = _condition.isPercent;

    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: Container(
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
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 10, 20, 22),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 38,
                    height: 4,
                    margin: const EdgeInsets.only(bottom: 18),
                    decoration: BoxDecoration(
                      color:
                          theme.colorScheme.onSurface.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ),
                Text(
                  widget.alert == null ? 'New price alert' : 'Edit alert',
                  style: theme.textTheme.headlineSmall,
                ),
                const SizedBox(height: 16),
                Text('METAL', style: theme.textTheme.labelSmall),
                const SizedBox(height: 8),
                PillSelector<Metal>(
                  options: Metal.values,
                  selected: _metal,
                  compact: true,
                  labelBuilder: (metal) => metal.label,
                  onSelected: (metal) => setState(() => _metal = metal),
                ),
                const SizedBox(height: 16),
                Text('CONDITION', style: theme.textTheme.labelSmall),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final condition in AlertCondition.values)
                      GestureDetector(
                        onTap: () =>
                            setState(() => _condition = condition),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: _condition == condition
                                ? AppColors.gold.withValues(alpha: 0.14)
                                : Colors.transparent,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: _condition == condition
                                  ? AppColors.gold.withValues(alpha: 0.6)
                                  : (theme.brightness == Brightness.light
                                      ? AppColors.lightBorder
                                      : AppColors.border),
                            ),
                          ),
                          child: Text(
                            condition.label,
                            style: theme.textTheme.bodySmall?.copyWith(
                              fontSize: 11,
                              fontWeight: _condition == condition
                                  ? FontWeight.w800
                                  : FontWeight.w600,
                              color: _condition == condition
                                  ? AppColors.gold
                                  : theme.colorScheme.onSurface
                                      .withValues(alpha: 0.75),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            isPercent ? 'PERCENTAGE' : 'THRESHOLD',
                            style: theme.textTheme.labelSmall,
                          ),
                          const SizedBox(height: 8),
                          TextField(
                            controller: _threshold,
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            inputFormatters: [
                              FilteringTextInputFormatter.allow(
                                RegExp(r'[0-9.]'),
                              ),
                            ],
                            decoration: InputDecoration(
                              prefixText: isPercent
                                  ? '% '
                                  : '${PriceFormatter.symbolFor(_currency).trim()} ',
                              hintText: isPercent ? '2.5' : '0.00',
                              helperText: isPercent
                                  ? 'Daily move in percent'
                                  : 'Price per gram',
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (!isPercent) ...[
                      const SizedBox(width: 10),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('CURRENCY', style: theme.textTheme.labelSmall),
                          const SizedBox(height: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                            decoration: BoxDecoration(
                              color: theme.colorScheme.surfaceContainerHighest,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: theme.brightness == Brightness.light
                                    ? AppColors.lightBorder
                                    : AppColors.border,
                              ),
                            ),
                            child: DropdownButtonHideUnderline(
                              child: DropdownButton<String>(
                                value: _currency,
                                isDense: true,
                                padding: const EdgeInsets.symmetric(vertical: 14),
                                dropdownColor:
                                    theme.colorScheme.surfaceContainerHighest,
                                items: [
                                  for (final code in {
                                    ...AppConstants.supportedCurrencies,
                                    _currency,
                                  })
                                    DropdownMenuItem(
                                      value: code,
                                      child: Text(
                                        code,
                                        style: theme.textTheme.bodySmall
                                            ?.copyWith(
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                ],
                                onChanged: (value) {
                                  if (value == null) return;
                                  setState(() => _currency = value);
                                },
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
                if (current != null && !isPercent) ...[
                  const SizedBox(height: 8),
                  Text(
                    'Current: ${PriceFormatter.money(current, _currency)} per gram',
                    style: theme.textTheme.bodySmall?.copyWith(fontSize: 10),
                  ),
                ],
                const SizedBox(height: 16),
                Text('NOTE (OPTIONAL)', style: theme.textTheme.labelSmall),
                const SizedBox(height: 8),
                TextField(
                  controller: _note,
                  maxLength: 80,
                  decoration: const InputDecoration(
                    hintText: 'e.g. buy the dip for a wedding gift',
                  ),
                ),
                if (_error != null) ...[
                  Text(
                    _error!,
                    style: const TextStyle(
                      color: AppColors.danger,
                      fontSize: 11,
                    ),
                  ),
                  const SizedBox(height: 8),
                ],
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: _save,
                    child: Text(
                      widget.alert == null ? 'Create alert' : 'Save changes',
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  AppConstants.alertsNote,
                  style: theme.textTheme.bodySmall,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _save() async {
    final value = double.tryParse(_threshold.text.trim());
    if (value == null || value <= 0) {
      setState(() => _error = 'Enter a number greater than zero.');
      return;
    }
    if (_condition.isPercent && value > 50) {
      setState(() => _error = 'Use a daily percentage below 50%.');
      return;
    }

    final controller = context.read<AlertsController>();
    final existing = widget.alert;
    if (existing == null) {
      await controller.add(
        PriceAlert(
          id: DateTime.now().microsecondsSinceEpoch.toString(),
          metal: _metal,
          condition: _condition,
          threshold: value,
          currency: _currency,
          createdAt: DateTime.now(),
          note: _note.text.trim(),
        ),
      );
    } else {
      await controller.updateAlert(
        existing.copyWith(
          metal: _metal,
          condition: _condition,
          threshold: value,
          currency: _currency,
          note: _note.text.trim(),
        ),
      );
    }
    if (mounted) Navigator.of(context).pop(true);
  }
}
