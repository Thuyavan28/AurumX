/// Central configuration. Change API endpoints or timings here only.
class ApiConfig {
  ApiConfig._();

  // Live spot (free, no API key, updates every 30 seconds).
  static const String goldApiBase = 'https://api.gold-api.com';

  // Live spot + FX table + gold/silver ratio + free chart history.
  static const String xausBase = 'https://xaus.com/api/v1';

  // Free daily FX fallback (includes AED, SAR, and 160+ world currencies).
  static const String fxFallbackUrl = 'https://open.er-api.com/v6/latest/USD';

  // Free ECB historical FX (does not include pegged AED/SAR).
  static const String frankfurterBase = 'https://api.frankfurter.dev/v1';

  // The live APIs cache for 30-60 seconds, so polling faster is wasteful.
  static const Duration liveCacheTtl = Duration(seconds: 30);
  static const Duration fxCacheTtl = Duration(hours: 12);
  static const Duration dailyHistoryTtl = Duration(hours: 6);
  static const Duration intradayHistoryTtl = Duration(minutes: 5);
  static const Duration historicalFxTtl = Duration(hours: 24);

  static const Duration requestTimeout = Duration(seconds: 20);
}

class AppConstants {
  AppConstants._();

  static const double troyOunceGrams = 31.1034768;

  /// Custom bullion weight unit: 1 carat = 8 grams.
  static const double caratGrams = 8.0;

  /// A forecast needs a reasonable amount of daily observations.
  static const int minPredictionPoints = 60;

  static const String appName = 'AurumX';
  static const String tagline = 'GLOBAL GOLD & SILVER INTELLIGENCE';

  static const String disclaimer =
      'Market estimates are for informational purposes only, not financial advice.';

  static const String retailDisclaimer =
      'Indicative retail prices add approximate local taxes/premiums to spot.';

  static const String historyBasisNote =
      'Daily history comes from the COMEX benchmark and is aligned to current live spot.';

  static const String silverCoverageNote =
      'The history provider caps silver at about 2 years of daily data.';

  static const String alertsNote =
      'Alerts are checked automatically whenever AurumX refreshes market prices.';

  static const List<String> supportedCurrencies = [
    'INR',
    'USD',
    'GBP',
    'AED',
    'SAR',
    'SGD',
    'AUD',
    'CAD',
    'EUR',
    'JPY',
    'CHF',
    'CNY',
    'HKD',
    'MYR',
    'THB',
    'KRW',
    'NZD',
    'QAR',
    'KWD',
    'ZAR',
  ];

  static const Map<String, String> currencyNames = {
    'INR': 'Indian Rupee',
    'USD': 'US Dollar',
    'GBP': 'British Pound',
    'AED': 'UAE Dirham',
    'SAR': 'Saudi Riyal',
    'SGD': 'Singapore Dollar',
    'AUD': 'Australian Dollar',
    'CAD': 'Canadian Dollar',
    'EUR': 'Euro',
    'JPY': 'Japanese Yen',
    'CHF': 'Swiss Franc',
    'CNY': 'Chinese Yuan',
    'HKD': 'Hong Kong Dollar',
    'MYR': 'Malaysian Ringgit',
    'THB': 'Thai Baht',
    'KRW': 'South Korean Won',
    'NZD': 'New Zealand Dollar',
    'QAR': 'Qatari Riyal',
    'KWD': 'Kuwaiti Dinar',
    'ZAR': 'South African Rand',
  };

  /// Currencies covered by the ECB historical FX feed.
  static const Set<String> historicalFxCurrencies = {
    'INR',
    'USD',
    'GBP',
    'SGD',
    'AUD',
    'CAD',
    'EUR',
    'JPY',
    'CHF',
    'CNY',
    'HKD',
    'MYR',
    'THB',
    'KRW',
    'NZD',
    'ZAR',
    'SEK',
    'NOK',
    'DKK',
    'PLN',
    'CZK',
    'HUF',
    'RON',
    'TRY',
    'BRL',
    'MXN',
    'IDR',
    'PHP',
    'ILS',
    'ISK',
  };

  static const List<int> refreshChoices = [30, 60, 300, 0];
}
