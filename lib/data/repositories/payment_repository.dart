import 'package:sqflite/sqflite.dart';
import 'package:uuid/uuid.dart';
import '../../core/constants/app_constants.dart';
import '../../core/utils/finance_calculator.dart';
import '../database/database_helper.dart';
import '../models/payment_model.dart';
import '../models/payment_transaction_model.dart';
import '../models/student_model.dart';
import '../models/group_model.dart';

class PaymentRepository {
  static const Uuid _uuid = Uuid();
  final DatabaseHelper _db;

  PaymentRepository({DatabaseHelper? db}) : _db = db ?? DatabaseHelper();

  /// Get all payments for a specific month/year
  Future<List<PaymentModel>> getByMonth(int month, int year) => getByMonthYear(month, year);

  Future<List<PaymentModel>> getByMonthYear(int month, int year) async {
    final rows = await _db.query(
      AppConstants.tablePayments,
      where: 'month = ? AND year = ?',
      whereArgs: [month, year],
    );
    return rows.map(PaymentModel.fromMap).toList();
  }

  /// Get payment for a specific student in a month/year (optional groupId)
  Future<PaymentModel?> getForStudent(
      String studentId, int month, int year, {String? groupId}) async {
    final where = groupId != null
        ? 'student_id = ? AND group_id = ? AND month = ? AND year = ?'
        : 'student_id = ? AND month = ? AND year = ?';
    final whereArgs = groupId != null
        ? [studentId, groupId, month, year]
        : [studentId, month, year];
    final rows = await _db.query(
      AppConstants.tablePayments,
      where: where,
      whereArgs: whereArgs,
    );
    return rows.isEmpty ? null : PaymentModel.fromMap(rows.first);
  }

  /// Get payment for a specific student + group in a month/year
  /// Used when recording a payment for a different month than the displayed one.
  Future<PaymentModel?> getByStudentGroupMonth(
      String studentId, String groupId, int month, int year) async {
    return getForStudent(studentId, month, year, groupId: groupId);
  }

  /// Get payment history for a student
  Future<List<PaymentModel>> getByStudent(String studentId) async {
    final rows = await _db.query(
      AppConstants.tablePayments,
      where: 'student_id = ?',
      whereArgs: [studentId],
      orderBy: 'year DESC, month DESC',
    );
    return rows.map(PaymentModel.fromMap).toList();
  }

  /// Get payments by group for a month
  Future<List<PaymentModel>> getByGroupAndMonth(
      String groupId, int month, int year) async {
    final rows = await _db.query(
      AppConstants.tablePayments,
      where: 'group_id = ? AND month = ? AND year = ?',
      whereArgs: [groupId, month, year],
    );
    return rows.map(PaymentModel.fromMap).toList();
  }

  Future<void> insert(PaymentModel payment) async {
    await _db.insert(AppConstants.tablePayments, payment.toMap());
  }

  Future<void> update(PaymentModel payment) async {
    await _db.update(AppConstants.tablePayments, payment.toMap(), payment.id);
  }

  Future<void> upsert(PaymentModel payment) async {
    final existing = await getForStudent(
        payment.studentId, payment.month, payment.year, groupId: payment.groupId);
    if (existing == null) {
      await insert(payment);
    } else {
      await update(payment.copyWith(id: existing.id));
    }
  }

  /// Execute an atomic payment save along with its transaction record
  ///
  /// FIN-01: حركة السجل (`payment_transactions`) تُكتب **فقط** عند تغيّر رصيد
  /// الطالب فعليًا. الفرق يُحسب داخل معاملة SQLite من القيمة المخزَّنة نفسها
  /// (وليس من الذاكرة) — فإعادة حفظ نفس المبلغ لا تُنتج حركة ثانية في السجل،
  /// يحفظ أو يحدّث صف الدفع داخل معاملة SQLite ويحسب الفرق المعتمد مقابل الرصيد المخزّن.
  Future<({String paymentId, double authoritativeDelta})> _upsertPaymentInsideTxn(
    Transaction txn,
    PaymentModel payment,
  ) async {
    final existingRows = await txn.query(
      AppConstants.tablePayments,
      where: 'student_id = ? AND group_id = ? AND month = ? AND year = ?',
      whereArgs: [payment.studentId, payment.groupId, payment.month, payment.year],
      limit: 1,
    );

    // القيمة المخزَّنة فعليًا — مصدر الحقيقة لحساب الفرق
    final storedAmount = existingRows.isEmpty
        ? 0.0
        : FinanceCalculator.round(
            (existingRows.first['amount'] as num?)?.toDouble() ?? 0.0,
          );
    final targetAmount = (payment.type == PaymentType.unpaid || payment.amount <= 0)
        ? 0.0
        : FinanceCalculator.round(payment.amount);
    final effectiveType = targetAmount == 0.0 ? PaymentType.unpaid : payment.type;

    double effectiveTotalDue = FinanceCalculator.round(payment.totalDue);
    if (effectiveTotalDue <= 0 &&
        await DatabaseHelper.tableExists(txn, AppConstants.tableStudents)) {
      final studentRows = await txn.query(
        AppConstants.tableStudents,
        where: 'id = ?',
        whereArgs: [payment.studentId],
        limit: 1,
      );
      if (studentRows.isNotEmpty) {
        final student = StudentModel.fromMap(studentRows.first);
        GroupModel? group;
        if (payment.groupId.isNotEmpty &&
            await DatabaseHelper.tableExists(txn, AppConstants.tableGroups)) {
          final groupRows = await txn.query(
            AppConstants.tableGroups,
            where: 'id = ?',
            whereArgs: [payment.groupId],
            limit: 1,
          );
          if (groupRows.isNotEmpty) {
            group = GroupModel.fromMap(groupRows.first);
          }
        }
        final isPerSession =
            (group?.isPerSession ?? false) || (student.paymentMode == 'per_session');
        if (!student.isExempt && !isPerSession) {
          if (group != null && group.monthlyPrice > 0) {
            effectiveTotalDue = student.calculateDueAmount(group.monthlyPrice);
          } else if (group == null && existingRows.isNotEmpty) {
            final storedDue = FinanceCalculator.round(
              (existingRows.first['total_due'] as num?)?.toDouble() ?? 0.0,
            );
            if (storedDue > 0) {
              effectiveTotalDue = storedDue;
            }
          }
        }
      }
    }

    // FIN-01: الفرق الحقيقي محسوب من المخزن — إعادة الحفظ بنفس المبلغ ⇒ فرق = 0
    final authoritativeDelta = FinanceCalculator.safeSubtract(targetAmount, storedAmount);

    // تاريخ السداد الحقيقي: لا يتغيّر إذا لم يتغيّر المبلغ (حفظ بلا أثر)
    final storedDate = existingRows.isEmpty
        ? null
        : DateTime.tryParse(existingRows.first['date'] as String? ?? '');
    final effectiveDate = (authoritativeDelta == 0.0 && storedDate != null)
        ? storedDate
        : payment.date;

    final String effectivePaymentId;
    if (existingRows.isEmpty) {
      effectivePaymentId = payment.id;
      await txn.insert(
        AppConstants.tablePayments,
        payment
            .copyWith(
              amount: targetAmount,
              totalDue: effectiveTotalDue,
              type: effectiveType,
              date: effectiveDate,
            )
            .toMap(),
      );
    } else {
      effectivePaymentId = existingRows.first['id'] as String;
      await txn.update(
        AppConstants.tablePayments,
        payment
            .copyWith(
              id: effectivePaymentId,
              amount: targetAmount,
              totalDue: effectiveTotalDue,
              type: effectiveType,
              date: effectiveDate,
            )
            .toMap(),
        where: 'id = ?',
        whereArgs: [effectivePaymentId],
      );
    }

    return (paymentId: effectivePaymentId, authoritativeDelta: authoritativeDelta);
  }

  /// تنسيق تاريخ الحصة المعياري YYYY-MM-DD
  static String formatSessionDate(DateTime date) {
    final y = date.year.toString().padLeft(4, '0');
    final m = date.month.toString().padLeft(2, '0');
    final d = date.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  /// إدراج حركة دفع داخل معاملة مع توافق خلفي إذا كان عمود session_date غير موجود
  Future<void> _insertTransactionInsideTxn(
    Transaction txn,
    PaymentTransactionModel transaction,
  ) async {
    final data = Map<String, dynamic>.from(transaction.toMap());
    if (data.containsKey('session_date')) {
      final hasCol = await DatabaseHelper.tableHasColumn(
        txn,
        AppConstants.tablePaymentTransactions,
        'session_date',
      );
      if (!hasCol) {
        data.remove('session_date');
      }
    }
    await txn.insert(AppConstants.tablePaymentTransactions, data);
  }

  /// بناء شرط SQL لربط حركات الدفع بالحصة والمجموعة بدقة مع التوافق الخلفي للحركات القديمة
  Future<({String whereClause, List<dynamic> whereArgs})>
      _buildSessionTransactionFilter(
    DatabaseExecutor db,
    DateTime sessionDate, {
    String? groupId,
  }) async {
    final sessionStr = formatSessionDate(sessionDate);
    final hasSessionDateCol = await DatabaseHelper.tableHasColumn(
      db,
      AppConstants.tablePaymentTransactions,
      'session_date',
    );

    final clauses = <String>['pt.amount != 0'];
    final args = <dynamic>[];

    if (groupId != null && groupId.isNotEmpty) {
      clauses.add('p.group_id = ?');
      args.add(groupId);
    }

    const legacyNoteCondition =
        "(pt.note LIKE 'دفع حصة%' OR pt.note LIKE 'إلغاء سداد حصة%' OR pt.note LIKE 'حصة %')";

    if (hasSessionDateCol) {
      clauses.add(
        '(pt.session_date = ? OR (pt.session_date IS NULL AND substr(pt.date, 1, 10) = ? AND $legacyNoteCondition))',
      );
      args.addAll([sessionStr, sessionStr]);
    } else {
      clauses.add('(substr(pt.date, 1, 10) = ? AND $legacyNoteCondition)');
      args.add(sessionStr);
    }

    return (
      whereClause: clauses.join(' AND '),
      whereArgs: args,
    );
  }

  /// ويبقى `payments` (رصيد الشهر) و`payment_transactions` (سجل الحركات) متسقين.
  Future<PaymentRecordResult> recordTransaction(
    PaymentModel payment,
    PaymentTransactionModel transaction,
  ) async {
    final db = await _db.database;
    String? savedPaymentId;
    String? savedTxnId;
    double movementAmount = 0.0;

    await db.transaction((txn) async {
      final outcome = await _upsertPaymentInsideTxn(txn, payment);
      savedPaymentId = outcome.paymentId;

      // حركة السجل تُسجَّل فقط عند تغيّر الرصيد — لا تكرار (FIN-01)
      if (outcome.authoritativeDelta != 0.0) {
        final effectiveTxn = transaction.copyWith(
          paymentId: outcome.paymentId,
          amount: outcome.authoritativeDelta,
        );
        await _insertTransactionInsideTxn(txn, effectiveTxn);
        savedTxnId = effectiveTxn.id;
        movementAmount = outcome.authoritativeDelta;
      }
    });

    return PaymentRecordResult(
      paymentId: savedPaymentId ?? payment.id,
      transactionId: savedTxnId,
      movementAmount: movementAmount,
    );
  }

  /// Get all transactions recorded today
  Future<List<Map<String, dynamic>>> getTodayTransactions() async {
    final now = DateTime.now();
    final startOfDay = DateTime(now.year, now.month, now.day).toIso8601String();
    final nextDayStart = DateTime(now.year, now.month, now.day + 1).toIso8601String();

    final db = await _db.database;
    final rows = await db.rawQuery('''
      SELECT t.*, s.name as student_name 
      FROM ${AppConstants.tablePaymentTransactions} t
      LEFT JOIN ${AppConstants.tableStudents} s ON t.student_id = s.id
      WHERE t.date >= ? AND t.date < ? AND t.amount != 0
      ORDER BY t.date DESC
    ''', [startOfDay, nextDayStart]);

    return rows;
  }

  /// Get transaction models for a specific session day (optionally filtered by groupId)
  Future<List<PaymentTransactionModel>> getTransactionsForDay(
    DateTime day, {
    String? groupId,
  }) async {
    final db = await _db.database;
    final filter = await _buildSessionTransactionFilter(
      db,
      day,
      groupId: groupId,
    );

    final rows = await db.rawQuery('''
      SELECT pt.*
      FROM ${AppConstants.tablePaymentTransactions} pt
      INNER JOIN ${AppConstants.tablePayments} p ON pt.payment_id = p.id
      WHERE ${filter.whereClause}
      ORDER BY pt.date DESC, pt.created_at DESC
    ''', filter.whereArgs);

    return rows.map(PaymentTransactionModel.fromMap).toList();
  }

  /// إرجاع صافي المدفوع الفعلي لكل طالب لحصة يوم محدد داخل مجموعة محددة
  Future<Map<String, double>> getSessionNetPaidByStudent(
    DateTime sessionDate, {
    String? groupId,
  }) async {
    final db = await _db.database;
    final filter = await _buildSessionTransactionFilter(
      db,
      sessionDate,
      groupId: groupId,
    );

    final rows = await db.rawQuery('''
      SELECT pt.student_id, COALESCE(SUM(pt.amount), 0) AS net_amount
      FROM ${AppConstants.tablePaymentTransactions} pt
      INNER JOIN ${AppConstants.tablePayments} p ON pt.payment_id = p.id
      WHERE ${filter.whereClause}
      GROUP BY pt.student_id
    ''', filter.whereArgs);

    final result = <String, double>{};
    for (final row in rows) {
      final studentId = row['student_id'] as String?;
      if (studentId == null || studentId.isEmpty) continue;
      final netAmount = FinanceCalculator.round(
        (row['net_amount'] as num?)?.toDouble() ?? 0.0,
      );
      if (netAmount > 0.0) {
        result[studentId] = netAmount;
      }
    }
    return result;
  }

  /// إرجاع إجمالي المبالغ الموجبة المسددة فعليًا لكل طالب في مجموعة بتاريخ محدد
  Future<Map<String, double>> getDailyPositivePaidByStudent({
    required String groupId,
    required DateTime date,
  }) async {
    final db = await _db.database;
    final dateStr =
        '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
    final rows = await db.rawQuery('''
      SELECT t.student_id, SUM(t.amount) AS total_amount
      FROM ${AppConstants.tablePaymentTransactions} t
      INNER JOIN ${AppConstants.tablePayments} p ON t.payment_id = p.id
      WHERE t.date LIKE ? AND p.group_id = ? AND t.amount > 0
      GROUP BY t.student_id
    ''', ['$dateStr%', groupId]);

    final result = <String, double>{};
    for (final row in rows) {
      final studentId = row['student_id'] as String?;
      if (studentId == null || studentId.isEmpty) continue;
      result[studentId] = (row['total_amount'] as num).toDouble();
    }
    return result;
  }

  /// Execute bulk atomic payment saves along with idempotent delta transactions
  Future<List<PaymentRecordResult>> bulkRecordTransactions(
    List<PaymentModel> payments,
    List<PaymentTransactionModel> transactions,
  ) async {
    final db = await _db.database;
    final results = <PaymentRecordResult>[];

    await db.transaction((txn) async {
      final inputIdToOutcome = <String, ({String paymentId, double authoritativeDelta})>{};
      final effectiveIdToOutcome = <String, ({String paymentId, double authoritativeDelta})>{};
      final studentOutcomes = <String, List<({String paymentId, double authoritativeDelta})>>{};
      final remainingDeltaByEffectiveId = <String, double>{};
      final inputIdToIndex = <String, int>{};
      final effectiveIdToIndex = <String, int>{};

      for (final payment in payments) {
        final outcome = await _upsertPaymentInsideTxn(txn, payment);
        final idx = results.length;
        inputIdToOutcome[payment.id] = outcome;
        effectiveIdToOutcome[outcome.paymentId] = outcome;
        studentOutcomes.putIfAbsent(payment.studentId, () => []).add(outcome);
        remainingDeltaByEffectiveId[outcome.paymentId] = outcome.authoritativeDelta;
        inputIdToIndex[payment.id] = idx;
        effectiveIdToIndex[outcome.paymentId] = idx;
        results.add(
          PaymentRecordResult(
            paymentId: outcome.paymentId,
            movementAmount: 0.0,
          ),
        );
      }

      for (final transaction in transactions) {
        final candidatesForStudent = studentOutcomes[transaction.studentId] ?? const [];
        final outcome = inputIdToOutcome[transaction.paymentId] ??
            effectiveIdToOutcome[transaction.paymentId] ??
            (candidatesForStudent.length == 1 ? candidatesForStudent.single : null);
        if (outcome == null) continue;

        final remainingDelta = remainingDeltaByEffectiveId[outcome.paymentId] ?? 0.0;
        if (remainingDelta != 0.0) {
          final effectiveTxn = transaction.copyWith(
            paymentId: outcome.paymentId,
            amount: remainingDelta,
          );
          await _insertTransactionInsideTxn(txn, effectiveTxn);
          remainingDeltaByEffectiveId[outcome.paymentId] = 0.0;

          final matchedPaymentIndex =
              inputIdToIndex[transaction.paymentId] ?? effectiveIdToIndex[outcome.paymentId];
          if (matchedPaymentIndex != null) {
            results[matchedPaymentIndex] = PaymentRecordResult(
              paymentId: outcome.paymentId,
              transactionId: effectiveTxn.id,
              movementAmount: remainingDelta,
            );
          }
        }
      }
    });

    return results;
  }

  Future<void> delete(String id) async {
    await _db.delete(AppConstants.tablePayments, id);
  }

  /// Financial summary for a month: expected vs collected with safe math
  Future<Map<String, double>> getMonthlySummary(int month, int year) async {
    final payments = await getByMonthYear(month, year);
    double expected = 0;
    double collected = 0;

    for (final p in payments) {
      expected = FinanceCalculator.safeAdd(expected, p.totalDue);
      collected = FinanceCalculator.safeAdd(collected, p.amount);
    }

    final remaining = FinanceCalculator.calculateRemaining(expected, collected);

    return {
      'expected': expected,
      'collected': collected,
      'remaining': remaining,
    };
  }

  /// Get students who haven't paid (unpaid) for a given month
  Future<List<String>> getUnpaidStudentIds(int month, int year) async {
    final rows = await _db.query(
      AppConstants.tablePayments,
      where: "month = ? AND year = ? AND type = 'لم يدفع'",
      whereArgs: [month, year],
    );
    return rows.map((r) => r['student_id'] as String).toList();
  }

  static const String _transactionJoinsSql = '''
      FROM ${AppConstants.tablePaymentTransactions} t
      LEFT JOIN ${AppConstants.tableStudents} s ON t.student_id = s.id
      LEFT JOIN ${AppConstants.tablePayments} p ON t.payment_id = p.id
      LEFT JOIN ${AppConstants.tableGroups} g ON g.id = COALESCE(p.group_id, s.group_id)
  ''';

  ({String whereSql, List<dynamic> whereArgs}) _buildTransactionFilter({
    String? searchQuery,
    String? studentId,
    String? groupId,
    String? paymentMethod,
    DateTime? startDate,
    DateTime? endDate,
  }) {
    final whereClauses = <String>['t.amount != 0'];
    final whereArgs = <dynamic>[];

    if (studentId != null && studentId.isNotEmpty) {
      whereClauses.add('t.student_id = ?');
      whereArgs.add(studentId);
    }

    if (groupId != null && groupId.isNotEmpty) {
      whereClauses.add('COALESCE(p.group_id, s.group_id) = ?');
      whereArgs.add(groupId);
    }

    if (paymentMethod != null && paymentMethod.isNotEmpty && paymentMethod != 'all') {
      whereClauses.add('t.payment_method = ?');
      whereArgs.add(paymentMethod);
    }

    if (startDate != null) {
      whereClauses.add('t.date >= ?');
      whereArgs.add(startDate.toIso8601String());
    }

    if (endDate != null) {
      whereClauses.add('t.date <= ?');
      whereArgs.add(endDate.toIso8601String());
    }

    if (searchQuery != null && searchQuery.trim().isNotEmpty) {
      final query = '%${searchQuery.trim().toLowerCase()}%';
      whereClauses.add(
        '(LOWER(s.name) LIKE ? OR s.phone LIKE ? OR s.parent_phone LIKE ? OR LOWER(t.note) LIKE ? OR LOWER(g.name) LIKE ?)',
      );
      whereArgs.addAll([query, query, query, query, query]);
    }

    return (whereSql: whereClauses.join(' AND '), whereArgs: whereArgs);
  }

  /// Get transactions with rich student and group details, supports search, filtering, and pagination
  Future<List<Map<String, dynamic>>> getTransactionsWithDetails({
    String? searchQuery,
    String? studentId,
    String? groupId,
    String? paymentMethod,
    DateTime? startDate,
    DateTime? endDate,
    int limit = 50,
    int offset = 0,
  }) async {
    final db = await _db.database;
    final filter = _buildTransactionFilter(
      searchQuery: searchQuery,
      studentId: studentId,
      groupId: groupId,
      paymentMethod: paymentMethod,
      startDate: startDate,
      endDate: endDate,
    );

    final sql = '''
      SELECT 
        t.id, t.payment_id, t.student_id, t.amount, t.date, t.payment_method, t.note, t.created_at,
        COALESCE(s.name, 'طالب محذوف') AS student_name, 
        COALESCE(s.phone, '') AS student_phone, 
        COALESCE(s.parent_phone, '') AS student_parent_phone,
        COALESCE(p.group_id, s.group_id) AS group_id,
        COALESCE(g.name, 'غير محدد') AS group_name,
        p.month, p.year, p.total_due, p.type AS payment_type
      $_transactionJoinsSql
      WHERE ${filter.whereSql}
      ORDER BY t.date DESC, t.created_at DESC
      LIMIT ? OFFSET ?
    ''';

    return await db.rawQuery(sql, [...filter.whereArgs, limit, offset]);
  }

  /// Get transaction statistics (count and total amount) for given filters
  Future<({int count, double totalAmount})> getTransactionStats({
    String? searchQuery,
    String? studentId,
    String? groupId,
    String? paymentMethod,
    DateTime? startDate,
    DateTime? endDate,
  }) async {
    final db = await _db.database;
    final filter = _buildTransactionFilter(
      searchQuery: searchQuery,
      studentId: studentId,
      groupId: groupId,
      paymentMethod: paymentMethod,
      startDate: startDate,
      endDate: endDate,
    );

    final sql = '''
      SELECT COUNT(*) AS total_count, COALESCE(SUM(t.amount), 0) AS total_amount
      $_transactionJoinsSql
      WHERE ${filter.whereSql}
    ''';

    final res = await db.rawQuery(sql, filter.whereArgs);
    if (res.isEmpty) return (count: 0, totalAmount: 0.0);
    final count = (res.first['total_count'] as num?)?.toInt() ?? 0;
    final total = FinanceCalculator.round((res.first['total_amount'] as num?)?.toDouble() ?? 0.0);
    return (count: count, totalAmount: total);
  }

  /// يحلّل التزامات الطالب الشهرية وتاريخ المدفوعات بدقة لكل من النظام الشهري ونظام الحصة.
  /// يُستخدم بشكل مشترك بين [getStudentFinancialSummary] و[settleStudentArrearsFIFO] لضمان التطابق.
  Future<_StudentObligationsSummary> _analyzeStudentObligations(
    DatabaseExecutor executor,
    String studentId, {
    String? fallbackGroupId,
  }) async {
    final paymentRows = await executor.query(
      AppConstants.tablePayments,
      where: 'student_id = ?',
      whereArgs: [studentId],
      orderBy: 'year DESC, month DESC',
    );
    final payments = paymentRows.map(PaymentModel.fromMap).toList();

    final studentRows = await executor.query(
      AppConstants.tableStudents,
      where: 'id = ?',
      whereArgs: [studentId],
      limit: 1,
    );
    final student = studentRows.isNotEmpty ? StudentModel.fromMap(studentRows.first) : null;

    GroupModel? group;
    final effectiveGroupId = (student != null && student.groupId.isNotEmpty)
        ? student.groupId
        : (fallbackGroupId ?? '');
    if (effectiveGroupId.isNotEmpty) {
      final groupRows = await executor.query(
        AppConstants.tableGroups,
        where: 'id = ?',
        whereArgs: [effectiveGroupId],
        limit: 1,
      );
      if (groupRows.isNotEmpty) {
        group = GroupModel.fromMap(groupRows.first);
      }
    }

    double totalDue = 0.0;
    double totalPaid = 0.0;
    final obligations = <_MonthObligation>[];
    final attendedByMonth = <String, int>{};

    final now = DateTime.now();
    bool isUpToCurrentMonth(int year, int month) =>
        year < now.year || (year == now.year && month <= now.month);

    final isExempt = student?.isExempt ?? false;
    final isPerSession =
        (group?.isPerSession ?? false) || (student?.paymentMode == 'per_session');

    final groupsById = <String, GroupModel>{};
    if (group != null) {
      groupsById[group.id] = group;
    }
    for (final p in payments) {
      if (p.groupId.isNotEmpty && !groupsById.containsKey(p.groupId)) {
        final gRows = await executor.query(
          AppConstants.tableGroups,
          where: 'id = ?',
          whereArgs: [p.groupId],
          limit: 1,
        );
        if (gRows.isNotEmpty) {
          groupsById[p.groupId] = GroupModel.fromMap(gRows.first);
        }
      }
    }

    if (student != null && !isExempt && isPerSession && group != null) {
      final sessionRate = group.effectiveSessionRate;

      if (await DatabaseHelper.tableExists(executor, AppConstants.tableAttendance)) {
        final attRows = await executor.query(
          AppConstants.tableAttendance,
          where: 'student_id = ? AND group_id = ?',
          whereArgs: [studentId, group.id],
          orderBy: 'date DESC',
        );

        final seenDays = <String>{};
        for (final row in attRows) {
          final rawDate = row['date'] as String? ?? '';
          if (rawDate.isEmpty) continue;
          final dayKey = rawDate.length >= 10 ? rawDate.substring(0, 10) : rawDate;
          if (!seenDays.add(dayKey)) continue;

          final status = AttendanceStatusExt.fromLabel(row['status'] as String? ?? 'حاضر');
          if (status == AttendanceStatus.absent ||
              status == AttendanceStatus.excused ||
              status == AttendanceStatus.cancelled) {
            continue;
          }

          final parsedDate = DateTime.tryParse(rawDate) ?? DateTime.tryParse(dayKey);
          if (parsedDate == null) continue;
          final ymKey = '${parsedDate.year}-${parsedDate.month}';
          attendedByMonth[ymKey] = (attendedByMonth[ymKey] ?? 0) + 1;
        }
      }

      final currentGroupPaymentByMonth = <String, PaymentModel>{};
      for (final p in payments) {
        totalPaid = FinanceCalculator.safeAdd(totalPaid, p.amount);
        if (p.groupId == group.id) {
          currentGroupPaymentByMonth['${p.year}-${p.month}'] = p;
        } else {
          // صف سداد سابق لمجموعة أخرى قبل النقل
          final oldGroup = groupsById[p.groupId];
          final priorDue = _resolveRecordedRowDue(
            payment: p,
            student: student,
            rowGroup: oldGroup,
          );
          totalDue = FinanceCalculator.safeAdd(totalDue, priorDue);
          final priorRemaining = FinanceCalculator.calculateRemaining(priorDue, p.amount);
          if (priorRemaining > 0 && isUpToCurrentMonth(p.year, p.month)) {
            obligations.add(_MonthObligation(
              groupId: p.groupId,
              year: p.year,
              month: p.month,
              totalDue: priorDue,
              currentPaid: p.amount,
              existingPaymentId: p.id,
            ));
          }
        }
      }

      final allGroupMonthKeys = <String>{
        ...currentGroupPaymentByMonth.keys,
        ...attendedByMonth.keys,
      };

      for (final ymKey in allGroupMonthKeys) {
        final parts = ymKey.split('-');
        final year = int.parse(parts[0]);
        final month = int.parse(parts[1]);
        final p = currentGroupPaymentByMonth[ymKey];
        final attendedCount = attendedByMonth[ymKey] ?? 0;

        final double monthDue;
        if (attendedCount > 0) {
          monthDue = student.calculateDueAmount(attendedCount * sessionRate);
        } else {
          monthDue = p?.totalDue ?? 0.0;
        }

        final monthPaid = p?.amount ?? 0.0;
        totalDue = FinanceCalculator.safeAdd(totalDue, monthDue);

        if (monthDue > monthPaid && isUpToCurrentMonth(year, month)) {
          obligations.add(_MonthObligation(
            groupId: group.id,
            year: year,
            month: month,
            totalDue: monthDue,
            currentPaid: monthPaid,
            existingPaymentId: p?.id,
          ));
        }
      }
    } else {
      final handledMonths = <String>{};
      for (final p in payments) {
        final rowGroup = groupsById[p.groupId] ?? group;
        final effectiveRowDue = _resolveRecordedRowDue(
          payment: p,
          student: student,
          rowGroup: rowGroup,
        );

        totalDue = FinanceCalculator.safeAdd(totalDue, effectiveRowDue);
        totalPaid = FinanceCalculator.safeAdd(totalPaid, p.amount);

        final rowRemaining =
            FinanceCalculator.calculateRemaining(effectiveRowDue, p.amount);
        if (!isExempt &&
            effectiveRowDue > 0 &&
            rowRemaining > 0 &&
            isUpToCurrentMonth(p.year, p.month)) {
          obligations.add(_MonthObligation(
            groupId: p.groupId,
            year: p.year,
            month: p.month,
            totalDue: effectiveRowDue,
            currentPaid: p.amount,
            existingPaymentId: p.id,
          ));
        }

        if (effectiveRowDue > 0 ||
            p.amount > 0 ||
            (group != null && p.groupId == group.id)) {
          handledMonths.add('${p.year}-${p.month}');
        }
      }

      // Accumulate unrecorded past months since enrollment for monthly students
      if (student != null &&
          !isExempt &&
          !isPerSession &&
          group != null &&
          group.monthlyPrice > 0) {
        var y = student.createdAt.year;
        var m = student.createdAt.month;

        final earliest = DateTime(now.year, now.month - 24, 1);
        if (DateTime(y, m, 1).isBefore(earliest)) {
          y = earliest.year;
          m = earliest.month;
        }

        final monthDue = student.calculateDueAmount(group.monthlyPrice);
        if (monthDue > 0) {
          while (y < now.year || (y == now.year && m <= now.month)) {
            final key = '$y-$m';
            if (!handledMonths.contains(key)) {
              totalDue = FinanceCalculator.safeAdd(totalDue, monthDue);
              obligations.add(_MonthObligation(
                groupId: group.id,
                year: y,
                month: m,
                totalDue: monthDue,
                currentPaid: 0.0,
              ));
            }
            m++;
            if (m > 12) {
              m = 1;
              y++;
            }
          }
        }
      }
    }

    obligations.sort((a, b) {
      final cmpYear = a.year.compareTo(b.year);
      if (cmpYear != 0) return cmpYear;
      return a.month.compareTo(b.month);
    });

    final remaining = FinanceCalculator.calculateRemaining(totalDue, totalPaid);

    return _StudentObligationsSummary(
      payments: payments,
      totalDue: totalDue,
      totalPaid: totalPaid,
      remaining: remaining,
      obligations: obligations,
      attendedByMonth: attendedByMonth,
    );
  }

  /// تسوية متأخرات الطالب بترتيب زمني تصاعدي (الأقدم أولًا - FIFO) داخل معاملة SQLite واحدة.
  ///
  /// يوزع [amount] (أو كامل المتبقي إن كان `null`) على الأشهر غير المسددة أو المسددة جزئيًا
  /// حتى الشهر الحالي، مع تحديث صفوف `payments` وتسجيل حركات `payment_transactions` لكل شهر.
  Future<List<PaymentRecordResult>> settleStudentArrearsFIFO({
    required String studentId,
    double? amount,
    String? groupId,
    DateTime? paymentDate,
    String paymentMethod = 'cash',
    String? note,
  }) async {
    final db = await _db.database;
    final effectiveDate = paymentDate ?? DateTime.now();
    final results = <PaymentRecordResult>[];

    await db.transaction((txn) async {
      final summary = await _analyzeStudentObligations(
        txn,
        studentId,
        fallbackGroupId: groupId,
      );

      double remainingToAllocate = amount != null
          ? FinanceCalculator.round(amount)
          : summary.remaining;

      if (remainingToAllocate <= 0 || summary.obligations.isEmpty) {
        return;
      }

      for (final ob in summary.obligations) {
        if (remainingToAllocate <= 0) break;
        final obRemaining = ob.remaining;
        if (obRemaining <= 0) continue;

        final allocated =
            remainingToAllocate >= obRemaining ? obRemaining : remainingToAllocate;
        final newPaid = FinanceCalculator.safeAdd(ob.currentPaid, allocated);
        final paymentType =
            newPaid >= ob.totalDue ? PaymentType.full : PaymentType.partial;

        final payment = PaymentModel(
          id: ob.existingPaymentId ?? _uuid.v4(),
          studentId: studentId,
          groupId: ob.groupId,
          month: ob.month,
          year: ob.year,
          amount: newPaid,
          totalDue: ob.totalDue,
          type: paymentType,
          date: effectiveDate,
        );

        final outcome = await _upsertPaymentInsideTxn(txn, payment);
        String? savedTxnId;

        if (outcome.authoritativeDelta != 0.0) {
          final monthNote = (note != null && note.trim().isNotEmpty)
              ? '${note.trim()} (${ob.month}/${ob.year})'
              : (paymentType == PaymentType.full
                  ? 'تسوية كامل متبقي شهر ${ob.month}/${ob.year}'
                  : 'تسوية جزئية لشهر ${ob.month}/${ob.year}');

          final txnModel = PaymentTransactionModel(
            id: _uuid.v4(),
            paymentId: outcome.paymentId,
            studentId: studentId,
            amount: outcome.authoritativeDelta,
            date: effectiveDate,
            paymentMethod: paymentMethod,
            note: monthNote,
            createdAt: DateTime.now(),
          );
          await _insertTransactionInsideTxn(txn, txnModel);
          savedTxnId = txnModel.id;
        }

        results.add(PaymentRecordResult(
          paymentId: outcome.paymentId,
          transactionId: savedTxnId,
          movementAmount: outcome.authoritativeDelta,
        ));

        remainingToAllocate =
            FinanceCalculator.safeSubtract(remainingToAllocate, allocated);
      }
    });

    return results;
  }

  /// Comprehensive Student Financial Summary across all months
  Future<Map<String, dynamic>> getStudentFinancialSummary(String studentId) async {
    final db = await _db.database;
    final obligationsSummary = await _analyzeStudentObligations(db, studentId);
    final transRows = await db.query(
      AppConstants.tablePaymentTransactions,
      where: 'student_id = ? AND amount != 0',
      whereArgs: [studentId],
      orderBy: 'date DESC, created_at DESC',
    );
    final transactions = transRows.map(PaymentTransactionModel.fromMap).toList();

    return {
      'payments': obligationsSummary.payments,
      'transactions': transactions,
      'totalDue': obligationsSummary.totalDue,
      'totalPaid': obligationsSummary.totalPaid,
      'remaining': obligationsSummary.remaining,
      'isFullySettled': obligationsSummary.remaining <= 0,
      'attendedSessionsByMonth': obligationsSummary.attendedByMonth,
    };
  }

  /// استخراج المستحق الفعلي لصف شهر مسجّل مسبقاً بشكل متسق مع خصم الطالب ونوع المجموعة
  double _resolveRecordedRowDue({
    required PaymentModel payment,
    required StudentModel? student,
    required GroupModel? rowGroup,
  }) {
    if (student != null && student.isExempt) return 0.0;
    if (payment.totalDue > 0) return payment.totalDue;

    final isRowPerSession =
        (rowGroup?.isPerSession ?? false) || (student?.paymentMode == 'per_session');
    if (!isRowPerSession &&
        student != null &&
        rowGroup != null &&
        rowGroup.monthlyPrice > 0) {
      return student.calculateDueAmount(rowGroup.monthlyPrice);
    }
    return 0.0;
  }

  /// استعلام مجمَّع (دفعة واحدة بدون N+1) لحساب المتأخرات السابقة لكل طالب نشط
  /// عن جميع الأشهر الأقدم من ([beforeMonth], [beforeYear]).
  Future<Map<String, double>> getPriorArrearsByStudent({
    required int beforeMonth,
    required int beforeYear,
    int maxLookbackMonths = 24,
  }) async {
    final db = await _db.database;
    if (!await DatabaseHelper.tableExists(db, AppConstants.tableStudents) ||
        !await DatabaseHelper.tableExists(db, AppConstants.tableGroups)) {
      return const {};
    }

    final groupRows = await db.query(AppConstants.tableGroups);
    final groupsById = <String, GroupModel>{
      for (final row in groupRows)
        if ((row['id'] as String?)?.isNotEmpty == true)
          row['id'] as String: GroupModel.fromMap(row),
    };

    final studentRows = await db.query(
      AppConstants.tableStudents,
      where: 'status = ?',
      whereArgs: [AppConstants.statusActive],
    );
    final activeStudents = studentRows.map(StudentModel.fromMap).toList();
    if (activeStudents.isEmpty) return const {};

    final priorPaymentRows =
        await DatabaseHelper.tableExists(db, AppConstants.tablePayments)
            ? await db.query(
                AppConstants.tablePayments,
                where: 'year < ? OR (year = ? AND month < ?)',
                whereArgs: [beforeYear, beforeYear, beforeMonth],
              )
            : const <Map<String, dynamic>>[];

    final paymentsByStudent = <String, List<PaymentModel>>{};
    for (final row in priorPaymentRows) {
      final p = PaymentModel.fromMap(row);
      paymentsByStudent.putIfAbsent(p.studentId, () => []).add(p);
    }

    final hasAnyPerSession = activeStudents.any((s) {
      if (s.isExempt) return false;
      final g = groupsById[s.groupId];
      return (g?.isPerSession ?? false) || s.paymentMode == 'per_session';
    });

    final beforeBoundary =
        '$beforeYear-${beforeMonth.toString().padLeft(2, '0')}-01';
    final attendedByStudentGroupMonth =
        <String, Map<String, Map<String, int>>>{};
    if (hasAnyPerSession &&
        await DatabaseHelper.tableExists(db, AppConstants.tableAttendance)) {
      final attRows = await db.query(
        AppConstants.tableAttendance,
        where: 'date < ?',
        whereArgs: [beforeBoundary],
      );
      final seenKeys = <String>{};
      for (final row in attRows) {
        final studentId = row['student_id'] as String?;
        final groupId = row['group_id'] as String?;
        final rawDate = row['date'] as String? ?? '';
        if (studentId == null ||
            studentId.isEmpty ||
            groupId == null ||
            groupId.isEmpty ||
            rawDate.isEmpty) {
          continue;
        }
        final dayKey = rawDate.length >= 10 ? rawDate.substring(0, 10) : rawDate;
        if (!seenKeys.add('$studentId|$groupId|$dayKey')) continue;

        final status = AttendanceStatusExt.fromLabel(
          row['status'] as String? ?? 'حاضر',
        );
        if (status == AttendanceStatus.absent ||
            status == AttendanceStatus.excused ||
            status == AttendanceStatus.cancelled) {
          continue;
        }

        final parsedDate =
            DateTime.tryParse(rawDate) ?? DateTime.tryParse(dayKey);
        if (parsedDate == null) continue;
        if (parsedDate.year > beforeYear ||
            (parsedDate.year == beforeYear && parsedDate.month >= beforeMonth)) {
          continue;
        }
        final ymKey = '${parsedDate.year}-${parsedDate.month}';
        final byGroup =
            attendedByStudentGroupMonth.putIfAbsent(studentId, () => {});
        final byMonth = byGroup.putIfAbsent(groupId, () => {});
        byMonth[ymKey] = (byMonth[ymKey] ?? 0) + 1;
      }
    }

    final prevMonthYear = beforeMonth == 1 ? beforeYear - 1 : beforeYear;
    final prevMonth = beforeMonth == 1 ? 12 : beforeMonth - 1;
    final earliestCutoff =
        DateTime(prevMonthYear, prevMonth - (maxLookbackMonths - 1), 1);

    final result = <String, double>{};

    for (final student in activeStudents) {
      if (student.isExempt) continue;
      final group = groupsById[student.groupId];
      final isPerSession =
          (group?.isPerSession ?? false) || student.paymentMode == 'per_session';
      final studentPayments =
          paymentsByStudent[student.id] ?? const <PaymentModel>[];

      double studentArrears = 0.0;

      if (isPerSession && group != null) {
        final sessionRate = group.effectiveSessionRate;
        final attByMonth =
            attendedByStudentGroupMonth[student.id]?[group.id] ??
                const <String, int>{};
        final currentGroupPaymentByMonth = <String, PaymentModel>{};

        for (final p in studentPayments) {
          if (p.groupId == group.id) {
            currentGroupPaymentByMonth['${p.year}-${p.month}'] = p;
          } else {
            final oldGroup = groupsById[p.groupId];
            final priorDue = _resolveRecordedRowDue(
              payment: p,
              student: student,
              rowGroup: oldGroup,
            );
            studentArrears = FinanceCalculator.safeAdd(
              studentArrears,
              FinanceCalculator.calculateRemaining(priorDue, p.amount),
            );
          }
        }

        final allKeys = <String>{
          ...currentGroupPaymentByMonth.keys,
          ...attByMonth.keys,
        };
        for (final ymKey in allKeys) {
          final p = currentGroupPaymentByMonth[ymKey];
          final attendedCount = attByMonth[ymKey] ?? 0;
          final double monthDue;
          if (attendedCount > 0) {
            monthDue = student.calculateDueAmount(attendedCount * sessionRate);
          } else {
            monthDue = p?.totalDue ?? 0.0;
          }
          studentArrears = FinanceCalculator.safeAdd(
            studentArrears,
            FinanceCalculator.calculateRemaining(monthDue, p?.amount ?? 0.0),
          );
        }
      } else {
        final handledMonths = <String>{};
        for (final p in studentPayments) {
          final rowGroup = groupsById[p.groupId] ?? group;
          final effectiveDue = _resolveRecordedRowDue(
            payment: p,
            student: student,
            rowGroup: rowGroup,
          );
          studentArrears = FinanceCalculator.safeAdd(
            studentArrears,
            FinanceCalculator.calculateRemaining(effectiveDue, p.amount),
          );

          if (effectiveDue > 0 ||
              p.amount > 0 ||
              (group != null && p.groupId == group.id)) {
            handledMonths.add('${p.year}-${p.month}');
          }
        }

        if (group != null && group.monthlyPrice > 0) {
          final monthDue = student.calculateDueAmount(group.monthlyPrice);
          if (monthDue > 0) {
            var y = student.createdAt.year;
            var m = student.createdAt.month;
            if (DateTime(y, m, 1).isBefore(earliestCutoff)) {
              y = earliestCutoff.year;
              m = earliestCutoff.month;
            }

            while (y < beforeYear || (y == beforeYear && m < beforeMonth)) {
              final key = '$y-$m';
              if (!handledMonths.contains(key)) {
                studentArrears = FinanceCalculator.safeAdd(studentArrears, monthDue);
              }
              m++;
              if (m > 12) {
                m = 1;
                y++;
              }
            }
          }
        }
      }

      final rounded = FinanceCalculator.round(studentArrears);
      if (rounded > 0) {
        result[student.id] = rounded;
      }
    }

    return result;
  }
}

class _MonthObligation {
  final String groupId;
  final int year;
  final int month;
  final double totalDue;
  final double currentPaid;
  final String? existingPaymentId;

  const _MonthObligation({
    required this.groupId,
    required this.year,
    required this.month,
    required this.totalDue,
    required this.currentPaid,
    this.existingPaymentId,
  });

  double get remaining =>
      FinanceCalculator.calculateRemaining(totalDue, currentPaid);
}

class _StudentObligationsSummary {
  final List<PaymentModel> payments;
  final double totalDue;
  final double totalPaid;
  final double remaining;
  final List<_MonthObligation> obligations;
  final Map<String, int> attendedByMonth;

  const _StudentObligationsSummary({
    required this.payments,
    required this.totalDue,
    required this.totalPaid,
    required this.remaining,
    required this.obligations,
    required this.attendedByMonth,
  });
}

/// نتيجة تنفيذ حركة سداد داخل معاملة SQLite واحدة.
///
/// [movementAmount] هو الفرق الحقيقي بين الرصيد المخزَّن والرصيد الجديد.
/// قيمة `0.0` ⇦ لم تتغيّر حالة السداد ⇒ لم تُكتب حركة في سجل الحركات (FIN-01).
class PaymentRecordResult {
  final String paymentId;
  final String? transactionId;
  final double movementAmount;

  const PaymentRecordResult({
    required this.paymentId,
    this.transactionId,
    required this.movementAmount,
  });

  /// هل كُتبت حركة جديدة في سجل الحركات؟
  bool get hasMovement => movementAmount != 0.0;
}
