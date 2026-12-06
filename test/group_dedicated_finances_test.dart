import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:helper/core/constants/app_constants.dart';
import 'package:helper/data/models/student_model.dart';
import 'package:helper/features/finance/finance_provider.dart';
import 'package:helper/features/finance/subscriptions_screen.dart';
import 'package:provider/provider.dart';

void main() {
  testWidgets('SubscriptionsScreen dedicated to group shows custom title and filters summaries', (tester) async {
    final s1 = StudentModel(
      id: 's1',
      name: 'أحمد علي',
      phone: '01000000001',
      parentPhone: '01000000002',
      level: 1,
      groupId: 'g1',
      createdAt: DateTime.now(),
    );

    final s2 = StudentModel(
      id: 's2',
      name: 'سارة محمد',
      phone: '01000000003',
      parentPhone: '01000000004',
      level: 2,
      groupId: 'g2',
      createdAt: DateTime.now(),
    );

    final summaries = [
      GroupPaymentSummary(
        groupId: 'g1',
        groupName: 'مجموعة النخبة',
        monthlyPrice: 200,
        studentStatuses: [
          StudentPaymentStatus(
            student: s1,
            paymentType: PaymentType.unpaid,
            amountPaid: 0,
          ),
        ],
      ),
      GroupPaymentSummary(
        groupId: 'g2',
        groupName: 'مجموعة الأبطال',
        monthlyPrice: 300,
        studentStatuses: [
          StudentPaymentStatus(
            student: s2,
            paymentType: PaymentType.unpaid,
            amountPaid: 0,
          ),
        ],
      ),
    ];

    // Build the widget tree with a fake provider
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<FinanceProvider>.value(
            value: _FakeFinanceProvider(summaries: summaries),
          ),
        ],
        child: const MaterialApp(
          home: SubscriptionsScreen(
            initialGroupId: 'g1',
            groupName: 'مجموعة النخبة',
          ),
        ),
      ),
    );

    await tester.pump();

    // Verify AppBar title shows the dedicated group title
    expect(find.text('ماليات: مجموعة النخبة'), findsOneWidget);

    // Verify that only group g1 is rendered and g2 is filtered out
    expect(find.text('أحمد علي'), findsOneWidget);
    expect(find.text('سارة محمد'), findsNothing);
  });
}

class _FakeFinanceProvider extends ChangeNotifier implements FinanceProvider {
  final List<GroupPaymentSummary> _summaries;

  _FakeFinanceProvider({required List<GroupPaymentSummary> summaries}) : _summaries = summaries;

  @override
  List<GroupPaymentSummary> get summaries => _summaries;

  @override
  bool get loading => false;

  @override
  int get month => DateTime.now().month;

  @override
  int get year => DateTime.now().year;

  @override
  double get totalExpected => 200;

  @override
  double get totalCollected => 0;

  @override
  double get totalRemaining => 200;

  @override
  Future<void> loadForMonth(int month, int year) async {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
