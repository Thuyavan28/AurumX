import 'package:material_ui/material_ui.dart';

import '../utils/app_colors.dart';

/// Centers page content on wide desktop/web screens while staying full-width on mobile.
class AurumPageFrame extends StatelessWidget {
  const AurumPageFrame({
    super.key,
    required this.child,
    this.maxWidth = 820,
  });

  final Widget child;
  final double maxWidth;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: child,
      ),
    );
  }
}

/// A crisp card surface with solid fill and metallic hairline border.
class AurumCard extends StatelessWidget {
  const AurumCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(18),
    this.accent,
    this.backgroundColor,
    this.onTap,
    this.borderRadius = 20,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color? accent;
  final Color? backgroundColor;
  final VoidCallback? onTap;
  final double borderRadius;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isLight = theme.brightness == Brightness.light;
    final resolvedAccent = accent == AppColors.gold
        ? AppColors.accentGold(theme.brightness)
        : accent;
    final borderColor = resolvedAccent?.withValues(alpha: isLight ? 0.55 : 0.42) ??
        (isLight ? AppColors.lightBorder : AppColors.border);
    final surface = backgroundColor ?? theme.colorScheme.surfaceContainerHighest;

    final content = Container(
      padding: padding,
      decoration: BoxDecoration(
        color: surface,
        borderRadius: BorderRadius.circular(borderRadius),
        border: Border.all(color: borderColor, width: accent != null ? 1.2 : 1),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isLight ? 0.04 : 0.28),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: child,
    );

    if (onTap == null) return content;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(borderRadius),
        child: content,
      ),
    );
  }
}
