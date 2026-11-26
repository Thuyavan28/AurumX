import 'package:material_ui/material_ui.dart';

import '../utils/app_colors.dart';
import '../utils/price_formatter.dart';

enum BadgeTone { live, cached, error, neutral, gold, silver }

/// Compact status pill used for live/cached/error states.
class StatusBadge extends StatelessWidget {
  const StatusBadge({
    super.key,
    required this.label,
    this.tone = BadgeTone.neutral,
    this.icon,
  });

  final String label;
  final BadgeTone tone;
  final IconData? icon;

  static StatusBadge live(DateTime? time) => StatusBadge(
        label: time == null ? 'Live' : 'Live · ${PriceFormatter.timeAgo(time)}',
        tone: BadgeTone.live,
        icon: Icons.bolt_rounded,
      );

  static StatusBadge cached(DateTime? time) => StatusBadge(
        label: time == null
            ? 'Cached'
            : 'Saved · ${PriceFormatter.timeAgo(time)}',
        tone: BadgeTone.cached,
        icon: Icons.history_rounded,
      );

  static const StatusBadge estimate = StatusBadge(
    label: 'Estimate',
    tone: BadgeTone.gold,
    icon: Icons.calculate_outlined,
  );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isLight = theme.brightness == Brightness.light;
    final goldTone = AppColors.accentGold(theme.brightness);
    final (color, background) = switch (tone) {
      BadgeTone.live => (
          isLight ? const Color(0xFF0E9F6E) : AppColors.success,
          AppColors.success.withValues(alpha: isLight ? 0.14 : 0.12),
        ),
      BadgeTone.cached => (
          goldTone,
          AppColors.gold.withValues(alpha: isLight ? 0.22 : 0.14),
        ),
      BadgeTone.error => (
          AppColors.danger,
          AppColors.danger.withValues(alpha: 0.12),
        ),
      BadgeTone.gold => (
          goldTone,
          isLight ? AppColors.goldSoft : AppColors.gold.withValues(alpha: 0.14),
        ),
      BadgeTone.silver => (
          isLight ? AppColors.darkSilver : AppColors.silver,
          AppColors.silver.withValues(alpha: isLight ? 0.22 : 0.12),
        ),
      BadgeTone.neutral => (
          theme.colorScheme.onSurface.withValues(alpha: 0.72),
          theme.colorScheme.onSurface.withValues(alpha: 0.06),
        ),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 12, color: color),
            const SizedBox(width: 4),
          ],
          Text(
            label,
            style: TextStyle(
              color: color,
              fontSize: 10.5,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.3,
            ),
          ),
        ],
      ),
    );
  }
}

/// A labelled value row used inside cards.
class InfoRow extends StatelessWidget {
  const InfoRow({
    super.key,
    required this.label,
    required this.value,
    this.valueColor,
    this.dense = false,
    this.trailing,
  });

  final String label;
  final String value;
  final Color? valueColor;
  final bool dense;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: EdgeInsets.symmetric(vertical: dense ? 3 : 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            flex: 3,
            child: Text(label, style: theme.textTheme.bodySmall),
          ),
          const SizedBox(width: 12),
          Expanded(
            flex: 4,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                Flexible(
                  child: Text(
                    value,
                    textAlign: TextAlign.right,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: valueColor ?? theme.colorScheme.onSurface,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                if (trailing != null) ...[
                  const SizedBox(width: 6),
                  trailing!,
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class DisclaimerBox extends StatelessWidget {
  const DisclaimerBox({
    super.key,
    required this.text,
    this.icon = Icons.info_outline_rounded,
    this.accent = AppColors.gold,
  });

  final String text;
  final IconData icon;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isLight = theme.brightness == Brightness.light;
    final resolvedAccent = accent == AppColors.gold
        ? AppColors.accentGold(theme.brightness)
        : accent;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      decoration: BoxDecoration(
        color: isLight
            ? AppColors.goldSoft.withValues(alpha: 0.65)
            : accent.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: resolvedAccent.withValues(alpha: 0.28)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 15, color: resolvedAccent),
          const SizedBox(width: 9),
          Expanded(
            child: Text(
              text,
              style: theme.textTheme.bodySmall?.copyWith(
                fontSize: 11.5,
                height: 1.42,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.title,
    required this.message,
    this.icon = Icons.inbox_outlined,
    this.action,
    this.actionLabel,
  });

  final String title;
  final String message;
  final IconData icon;
  final VoidCallback? action;
  final String? actionLabel;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final goldColor = AppColors.accentGold(theme.brightness);
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 40),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 64,
              height: 64,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: AppColors.gold.withValues(alpha: 0.14),
                border: Border.all(color: goldColor.withValues(alpha: 0.4)),
              ),
              child: Icon(icon, color: goldColor, size: 26),
            ),
            const SizedBox(height: 18),
            Text(title, style: theme.textTheme.titleMedium),
            const SizedBox(height: 8),
            Text(
              message,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall,
            ),
            if (action != null && actionLabel != null) ...[
              const SizedBox(height: 18),
              FilledButton(
                onPressed: action,
                child: Text(actionLabel!),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
