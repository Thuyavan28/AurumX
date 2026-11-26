import 'package:material_ui/material_ui.dart';

/// AurumX palette: obsidian surfaces with bold yellow-gold and silver accents.
class AppColors {
  AppColors._();

  static const Color gold = Color(0xFFF5C518);
  static const Color brightGold = Color(0xFFFFE15D);
  static const Color darkGold = Color(0xFFB38200);
  static const Color goldSoft = Color(0xFFFFF5D1);
  static const Color darkGoldSurface = Color(0xFF1A170D);

  static const Color background = Color(0xFF080A0E);
  static const Color secondaryBackground = Color(0xFF11151C);
  static const Color card = Color(0xFF171C24);

  static const Color textPrimary = Color(0xFFFFFFFF);
  static const Color textSecondary = Color(0xFFA0AAB8);

  static const Color success = Color(0xFF16C784);
  static const Color danger = Color(0xFFEA3943);
  static const Color warning = Color(0xFFF5C518);
  static const Color border = Color(0xFF282E39);

  static const Color silver = Color(0xFFC7D0DC);
  static const Color brightSilver = Color(0xFFEFF4FA);
  static const Color darkSilver = Color(0xFF6B7785);

  static const Color midnight = Color(0xFF04060A);
  static const Color midnightSurface = Color(0xFF0A0D12);
  static const Color midnightCard = Color(0xFF10141C);

  static const Color lightBackground = Color(0xFFF8F6EF);
  static const Color lightSurface = Color(0xFFFFFFFF);
  static const Color lightCard = Color(0xFFFFFFFF);
  static const Color lightText = Color(0xFF11151C);
  static const Color lightTextSecondary = Color(0xFF5A6472);
  static const Color lightBorder = Color(0xFFE2DDD0);

  /// High-contrast gold for text/icons depending on surface brightness.
  static Color accentGold(Brightness brightness) =>
      brightness == Brightness.light ? darkGold : gold;

  /// Subtle tinted card fill without gradients.
  static Color goldCardSurface(Brightness brightness) =>
      brightness == Brightness.light ? const Color(0xFFFFFCEF) : darkGoldSurface;

  static Color metal(MetalTone tone) => tone == MetalTone.gold ? gold : silver;
}

/// Small helper so widgets can share metal accents without importing models.
enum MetalTone { gold, silver }
