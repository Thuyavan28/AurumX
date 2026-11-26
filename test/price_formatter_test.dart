import 'package:flutter_test/flutter_test.dart';

import 'package:aurumx/utils/price_formatter.dart';

void main() {
  group('PriceFormatter', () {
    test('formats Indian rupee with local grouping', () {
      final text = PriceFormatter.money(10663.10, 'INR');
      expect(text, contains('₹'));
      expect(text, contains('10,663.10'));
    });

    test('formats US dollars', () {
      expect(PriceFormatter.money(3570.20, 'USD'), r'$3,570.20');
    });

    test('uses four decimals for very small values', () {
      expect(PriceFormatter.money(0.8234, 'USD'), r'$0.8234');
    });

    test('signedMoney prefixes positive and negative deltas clearly', () {
      expect(PriceFormatter.signedMoney(142.3, 'USD'), r'+$142.30');
      expect(PriceFormatter.signedMoney(-85.1, 'USD'), r'-$85.10');
      expect(PriceFormatter.signedMoney(0, 'USD'), r'$0.00');
    });

    test('percent adds a plus sign only for gains', () {
      expect(PriceFormatter.percent(1.234), '+1.23%');
      expect(PriceFormatter.percent(-0.5), '-0.50%');
      expect(PriceFormatter.percent(0), '0.00%');
      expect(PriceFormatter.percent(2, sign: false), '2.00%');
    });

    test('timeAgo is human readable', () {
      final now = DateTime(2026, 11, 26, 12);
      expect(PriceFormatter.timeAgo(null, now: now), 'never');
      expect(
        PriceFormatter.timeAgo(now.subtract(const Duration(seconds: 10)), now: now),
        'just now',
      );
      expect(
        PriceFormatter.timeAgo(now.subtract(const Duration(minutes: 5)), now: now),
        '5m ago',
      );
      expect(
        PriceFormatter.timeAgo(now.subtract(const Duration(hours: 3)), now: now),
        '3h ago',
      );
      expect(
        PriceFormatter.timeAgo(now.subtract(const Duration(days: 2)), now: now),
        '2d ago',
      );
    });

    test('greeting follows the hour', () {
      expect(PriceFormatter.greeting(DateTime(2026, 1, 1, 8)), 'Good morning');
      expect(PriceFormatter.greeting(DateTime(2026, 1, 1, 14)), 'Good afternoon');
      expect(PriceFormatter.greeting(DateTime(2026, 1, 1, 19)), 'Good evening');
      expect(PriceFormatter.greeting(DateTime(2026, 1, 1, 2)), 'Good night');
    });
  });
}
