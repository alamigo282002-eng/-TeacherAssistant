import 'package:flutter_test/flutter_test.dart';
import 'package:helper/core/constants/app_constants.dart';
import 'package:helper/core/utils/finance_calculator.dart';
import 'package:helper/data/models/student_model.dart';
import 'package:helper/features/finance/finance_provider.dart';

void main() {
  group('Finance V4 - FinanceCalculator Tests', () {
    const basePrice = 100.0;

    test('calculateDueAmount - Fixed Discount', () {
      final amount = FinanceCalculator.calculateDueAmount(
        basePrice: basePrice,
        discountType: 'fixed',
        discountAmount: 20.0,
        isExempt: false,
      );
      expect(amount, 80.0);
    });

    test('calculateDueAmount - Fixed Discount over base price', () {
      final amount = FinanceCalculator.calculateDueAmount(
        basePrice: basePrice,
        discountType: 'fixed',
        discountAmount: 150.0,
        isExempt: false,
      );
      expect(amount, 0.0); // should not be negative
    });

    test('calculateDueAmount - Percent Discount', () {
      final amount = FinanceCalculator.calculateDueAmount(
        basePrice: basePrice,
        discountType: 'percent',
        discountAmount: 25.0, // 25%
        isExempt: false,
      );
      expect(amount, 75.0);
    });

    test('calculateDueAmount - Percent Discount over 100', () {
      final amount = FinanceCalculator.calculateDueAmount(
        basePrice: basePrice,
        discountType: 'percent',
        discountAmount: 150.0, // 150%
        isExempt: false,
      );
      expect(amount, 0.0); // should not be negative
    });

    test('calculateDueAmount - No Discount', () {
      final amount = FinanceCalculator.calculateDueAmount(
        basePrice: basePrice,
        discountType: 'none',
        discountAmount: 0.0,
        isExempt: false,
      );
      expect(amount, 100.0);
    });

    test('calculateDueAmount - Exempt Student', () {
      final amount = FinanceCalculator.calculateDueAmount(
        basePrice: basePrice,
        discountType: 'none',
        discountAmount: 0.0,
        isExempt: true,
      );
      expect(amount, 0.0);
    });
  });

  group('Finance V4 - StudentModel calculateDueAmount', () {
    const basePrice = 100.0;
    
    test('Student with Fixed Discount', () {
      final student = StudentModel(
        id: 's1',
        groupId: 'g1',
        name: 'Ahmed',
        phone: '123',
        parentPhone: '456',
        level: 5,
        createdAt: DateTime.now(),
        discountType: 'fixed',
        discountAmount: 15.0,
      );
      
      expect(student.calculateDueAmount(basePrice), 85.0);
    });

    test('Student with Percent Discount', () {
      final student = StudentModel(
        id: 's2',
        groupId: 'g1',
        name: 'Sara',
        phone: '123',
        parentPhone: '456',
        level: 5,
        createdAt: DateTime.now(),
        discountType: 'percent',
        discountAmount: 10.0,
      );
      
      expect(student.calculateDueAmount(basePrice), 90.0);
    });

    test('Student with Sibling Discount', () {
      final student = StudentModel(
        id: 's3',
        groupId: 'g1',
        name: 'Khaled',
        phone: '123',
        parentPhone: '456',
        level: 5,
        createdAt: DateTime.now(),
        discountType: 'sibling',
        discountAmount: 30.0,
      );
      
      expect(student.calculateDueAmount(basePrice), 70.0);
    });
    
    test('Exempt Student (amount always 0)', () {
      final student = StudentModel(
        id: 's4',
        groupId: 'g1',
        name: 'Ali',
        phone: '123',
        parentPhone: '456',
        level: 5,
        createdAt: DateTime.now(),
        discountType: 'exempt',
      );
      
      expect(student.calculateDueAmount(basePrice), 0.0);
    });
  });

  group('Finance V4 - StudentPaymentStatus & Per-Session effectiveDue Tests', () {
    test('Per-session student with 6 attended sessions at 50 EGP results in effectiveDue 300 and matching remaining', () {
      final student = StudentModel(
        id: 's5',
        groupId: 'g1',
        name: 'Mahmoud',
        phone: '123',
        parentPhone: '456',
        level: 5,
        createdAt: DateTime.now(),
        paymentMode: 'per_session',
      );

      final status = StudentPaymentStatus(
        student: student,
        paymentType: PaymentType.unpaid,
        amountPaid: 0.0,
        attendedSessionsCount: 6,
        customDue: 300.0,
      );

      const basePrice = 50.0;
      expect(status.effectiveDue(basePrice), 300.0);
      expect(status.remaining(basePrice), 300.0);
      expect(status.isPaid(basePrice), false);

      final summary = GroupPaymentSummary(
        groupId: 'g1',
        groupName: 'مجموعة 1',
        paymentMode: 'per_session',
        monthlyPrice: 0.0,
        sessionPrice: 50.0,
        studentStatuses: [status],
      );

      expect(summary.expected, 300.0);
      expect(summary.remaining, 300.0);
    });
  });
}

