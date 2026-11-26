import 'package:material_ui/material_ui.dart';

import '../models/app_settings.dart';
import '../utils/app_colors.dart';

class SectionHeader extends StatelessWidget {
  const SectionHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.action,
    this.actionLabel,
    this.accent = AppColors.gold,
  });

  final String title;
  final String? subtitle;
  final VoidCallback? action;
  final String? actionLabel;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final barColor = accent == AppColors.gold
        ? AppColors.accentGold(theme.brightness)
        : accent;
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Container(
            width: 3.5,
            height: 20,
            margin: const EdgeInsets.only(right: 10, bottom: 2),
            decoration: BoxDecoration(
              color: barColor,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: theme.textTheme.titleLarge),
                if (subtitle != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(
                      subtitle!,
                      style: theme.textTheme.bodySmall,
                    ),
                  ),
              ],
            ),
          ),
          if (action != null && actionLabel != null)
            TextButton(
              onPressed: action,
              style: TextButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                minimumSize: const Size(0, 34),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              child: Text(actionLabel!),
            ),
        ],
      ),
    );
  }
}

/// Solid capsule selector used for units, ranges, and metal selection.
class PillSelector<T> extends StatelessWidget {
  const PillSelector({
    super.key,
    required this.options,
    required this.selected,
    required this.onSelected,
    required this.labelBuilder,
    this.accent = AppColors.gold,
    this.compact = false,
  });

  final List<T> options;
  final T selected;
  final ValueChanged<T> onSelected;
  final String Function(T value) labelBuilder;
  final Color accent;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isLight = theme.brightness == Brightness.light;
    final activeBg = accent == AppColors.gold
        ? AppColors.gold
        : (isLight ? AppColors.darkSilver : accent);
    final activeText =
        accent == AppColors.gold ? AppColors.background : AppColors.background;

    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final option in options)
          MouseRegion(
            cursor: SystemMouseCursors.click,
            child: GestureDetector(
              onTap: () => onSelected(option),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                padding: EdgeInsets.symmetric(
                  horizontal: compact ? 13 : 16,
                  vertical: compact ? 7 : 9,
                ),
                decoration: BoxDecoration(
                  color: option == selected
                      ? activeBg
                      : (isLight
                          ? AppColors.lightSurface
                          : theme.colorScheme.surfaceContainerHighest),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(
                    color: option == selected
                        ? activeBg
                        : (isLight ? AppColors.lightBorder : AppColors.border),
                  ),
                ),
                child: Text(
                  labelBuilder(option),
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: option == selected
                        ? activeText
                        : theme.colorScheme.onSurface.withValues(alpha: 0.78),
                    fontWeight:
                        option == selected ? FontWeight.w800 : FontWeight.w600,
                    fontSize: compact ? 12 : 12.5,
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// Interactive pill dropdown for switching between Gram (1g), Carat (8g), and Troy Ounce.
class UnitSelectorPill extends StatelessWidget {
  const UnitSelectorPill({
    super.key,
    required this.unit,
    required this.onSelected,
    this.accent,
  });

  final PriceUnit unit;
  final ValueChanged<PriceUnit> onSelected;
  final Color? accent;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isLight = theme.brightness == Brightness.light;
    final resolvedAccent = accent ?? AppColors.accentGold(theme.brightness);

    return PopupMenuButton<PriceUnit>(
      initialValue: unit,
      tooltip: 'Change weight unit (1g, 8g carat, troy oz)',
      color: theme.colorScheme.surfaceContainerHighest,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(
          color: isLight ? AppColors.lightBorder : AppColors.border,
        ),
      ),
      onSelected: onSelected,
      itemBuilder: (context) => [
        for (final option in PriceUnit.values)
          PopupMenuItem<PriceUnit>(
            value: option,
            child: Row(
              children: [
                Icon(
                  option == unit
                      ? Icons.check_circle_rounded
                      : Icons.radio_button_unchecked_rounded,
                  size: 16,
                  color: option == unit
                      ? resolvedAccent
                      : theme.colorScheme.onSurface.withValues(alpha: 0.4),
                ),
                const SizedBox(width: 10),
                Text(
                  option.label,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurface,
                    fontWeight:
                        option == unit ? FontWeight.w800 : FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
      ],
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: theme.colorScheme.surface,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: isLight ? AppColors.lightBorder : AppColors.border,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              unit.pillLabel,
              style: theme.textTheme.bodySmall?.copyWith(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: theme.colorScheme.onSurface,
              ),
            ),
            const SizedBox(width: 4),
            Icon(
              Icons.expand_more_rounded,
              size: 15,
              color: resolvedAccent,
            ),
          ],
        ),
      ),
    );
  }
}
