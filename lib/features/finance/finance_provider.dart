import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';
import '../../data/models/group_model.dart';
import '../../data/models/payment_model.dart';
import '../../data/models/payment_transaction_model.dart';
import '../../data/models/student_model.dart';
import '../../data/models/expense_model.dart';
import '../../data/repositories/activity_log_repository.dart';
import '../../data/repositories/group_repository.dart';
import '../../data/repositories/payment_repository.dart';
import '../../data/repositories/student_repository.dart';
import '../../data/repositories/expense_repository.dart';
import '../../data/repositories/attendance_repository.dart';
import '../../data/models/attendance_model.dart';
import '../../core/constants/app_constants.dart';
import '../../core/utils/app_logger.dart';
import '../../core/utils/finance_calculator.dart';

/// نتيجة محاولة تسجيل سداد — تُستخدم في الواجهة لعرض رسالة دقيقة للمعلم.
enum PaymentSaveResult {
  /// سُجِّلت حركة جديدة وتحديث رصيد الشهر.
  recorded,

  /// المبلغ مطابق للمحصل بالفعل — لم تتغيّر حالة السداد ولم تُكتب حركة جديدة (FIN-01).
  unchanged,

  /// توجد عملية جارية لنفس الطالب — تم تجاهل الطلب (نقرة مزدوجة).
  blocked,
}

class GroupPaymentSummary {
  final String groupId;
  final String groupName;
  final String paymentMode;
  final double monthlyPrice;
  final double sessionPrice;
  final List<StudentPaymentStatus> studentStatuses;

  GroupPaymentSummary({
    required this.groupId,
    required this.groupName,
    this.paymentMode = 'monthly',
    required this.monthlyPrice,
    this.sessionPrice = 0,
    required this.studentStatuses,
  });

  double get basePrice => paymentMode == 'per_session' ? sessionPrice : monthlyPrice;

  double get expected => FinanceCalculator.round(
      studentStatuses.fold(0.0, (sum, s) => sum + s.effectiveDue(basePrice)));
  double get collected => FinanceCalculator.round(
      studentStatuses.fold(0.0, (sum, s) => sum + s.amountPaid));
  double get remaining => FinanceCalculator.calculateRemaining(expected, collected);
  double get collectionRate => FinanceCalculator.calculateCollectionRate(expected, collected);

  int get paidCount => studentStatuses.where((s) => s.isPaid(basePrice)).length;

  int get unpaidCount => studentStatuses.where((s) => !s.isPaid(basePrice)).length;

  int get totalCount => studentStatuses.length;
}

class StudentPaymentStatus {
  final StudentModel student;
  PaymentType paymentType;
  double amountPaid;
  String? paymentId;
  int attendedSessionsCount;
  double? customDue;

  /// إجمالي المستحق كما هو **مسجَّل فعليًا** في جدول `payments`.
  /// `null` = لا يوجد سجل دفع لهذا الطالب في الشهر المعروض.
  double? storedTotalDue;

  /// تاريخ السداد كما هو **مسجَّل فعليًا** في جدول `payments`.
  DateTime? storedPaymentDate;

  /// إجمالي المتأخرات السابقة عن الأشهر الأقدم من الشهر المعروض (يُحسب باستعلام مجمّع واحد).
  double priorArrears;

  StudentPaymentStatus({
    required this.student,
    required this.paymentType,
    required this.amountPaid,
    this.paymentId,
    this.attendedSessionsCount = 0,
    this.customDue,
    this.storedTotalDue,
    this.storedPaymentDate,
    this.priorArrears = 0.0,
  });

  double effectiveDue(double basePrice) {
    if (student.isExempt) return 0.0;
    if (customDue != null) return customDue!;
    return student.calculateDueAmount(basePrice);
  }

  double remaining(double basePrice) =>
      FinanceCalculator.calculateRemaining(effectiveDue(basePrice), amountPaid);

  bool isPaid(double basePrice) {
    if (student.isExempt) return true;
    final due = effectiveDue(basePrice);
    if (due == 0) return true;
    if (customDue != null) {
      return amountPaid >= due;
    }
    return paymentType == PaymentType.full || amountPaid >= due;
  }
}

class FinanceProvider extends ChangeNotifier {
  final PaymentRepository _paymentRepo;
  final GroupRepository _groupRepo;
  final StudentRepository _studentRepo;
  final ActivityLogRepository _activityLogRepo;
  final ExpenseRepository _expenseRepo;
  final AttendanceRepository _attendanceRepo;
  final _uuid = const Uuid();

  FinanceProvider({
    PaymentRepository? paymentRepo,
    GroupRepository? groupRepo,
    StudentRepository? studentRepo,
    ActivityLogRepository? activityLogRepo,
    ExpenseRepository? expenseRepo,
    AttendanceRepository? attendanceRepo,
  })  : _paymentRepo = paymentRepo ?? PaymentRepository(),
        _groupRepo = groupRepo ?? GroupRepository(),
        _studentRepo = studentRepo ?? StudentRepository(),
        _activityLogRepo = activityLogRepo ?? ActivityLogRepository(),
        _expenseRepo = expenseRepo ?? ExpenseRepository(),
        _attendanceRepo = attendanceRepo ?? AttendanceRepository();

  int _month = DateTime.now().month;
  int _year = DateTime.now().year;
  List<GroupModel> _groups = [];
  String? _selectedGroupId;
  List<GroupPaymentSummary> _summaries = [];
  List<ExpenseModel> _expenses = [];
  Map<String, double> _priorArrearsByStudent = const {};
  double _archivedOrPausedCollected = 0.0;
  bool _loading = false;
  String? _errorMessage;

  // Concurrency lock to prevent duplicate financial operations from repeated taps
  final Set<String> _pendingOperations = {};

  List<GroupModel> get groups => _groups;
  String? get selectedGroupId => _selectedGroupId;
  List<GroupPaymentSummary> get summaries => _summaries;
  Map<String, double> get priorArrearsByStudent => _priorArrearsByStudent;
  double priorArrearsForStudent(String studentId) =>
      _priorArrearsByStudent[studentId] ?? 0.0;

  List<ExpenseModel> get expenses => _expenses;
  double get totalExpenses => FinanceCalculator.round(
      _expenses.fold(0.0, (sum, e) => sum + e.amount));
  double get netProfit => FinanceCalculator.safeSubtract(totalCollected, totalExpenses);

  bool get loading => _loading;
  String? get errorMessage => _errorMessage;
  int get month => _month;
  int get year => _year;

  bool isProcessing(String studentId, [String? groupId]) {
    final key = '$studentId-${groupId ?? ""}';
    return _pendingOperations.contains(key);
  }

  void filterByGroup(String? groupId) {
    _selectedGroupId = groupId;
    notifyListeners();
  }

  double get totalExpected => FinanceCalculator.round(
      _summaries.fold(0.0, (sum, g) => sum + g.expected));

  /// إجمالي المحصل من الطلاب النشطين في المجموعات النشطة فقط.
  double get activeCollected => FinanceCalculator.round(
      _summaries.fold(0.0, (sum, g) => sum + g.collected));

  /// المحصل التاريخي الإضافي من الطلاب المؤرشفين أو المجموعات المتوقفة/المنتهية.
  double get archivedOrPausedCollected => _archivedOrPausedCollected;

  /// إجمالي المحصل الفعلي للشهر كاملًا (شاملًا الطلاب المؤرشفين والمجموعات المتوقفة/المنتهية).
  double get totalCollected =>
      FinanceCalculator.safeAdd(activeCollected, _archivedOrPausedCollected);

  /// إجمالي المتبقي غير المدفوع للطلاب النشطين في المجموعات النشطة.
  double get totalRemaining => FinanceCalculator.round(
        _summaries.fold(
          0.0,
          (sum, g) =>
              sum +
              g.studentStatuses.fold(
                0.0,
                (sSum, s) => sSum + s.remaining(g.basePrice),
              ),
        ),
      );

  double get overallRate =>
      FinanceCalculator.calculateCollectionRate(totalExpected, totalCollected);

  Future<void> loadPayments() async {
    await loadForMonth(_month, _year);
  }

  Future<void> loadForMonth(int month, int year) async {
    _month = month;
    _year = year;
    await _reload();
  }

  Future<void> _reload() async {
    _loading = true;
    notifyListeners();
    try {
      _expenses = await _expenseRepo.getByMonth(_month, _year);
      final groups = await _groupRepo.getActive();
      _groups = groups;
      final allMonthPayments = await _paymentRepo.getByMonthYear(_month, _year);
      final priorArrearsMap = await _paymentRepo.getPriorArrearsByStudent(
        beforeMonth: _month,
        beforeYear: _year,
      );
      _priorArrearsByStudent = priorArrearsMap;
      final paymentsByGroup = <String, Map<String, PaymentModel>>{};
      for (final p in allMonthPayments) {
        paymentsByGroup.putIfAbsent(p.groupId, () => {})[p.studentId] = p;
      }

      final summaries = <GroupPaymentSummary>[];

      for (final group in groups) {
        final students = await _studentRepo.getByGroup(group.id);
        final paymentMap = paymentsByGroup[group.id] ?? const <String, PaymentModel>{};

        // If group or any student is per-session, fetch attendance records
        final isGroupPerSession = group.paymentMode == 'per_session';
        final hasPerSessionStudent =
            isGroupPerSession || students.any((s) => s.paymentMode == 'per_session');
        final groupAttendance = hasPerSessionStudent
            ? await _attendanceRepo.getByGroupAndMonth(group.id, _month, _year)
            : const <AttendanceModel>[];

        final statuses = students.map((s) {
          final payment = paymentMap[s.id];
          final isStudentPerSession = isGroupPerSession || s.paymentMode == 'per_session';
          
          int attendedCount = 0;
          double? customDue;

          if (isStudentPerSession) {
            final presentRecords = groupAttendance.where((a) =>
                a.studentId == s.id &&
                a.status != AttendanceStatus.absent &&
                a.status != AttendanceStatus.excused &&
                a.status != AttendanceStatus.cancelled);
            attendedCount = presentRecords.length;
            final sessionRate = group.effectiveSessionRate;
            customDue = s.calculateDueAmount(attendedCount * sessionRate);
          }

          return StudentPaymentStatus(
            student: s,
            paymentType: payment?.type ?? PaymentType.unpaid,
            amountPaid: payment?.amount ?? 0,
            paymentId: payment?.id,
            attendedSessionsCount: attendedCount,
            customDue: customDue,
            storedTotalDue: payment?.totalDue,
            storedPaymentDate: payment?.date,
            priorArrears: priorArrearsMap[s.id] ?? 0.0,
          );
        }).toList();

        summaries.add(GroupPaymentSummary(
          groupId: group.id,
          groupName: group.name,
          paymentMode: group.paymentMode,
          monthlyPrice: group.monthlyPrice,
          sessionPrice: group.sessionPrice,
          studentStatuses: statuses,
        ));
      }

      final activeCollectedSum = FinanceCalculator.round(
        summaries.fold(0.0, (sum, g) => sum + g.collected),
      );
      final allCollectedSum = FinanceCalculator.round(
        allMonthPayments.fold(0.0, (sum, p) => sum + p.amount),
      );
      _archivedOrPausedCollected = FinanceCalculator.round(
        (allCollectedSum - activeCollectedSum).clamp(0.0, double.infinity),
      );

      _summaries = summaries;
      _errorMessage = null;
    } catch (e, stack) {
      _errorMessage = 'حدث خطأ أثناء تحميل البيانات المالية';
      AppLogger.e('Failed to reload finance summaries for $_month/$_year', tag: 'FinanceProvider', error: e, stackTrace: stack);
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  Future<void> addExpense(ExpenseModel expense) async {
    await _expenseRepo.insert(expense);
    await _reloadExpenses();
    _activityLogRepo.log(
      actionType: 'expense_add',
      title: 'إضافة مصروف',
      description: 'تم تسجيل مصروف بقيمة ${expense.amount.toInt()} ج (${expense.title})',
      entityId: expense.id,
      entityType: 'expense',
    );
  }

  Future<void> updateExpense(ExpenseModel expense) async {
    await _expenseRepo.update(expense);
    await _reloadExpenses();
    _activityLogRepo.log(
      actionType: 'expense_update',
      title: 'تعديل مصروف',
      description: 'تم تعديل مصروف "${expense.title}"',
      entityId: expense.id,
      entityType: 'expense',
    );
  }

  Future<void> deleteExpense(String id) async {
    await _expenseRepo.delete(id);
    await _reloadExpenses();
    _activityLogRepo.log(
      actionType: 'expense_delete',
      title: 'حذف مصروف',
      description: 'تم حذف مصروف من السجل',
      entityId: id,
      entityType: 'expense',
    );
  }

  Future<void> _reloadExpenses() async {
    _expenses = await _expenseRepo.getByMonth(_month, _year);
    notifyListeners();
  }

  /// Direct precise payment setter (full, partial or unpaid) without delta drift.
  /// [overrideMonth] and [overrideYear] allow recording a payment for a different
  /// month than the one currently displayed (e.g. paying August while viewing September).
  /// Direct precise payment setter (full, partial or unpaid) without delta drift.
  /// [overrideMonth] and [overrideYear] allow recording a payment for a different
  /// month than the one currently displayed (e.g. paying August while viewing September).
  Future<PaymentSaveResult> setPaymentExact({
    required String studentId,
    required String groupId,
    required PaymentType type,
    required double totalDue,
    required double exactAmountPaid,
    int? overrideMonth,
    int? overrideYear,
    DateTime? paymentDate,
    DateTime? sessionDate,
    String paymentMethod = 'cash',
    String? note,
  }) async {
    final targetMonth = overrideMonth ?? _month;
    final targetYear = overrideYear ?? _year;
    final lockKey = '$studentId-$groupId-$targetMonth-$targetYear';

    // 1. Anti-duplicate lock check
    if (_pendingOperations.contains(lockKey)) {
      AppLogger.w('Duplicate payment tap blocked for $lockKey', tag: 'FinanceProvider');
      return PaymentSaveResult.blocked;
    }
    _pendingOperations.add(lockKey);
    _pendingOperations.add('$studentId-$groupId');

    // 2. Safe monetary rounding
    var safeDue = FinanceCalculator.round(totalDue);
    final safePaid = FinanceCalculator.round(exactAmountPaid);
    final effectiveType = safePaid <= 0 ? PaymentType.unpaid : type;
    final effectiveDate = paymentDate ?? DateTime.now();

    // Ensure non-exempt monthly students never lose their monthly totalDue on cancel/reset
    if (safeDue <= 0) {
      for (final groupSummary in _summaries) {
        if (groupSummary.groupId == groupId) {
          final match = groupSummary.studentStatuses
              .where((s) => s.student.id == studentId)
              .firstOrNull;
          if (match != null && !match.student.isExempt) {
            final isPerSession = groupSummary.paymentMode == 'per_session' ||
                match.student.paymentMode == 'per_session';
            if (!isPerSession && groupSummary.monthlyPrice > 0) {
              safeDue = match.student.calculateDueAmount(groupSummary.monthlyPrice);
            }
          }
          break;
        }
      }
    }

    // Only do optimistic UI update when payment is for the currently displayed month
    final isCurrentMonth = (targetMonth == _month && targetYear == _year);

    PaymentType? oldType;
    double? oldAmount;
    double? oldStoredDue;
    StudentPaymentStatus? targetStatus;

    if (isCurrentMonth) {
      for (final groupSummary in _summaries) {
        if (groupSummary.groupId == groupId) {
          for (final status in groupSummary.studentStatuses) {
            if (status.student.id == studentId) {
              oldType = status.paymentType;
              oldAmount = status.amountPaid;
              oldStoredDue = status.storedTotalDue;
              targetStatus = status;

              status.paymentType = effectiveType;
              status.amountPaid = safePaid;
              status.storedTotalDue = safeDue;
              break;
            }
          }
          break;
        }
      }
      notifyListeners();
    }

    try {
      if (safeDue <= 0) {
        try {
          final student = await _studentRepo.getById(studentId);
          final group = groupId.isNotEmpty ? await _groupRepo.getById(groupId) : null;
          if (student != null && !student.isExempt && group != null) {
            final isPerSession =
                group.isPerSession || student.paymentMode == 'per_session';
            if (!isPerSession && group.monthlyPrice > 0) {
              safeDue = student.calculateDueAmount(group.monthlyPrice);
              if (isCurrentMonth && targetStatus != null) {
                targetStatus.storedTotalDue = safeDue;
              }
            }
          }
        } catch (_) {
          // Ignore lookup failures in minimal mock DB setups; repository handles txn fallback.
        }
      }

      // Fetch existing payment for the target month (may differ from displayed month)
      String? existingPaymentId;
      double priorAmount = 0.0;
      if (!isCurrentMonth || targetStatus == null) {
        final existing = await _paymentRepo.getByStudentGroupMonth(
          studentId, groupId, targetMonth, targetYear,
        );
        existingPaymentId = existing?.id;
        priorAmount = existing?.amount ?? 0.0;
      } else {
        existingPaymentId = targetStatus.paymentId;
        priorAmount = oldAmount ?? 0.0;
      }

      final payment = PaymentModel(
        id: existingPaymentId ?? _uuid.v4(),
        studentId: studentId,
        groupId: groupId,
        month: targetMonth,
        year: targetYear,
        amount: safePaid,
        totalDue: safeDue,
        type: effectiveType,
        date: effectiveDate,
      );

      // FIN-01: حركة السجل تُحسب كالفرق بين الجديد والمحصل فعلًا.
      // إعادة حفظ نفس المبلغ ⇒ فرق = 0 ⇒ لا حركة ثانية في سجل الحركات.
      final delta = FinanceCalculator.safeSubtract(safePaid, priorAmount);
      final effectiveTxnAmount = delta;

      final transactionNote = note?.trim().isNotEmpty == true
          ? note!.trim()
          : (effectiveTxnAmount < 0 || type == PaymentType.unpaid
              ? 'إلغاء سداد'
              : (type == PaymentType.partial ? 'دفع جزئي' : 'سداد كامل'));

      final transaction = PaymentTransactionModel(
        id: _uuid.v4(),
        paymentId: payment.id,
        studentId: studentId,
        amount: effectiveTxnAmount,
        date: effectiveDate,
        sessionDate: sessionDate != null
            ? PaymentRepository.formatSessionDate(sessionDate)
            : null,
        paymentMethod: paymentMethod,
        note: transactionNote,
        createdAt: DateTime.now(),
      );

      final recordResult = await _paymentRepo.recordTransaction(payment, transaction);

      // Auto-sync attendance for per-session groups when recording positive payment in target month
      final targetGroup = _groups.where((g) => g.id == groupId).firstOrNull;
      final attDate = sessionDate ?? effectiveDate;
      if (targetGroup?.isPerSession == true &&
          safePaid > 0 &&
          type != PaymentType.unpaid &&
          recordResult.movementAmount > 0 &&
          attDate.month == targetMonth &&
          attDate.year == targetYear) {
        final existingAtt = await _attendanceRepo.getByStudentAndDate(studentId, attDate);
        if (existingAtt == null) {
          final att = AttendanceModel(
            id: AttendanceModel.generateId(studentId, attDate),
            studentId: studentId,
            groupId: groupId,
            date: attDate,
            status: AttendanceStatus.present,
          );
          await _attendanceRepo.upsert(att);
        }
      }

      if (isCurrentMonth && targetStatus != null) {
        targetStatus.paymentId = recordResult.paymentId;
        if (recordResult.hasMovement) {
          targetStatus.storedPaymentDate = effectiveDate;
        }
      }

      // Reload current month view if we wrote to a different month or student wasn't in active summaries
      if (!isCurrentMonth || targetStatus == null) {
        await _reload();
      }

      String studentName = targetStatus?.student.name ?? 'طالب';

      // FIN-01: لا حركة ولا سجل نشاط إن لم يتغيّر المبلغ فعليًا
      if (recordResult.hasMovement) {
        _activityLogRepo.log(
          actionType: type == PaymentType.unpaid ? 'payment_cancel' : 'payment_record',
          title: type == PaymentType.unpaid ? 'إلغاء سداد' : 'تسجيل سداد',
          description: type == PaymentType.unpaid
              ? 'تم إلغاء سداد الطالب "$studentName" لشهر $targetMonth/$targetYear'
              : 'تم تسجيل سداد بقيمة ${safePaid.toInt()} ج للطالب "$studentName" لشهر $targetMonth/$targetYear (${type.label})',
          entityId: studentId,
          entityType: 'payment',
        );
      }

      return recordResult.hasMovement
          ? PaymentSaveResult.recorded
          : PaymentSaveResult.unchanged;
    } catch (e) {
      if (isCurrentMonth && targetStatus != null && oldType != null && oldAmount != null) {
        targetStatus.paymentType = oldType;
        targetStatus.amountPaid = oldAmount;
        targetStatus.storedTotalDue = oldStoredDue;
        notifyListeners();
      }
      rethrow;
    } finally {
      _pendingOperations.remove(lockKey);
      _pendingOperations.remove('$studentId-$groupId');
    }
  }

  /// Instant reactive payment update without UI lag + Rollback on failure
  Future<void> updatePayment(
    String studentId,
    String groupId,
    PaymentType type,
    double totalDue,
    double addedAmount,
  ) async {
    double currentPaid = 0.0;
    for (final g in _summaries) {
      if (g.groupId == groupId) {
        final s = g.studentStatuses.where((st) => st.student.id == studentId).firstOrNull;
        if (s != null) {
          currentPaid = s.amountPaid;
          break;
        }
      }
    }
    final newPaid = FinanceCalculator.round(
      (currentPaid + addedAmount).clamp(0.0, totalDue > 0 ? totalDue : double.infinity),
    );
    await setPaymentExact(
      studentId: studentId,
      groupId: groupId,
      type: type,
      totalDue: totalDue,
      exactAmountPaid: newPaid,
    );
  }

  /// Cancel payment completely and set to unpaid
  Future<void> cancelPayment(
    String studentId,
    String groupId, {
    int? overrideMonth,
    int? overrideYear,
  }) async {
    double due = 0.0;
    final targetMonth = overrideMonth ?? _month;
    final targetYear = overrideYear ?? _year;
    final isSameDisplayedMonth = targetMonth == _month && targetYear == _year;

    if (isSameDisplayedMonth) {
      for (final g in _summaries) {
        if (g.groupId == groupId) {
          final s = g.studentStatuses.where((st) => st.student.id == studentId).firstOrNull;
          if (s != null) {
            final isPerSession =
                g.paymentMode == 'per_session' || s.student.paymentMode == 'per_session';
            due = (!s.student.isExempt && !isPerSession && g.monthlyPrice > 0)
                ? s.student.calculateDueAmount(g.monthlyPrice)
                : s.effectiveDue(g.basePrice);
            break;
          }
        }
      }
    }

    if (due <= 0) {
      try {
        final student = await _studentRepo.getById(studentId);
        final group = groupId.isNotEmpty ? await _groupRepo.getById(groupId) : null;
        if (student != null) {
          if (student.isExempt) {
            due = 0.0;
          } else {
            final isPerSession =
                (group?.isPerSession ?? false) || student.paymentMode == 'per_session';
            if (!isPerSession && group != null && group.monthlyPrice > 0) {
              due = student.calculateDueAmount(group.monthlyPrice);
            } else if (isPerSession && group != null) {
              final attRecords = await _attendanceRepo.getByStudentAndMonth(
                studentId,
                targetMonth,
                targetYear,
              );
              final attendedCount = attRecords
                  .where((a) =>
                      a.groupId == group.id &&
                      a.status != AttendanceStatus.absent &&
                      a.status != AttendanceStatus.excused &&
                      a.status != AttendanceStatus.cancelled)
                  .length;
              if (attendedCount > 0) {
                final sessionRate = group.effectiveSessionRate;
                due = student.calculateDueAmount(attendedCount * sessionRate);
              }
            }
          }
        }
      } catch (_) {
        // Fallback handled inside repository transaction if minimal mock DB is used.
      }
    }

    await setPaymentExact(
      studentId: studentId,
      groupId: groupId,
      type: PaymentType.unpaid,
      totalDue: due,
      exactAmountPaid: 0.0,
      overrideMonth: overrideMonth,
      overrideYear: overrideYear,
    );
  }

  /// Bulk mark multiple students as paid using a single SQLite transaction with duplicate prevention
  Future<void> bulkMarkAsPaid(List<StudentPaymentStatus> selectedStudents, [String? explicitGroupId]) async {
    final lockKey = 'bulk-payment-$_month-$_year';
    if (_pendingOperations.contains(lockKey)) {
      AppLogger.w('Bulk payment operation already active', tag: 'FinanceProvider');
      return;
    }
    _pendingOperations.add(lockKey);

    // 1. Store old states for all selected students in case of rollback
    final Map<String, _StudentStateBackup> backups = {};
    
    // 2. Prepare database models
    final List<PaymentModel> payments = [];
    final List<PaymentTransactionModel> transactions = [];
    
    for (final status in selectedStudents) {
      if (status.student.isExempt) continue;

      // Find the specific group summary for this student
      GroupPaymentSummary? groupSummary;
      if (explicitGroupId != null) {
        groupSummary = _summaries.where((g) => g.groupId == explicitGroupId).firstOrNull;
      }
      groupSummary ??= _summaries.where((g) => g.groupId == status.student.groupId).firstOrNull ??
          _summaries.where((g) => g.studentStatuses.any((s) => s.student.id == status.student.id)).firstOrNull;

      final double basePrice = groupSummary?.basePrice ?? 0.0;
      final String targetGroupId = groupSummary?.groupId ?? status.student.groupId;

      final due = FinanceCalculator.round(status.effectiveDue(basePrice));
      final remaining = FinanceCalculator.calculateRemaining(due, status.amountPaid);
      
      if (due == 0 || remaining == 0) continue; // Already fully paid or zero fee

      // Backup old state
      backups[status.student.id] = _StudentStateBackup(
        type: status.paymentType,
        amount: status.amountPaid,
      );

      // Optimistic update
      status.paymentType = PaymentType.full;
      status.amountPaid = due;

      final payment = PaymentModel(
        id: status.paymentId ?? _uuid.v4(),
        studentId: status.student.id,
        groupId: targetGroupId,
        month: _month,
        year: _year,
        amount: due,
        totalDue: due,
        type: PaymentType.full,
        date: DateTime.now(),
      );
      payments.add(payment);

      transactions.add(PaymentTransactionModel(
        id: _uuid.v4(),
        paymentId: payment.id,
        studentId: status.student.id,
        amount: remaining, // transaction is only for the newly paid amount
        date: DateTime.now(),
        paymentMethod: 'cash',
        note: 'سداد مجمع',
        createdAt: DateTime.now(),
      ));
    }

    if (payments.isEmpty) {
      _pendingOperations.remove(lockKey);
      return; // Nothing to do
    }

    notifyListeners();

    try {
      // 3. Execute bulk SQLite transaction
      final results = await _paymentRepo.bulkRecordTransactions(payments, transactions);

      final today = DateTime.now();
      for (var i = 0; i < payments.length; i++) {
        final p = payments[i];
        final st = selectedStudents.where((s) => s.student.id == p.studentId).firstOrNull;
        if (st != null) {
          st.paymentId = results[i].paymentId;
        }

        final g = _groups.where((grp) => grp.id == p.groupId).firstOrNull;
        if (g?.isPerSession == true && p.amount > 0) {
          final existingAtt = await _attendanceRepo.getByStudentAndDate(p.studentId, today);
          if (existingAtt == null) {
            final att = AttendanceModel(
              id: AttendanceModel.generateId(p.studentId, today),
              studentId: p.studentId,
              groupId: p.groupId,
              date: today,
              status: AttendanceStatus.present,
            );
            await _attendanceRepo.upsert(att);
          }
        }
      }

      if (results.any((r) => r.hasMovement)) {
        _activityLogRepo.log(
          actionType: 'bulk_payment_record',
          title: 'دفع مجمع',
          description: 'تم تسجيل دفعات لـ ${payments.length} طلاب دفعة واحدة.',
          entityId: explicitGroupId ?? payments.first.groupId,
          entityType: 'payment',
        );
      }
    } catch (e) {
      // 4. Rollback all optimistic updates on failure
      for (final status in selectedStudents) {
        if (backups.containsKey(status.student.id)) {
          status.paymentType = backups[status.student.id]!.type;
          status.amountPaid = backups[status.student.id]!.amount;
        }
      }
      notifyListeners();
      rethrow;
    } finally {
      _pendingOperations.remove(lockKey);
    }
  }

  /// تسوية متأخرات الطالب بترتيب زمني تصاعدي (الأقدم أولًا - FIFO) داخل معاملة واحدة.
  Future<List<PaymentRecordResult>> settleStudentArrearsFIFO({
    required String studentId,
    double? amount,
    String? groupId,
    DateTime? paymentDate,
    String paymentMethod = 'cash',
    String? note,
  }) async {
    final lockKey = 'fifo-settle-$studentId';
    if (_pendingOperations.contains(lockKey)) {
      AppLogger.w('Duplicate FIFO settle tap blocked for $studentId', tag: 'FinanceProvider');
      return const [];
    }
    _pendingOperations.add(lockKey);

    try {
      final results = await _paymentRepo.settleStudentArrearsFIFO(
        studentId: studentId,
        amount: amount,
        groupId: groupId,
        paymentDate: paymentDate,
        paymentMethod: paymentMethod,
        note: note,
      );

      if (results.any((r) => r.hasMovement)) {
        final totalSettled = FinanceCalculator.round(
          results.fold(0.0, (sum, r) => sum + r.movementAmount),
        );
        final settledMonthsCount = results.where((r) => r.hasMovement).length;
        final student = await _studentRepo.getById(studentId);
        final studentName = student?.name ?? 'طالب';
        _activityLogRepo.log(
          actionType: 'payment_record',
          title: 'تسوية متأخرات',
          description:
              'تمت تسوية متأخرات بقيمة ${totalSettled.toInt()} ج للطالب "$studentName" ($settledMonthsCount أشهر)',
          entityId: studentId,
          entityType: 'payment',
        );
      }

      await _reload();
      return results;
    } finally {
      _pendingOperations.remove(lockKey);
    }
  }

  /// Get comprehensive student financial summary
  Future<Map<String, dynamic>> getStudentFinancialSummary(String studentId) async {
    return await _paymentRepo.getStudentFinancialSummary(studentId);
  }

  PaymentType cyclePayment(PaymentType current) {
    switch (current) {
      case PaymentType.unpaid:
        return PaymentType.full;
      case PaymentType.partial:
        return PaymentType.full;
      case PaymentType.full:
        return PaymentType.unpaid;
    }
  }

  void nextMonth() {
    if (_month == 12) {
      _month = 1;
      _year++;
    } else {
      _month++;
    }
    _reload();
  }

  void prevMonth() {
    if (_month == 1) {
      _month = 12;
      _year--;
    } else {
      _month--;
    }
    _reload();
  }
}

class _StudentStateBackup {
  final PaymentType type;
  final double amount;
  _StudentStateBackup({required this.type, required this.amount});
}
