import 'dart:async';
import 'package:flutter/foundation.dart';
import '../../core/constants/app_constants.dart';
import '../../data/database/database_helper.dart';
import '../../data/models/attendance_model.dart';
import '../../data/models/group_model.dart';
import '../../data/models/student_model.dart';
import '../../data/repositories/activity_log_repository.dart';
import '../../data/repositories/attendance_repository.dart';
import '../../data/repositories/student_repository.dart';
import '../../core/utils/app_logger.dart';

class AttendanceEntry {
  final String? id;
  final StudentModel student;
  AttendanceStatus status;
  bool homeworkDone;
  String homeworkStatus; // 'done', 'partial', 'notDone', 'none'
  String recitationRating; // 'ممتاز', 'جيد جداً', 'جيد', 'ضعيف', 'none'
  double? recitationPoints;
  String participation; // 'active', 'normal', 'inactive', 'none'
  double? examScore;
  String note;

  AttendanceEntry({
    this.id,
    required this.student,
    this.status = AttendanceStatus.present,
    this.homeworkDone = false,
    this.homeworkStatus = 'none',
    this.recitationRating = 'none',
    this.recitationPoints,
    this.participation = 'none',
    this.examScore,
    this.note = '',
  });
}

class SessionDateInfo {
  final DateTime date;
  final String dayName;
  final bool isToday;
  final bool isRecorded;
  final bool isCancelled;
  final int presentCount;
  final int absentCount;
  final int totalCount;

  const SessionDateInfo({
    required this.date,
    required this.dayName,
    required this.isToday,
    required this.isRecorded,
    required this.isCancelled,
    this.presentCount = 0,
    this.absentCount = 0,
    this.totalCount = 0,
  });
}

class AttendanceProvider extends ChangeNotifier {
  final AttendanceRepository _repo;
  final StudentRepository _studentRepo;
  final ActivityLogRepository _activityLogRepo;

  AttendanceProvider({
    AttendanceRepository? repo,
    StudentRepository? studentRepo,
    ActivityLogRepository? activityLogRepo,
  })  : _repo = repo ?? AttendanceRepository(),
        _studentRepo = studentRepo ?? StudentRepository(),
        _activityLogRepo = activityLogRepo ?? ActivityLogRepository();

  List<AttendanceEntry> _entries = [];
  bool _loading = false;
  bool _saving = false;
  String? _groupId;
  DateTime _date = DateTime.now();
  String? _errorMessage;
  int _loadRequestId = 0;
  DateTime? _lastSaveTime;
  Timer? _noteDebounceTimer;

  // Track initial/saved state to avoid points inflation on repeated saves or status edits
  final Map<String, AttendanceStatus> _savedStatuses = {};
  final Map<String, String> _savedHomework = {};
  final Map<String, String> _savedRecitation = {};
  final Map<String, int> _savedSessionPoints = {};
  final Set<String> _awardingPointStudentIds = {};
  
  // Cache of monthly session summaries
  Map<String, SessionDateInfo> _monthSessionsMap = {};

  List<AttendanceEntry> get entries => _entries;
  bool get loading => _loading;
  bool get saving => _saving;
  String? get groupId => _groupId;
  DateTime get date => _date;
  String? get errorMessage => _errorMessage;
  Map<String, SessionDateInfo> get monthSessionsMap => _monthSessionsMap;
  Map<String, int> _studentAbsenceCounts = {};
  Map<String, int> get studentAbsenceCounts => _studentAbsenceCounts;

  bool _hasUnsavedChanges = false;
  bool get hasUnsavedChanges => _hasUnsavedChanges;

  List<AttendanceEntry> get frequentAbsentees => _entries
      .where((e) => (_studentAbsenceCounts[e.student.id] ?? 0) >= 2)
      .toList();

  Future<void> loadForGroup(String groupId, {DateTime? date}) async {
    final currentRequestId = ++_loadRequestId;
    _groupId = groupId;
    final targetDate = date ?? DateTime.now();
    _date = DateTime(targetDate.year, targetDate.month, targetDate.day);
    _loading = true;
    notifyListeners();

    try {
      _errorMessage = null;
      final students = await _studentRepo.getByGroup(groupId);
      // Load existing records for target date (guaranteed 1 record per student by repository)
      final existing = await _repo.getByGroupAndDate(groupId, _date);
      if (_loadRequestId != currentRequestId) return; // Ignore stale response

      final existingMap = {for (final a in existing) a.studentId: a};

      _savedStatuses.clear();
      _savedHomework.clear();
      _savedRecitation.clear();
      _savedSessionPoints.clear();

      for (final r in existing) {
        int pts = 0;
        if (r.status == AttendanceStatus.present) pts += AppConstants.pointsForAttendance;
        if (r.homeworkDone || r.homeworkStatus == 'done') pts += AppConstants.pointsForHomework;
        if (r.recitationRating == 'ممتاز') pts += 2;
        _savedSessionPoints[r.studentId] = pts;
      }

      _entries = students.map((s) {
        final record = existingMap[s.id];
        final hwDone = record?.homeworkDone ?? false;
        final hwStatus = record?.homeworkStatus ?? (hwDone ? 'done' : 'none');
        final currentStatus = record?.status ?? AttendanceStatus.present;
        final currentRec = record?.recitationRating ?? 'none';

        if (record != null) {
          _savedStatuses[s.id] = currentStatus;
          _savedHomework[s.id] = hwStatus;
          _savedRecitation[s.id] = currentRec;
        }

        final deterministicId = AttendanceModel.generateId(s.id, _date);

        return AttendanceEntry(
          id: record?.id ?? deterministicId,
          student: s,
          status: currentStatus,
          homeworkDone: hwDone || hwStatus == 'done',
          homeworkStatus: hwStatus,
          recitationRating: currentRec,
          recitationPoints: record?.recitationPoints,
          participation: record?.participation ?? 'none',
          examScore: record?.examScore,
          note: record?.note ?? '',
        );
      }).toList();

      // الجلسة تعتبر غير معدلة إذا كانت مسجلة مسبقاً في قاعدة البيانات
      _hasUnsavedChanges = existing.isEmpty;

      // Smart Local Rule: Count recent absences for students in this group (Single SQL query)
      _studentAbsenceCounts = await _repo.getAbsenceCountsByGroup(groupId, minCount: 2);

      await loadMonthSessionsSummary(groupId, _date.year, _date.month, shouldNotify: false);
    } catch (e, stack) {
      if (_loadRequestId == currentRequestId) {
        _errorMessage = 'حدث خطأ أثناء تحميل بيانات الحضور';
      }
      AppLogger.e('Failed to load attendance for group $groupId', tag: 'AttendanceProvider', error: e, stackTrace: stack);
    } finally {
      if (_loadRequestId == currentRequestId) {
        _loading = false;
        notifyListeners();
      }
    }
  }

  Future<void> setDate(DateTime newDate) async {
    final normalized = DateTime(newDate.year, newDate.month, newDate.day);
    if (_groupId != null) {
      await loadForGroup(_groupId!, date: normalized);
    } else {
      _date = normalized;
      notifyListeners();
    }
  }

  Future<void> loadMonthSessionsSummary(String groupId, int year, int month, {bool shouldNotify = true}) async {
    try {
      // Find all records in this month
      final allMonthRecords = await _getGroupAttendanceForMonth(groupId, year, month);
      final Map<String, List<AttendanceModel>> byDay = {};
      for (final r in allMonthRecords) {
        final key = _formatDateKey(r.date);
        byDay.putIfAbsent(key, () => []).add(r);
      }

      final now = DateTime.now();
      final todayKey = _formatDateKey(now);

      final Map<String, SessionDateInfo> result = {};
      byDay.forEach((dayKey, list) {
        final sampleDate = list.first.date;
        final isCancelled = list.isNotEmpty && list.every((r) => r.status == AttendanceStatus.cancelled);
        final present = list.where((r) => r.status == AttendanceStatus.present).length;
        final absent = list.where((r) => r.status == AttendanceStatus.absent).length;

        result[dayKey] = SessionDateInfo(
          date: sampleDate,
          dayName: _getDayArabicName(sampleDate),
          isToday: dayKey == todayKey,
          isRecorded: list.isNotEmpty,
          isCancelled: isCancelled,
          presentCount: present,
          absentCount: absent,
          totalCount: list.length,
        );
      });

      _monthSessionsMap = result;
      if (shouldNotify) {
        notifyListeners();
      }
    } catch (e, stack) {
      AppLogger.e('Failed to load month sessions summary for $groupId', tag: 'AttendanceProvider', error: e, stackTrace: stack);
    }
  }

  Future<List<AttendanceModel>> _getGroupAttendanceForMonth(String groupId, int year, int month) async {
    final start = '$year-${month.toString().padLeft(2, '0')}-01';
    final endMonth = month == 12 ? 1 : month + 1;
    final endYear = month == 12 ? year + 1 : year;
    final end = '$endYear-${endMonth.toString().padLeft(2, '0')}-01';

    final db = DatabaseHelper();
    final res = await db.query(
      AppConstants.tableAttendance,
      where: 'group_id = ? AND date >= ? AND date < ?',
      whereArgs: [groupId, start, end],
      orderBy: 'date ASC',
    );
    return res.map(AttendanceModel.fromMap).toList();
  }

  List<DateTime> calculateMonthlyScheduleDates(GroupModel group, int year, int month) {
    final List<DateTime> dates = [];
    final daysInMonth = DateTime(year, month + 1, 0).day;
    final scheduledDayNames = group.days.map((d) => d.day.trim()).toSet();

    for (int day = 1; day <= daysInMonth; day++) {
      final d = DateTime(year, month, day);
      final arabicName = _getDayArabicName(d);
      if (scheduledDayNames.contains(arabicName)) {
        dates.add(d);
      }
    }
    return dates;
  }

  String _getDayArabicName(DateTime date) {
    const days = ['الإثنين', 'الثلاثاء', 'الأربعاء', 'الخميس', 'الجمعة', 'السبت', 'الأحد'];
    return days[date.weekday - 1];
  }

  String _formatDateKey(DateTime dt) =>
      '${dt.year}-${dt.month.toString().padLeft(2, '0')}-${dt.day.toString().padLeft(2, '0')}';

  void toggleStatus(int index) {
    cycleStatus(index);
  }

  /// التبديل بين الحالات: حاضر -> غائب -> حاضر (تم إزالة معذور نهائياً)
  void cycleStatus(int index) {
    if (index < 0 || index >= _entries.length) return;
    final current = _entries[index].status;
    final next = (current == AttendanceStatus.present)
        ? AttendanceStatus.absent
        : AttendanceStatus.present;
    setStatus(index, next);
  }

  void setStatus(int index, AttendanceStatus status) {
    _entries[index].status = status;
    if (status == AttendanceStatus.absent || status == AttendanceStatus.cancelled) {
      _entries[index].homeworkDone = false;
      _entries[index].homeworkStatus = 'none';
      _entries[index].participation = 'none';
      _entries[index].recitationRating = 'none';
      _entries[index].recitationPoints = null;
      _entries[index].examScore = null;
    }
    notifyListeners();
    _autoSaveEntry(index);
  }

  void setHomeworkStatus(int index, String status) {
    _entries[index].homeworkStatus = status;
    _entries[index].homeworkDone = status == 'done';
    notifyListeners();
    _autoSaveEntry(index);
  }

  void cycleHomeworkStatus(int index) {
    final current = _entries[index].homeworkStatus;
    final String next;
    switch (current) {
      case 'none':
        next = 'done';
        break;
      case 'done':
        next = 'partial';
        break;
      case 'partial':
        next = 'notDone';
        break;
      case 'notDone':
      default:
        next = 'none';
        break;
    }
    setHomeworkStatus(index, next);
  }

  void setRecitationRating(int index, String rating, [double? points]) {
    _entries[index].recitationRating = rating;
    if (points != null) {
      _entries[index].recitationPoints = points;
    }
    notifyListeners();
    _autoSaveEntry(index);
  }

  void cycleRecitationRating(int index) {
    final current = _entries[index].recitationRating;
    final String next;
    switch (current) {
      case 'none':
        next = 'ممتاز';
        break;
      case 'ممتاز':
        next = 'جيد جداً';
        break;
      case 'جيد جداً':
        next = 'جيد';
        break;
      case 'جيد':
        next = 'ضعيف';
        break;
      default:
        next = 'none';
        break;
    }
    setRecitationRating(index, next);
  }

  void setParticipation(int index, String participation) {
    _entries[index].participation = participation;
    notifyListeners();
    _autoSaveEntry(index);
  }

  void cycleParticipation(int index) {
    final current = _entries[index].participation;
    final String next;
    switch (current) {
      case 'none':
        next = 'active';
        break;
      case 'active':
        next = 'normal';
        break;
      case 'normal':
        next = 'inactive';
        break;
      default:
        next = 'none';
        break;
    }
    setParticipation(index, next);
  }

  void setExamScore(int index, double? score) {
    _entries[index].examScore = score;
    notifyListeners();
    _autoSaveEntry(index);
  }

  void setHomework(int index, bool done) {
    _entries[index].homeworkDone = done;
    _entries[index].homeworkStatus = done ? 'done' : 'notDone';
    notifyListeners();
    _autoSaveEntry(index);
  }

  void setRecitationPoints(int index, double? points) {
    if (index >= 0 && index < _entries.length) {
      if (points != null) {
        points = points.clamp(0.0, 10.0);
      }
      _entries[index].recitationPoints = points;
      notifyListeners();
      _autoSaveEntry(index);
    }
  }

  void toggleHomework(int index) {
    final newDone = !_entries[index].homeworkDone;
    setHomework(index, newDone);
  }

  void setNote(int index, String note) {
    if (index < 0 || index >= _entries.length) return;
    _entries[index].note = note;
    _noteDebounceTimer?.cancel();
    _noteDebounceTimer = Timer(const Duration(milliseconds: 500), () {
      _autoSaveEntry(index);
    });
  }

  Future<void> _autoSaveEntry(int index) async {
    if (index < 0 || index >= _entries.length || _groupId == null) return;
    final entry = _entries[index];
    final studentId = entry.student.id;
    final normalizedDate = DateTime(_date.year, _date.month, _date.day);
    final deterministicId = AttendanceModel.generateId(studentId, normalizedDate);

    final record = AttendanceModel(
      id: entry.id?.isNotEmpty == true ? entry.id! : deterministicId,
      studentId: studentId,
      groupId: _groupId!,
      date: normalizedDate,
      status: entry.status,
      homeworkDone: entry.status == AttendanceStatus.present ? entry.homeworkDone : false,
      homeworkStatus: entry.status == AttendanceStatus.present ? entry.homeworkStatus : 'none',
      recitationRating: entry.status == AttendanceStatus.present ? entry.recitationRating : 'none',
      recitationPoints: entry.recitationPoints,
      participation: entry.status == AttendanceStatus.present ? entry.participation : 'none',
      examScore: entry.examScore,
      note: entry.note,
    );

    try {
      await _repo.upsert(record);

      // احتساب النقاط التراكمية بناء على الحالة الحالية للطالب في هذه الجلسة بدقة
      int currentSessionPoints = 0;
      if (entry.status == AttendanceStatus.present) {
        currentSessionPoints += AppConstants.pointsForAttendance; // +1
        if (entry.homeworkDone || entry.homeworkStatus == 'done') {
          currentSessionPoints += AppConstants.pointsForHomework; // +1
        }
        if (entry.recitationRating == 'ممتاز') {
          currentSessionPoints += 2; // +2
        }
      }

      final prevPoints = _savedSessionPoints[studentId] ?? 0;
      final delta = currentSessionPoints - prevPoints;

      if (delta != 0) {
        _savedSessionPoints[studentId] = currentSessionPoints;
        await _studentRepo.addPoints(studentId, delta);
        final newPoints = (entry.student.points + delta).clamp(0, 999999);
        _entries[index] = AttendanceEntry(
          id: entry.id ?? deterministicId,
          student: entry.student.copyWith(points: newPoints),
          status: entry.status,
          homeworkDone: entry.homeworkDone,
          homeworkStatus: entry.homeworkStatus,
          recitationRating: entry.recitationRating,
          recitationPoints: entry.recitationPoints,
          participation: entry.participation,
          examScore: entry.examScore,
          note: entry.note,
        );
      }

      _savedStatuses[studentId] = entry.status;
      _savedHomework[studentId] = entry.homeworkStatus;
      _savedRecitation[studentId] = entry.recitationRating;

      loadMonthSessionsSummary(_groupId!, _date.year, _date.month, shouldNotify: false);
      notifyListeners();
    } catch (e, stack) {
      AppLogger.e('Auto-save failed for student $studentId', tag: 'AttendanceProvider', error: e, stackTrace: stack);
    }
  }

  Future<int> addLiveParticipationPoint(int index) async {
    if (index < 0 || index >= _entries.length) return 0;
    final studentId = _entries[index].student.id;
    if (_awardingPointStudentIds.contains(studentId)) {
      return _entries[index].student.points;
    }
    _awardingPointStudentIds.add(studentId);

    try {
      await _studentRepo.addPoints(studentId, 1);
      final updatedStudent = _entries[index].student.copyWith(
        points: _entries[index].student.points + 1,
      );
      _entries[index] = AttendanceEntry(
        id: _entries[index].id,
        student: updatedStudent,
        status: _entries[index].status,
        homeworkDone: _entries[index].homeworkDone,
        homeworkStatus: _entries[index].homeworkStatus,
        recitationRating: _entries[index].recitationRating,
        recitationPoints: _entries[index].recitationPoints,
        participation: 'active',
        examScore: _entries[index].examScore,
        note: _entries[index].note,
      );
      _autoSaveEntry(index);
      return updatedStudent.points;
    } finally {
      _awardingPointStudentIds.remove(studentId);
    }
  }

  Future<void> markAllPresent() async {
    for (int i = 0; i < _entries.length; i++) {
      _entries[i].status = AttendanceStatus.present;
    }
    notifyListeners();
    await save();
  }

  Future<void> markAllAbsent() async {
    for (int i = 0; i < _entries.length; i++) {
      _entries[i].status = AttendanceStatus.absent;
      _entries[i].homeworkDone = false;
      _entries[i].homeworkStatus = 'none';
      _entries[i].participation = 'none';
    }
    notifyListeners();
    await save();
  }

  Future<void> markAllHomeworkDone() async {
    for (int i = 0; i < _entries.length; i++) {
      if (_entries[i].status == AttendanceStatus.present) {
        _entries[i].homeworkDone = true;
        _entries[i].homeworkStatus = 'done';
      }
    }
    notifyListeners();
    await save();
  }

  Future<bool> save() async {
    // 1. حماية التكرار والضغط المزدوج والعمليات المتزامنة
    if (_saving) return false;
    final now = DateTime.now();
    if (_lastSaveTime != null && now.difference(_lastSaveTime!).inMilliseconds < 400) {
      return false;
    }
    _lastSaveTime = now;

    if (_groupId == null) return false;
    _saving = true;
    notifyListeners();

    try {
      final normalizedDate = DateTime(_date.year, _date.month, _date.day);

      // إنشاء السجلات مع ضمان الهوية الفريدة: studentId + date
      final records = _entries.map((e) {
        final deterministicId = AttendanceModel.generateId(e.student.id, normalizedDate);
        return AttendanceModel(
          id: e.id?.isNotEmpty == true ? e.id! : deterministicId,
          studentId: e.student.id,
          groupId: _groupId!,
          date: normalizedDate,
          status: e.status,
          homeworkDone: e.status == AttendanceStatus.present ? e.homeworkDone : false,
          homeworkStatus: e.status == AttendanceStatus.present ? e.homeworkStatus : 'none',
          recitationRating: e.status == AttendanceStatus.present ? e.recitationRating : 'none',
          recitationPoints: e.recitationPoints,
          participation: e.status == AttendanceStatus.present ? e.participation : 'none',
          examScore: e.examScore,
          note: e.note,
        );
      }).toList();

      await _repo.upsertBatch(records);

      // تحديث الـ IDs في الـ entries لضمان مطابقتها
      for (int i = 0; i < _entries.length; i++) {
        final deterministicId = AttendanceModel.generateId(_entries[i].student.id, normalizedDate);
        if (_entries[i].id == null || _entries[i].id!.isEmpty) {
          _entries[i] = AttendanceEntry(
            id: deterministicId,
            student: _entries[i].student,
            status: _entries[i].status,
            homeworkDone: _entries[i].homeworkDone,
            homeworkStatus: _entries[i].homeworkStatus,
            recitationRating: _entries[i].recitationRating,
            recitationPoints: _entries[i].recitationPoints,
            participation: _entries[i].participation,
            examScore: _entries[i].examScore,
            note: _entries[i].note,
          );
        }
      }

      // احتساب النقاط بحساب الفرق (Delta) بدقة لمنع تضخم النقاط عند تكرار الحفظ أو التعديل
      for (final e in _entries) {
        final sId = e.student.id;
        final prevStatus = _savedStatuses[sId];
        final prevHw = _savedHomework[sId];
        final prevRec = _savedRecitation[sId];

        // 1. نقاط الحضور
        if (prevStatus == null) {
          if (e.status == AttendanceStatus.present) {
            await _studentRepo.addPoints(sId, AppConstants.pointsForAttendance);
          }
        } else if (prevStatus != AttendanceStatus.present && e.status == AttendanceStatus.present) {
          await _studentRepo.addPoints(sId, AppConstants.pointsForAttendance);
        } else if (prevStatus == AttendanceStatus.present && e.status != AttendanceStatus.present) {
          await _studentRepo.addPoints(sId, -AppConstants.pointsForAttendance);
        }

        // 2. نقاط الواجب
        final isHwNow = (e.homeworkStatus == 'done' || e.homeworkDone) && e.status == AttendanceStatus.present;
        final isHwBefore = (prevHw == 'done') && prevStatus == AttendanceStatus.present;
        if (!isHwBefore && isHwNow) {
          await _studentRepo.addPoints(sId, AppConstants.pointsForHomework);
        } else if (isHwBefore && !isHwNow) {
          await _studentRepo.addPoints(sId, -AppConstants.pointsForHomework);
        }

        // 3. نقاط التسميع ممتاز (+2)
        final isRecNow = e.recitationRating == 'ممتاز' && e.status == AttendanceStatus.present;
        final isRecBefore = prevRec == 'ممتاز' && prevStatus == AttendanceStatus.present;
        if (!isRecBefore && isRecNow) {
          await _studentRepo.addPoints(sId, 2);
        } else if (isRecBefore && !isRecNow) {
          await _studentRepo.addPoints(sId, -2);
        }

        // تحديث الحالة المحفوظة
        _savedStatuses[sId] = e.status;
        _savedHomework[sId] = e.homeworkStatus;
        _savedRecitation[sId] = e.recitationRating;
      }

      _activityLogRepo.log(
        actionType: 'attendance_record',
        title: 'تسجيل الحضور والمتابعة اليومية',
        description: 'تم رصد متابعة $presentCount طالب، وغياب $absentCount',
        entityId: _groupId,
        entityType: 'attendance',
      );

      _hasUnsavedChanges = false;
      await loadMonthSessionsSummary(_groupId!, _date.year, _date.month);
      return true;
    } catch (e, stack) {
      AppLogger.e('Failed to save attendance for group $_groupId', tag: 'AttendanceProvider', error: e, stackTrace: stack);
      return false;
    } finally {
      _saving = false;
      notifyListeners();
    }
  }

  int get presentCount => _entries.where((e) => e.status == AttendanceStatus.present).length;
  int get absentCount => _entries.where((e) => e.status == AttendanceStatus.absent).length;
  int get excusedCount => _entries.where((e) => e.status == AttendanceStatus.excused).length;
  int get cancelledCount => _entries.where((e) => e.status == AttendanceStatus.cancelled).length;
  int get homeworkDoneCount => _entries.where((e) => e.homeworkStatus == 'done' || e.homeworkDone).length;
  int get activeParticipationCount => _entries.where((e) => e.participation == 'active').length;

  /// تصفير الكاش الداخلي للحضور بعد استعادة نسخة احتياطية شاملة.
  void resetState() {
    _loadRequestId++;
    _noteDebounceTimer?.cancel();
    _entries = [];
    _groupId = null;
    _errorMessage = null;
    _hasUnsavedChanges = false;
    _loading = false;
    _saving = false;
    _savedStatuses.clear();
    _savedHomework.clear();
    _savedRecitation.clear();
    _savedSessionPoints.clear();
    _awardingPointStudentIds.clear();
    _monthSessionsMap = {};
    _studentAbsenceCounts = {};
    notifyListeners();
  }

  @override
  void dispose() {
    _noteDebounceTimer?.cancel();
    super.dispose();
  }
}
