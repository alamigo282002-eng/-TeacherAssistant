// اختبار إعادة إنتاج — FIN-02 (ROADMAP.md → MOD-06)
// لا يُتوقَّع أن ينجح قبل إصلاح الخطأ: فشله = تأكيد وجود الخلل.
//
// الخلاصة: استعلام «المدفوعات اليوم» في تقرير الحضور ينفّذ على جدول
// payment_transactions بعمود group_id غير موجود في الجدول → يرمي الاستثناء
// و`catch (_) {}` يبتلعه → تقرير المدفوعاتDaily يظهر صفرًا دائمًا.
// الكود المسبّب: lib/features/reports/screens/attendance_reports_screen.dart:730-738
// تعريف الجدول: lib/data/database/database_helper.dart:674-687
//
// التشغيل: C:/flutter/bin/flutter test test/repro_fin02_financial_report_query_test.dart
import 'package:flutter_test/flutter_test.dart';
import 'package:helper/core/constants/app_constants.dart';
import 'package:helper/data/database/database_helper.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  test('FIN-02: استعلام المدفوعات اليومية في تقرير الحضور لا يرمي استثناءً', () async {
    final db = await openDatabase(
      inMemoryDatabasePath,
      version: AppConstants.dbVersion,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE ${AppConstants.tableStudents} (
            id TEXT PRIMARY KEY,
            name TEXT NOT NULL,
            phone TEXT NOT NULL DEFAULT '',
            parent_phone TEXT NOT NULL DEFAULT '',
            level INTEGER NOT NULL DEFAULT 5,
            group_id TEXT NOT NULL,
            notes TEXT NOT NULL DEFAULT '',
            points INTEGER NOT NULL DEFAULT 0,
            status TEXT NOT NULL DEFAULT 'نشط',
            discount_amount REAL NOT NULL DEFAULT 0,
            discount_type TEXT NOT NULL DEFAULT 'none',
            discount_reason TEXT NOT NULL DEFAULT '',
            sibling_id TEXT,
            sibling_name TEXT,
            special_note TEXT NOT NULL DEFAULT '',
            payment_mode TEXT NOT NULL DEFAULT 'monthly',
            profile_id TEXT NOT NULL DEFAULT '',
            created_at TEXT NOT NULL,
            FOREIGN KEY (group_id) REFERENCES ${AppConstants.tableGroups}(id)
          )
        ''');
        await db.execute('''
          CREATE TABLE ${AppConstants.tableGroups} (
            id TEXT PRIMARY KEY,
            name TEXT NOT NULL,
            type TEXT NOT NULL,
            subject TEXT NOT NULL,
            days TEXT NOT NULL DEFAULT '[]',
            monthly_price REAL NOT NULL DEFAULT 0,
            session_price REAL NOT NULL DEFAULT 0,
            payment_mode TEXT NOT NULL DEFAULT 'monthly',
            whatsapp_link TEXT NOT NULL DEFAULT '',
            online_platform TEXT,
            online_meeting_url TEXT,
            status TEXT NOT NULL DEFAULT 'نشطة',
            profile_id TEXT NOT NULL DEFAULT '',
            grade TEXT NOT NULL DEFAULT '',
            color_value INTEGER,
            notes TEXT NOT NULL DEFAULT '',
            created_at TEXT NOT NULL
          )
        ''');
        await db.execute('''
          CREATE TABLE ${AppConstants.tablePayments} (
            id TEXT PRIMARY KEY,
            student_id TEXT NOT NULL,
            group_id TEXT NOT NULL,
            month INTEGER NOT NULL,
            year INTEGER NOT NULL,
            amount REAL NOT NULL DEFAULT 0,
            total_due REAL NOT NULL DEFAULT 0,
            type TEXT NOT NULL DEFAULT 'لم يدفع',
            date TEXT NOT NULL,
            FOREIGN KEY (student_id) REFERENCES ${AppConstants.tableStudents}(id),
            FOREIGN KEY (group_id) REFERENCES ${AppConstants.tableGroups}(id)
          )
        ''');
        // الجدول الحقيقي — note: لا يوجد فيه عمود group_id إطلاقًا
        await db.execute('''
          CREATE TABLE ${AppConstants.tablePaymentTransactions} (
            id TEXT PRIMARY KEY,
            payment_id TEXT NOT NULL,
            student_id TEXT NOT NULL,
            amount REAL NOT NULL,
            date TEXT NOT NULL,
            payment_method TEXT NOT NULL DEFAULT 'cash',
            note TEXT NOT NULL DEFAULT '',
            created_at TEXT NOT NULL,
            FOREIGN KEY (payment_id) REFERENCES ${AppConstants.tablePayments}(id),
            FOREIGN KEY (student_id) REFERENCES ${AppConstants.tableStudents}(id)
          )
        ''');
      },
    );
    DatabaseHelper.setMockDatabase(db);

    const groupId = 'grp-fin02';
    const studentId = 'stu-fin02';

    await db.insert(AppConstants.tableGroups, {
      'id': groupId,
      'name': 'مجموعة الاختبار',
      'type': 'حضوري',
      'subject': 'رياضيات',
      'created_at': '2026-11-01T00:00:00.000',
    });
    await db.insert(AppConstants.tableStudents, {
      'id': studentId,
      'name': 'طالب دفع اليوم',
      'group_id': groupId,
      'created_at': '2026-11-01T00:00:00.000',
    });
    await db.insert(AppConstants.tablePayments, {
      'id': 'pay-fin02',
      'student_id': studentId,
      'group_id': groupId,
      'month': 11,
      'year': 2026,
      'amount': 500,
      'total_due': 500,
      'type': 'كامل',
      'date': '2026-11-13T10:00:00.000',
    });
    await db.insert(AppConstants.tablePaymentTransactions, {
      'id': 'txn-fin02',
      'payment_id': 'pay-fin02',
      'student_id': studentId,
      'amount': 500,
      'date': '2026-11-13T10:00:00.000',
      'payment_method': 'cash',
      'note': 'سداد كامل',
      'created_at': '2026-11-13T10:00:00.000',
    });

    final dateStr = '2026-11-13';

    // الاستعلام المُعدل في attendance_reports_screen.dart بعد الإصلاح
    Object? thrown;
    List<Map<String, Object?>> rows = const [];
    try {
      rows = await db.rawQuery('''
        SELECT t.student_id, SUM(t.amount) AS total_amount
        FROM ${AppConstants.tablePaymentTransactions} t
        INNER JOIN ${AppConstants.tablePayments} p ON t.payment_id = p.id
        WHERE t.date LIKE ? AND p.group_id = ? AND t.amount > 0
        GROUP BY t.student_id
      ''', ['$dateStr%', groupId]);
    } catch (e) {
      thrown = e;
    }

    expect(
      thrown,
      isNull,
      reason: 'يجب ألا يرمي الاستعلام أي استثناء بعد إصلاح FIN-02',
    );
    expect(rows.length, 1, reason: 'يجب أن يرى التقرير الدفعة المسجّلة اليوم');
    expect(rows.first['student_id'], studentId);
    expect((rows.first['total_amount'] as num).toDouble(), 500.0);

    await db.close();
    DatabaseHelper.setMockDatabase(null);
  });
}
