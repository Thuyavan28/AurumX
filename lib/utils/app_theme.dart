import 'package:material_ui/material_ui.dart';

import '../models/app_settings.dart';
import 'app_colors.dart';

class AppTheme {
  AppTheme._();

  static ThemeData build(AppThemeChoice choice) {
    final isLight = choice == AppThemeChoice.light;
    final isMidnight = choice == AppThemeChoice.midnight;

    final background = isLight
        ? AppColors.lightBackground
        : (isMidnight ? AppColors.midnight : AppColors.background);
    final surface = isLight
        ? AppColors.lightSurface
        : (isMidnight ? AppColors.midnightSurface : AppColors.secondaryBackground);
    final card = isLight
        ? AppColors.lightCard
        : (isMidnight ? AppColors.midnightCard : AppColors.card);
    final text = isLight ? AppColors.lightText : AppColors.textPrimary;
    final secondary =
        isLight ? AppColors.lightTextSecondary : AppColors.textSecondary;
    final border = isLight ? AppColors.lightBorder : AppColors.border;
    final primary = isLight ? AppColors.darkGold : AppColors.gold;

    final scheme = ColorScheme(
      brightness: isLight ? Brightness.light : Brightness.dark,
      primary: primary,
      onPrimary: isLight ? Colors.white : AppColors.background,
      secondary: isLight ? AppColors.darkSilver : AppColors.silver,
      onSecondary: AppColors.background,
      error: AppColors.danger,
      onError: Colors.white,
      surface: surface,
      onSurface: text,
      surfaceContainerHighest: card,
      outline: border,
      outlineVariant: border,
      shadow: Colors.black,
    );

    final base = ThemeData(
      useMaterial3: true,
      brightness: isLight ? Brightness.light : Brightness.dark,
      colorScheme: scheme,
      scaffoldBackgroundColor: background,
      fontFamily: 'Manrope',
    );

    final textTheme = base.textTheme
        .apply(
          bodyColor: text,
          displayColor: text,
        )
        .copyWith(
          displayLarge: TextStyle(
            fontFamily: 'Cinzel',
            fontSize: 40,
            fontWeight: FontWeight.w700,
            letterSpacing: 1.8,
            color: text,
            height: 1.12,
          ),
          displayMedium: TextStyle(
            fontFamily: 'Cinzel',
            fontSize: 30,
            fontWeight: FontWeight.w600,
            letterSpacing: 1.4,
            color: text,
            height: 1.18,
          ),
          displaySmall: TextStyle(
            fontFamily: 'Cinzel',
            fontSize: 26,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.8,
            color: text,
            height: 1.2,
          ),
          headlineMedium: TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.w700,
            color: text,
            letterSpacing: -0.3,
          ),
          headlineSmall: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w700,
            color: text,
            letterSpacing: -0.2,
          ),
          titleLarge: TextStyle(
            fontSize: 17.5,
            fontWeight: FontWeight.w700,
            color: text,
          ),
          titleMedium: TextStyle(
            fontSize: 15.5,
            fontWeight: FontWeight.w600,
            color: text,
          ),
          bodyLarge: TextStyle(fontSize: 15, color: text, height: 1.48),
          bodyMedium: TextStyle(fontSize: 14, color: secondary, height: 1.45),
          bodySmall: TextStyle(fontSize: 12.5, color: secondary, height: 1.42),
          labelLarge: TextStyle(
            fontSize: 13.5,
            fontWeight: FontWeight.w700,
            color: text,
            letterSpacing: 0.2,
          ),
          labelSmall: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w700,
            color: secondary,
            letterSpacing: 1.1,
          ),
        );

    return base.copyWith(
      textTheme: textTheme,
      splashColor: primary.withValues(alpha: 0.08),
      highlightColor: primary.withValues(alpha: 0.05),
      appBarTheme: AppBarTheme(
        backgroundColor: background,
        foregroundColor: text,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        toolbarHeight: 62,
        centerTitle: false,
        titleTextStyle: textTheme.titleLarge?.copyWith(fontSize: 19),
      ),
      dividerTheme: DividerThemeData(color: border, thickness: 1, space: 1),
      cardTheme: CardThemeData(
        color: card,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: border),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: card,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: BorderSide(color: border),
        ),
        titleTextStyle: textTheme.titleLarge,
        contentTextStyle: textTheme.bodyMedium,
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: surface,
        surfaceTintColor: Colors.transparent,
        modalBackgroundColor: surface,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: card,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        hintStyle: textTheme.bodyMedium?.copyWith(
          color: secondary.withValues(alpha: 0.75),
        ),
        labelStyle: textTheme.bodyMedium,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: primary, width: 1.5),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: AppColors.gold,
          foregroundColor: AppColors.background,
          minimumSize: const Size(0, 50),
          textStyle: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w800,
            letterSpacing: 0.2,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: text,
          minimumSize: const Size(0, 48),
          side: BorderSide(color: border),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          textStyle: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: primary,
          textStyle: const TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: card,
        selectedColor: isLight
            ? AppColors.goldSoft
            : AppColors.gold.withValues(alpha: 0.16),
        disabledColor: card,
        side: BorderSide(color: border),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(999),
        ),
        labelStyle: textTheme.bodySmall?.copyWith(fontWeight: FontWeight.w600),
        secondaryLabelStyle: textTheme.bodySmall?.copyWith(
          color: primary,
          fontWeight: FontWeight.w700,
        ),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: card,
        contentTextStyle: textTheme.bodyMedium?.copyWith(color: text),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: border),
        ),
      ),
      iconTheme: IconThemeData(color: text, size: 22),
      progressIndicatorTheme: ProgressIndicatorThemeData(color: primary),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected) ? primary : secondary,
        ),
        trackColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? primary.withValues(alpha: 0.35)
              : border,
        ),
      ),
    );
  }
}
