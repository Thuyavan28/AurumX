import 'package:intl/intl.dart';

/// All user-facing number, currency and date formatting lives here.
class PriceFormatter {
  PriceFormatter._();

  static const Map<String, String> _symbols = {
    'INR': '₹',
    'USD': r'$',
    'GBP': '£',
    'EUR': '€',
    'JPY': '¥',
    'CNY': '¥',
    'AED': 'AED ',
    'SAR': 'SAR ',
    'SGD': r'S$',
    'AUD': r'A$',
    'CAD': r'C$',
    'NZD': r'NZ$',
    'HKD': r'HK$',
    'TWD': r'NT$',
    'CHF': 'CHF ',
    'KRW': '₩',
    'THB': '฿',
    'VND': '₫',
    'PHP': '₱',
    'TRY': '₺',
    'RUB': '₽',
    'UAH': '₴',
    'ILS': '₪',
    'NGN': '₦',
    'PLN': 'zł',
    'MYR': 'RM ',
    'IDR': 'Rp ',
    'BRL': r'R$',
    'MXN': r'MX$',
    'ZAR': 'R ',
    'PKR': 'Rs ',
    'BDT': '৳',
    'LKR': 'Rs ',
    'NPR': 'Rs ',
    'SEK': 'kr ',
    'NOK': 'kr ',
    'DKK': 'kr ',
  };

  static const Set<String> _zeroDecimalCurrencies = {
    'JPY',
    'KRW',
    'VND',
    'IDR',
    'CLP',
    'COP',
    'HUF',
    'ISK',
    'PYG',
    'UGX',
    'TZS',
    'RWF',
    'GNF',
    'BIF',
    'KMF',
    'XAF',
    'XOF',
    'XPF',
    'KHR',
    'LAK',
    'MMK',
    'UZS',
    'IQD',
    'IRR',
    'LBP',
    'MGA',
  };

  static String symbolFor(String currency) => _symbols[currency] ?? '$currency ';

  static int _decimalsFor(double value, String currency) {
    if (value == 0) return _zeroDecimalCurrencies.contains(currency) ? 0 : 2;
    if (_zeroDecimalCurrencies.contains(currency)) {
      return value.abs() >= 1000 ? 0 : 2;
    }
    if (value.abs() >= 100000) return 0;
    if (value.abs() >= 1000) return 2;
    if (value.abs() >= 1) return 2;
    return 4;
  }

  /// Example: ₹10,663.10 or $3,570.20
  static String money(double value, String currency, {int? decimals}) {
    final digits = decimals ?? _decimalsFor(value, currency);
    final locale = currency == 'INR' ? 'en_IN' : 'en_US';
    return NumberFormat.currency(
      locale: locale,
      symbol: symbolFor(currency),
      decimalDigits: digits,
    ).format(value);
  }

  /// Example: +$142.30 or -₹195.20
  static String signedMoney(double delta, String currency, {int? decimals}) {
    final prefix = delta > 0 ? '+' : (delta < 0 ? '-' : '');
    return '$prefix${money(delta.abs(), currency, decimals: decimals)}';
  }

  /// Compact values for chart axes: 1.2K, 3.4M.
  static String compact(double value, String currency) {
    final abs = value.abs();
    if (abs >= 1000000000) {
      return '${(value / 1000000000).toStringAsFixed(1)}B';
    }
    if (abs >= 1000000) {
      return '${(value / 1000000).toStringAsFixed(1)}M';
    }
    if (abs >= 10000) {
      return '${(value / 1000).toStringAsFixed(1)}K';
    }
    if (abs >= 1000) {
      return NumberFormat('#,##0').format(value);
    }
    if (abs >= 10) return value.toStringAsFixed(0);
    return value.toStringAsFixed(1);
  }

  static String number(double value, {int decimals = 2}) {
    return NumberFormat('#,##0.${'0' * decimals}').format(value);
  }

  static String percent(double value, {int decimals = 2, bool sign = true}) {
    final prefix = sign && value > 0 ? '+' : '';
    return '$prefix${value.toStringAsFixed(decimals)}%';
  }

  static String date(DateTime date) => DateFormat('d MMM yyyy').format(date);

  static String shortDate(DateTime date) => DateFormat('d MMM').format(date);

  static String monthYear(DateTime date) => DateFormat('MMM yy').format(date);

  static String dateTime(DateTime date) =>
      DateFormat('d MMM yyyy, HH:mm').format(date);

  static String time(DateTime date) => DateFormat('HH:mm').format(date);

  static String weekdayDate(DateTime date) =>
      DateFormat('EEEE, d MMMM').format(date);

  /// Friendly relative age used by the stale-data badges.
  static String timeAgo(DateTime? time, {DateTime? now}) {
    if (time == null) return 'never';
    final diff = (now ?? DateTime.now()).difference(time);
    if (diff.inSeconds < 45) return 'just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24) return '${diff.inHours}h ago';
    if (diff.inDays < 30) return '${diff.inDays}d ago';
    return date(time);
  }

  static String greeting(DateTime now) {
    final hour = now.hour;
    if (hour < 5) return 'Good night';
    if (hour < 12) return 'Good morning';
    if (hour < 17) return 'Good afternoon';
    if (hour < 21) return 'Good evening';
    return 'Good night';
  }

  static String unitLabel(bool grams) => grams ? 'gram' : 'troy oz';

  static String karatLabel(int karat) => '${karat}K';
}
