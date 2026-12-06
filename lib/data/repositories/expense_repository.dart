import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite/sqflite.dart';
import '../../core/constants/app_constants.dart';
import '../../core/utils/app_logger.dart';
import '../database/database_helper.dart';
import '../models/expense_model.dart';

class ExpenseRepository {
  static const String legacyCustomCategoriesPrefsKey = 'custom_expense_categories_v1';
  static const String _categoriesMigratedPrefsKey = 'custom_expense_categories_migrated_v1';

  final DatabaseHelper _db;

  ExpenseRepository({DatabaseHelper? db}) : _db = db ?? DatabaseHelper();

  Future<int> insert(ExpenseModel expense) async {
    try {
      final db = await _db.database;
      final result = await db.insert(
        AppConstants.tableExpenses,
        expense.toMap(),
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
      return result;
    } catch (e, stack) {
      AppLogger.e('Failed to insert expense: ${expense.title}', tag: 'ExpenseRepository', error: e, stackTrace: stack);
      rethrow;
    }
  }

  Future<int> update(ExpenseModel expense) async {
    try {
      final db = await _db.database;
      final result = await db.update(
        AppConstants.tableExpenses,
        expense.toMap(),
        where: 'id = ?',
        whereArgs: [expense.id],
      );
      return result;
    } catch (e, stack) {
      AppLogger.e('Failed to update expense: ${expense.id}', tag: 'ExpenseRepository', error: e, stackTrace: stack);
      rethrow;
    }
  }

  Future<int> delete(String id) async {
    try {
      final db = await _db.database;
      final result = await db.delete(
        AppConstants.tableExpenses,
        where: 'id = ?',
        whereArgs: [id],
      );
      return result;
    } catch (e, stack) {
      AppLogger.e('Failed to delete expense: $id', tag: 'ExpenseRepository', error: e, stackTrace: stack);
      rethrow;
    }
  }

  Future<List<ExpenseModel>> getByMonth(int month, int year) async {
    try {
      final db = await _db.database;
      final start = '$year-${month.toString().padLeft(2, '0')}-01';
      final endMonth = month == 12 ? 1 : month + 1;
      final endYear = month == 12 ? year + 1 : year;
      final end = '$endYear-${endMonth.toString().padLeft(2, '0')}-01';

      final res = await db.query(
        AppConstants.tableExpenses,
        where: 'date >= ? AND date < ?',
        whereArgs: [start, end],
        orderBy: 'date DESC, created_at DESC',
      );
      return res.map((m) => ExpenseModel.fromMap(m)).toList();
    } catch (e, stack) {
      AppLogger.e('Failed to get expenses for month: $month/$year', tag: 'ExpenseRepository', error: e, stackTrace: stack);
      return [];
    }
  }

  Future<List<ExpenseModel>> getTodayExpenses() async {
    try {
      final db = await _db.database;
      final now = DateTime.now();
      final todayStr = '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
      
      final res = await db.query(
        AppConstants.tableExpenses,
        where: "substr(date, 1, 10) = ?",
        whereArgs: [todayStr],
        orderBy: 'created_at DESC',
      );
      return res.map((m) => ExpenseModel.fromMap(m)).toList();
    } catch (e, stack) {
      AppLogger.e('Failed to get today expenses', tag: 'ExpenseRepository', error: e, stackTrace: stack);
      return [];
    }
  }

  Future<List<ExpenseModel>> getAll() async {
    try {
      final db = await _db.database;
      final res = await db.query(
        AppConstants.tableExpenses,
        orderBy: 'date DESC',
      );
      return res.map((m) => ExpenseModel.fromMap(m)).toList();
    } catch (e, stack) {
      AppLogger.e('Failed to get all expenses', tag: 'ExpenseRepository', error: e, stackTrace: stack);
      return [];
    }
  }

  Future<double> getTotalForMonth(int month, int year) async {
    final list = await getByMonth(month, year);
    return list.fold<double>(0.0, (sum, item) => sum + item.amount);
  }

  Future<void> _ensureCategoriesTable(DatabaseExecutor db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS ${AppConstants.tableExpenseCategories} (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT UNIQUE NOT NULL,
        created_at TEXT
      )
    ''');
  }

  Future<void> _migrateLegacyCategoriesIfNeeded(Database db) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final alreadyMigrated = prefs.getBool(_categoriesMigratedPrefsKey) ?? false;
      final legacy = prefs.getStringList(legacyCustomCategoriesPrefsKey);

      if (alreadyMigrated && (legacy == null || legacy.isEmpty)) {
        return;
      }

      if (legacy != null && legacy.isNotEmpty) {
        final nowIso = DateTime.now().toIso8601String();
        await db.transaction((txn) async {
          for (final rawName in legacy) {
            final trimmed = rawName.trim();
            if (trimmed.isEmpty) continue;
            await txn.insert(
              AppConstants.tableExpenseCategories,
              {
                'name': trimmed,
                'created_at': nowIso,
              },
              conflictAlgorithm: ConflictAlgorithm.ignore,
            );
          }
        });
        await prefs.remove(legacyCustomCategoriesPrefsKey);
      }

      await prefs.setBool(_categoriesMigratedPrefsKey, true);
    } catch (e) {
      AppLogger.w('Legacy expense categories migration skipped', tag: 'ExpenseRepository', error: e);
    }
  }

  /// استرجاع تصنيفات المصروفات المخصصة مع ترحيل لمرة واحدة من SharedPreferences
  Future<List<String>> getCustomCategories() async {
    try {
      final db = await _db.database;
      await _ensureCategoriesTable(db);
      await _migrateLegacyCategoriesIfNeeded(db);

      final rows = await db.query(
        AppConstants.tableExpenseCategories,
        columns: ['name'],
        orderBy: 'id ASC',
      );
      return rows
          .map((r) => (r['name'] as String? ?? '').trim())
          .where((name) => name.isNotEmpty)
          .toList();
    } catch (e) {
      AppLogger.w('Failed to get custom expense categories', tag: 'ExpenseRepository', error: e);
      return [];
    }
  }

  /// إضافة تصنيف مصروف مخصص في قاعدة البيانات مع تجاهل التكرار بأمان
  Future<void> addCustomCategory(String name) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return;

    try {
      final db = await _db.database;
      await _ensureCategoriesTable(db);
      await db.insert(
        AppConstants.tableExpenseCategories,
        {
          'name': trimmed,
          'created_at': DateTime.now().toIso8601String(),
        },
        conflictAlgorithm: ConflictAlgorithm.ignore,
      );
    } catch (e, stack) {
      AppLogger.e('Failed to add custom expense category: $trimmed', tag: 'ExpenseRepository', error: e, stackTrace: stack);
    }
  }

  /// حذف تصنيف مصروف مخصص بالاسم
  Future<void> deleteCustomCategory(String name) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return;

    try {
      final db = await _db.database;
      await _ensureCategoriesTable(db);
      await db.delete(
        AppConstants.tableExpenseCategories,
        where: 'name = ?',
        whereArgs: [trimmed],
      );
    } catch (e, stack) {
      AppLogger.e('Failed to delete custom expense category: $trimmed', tag: 'ExpenseRepository', error: e, stackTrace: stack);
    }
  }
}
