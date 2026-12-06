import 'package:flutter_test/flutter_test.dart';
import 'package:helper/core/utils/finance_calculator.dart';

void main() {
  group('FinanceCalculator Floating-Point Accuracy & Operations', () {
    test('round eliminates floating point drift and negative zeros', () {
      expect(FinanceCalculator.round(0.1 + 0.2), equals(0.3));
      expect(FinanceCalculator.round(-0.00000001), equals(0.0));
      expect(FinanceCalculator.round(123.456), equals(123.46));
      expect(FinanceCalculator.round(123.454), equals(123.45));
      expect(FinanceCalculator.round(0.0), equals(0.0));
    });

    test('safeAdd handles multiple additions without precision loss', () {
      // 0.1 + 0.2 in standard double is 0.30000000000000004
      expect(FinanceCalculator.safeAdd(0.1, 0.2), equals(0.3));
      expect(FinanceCalculator.safeAdd(150.25, 49.75), equals(200.0));
    });

    test('safeSubtract avoids precision loss', () {
      expect(FinanceCalculator.safeSubtract(1.0, 0.9), equals(0.1));
      expect(FinanceCalculator.safeSubtract(100.0, 30.5), equals(69.5));
    });

    test('calculateRemaining ensures non-negative balances with accurate math', () {
      // Total due 100, paid 40 -> 60 remaining
      expect(FinanceCalculator.calculateRemaining(100.0, 40.0), equals(60.0));
      // Overpayment: total due 100, paid 120 -> 0 remaining
      expect(FinanceCalculator.calculateRemaining(100.0, 120.0), equals(0.0));
      // Exact payment
      expect(FinanceCalculator.calculateRemaining(150.0, 150.0), equals(0.0));
    });

    test('calculateCollectionRate handles zero due gracefully', () {
      expect(FinanceCalculator.calculateCollectionRate(100.0, 50.0), equals(0.5));
      expect(FinanceCalculator.calculateCollectionRate(100.0, 100.0), equals(1.0));
      // Capped at 100% (1.0)
      expect(FinanceCalculator.calculateCollectionRate(100.0, 150.0), equals(1.0));
      // Total due 0 -> 0.0
      expect(FinanceCalculator.calculateCollectionRate(0.0, 0.0), equals(0.0));
    });

    test('parseAmount parses both Arabic-Indic and ASCII numerals and handles thousands commas (FIN-05)', () {
      expect(FinanceCalculator.parseAmount('150.50'), equals(150.5));
      // Arabic digits: ١٥٠.٥
      expect(FinanceCalculator.parseAmount('١٥٠.٥'), equals(150.5));
      // Thousands separator with comma (FIN-05 prevention)
      expect(FinanceCalculator.parseAmount('1,500'), equals(1500.0));
      expect(FinanceCalculator.parseAmount('15,000'), equals(15000.0));
      expect(FinanceCalculator.parseAmount('1,500.75'), equals(1500.75));
      expect(FinanceCalculator.parseAmount('١,٥٠٠'), equals(1500.0));
      expect(FinanceCalculator.parseAmount('١٬٥٠٠'), equals(1500.0));
      // Decimal comma with 1 or 2 digits
      expect(FinanceCalculator.parseAmount('15,5'), equals(15.5));
      expect(FinanceCalculator.parseAmount('15,50'), equals(15.5));
      // Invalid input
      expect(FinanceCalculator.parseAmount('abc'), isNull);
      expect(FinanceCalculator.parseAmount(''), isNull);
      expect(FinanceCalculator.parseAmount('-100'), isNull);
    });

    test('isValidAmount validates monetary amounts', () {
      expect(FinanceCalculator.isValidAmount(100.0), isTrue);
      expect(FinanceCalculator.isValidAmount(0.0), isTrue);
      expect(FinanceCalculator.isValidAmount(-50.0), isFalse);
      expect(FinanceCalculator.isValidAmount(null), isFalse);
      expect(FinanceCalculator.isValidAmount(double.nan), isFalse);
      expect(FinanceCalculator.isValidAmount(double.infinity), isFalse);
    });
  });
}
