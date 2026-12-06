import 'package:flutter_test/flutter_test.dart';
import 'package:helper/core/utils/mock_data_generator.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  group('🛠️ Developer Testing Controls & Mock Data Tests', () {
    setUp(() async {
      // Ensure clean state before each test
      await MockDataGenerator.clearAllData();
    });

    tearDown(() async {
      await MockDataGenerator.clearAllData();
    });

    test('Should generate fake groups and students correctly', () async {
      final groups = await MockDataGenerator.generateMockGroups(3);
      expect(groups.length, equals(3));
      for (final g in groups) {
        expect(g.name.isNotEmpty, isTrue);
        expect(g.subject?.isNotEmpty ?? false, isTrue);
        expect(g.days.isNotEmpty, isTrue);
      }

      final students = await MockDataGenerator.generateMockStudents(
        count: 8,
        targetGroupIds: groups.map((g) => g.id).toList(),
      );
      expect(students.length, equals(8));
      for (final s in students) {
        expect(s.name.isNotEmpty, isTrue);
        expect(s.groupId.isNotEmpty, isTrue);
        expect(s.phone.isNotEmpty, isTrue);
      }

      final stats = await MockDataGenerator.getDatabaseStats();
      expect(stats['groups'], equals(3));
      expect(stats['students'], equals(8));
    });

    test('Should generate fake notes and financial records', () async {
      // 1. Fake notes
      final notesCount = await MockDataGenerator.generateMockNotes(count: 5);
      expect(notesCount, equals(5));

      // 2. Fake financial records (requires groups & students)
      final groups = await MockDataGenerator.generateMockGroups(2);
      await MockDataGenerator.generateMockStudents(
        count: 6,
        targetGroupIds: groups.map((g) => g.id).toList(),
      );
      final financialCount = await MockDataGenerator.generateMockFinancialRecords(count: 6);
      expect(financialCount, equals(6));

      final stats = await MockDataGenerator.getDatabaseStats();
      expect(stats['notes'], equals(5));
      expect(stats['transactions'], equals(6));
    });

    test('Should inject long names and long notes for edge-case stress testing', () async {
      final longNamesResult = await MockDataGenerator.generateLongNamesScenario(count: 4);
      expect(longNamesResult['students'], equals(4));

      final longNotesCount = await MockDataGenerator.generateLongNotesScenario(count: 3);
      expect(longNotesCount, equals(3));

      final stats = await MockDataGenerator.getDatabaseStats();
      expect(stats['students'], greaterThanOrEqualTo(4));
      expect(stats['notes'], equals(3));
    });

    test('Should clear all data completely on request', () async {
      await MockDataGenerator.generateMockGroups(2);
      await MockDataGenerator.generateMockNotes(count: 3);

      var stats = await MockDataGenerator.getDatabaseStats();
      expect(stats['groups'], greaterThan(0));
      expect(stats['notes'], greaterThan(0));

      // Clear all
      await MockDataGenerator.clearAllData();

      stats = await MockDataGenerator.getDatabaseStats();
      expect(stats['groups'], equals(0));
      expect(stats['students'], equals(0));
      expect(stats['attendance'], equals(0));
      expect(stats['exams'], equals(0));
      expect(stats['payments'], equals(0));
      expect(stats['notes'], equals(0));
      expect(stats['transactions'], equals(0));
      expect(stats['examResults'], equals(0));
      expect(stats['expenses'], equals(0));
      expect(stats['expenseCategories'], equals(0));
      expect(stats['pdfExams'], equals(0));
      expect(stats['trash'], equals(0));
      expect(stats['activityLogs'], equals(0));
    });
  });
}
