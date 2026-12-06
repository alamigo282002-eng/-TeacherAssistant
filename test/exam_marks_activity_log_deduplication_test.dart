import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:helper/core/constants/app_constants.dart';
import 'package:helper/data/database/database_helper.dart';
import 'package:helper/data/models/exam_model.dart';
import 'package:helper/data/repositories/activity_log_repository.dart';
import 'package:helper/data/repositories/exam_repository.dart';
import 'package:helper/features/exams/exams_provider.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  group('ActivityLogRepository — منع تكرار سجل النشاطات عند حفظ درجات الاختبار', () {
    late Database db;
    late ActivityLogRepository repo;

    setUp(() async {
      db = await openDatabase(
        inMemoryDatabasePath,
        version: 1,
        onCreate: (db, version) async {
          await db.execute('''
            CREATE TABLE ${AppConstants.tableActivityLogs} (
              id TEXT PRIMARY KEY,
              action_type TEXT NOT NULL,
              title TEXT NOT NULL,
              description TEXT NOT NULL,
              entity_id TEXT,
              entity_type TEXT,
              extra_data TEXT,
              created_at TEXT NOT NULL
            )
          ''');
          await db.execute('''
            CREATE TABLE ${AppConstants.tableExams} (
              id TEXT PRIMARY KEY,
              group_id TEXT NOT NULL,
              name TEXT NOT NULL,
              total_marks REAL NOT NULL,
              date TEXT NOT NULL
            )
          ''');
          await db.execute('''
            CREATE TABLE ${AppConstants.tableExamResults} (
              id TEXT PRIMARY KEY,
              exam_id TEXT NOT NULL,
              student_id TEXT NOT NULL,
              marks REAL
            )
          ''');
          await db.execute('''
            CREATE TABLE ${AppConstants.tableStudents} (
              id TEXT PRIMARY KEY,
              name TEXT NOT NULL,
              group_id TEXT NOT NULL,
              points INTEGER NOT NULL DEFAULT 0
            )
          ''');
        },
      );
      DatabaseHelper.setMockDatabase(db);
      repo = ActivityLogRepository();
    });

    tearDown(() async {
      DatabaseHelper.setMockDatabase(null);
      await db.close();
    });

    test('حفظ درجات نفس الاختبار عدة مرات لا يكرر السجل ويحتفظ بآخر تحديث', () async {
      const examId = 'exam-101';

      // 1. أول عملية حفظ للدرجات
      await repo.log(
        actionType: 'exam_marks',
        title: 'رصد درجات الاختبار',
        description: 'تم رصد وتحديث درجات 5 طالب للاختبار',
        entityId: examId,
        entityType: 'exam',
      );

      var logs = await repo.getLogs();
      expect(logs.length, equals(1));
      expect(logs.first.entityId, equals(examId));
      expect(logs.first.description, contains('5 طالب'));

      // 2. ثاني عملية حفظ لنفس الاختبار (مع تحديث عدد الطلاب)
      await repo.log(
        actionType: 'exam_marks',
        title: 'رصد درجات الاختبار',
        description: 'تم رصد وتحديث درجات 12 طالب للاختبار',
        entityId: examId,
        entityType: 'exam',
      );

      logs = await repo.getLogs();
      expect(logs.length, equals(1), reason: 'يجب ألا يتم تكرار السجل لنفس الاختبار');
      expect(logs.first.entityId, equals(examId));
      expect(logs.first.description, contains('12 طالب'), reason: 'يجب أن يتم تحديث الوصف بآخر عملية حفظ');

      // 3. ثالث عملية حفظ لنفس الاختبار
      await repo.log(
        actionType: 'exam_marks',
        title: 'رصد درجات الاختبار',
        description: 'تم رصد وتحديث درجات 15 طالب للاختبار',
        entityId: examId,
        entityType: 'exam',
      );

      logs = await repo.getLogs();
      expect(logs.length, equals(1));
      expect(logs.first.description, contains('15 طالب'));
    });

    test('اختبارات مختلفة تحتفظ بسجلاتها المستقلة دون حذف بالخطأ', () async {
      await repo.log(
        actionType: 'exam_marks',
        title: 'رصد درجات اختبار جبر',
        description: 'تم رصد 10 طلاب',
        entityId: 'exam-algebra',
        entityType: 'exam',
      );

      await repo.log(
        actionType: 'exam_marks',
        title: 'رصد درجات اختبار هندسة',
        description: 'تم رصد 8 طلاب',
        entityId: 'exam-geometry',
        entityType: 'exam',
      );

      final logs = await repo.getLogs();
      expect(logs.length, equals(2));
      final ids = logs.map((l) => l.entityId).toSet();
      expect(ids, containsAll(['exam-algebra', 'exam-geometry']));
    });

    test('تنظيف السجلات التاريخية المكررة تلقائياً عند طلب السجلات', () async {
      const examId = 'exam-dup-legacy';

      // محاكاة وجود سجلات مكررة قديمة في قاعدة البيانات
      await db.insert(AppConstants.tableActivityLogs, {
        'id': 'log-1',
        'action_type': 'exam_marks',
        'title': 'رصد درجات قديم 1',
        'description': 'تم رصد 3 طلاب',
        'entity_id': examId,
        'entity_type': 'exam',
        'created_at': DateTime.now().subtract(const Duration(hours: 3)).toIso8601String(),
      });
      await db.insert(AppConstants.tableActivityLogs, {
        'id': 'log-2',
        'action_type': 'exam_marks',
        'title': 'رصد درجات قديم 2',
        'description': 'تم رصد 7 طلاب',
        'entity_id': examId,
        'entity_type': 'exam',
        'created_at': DateTime.now().subtract(const Duration(hours: 1)).toIso8601String(),
      });

      // التحقق من أن قاعدة البيانات فيها 2 قبل التنظيف
      final rawCountResult = await db.rawQuery(
        'SELECT COUNT(*) as count FROM ${AppConstants.tableActivityLogs} WHERE entity_id = ?',
        [examId],
      );
      final rawCount = rawCountResult.first['count'] as int;
      expect(rawCount, equals(2));

      // استدعاء getLogs يقوم بالتنظيف التلقائي
      final logs = await repo.getLogs();
      expect(logs.length, equals(1));
      expect(logs.first.id, equals('log-2'), reason: 'يجب الاحتفاظ بأحدث سجل زمنيًا');
      expect(logs.first.description, contains('7 طلاب'));
    });

    test('ExamsProvider.saveResults يستخدم عدم التكرار', () async {
      final examRepo = ExamRepository();
      final provider = ExamsProvider(
        examRepo: examRepo,
        activityLogRepo: repo,
      );

      const examId = 'provider-exam-1';
      const groupId = 'group-1';

      // إنشاء الامتحان في جدول الامتحانات أولاً
      await examRepo.insert(ExamModel(
        id: examId,
        groupId: groupId,
        name: 'امتحان شهري',
        totalMarks: 20,
        date: DateTime.now(),
      ));

      // حفظ الدرجات مرتين من خلال البروفايدر
      await provider.saveResults(examId, groupId, [
        {'student_id': 's1', 'marks': 18.0},
      ]);
      await provider.saveResults(examId, groupId, [
        {'student_id': 's1', 'marks': 19.0},
        {'student_id': 's2', 'marks': 20.0},
      ]);

      final logs = await repo.getLogs();
      final examLogs = logs.where((l) => l.entityId == examId).toList();
      expect(examLogs.length, equals(1), reason: 'البروفايدر يجب ألا ينشئ أكثر من سجل لنفس الامتحان');
      expect(examLogs.first.description, contains('2 طالب'));
    });
  });
}
