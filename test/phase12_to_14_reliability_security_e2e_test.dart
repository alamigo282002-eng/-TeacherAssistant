import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:helper/core/constants/app_constants.dart';
import 'package:helper/data/database/database_helper.dart';
import 'package:helper/data/models/group_model.dart';
import 'package:helper/data/models/student_model.dart';
import 'package:helper/data/repositories/attendance_repository.dart';
import 'package:helper/data/repositories/group_repository.dart';
import 'package:helper/data/repositories/payment_repository.dart';
import 'package:helper/data/repositories/student_repository.dart';
import 'package:helper/features/finance/finance_provider.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  setUp(() async {
    final db = await DatabaseHelper().database;
    await db.delete(AppConstants.tableTrash);
    await db.delete(AppConstants.tablePayments);
    await db.delete(AppConstants.tableAttendance);
    await db.delete(AppConstants.tableStudents);
    await db.delete(AppConstants.tableGroups);
  });

  group('الأقسام ١٢ - ١٤: اختبارات الموثوقية والأداء، الأمان، والحالات الحدية (Edge Cases)', () {
    test('1. [القسم ١٢] اختبار الأداء مع حجم بيانات كبير (500 طالب، 10 فصول، حضور ومدفوعات)', () async {
      final db = await DatabaseHelper().database;
      final studentRepo = StudentRepository();
      final attendanceRepo = AttendanceRepository();

      final stopwatch = Stopwatch()..start();

      // إنشاء 10 فصول
      await db.transaction((txn) async {
        for (int g = 1; g <= 10; g++) {
          final group = GroupModel(
            id: 'perf-grp-$g',
            name: 'فصل الأداء الفائق $g',
            subject: 'رياضيات',
            type: GroupType.center,
            monthlyPrice: 200,
            days: const [GroupDay(day: 'السبت', time: '12:00')],
            createdAt: DateTime.now(),
          );
          await txn.insert(AppConstants.tableGroups, group.toMap());
        }

        // إنشاء 500 طالب (50 طالب لكل فصل)
        for (int s = 1; s <= 500; s++) {
          final gId = 'perf-grp-${((s - 1) % 10) + 1}';
          final student = StudentModel(
            id: 'perf-std-$s',
            name: 'طالب أداء رقم $s',
            phone: '010${s.toString().padLeft(8, '0')}',
            parentPhone: '011${s.toString().padLeft(8, '0')}',
            groupId: gId,
            level: (s % 3) + 1,
            points: s * 5,
            createdAt: DateTime.now(),
          );
          await txn.insert(AppConstants.tableStudents, student.toMap());
        }
      });

      final insertDuration = stopwatch.elapsedMilliseconds;
      expect(insertDuration, lessThan(3000), reason: 'إدخال 500 طالب و 10 فصول يجب أن يتم في أقل من 3 ثوان');

      // اختبار سرعة الاستعلام بعد التحميل الكبير
      stopwatch.reset();
      final allStudents = await studentRepo.getAll();
      final queryDuration = stopwatch.elapsedMilliseconds;

      expect(allStudents.length, equals(500));
      expect(queryDuration, lessThan(500), reason: 'استرجاع 500 طالب يجب ألا يتجاوز 500 ملي ثانية');

      // اختبار حساب نسبة الحضور لفصل
      final rate = await attendanceRepo.getGroupAttendanceRate('perf-grp-1');
      expect(rate, isA<double>());
    });

    test('2. [القسم ١٢] سلامة المعاملات (Transaction Atomicity) عند حدوث خطأ مفاجئ أثناء الحفظ', () async {
      final db = await DatabaseHelper().database;

      final initialStudents = await db.query(AppConstants.tableStudents);
      final countBefore = initialStudents.length;

      // محاكاة عملية حفظ متعددة تفشل في المنتصف
      try {
        await db.transaction((txn) async {
          // خطوة 1: ناجحة
          await txn.insert(AppConstants.tableStudents, {
            'id': 'temp-valid-1',
            'name': 'طالب صحيح',
            'group_id': 'perf-grp-1',
            'phone': '01012345678',
            'parent_phone': '01112345678',
            'level': 1,
            'points': 0,
            'status': 'نشط',
            'discount_amount': 0.0,
            'discount_type': 'none',
            'discount_reason': '',
            'special_note': '',
            'payment_mode': 'monthly',
            'created_at': DateTime.now().toIso8601String(),
          });

          // خطوة 2: رمي خطأ عمدي (مثل انقطاع مفاجئ أو قيد غير صالح)
          throw Exception('خطأ محاكي أثناء الحفظ المفاجئ');
        });
      } catch (_) {}

      // التحقق من أن قاعدة البيانات تراجعت تماماً (Rollback) ولم يتم إدراج السجل الأول
      final countAfter = (await db.query(AppConstants.tableStudents)).length;
      expect(countAfter, equals(countBefore), reason: 'يجب التراجع التام وعدم بقاء أي بيانات غير مكتملة');
    });

    test('3. [القسم ١٤] الحالات الحدية (فصل فارغ، طالب بلا مدفوعات، شهر بلا بيانات)', () async {
      final groupRepo = GroupRepository();
      final studentRepo = StudentRepository();
      final paymentRepo = PaymentRepository();
      final attendanceRepo = AttendanceRepository();

      // أ) فصل بدون طلاب
      final emptyGroup = GroupModel(
        id: 'edge-empty-grp',
        name: 'فصل جديد فارغ تماماً',
        subject: 'تاريخ',
        type: GroupType.center,
        monthlyPrice: 150,
        days: const [GroupDay(day: 'الخميس', time: '18:00')],
        createdAt: DateTime.now(),
      );
      await groupRepo.insert(emptyGroup);

      final groupStudents = await studentRepo.getByGroup(emptyGroup.id);
      expect(groupStudents.isEmpty, isTrue);

      // نسبة الحضور لفصل فارغ لا تسبب أي خطأ في القسمة وتعود بقيمة قياسية صالحة
      final emptyAttendanceRate = await attendanceRepo.getGroupAttendanceRate(emptyGroup.id);
      expect(emptyAttendanceRate, inInclusiveRange(0.0, 1.0));

      // ب) طالب بدون أي دفعات مالية
      final studentNoPayments = StudentModel(
        id: 'edge-std-no-pay',
        name: 'طالب جديد لم يسدد بعد',
        phone: '01099998888',
        parentPhone: '01199998888',
        groupId: emptyGroup.id,
        level: 1,
        createdAt: DateTime.now(),
      );
      await studentRepo.insert(studentNoPayments);

      final payments = await paymentRepo.getForStudent(studentNoPayments.id, 9, 2026);
      expect(payments, isNull);

      // ج) تقرير مالي لشهر لا يحتوي على أي بيانات
      final financeProvider = FinanceProvider(
        paymentRepo: paymentRepo,
        groupRepo: groupRepo,
        studentRepo: studentRepo,
      );
      await financeProvider.loadForMonth(1, 2025);

      expect(financeProvider.totalExpected, greaterThanOrEqualTo(0.0));
      expect(financeProvider.totalCollected, equals(0.0));
      expect(financeProvider.overallRate, equals(0.0));
    });
  });
}
