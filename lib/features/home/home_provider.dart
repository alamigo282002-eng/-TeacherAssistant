import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../core/services/widget_sync_service.dart';
import '../../core/utils/date_helper.dart';
import '../../data/models/group_model.dart';
import '../../data/models/note_model.dart';
import '../../data/repositories/attendance_repository.dart';
import '../../data/repositories/group_repository.dart';
import '../../data/repositories/note_repository.dart';
import '../../data/repositories/student_repository.dart';
import 'package:uuid/uuid.dart';
import '../../core/utils/app_logger.dart';

class HomeStats {
  final int totalStudents;
  final int totalGroups;
  final int absentToday;

  const HomeStats({
    required this.totalStudents,
    required this.totalGroups,
    required this.absentToday,
  });
}

class ActiveSessionInfo {
  final GroupModel group;
  final String dayName;
  final String time;
  final int minutesUntil;
  final int studentCount;
  final bool isRunningNow;
  final int elapsedMinutes;
  final String dayTimingLabel;

  const ActiveSessionInfo({
    required this.group,
    required this.dayName,
    required this.time,
    required this.minutesUntil,
    required this.studentCount,
    required this.isRunningNow,
    this.elapsedMinutes = 0,
    this.dayTimingLabel = '',
  });
}

class NextSessionInfo {
  final GroupModel group;
  final String dayName;
  final int weekday;
  final String time;
  final int minutesUntil;
  final int studentCount;
  final String dayTimingLabel;

  const NextSessionInfo({
    required this.group,
    required this.dayName,
    required this.weekday,
    required this.time,
    required this.minutesUntil,
    required this.studentCount,
    this.dayTimingLabel = '',
  });

  bool get isTomorrow => weekday == (DateTime.now().add(const Duration(days: 1)).weekday);
  bool get isToday => weekday == DateTime.now().weekday;
}

class HomeProvider extends ChangeNotifier {
  final GroupRepository _groupRepo;
  final StudentRepository _studentRepo;
  final AttendanceRepository _attendanceRepo;
  final NoteRepository _noteRepo;
  final _uuid = const Uuid();

  HomeProvider({
    GroupRepository? groupRepo,
    StudentRepository? studentRepo,
    AttendanceRepository? attendanceRepo,
    NoteRepository? noteRepo,
  })  : _groupRepo = groupRepo ?? GroupRepository(),
        _studentRepo = studentRepo ?? StudentRepository(),
        _attendanceRepo = attendanceRepo ?? AttendanceRepository(),
        _noteRepo = noteRepo ?? NoteRepository();

  HomeStats? _stats;
  List<GroupModel> _todaysGroups = [];
  Map<String, int> _groupStudentCounts = {};
  Set<String> _preparedGroupIds = {};
  NextSessionInfo? _nextSession;
  List<ActiveSessionInfo> _activeSessions = [];
  String _todayNote = '';
  bool _loading = false;
  String? _errorMessage;

  HomeStats? get stats => _stats;
  List<GroupModel> get todaysGroups => _todaysGroups;
  Map<String, int> get groupStudentCounts => _groupStudentCounts;
  Set<String> get preparedGroupIds => _preparedGroupIds;
  NextSessionInfo? get nextSession => _nextSession;
  List<ActiveSessionInfo> get activeSessions => _activeSessions;
  String get todayNote => _todayNote;
  bool get loading => _loading;
  String? get errorMessage => _errorMessage;

  int get remainingPrepCount {
    final unready = _todaysGroups.where((g) => !_preparedGroupIds.contains(g.id)).length;
    return unready;
  }

  Future<void> loadHomeData() => loadData();

  String _todayDateKey() {
    final now = DateTime.now();
    return '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
  }

  Future<void> loadData() async {
    _loading = true;
    _errorMessage = null;
    notifyListeners();
    try {
      // Load today's general note from unified NoteRepository
      final todayKey = _todayDateKey();
      final prefs = await SharedPreferences.getInstance();

      try {
        final allGeneralNotes = await _noteRepo.getGeneralNotes();
        NoteModel? currentTodayNote;

        for (final n in allGeneralNotes) {
          if (n.targetId == 'today_$todayKey') {
            currentTodayNote = n;
            break;
          }
        }

        // Clean up legacy SharedPreferences cache keys from older days
        for (final key in prefs.getKeys()) {
          if (key.startsWith('today_note_') && key != 'today_note_$todayKey') {
            await prefs.remove(key);
          }
        }

        if (currentTodayNote != null) {
          _todayNote = currentTodayNote.content;
        } else {
          _todayNote = prefs.getString('today_note_$todayKey') ?? '';
        }
      } catch (e) {
        AppLogger.w('Failed to load today note from repository', tag: 'HomeProvider', error: e);
        _todayNote = prefs.getString('today_note_$todayKey') ?? '';
      }

      final todayName = AppDateUtils.todayArabicDayName();
      final groups = await _groupRepo.getAll();
      final studentCount = await _studentRepo.countActive();
      final absentToday = await _attendanceRepo.getAbsentToday();
      final todaysGroups = await _groupRepo.getGroupsForDay(todayName);

      // Student counts per group
      final counts = <String, int>{};
      for (final g in groups) {
        final students = await _studentRepo.getByGroup(g.id);
        counts[g.id] = students.length;
      }
      _groupStudentCounts = counts;

      // Check which groups are prepared today
      final prepared = <String>{};
      final now = DateTime.now();
      final todayWeekday = now.weekday;

      for (final g in todaysGroups) {
        final records = await _attendanceRepo.getByGroupAndDate(g.id, now);
        if (records.isNotEmpty) {
          prepared.add(g.id);
        }
      }
      _preparedGroupIds = prepared;

      // 1. Identify Running Sessions Today (active right now and not yet completed)
      final runningList = <ActiveSessionInfo>[];

      for (final g in todaysGroups.where((g) => g.status == GroupStatus.active)) {
        for (final day in g.days) {
          if (AppDateUtils.weekdayFromArabicName(day.day) == todayWeekday) {
            final duration = day.durationMinutes > 0 ? day.durationMinutes : 60;
            final isPrepared = _preparedGroupIds.contains(g.id);
            final isRunning = !isPrepared && AppDateUtils.isSessionCurrentlyRunning(
              todayWeekday,
              day.time,
              durationMinutes: duration,
            );
            if (isRunning) {
              final elapsed = AppDateUtils.elapsedSessionMinutes(
                todayWeekday,
                day.time,
                durationMinutes: duration,
              );
              runningList.add(
                ActiveSessionInfo(
                  group: g,
                  dayName: day.day,
                  time: day.time,
                  minutesUntil: 0,
                  studentCount: counts[g.id] ?? 0,
                  isRunningNow: true,
                  elapsedMinutes: elapsed,
                  dayTimingLabel: 'اليوم',
                ),
              );
            }
          }
        }
      }

      // 2. Find Next Upcoming Session Today (Strict future only in the same day)
      NextSessionInfo? nextInfo;
      int? minUpcomingMinutes;

      // Check upcoming sessions today (strictly start time > now)
      for (final g in todaysGroups.where((g) => g.status == GroupStatus.active)) {
        for (final day in g.days) {
          if (AppDateUtils.weekdayFromArabicName(day.day) == todayWeekday) {
            final parts = day.time.split(':');
            if (parts.length >= 2) {
              final h = int.tryParse(parts[0]) ?? 0;
              final m = int.tryParse(parts[1]) ?? 0;
              final sessionStart = DateTime(now.year, now.month, now.day, h, m);
              if (sessionStart.isAfter(now)) {
                final diff = sessionStart.difference(now).inMinutes;
                if (minUpcomingMinutes == null || diff < minUpcomingMinutes) {
                  minUpcomingMinutes = diff;
                  nextInfo = NextSessionInfo(
                    group: g,
                    dayName: day.day,
                    weekday: todayWeekday,
                    time: day.time,
                    minutesUntil: diff,
                    studentCount: counts[g.id] ?? 0,
                    dayTimingLabel: 'اليوم',
                  );
                }
              }
            }
          }
        }
      }

      // If no session is running right now, show upcoming session in activeSessions list (today only)
      if (runningList.isEmpty && nextInfo != null) {
        runningList.add(
          ActiveSessionInfo(
            group: nextInfo.group,
            dayName: nextInfo.dayName,
            time: nextInfo.time,
            minutesUntil: nextInfo.minutesUntil,
            studentCount: nextInfo.studentCount,
            isRunningNow: false,
            dayTimingLabel: 'اليوم',
          ),
        );
      }

      _stats = HomeStats(
        totalStudents: studentCount,
        totalGroups: groups.where((g) => g.status == GroupStatus.active).length,
        absentToday: absentToday.length,
      );
      _todaysGroups = todaysGroups;
      _nextSession = nextInfo;
      _activeSessions = runningList;

      // Sync data to native Android Home Screen Widget
      try {
        final prefs = await SharedPreferences.getInstance();
        final teacherName = prefs.getString('teacher_name') ?? 'المعلم';
        await WidgetSyncService.syncWidgetData(
          teacherName: teacherName,
          nextGroupName: nextInfo?.group.name,
          nextGroupTime: nextInfo?.time,
          todayGroupsCount: todaysGroups.length,
        );
      } catch (e) {
        AppLogger.w('Failed to sync native Android widget data', tag: 'HomeProvider', error: e);
      }
    } catch (e, stack) {
      _errorMessage = e.toString();
      AppLogger.e('Failed to load home provider data', tag: 'HomeProvider', error: e, stackTrace: stack);
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  Future<void> saveTodayNote(String note) async {
    _todayNote = note;
    final todayKey = _todayDateKey();
    final targetId = 'today_$todayKey';
    final prefs = await SharedPreferences.getInstance();

    if (note.trim().isEmpty) {
      await prefs.remove('today_note_$todayKey');
    } else {
      await prefs.setString('today_note_$todayKey', note);
    }

    // Save to unified NoteRepository
    try {
      final existingTodayNotes = await _noteRepo.getByTarget('general', targetId);
      if (existingTodayNotes.isNotEmpty) {
        if (note.trim().isEmpty) {
          await _noteRepo.delete(existingTodayNotes.first.id);
        } else {
          final updated = existingTodayNotes.first.copyWith(
            content: note,
            category: 'daily',
            updatedAt: DateTime.now(),
          );
          await _noteRepo.update(updated);
        }
      } else if (note.trim().isNotEmpty) {
        final newNote = NoteModel(
          id: _uuid.v4(),
          type: 'general',
          targetId: targetId,
          content: note,
          category: 'daily',
          createdAt: DateTime.now(),
        );
        await _noteRepo.insert(newNote);
      }
    } catch (e) {
      AppLogger.w('Failed to save today note to repository', tag: 'HomeProvider', error: e);
    }

    notifyListeners();
  }

  Future<void> clearTodayNote() async {
    await saveTodayNote('');
  }
}
