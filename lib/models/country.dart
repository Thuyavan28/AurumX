class Country {
  const Country({
    required this.code,
    required this.name,
    required this.currency,
    required this.flag,
    required this.goldRetailPremiumPct,
    required this.silverRetailPremiumPct,
    required this.taxNote,
  });

  final String code;
  final String name;
  final String currency;
  final String flag;

  /// Approximate jewellery premium/tax over spot. Clearly labelled in the UI.
  final double goldRetailPremiumPct;
  final double silverRetailPremiumPct;
  final String taxNote;

  String get currencyLabel => '$currency · $name';

  double premiumFor(bool isGold) =>
      isGold ? goldRetailPremiumPct : silverRetailPremiumPct;
}
