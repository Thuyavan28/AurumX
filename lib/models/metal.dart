enum Metal {
  gold(label: 'Gold', symbol: 'XAU', chemical: 'Au'),
  silver(label: 'Silver', symbol: 'XAG', chemical: 'Ag');

  const Metal({required this.label, required this.symbol, required this.chemical});

  final String label;
  final String symbol;
  final String chemical;

  static Metal fromName(String value) {
    return Metal.values.firstWhere(
      (metal) => metal.name == value.toLowerCase(),
      orElse: () => Metal.gold,
    );
  }
}
