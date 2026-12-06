import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:helper/core/constants/app_constants.dart';
import 'package:helper/data/database/database_helper.dart';
import 'package:helper/data/models/group_model.dart';
import 'package:helper/data/models/student_model.dart';
import 'package:helper/data/models/trash_item_model.dart';
import 'package:helper/data/repositories/group_repository.dart';
import 'package:helper/data/repositories/student_repository.dart';
import 'package:helper/data/repositories/trash_repository.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  setUp(() async {
    final db = await DatabaseHelper().database;
    await db.delete(AppConstants.tableTrash);
    await db.delete(AppConstants.tablePaymentTransactions);
    await db.delete(AppConstants.tablePayments);
    await db.delete(AppConstants.tableExamResults);
    await db.delete(AppConstants.tableAttendance);
    await db.delete(AppConstants.tableExams);
    await db.delete(AppConstants.tableStudents);
    await db.delete(AppConstants.tableGroups);
  });

  group('القسم ١٠: سلة المهملات والاحتفاظ لمدة 30 يوماً والاسترجاع الانتقائي', () {
    test('1. نقل العناصر المحذوفة إلى سلة المهملات بدل الحذف المباشر', () async {
      final studentRepo = StudentRepository();
      final groupRepo = GroupRepository();
      final trashRepo = TrashRepository();

      final group = GroupModel(
        id: 'grp-phase10-1',
        name: 'مجموعة اللغة الإنجليزية',
        subject: 'إنجليزي',
        type: GroupType.center,
        monthlyPrice: 200,
        days: const [GroupDay(day: 'الاثنين', time: '16:00')],
        createdAt: DateTime.now(),
      );
      await groupRepo.insert(group);

      final student = StudentModel(
        id: 'std-phase10-1',
        name: 'حازم مصطفى كامل',
        phone: '01055556666',
        parentPhone: '01155556666',
        groupId: group.id,
        level: 1,
        createdAt: DateTime.now(),
      );
      await studentRepo.insert(student);

      // الحذف الناعم للطالب والفصل
      await studentRepo.softDelete(student.id);
      await groupRepo.softDelete(group.id);

      // التحقق من أن العناصر لم تعد في الجداول الرئيسية
      final stdInMain = await studentRepo.getById(student.id);
      expect(stdInMain, isNull);

      final grpInMain = await groupRepo.getById(group.id);
      expect(grpInMain, isNull);

      // التحقق من وجودهما في سلة المهملات
      final trashItems = await trashRepo.getAll();
      expect(trashItems.length, equals(2));
      expect(trashItems.any((i) => i.entityType == 'student' && i.title == 'حازم مصطفى كامل'), isTrue);
      expect(trashItems.any((i) => i.entityType == 'group' && i.title == 'مجموعة اللغة الإنجليزية'), isTrue);
    });

    test('2. حساب مدة الاحتفاظ (30 يوماً) والحذف التلقائي للمنتهي الصلاحية', () async {
      final trashRepo = TrashRepository();

      // عنصر محذوف منذ 5 أيام -> متبقي 25 يوماً
      final itemRecent = TrashItemModel(
        id: 'trash-recent',
        entityType: 'student',
        entityId: 'std-rec',
        title: 'طالب حديث الحذف',
        dataJson: '{"id": "std-rec", "name": "طالب حديث"}',
        deletedAt: DateTime.now().subtract(const Duration(days: 5)),
      );
      await trashRepo.moveToTrash(itemRecent);
      expect(itemRecent.daysRemaining, inInclusiveRange(24, 25));

      // عنصر محذوف منذ 32 يوماً (منتهي الصلاحية > 30 يوم)
      final itemExpired = TrashItemModel(
        id: 'trash-expired',
        entityType: 'student',
        entityId: 'std-exp',
        title: 'طالب قديم منتهي',
        dataJson: '{"id": "std-exp", "name": "طالب قديم"}',
        deletedAt: DateTime.now().subtract(const Duration(days: 32)),
      );
      await trashRepo.moveToTrash(itemExpired);
      expect(itemExpired.daysRemaining, equals(0));

      // تشغيل الحذف التلقائي للمنتهي الصلاحية (يحدث تلقائياً داخل getAll)
      final activeTrash = await trashRepo.getAll();
      expect(activeTrash.length, equals(1));
      expect(activeTrash.first.id, equals('trash-recent'));
    });

    test('3. استرجاع دفعة محددة بانتقائية (Selective Batch Restore) دون استرجاع الكل', () async {
      final trashRepo = TrashRepository();
      final studentRepo = StudentRepository();

      // إضافة 3 طلاب إلى سلة المهملات
      final std1 = TrashItemModel(
        id: 'trash-s1',
        entityType: 'student',
        entityId: 's1',
        title: 'طالب 1',
        dataJson: jsonEncode(StudentModel(
          id: 's1',
          name: 'طالب 1',
          phone: '01000000001',
          parentPhone: '01100000001',
          groupId: 'g1',
          level: 1,
          createdAt: DateTime.now(),
        ).toMap()),
        deletedAt: DateTime.now(),
      );
      final std2 = TrashItemModel(
        id: 'trash-s2',
        entityType: 'student',
        entityId: 's2',
        title: 'طالب 2',
        dataJson: jsonEncode(StudentModel(
          id: 's2',
          name: 'طالب 2',
          phone: '01000000002',
          parentPhone: '01100000002',
          groupId: 'g1',
          level: 1,
          createdAt: DateTime.now(),
        ).toMap()),
        deletedAt: DateTime.now(),
      );
      final std3 = TrashItemModel(
        id: 'trash-s3',
        entityType: 'student',
        entityId: 's3',
        title: 'طالب 3',
        dataJson: jsonEncode(StudentModel(
          id: 's3',
          name: 'طالب 3',
          phone: '01000000003',
          parentPhone: '01100000003',
          groupId: 'g1',
          level: 1,
          createdAt: DateTime.now(),
        ).toMap()),
        deletedAt: DateTime.now(),
      );

      await trashRepo.moveToTrash(std1);
      await trashRepo.moveToTrash(std2);
      await trashRepo.moveToTrash(std3);

      expect((await trashRepo.getAll()).length, equals(3));

      // المعلم اختار استرجاع s1 و s3 فقط وتجاهل s2
      final selectedToRestore = ['trash-s1', 'trash-s3'];
      final restoredCount = await trashRepo.restoreBatch(selectedToRestore);
      expect(restoredCount, equals(2));

      // التحقق من عودة s1 و s3 إلى جدول الطلاب
      final restoredS1 = await studentRepo.getById('s1');
      final restoredS3 = await studentRepo.getById('s3');
      final notRestoredS2 = await studentRepo.getById('s2');

      expect(restoredS1, isNotNull);
      expect(restoredS1!.name, equals('طالب 1'));
      expect(restoredS3, isNotNull);
      expect(restoredS3!.name, equals('طالب 3'));
      expect(notRestoredS2, isNull);

      // التأكد من بقاء s2 فقط داخل سلة المهملات
      final remainingInTrash = await trashRepo.getAll();
      expect(remainingInTrash.length, equals(1));
      expect(remainingInTrash.first.id, equals('trash-s2'));
    });

    test('4. حذف مجموعة مع امتحانات ونتائج ومدفوعات وطلاب مؤرشفين دون تعارض FK ثم استرجاعها (P0-3)', () async {
      final db = await DatabaseHelper().database;
      final groupRepo = GroupRepository();
      final trashRepo = TrashRepository();

      final groupA = GroupModel(
        id: 'grp-fk-a',
        name: 'مجموعة الكيمياء',
        subject: 'كيمياء',
        type: GroupType.center,
        monthlyPrice: 300,
        days: const [GroupDay(day: 'السبت', time: '14:00')],
        createdAt: DateTime.now(),
      );
      final groupB = GroupModel(
        id: 'grp-fk-b',
        name: 'مجموعة الفيزياء',
        subject: 'فيزياء',
        type: GroupType.center,
        monthlyPrice: 300,
        days: const [GroupDay(day: 'الأحد', time: '14:00')],
        createdAt: DateTime.now(),
      );
      await groupRepo.insert(groupA);
      await groupRepo.insert(groupB);

      // طالب تم نقله إلى B لكن له مدفوعات وامتحان مرتبطان بـ A + طالب مؤرشف باقٍ داخل A
      final movedStudent = StudentModel(
        id: 'std-moved',
        name: 'سيف الدين',
        phone: '01011111111',
        parentPhone: '01111111111',
        groupId: groupB.id,
        level: 2,
        createdAt: DateTime.now(),
      );
      final archivedStudent = StudentModel(
        id: 'std-archived',
        name: 'طارق المؤرشف',
        phone: '01022222222',
        parentPhone: '01122222222',
        groupId: groupA.id,
        level: 3,
        status: StudentStatus.archived,
        createdAt: DateTime.now(),
      );
      await db.insert(AppConstants.tableStudents, movedStudent.toMap());
      await db.insert(AppConstants.tableStudents, archivedStudent.toMap());

      await db.insert(AppConstants.tableExams, {
        'id': 'ex-fk-1',
        'group_id': groupA.id,
        'name': 'امتحان الشهر',
        'total_marks': 50.0,
        'date': DateTime.now().toIso8601String(),
      });
      await db.insert(AppConstants.tableExamResults, {
        'id': 'res-fk-1',
        'exam_id': 'ex-fk-1',
        'student_id': movedStudent.id,
        'marks': 45.0,
      });
      await db.insert(AppConstants.tablePayments, {
        'id': 'pay-fk-1',
        'student_id': movedStudent.id,
        'group_id': groupA.id,
        'month': 11,
        'year': 2026,
        'amount': 300.0,
        'total_due': 300.0,
        'type': PaymentType.full.label,
        'date': DateTime.now().toIso8601String(),
      });
      await db.insert(AppConstants.tablePaymentTransactions, {
        'id': 'tx-fk-1',
        'payment_id': 'pay-fk-1',
        'student_id': movedStudent.id,
        'amount': 300.0,
        'date': DateTime.now().toIso8601String(),
        'payment_method': 'cash',
        'note': '',
        'created_at': DateTime.now().toIso8601String(),
      });

      // الحذف الناعم للمجموعة A مع تفعيل foreign_keys=ON يجب ألا يفشل
      await groupRepo.softDelete(groupA.id);
      expect(await groupRepo.getById(groupA.id), isNull);
      expect(await db.query(AppConstants.tableExamResults, where: 'id = ?', whereArgs: ['res-fk-1']), isEmpty);
      expect(await db.query(AppConstants.tablePaymentTransactions, where: 'id = ?', whereArgs: ['tx-fk-1']), isEmpty);

      final trashItems = await trashRepo.getByType('group');
      expect(trashItems.length, 1);

      // استرجاع المجموعة يسترجع كافة الجداول التابعة بسلامة تامة
      final restored = await trashRepo.restore(trashItems.first.id);
      expect(restored, isTrue);
      expect(await groupRepo.getById(groupA.id), isNotNull);
      expect((await db.query(AppConstants.tableStudents, where: 'id = ?', whereArgs: [archivedStudent.id])).length, 1);
      expect((await db.query(AppConstants.tableExamResults, where: 'id = ?', whereArgs: ['res-fk-1'])).length, 1);
      expect((await db.query(AppConstants.tablePaymentTransactions, where: 'id = ?', whereArgs: ['tx-fk-1'])).length, 1);
    });

    test('5. الحذف النهائي للمجموعة من السلة يحذف التوابع بالترتيب الصحيح دون تعارض FK (P0-3)', () async {
      final db = await DatabaseHelper().database;
      final groupRepo = GroupRepository();
      final trashRepo = TrashRepository();

      final group = GroupModel(
        id: 'grp-perm-del',
        name: 'مجموعة الحذف النهائي',
        subject: 'أحياء',
        type: GroupType.center,
        days: const [GroupDay(day: 'الاثنين', time: '18:00')],
        createdAt: DateTime.now(),
      );
      await groupRepo.insert(group);

      await db.insert(AppConstants.tableStudents, {
        'id': 'std-perm-1',
        'name': 'يوسف',
        'group_id': group.id,
        'created_at': DateTime.now().toIso8601String(),
      });
      await db.insert(AppConstants.tableExams, {
        'id': 'ex-perm-1',
        'group_id': group.id,
        'name': 'اختبار',
        'total_marks': 20.0,
        'date': DateTime.now().toIso8601String(),
      });
      await db.insert(AppConstants.tableExamResults, {
        'id': 'er-perm-1',
        'exam_id': 'ex-perm-1',
        'student_id': 'std-perm-1',
        'marks': 19.0,
      });

      final trashItem = TrashItemModel(
        id: 'trash-perm-grp',
        entityType: 'group',
        entityId: group.id,
        title: group.name,
        dataJson: jsonEncode({'group': group.toMap()}),
        deletedAt: DateTime.now(),
      );
      await trashRepo.moveToTrash(trashItem);

      await trashRepo.deletePermanently(trashItem.id);
      expect(await groupRepo.getById(group.id), isNull);
      expect(await db.query(AppConstants.tableExamResults, where: 'id = ?', whereArgs: ['er-perm-1']), isEmpty);
      expect(await db.query(AppConstants.tableTrash, where: 'id = ?', whereArgs: [trashItem.id]), isEmpty);
    });
  });
}
