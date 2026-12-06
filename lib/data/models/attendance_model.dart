import '../../core/constants/app_constants.dart';

class AttendanceModel {
  final String id;
  final String studentId;
  final String groupId;
  final DateTime date;
  final AttendanceStatus status;
  final bool homeworkDone;
  final String homeworkStatus; // 'done', 'partial', 'notDone', 'none'
  final String recitationRating; // 'ممتاز', 'جيد جداً', 'جيد', 'ضعيف', 'none'
  final double? recitationPoints;
  final String participation; // 'متفاعل', 'عادي', 'خامل', 'none'
  final double? examScore;
  final String note;

  const AttendanceModel({
    required this.id,
    required this.studentId,
    required this.groupId,
    required this.date,
    this.status = AttendanceStatus.present,
    this.homeworkDone = false,
    this.homeworkStatus = 'none',
    this.recitationRating = 'none',
    this.recitationPoints,
    this.participation = 'none',
    this.examScore,
    this.note = '',
  });

  static String normalizeDate(DateTime dt) {
    final y = dt.year.toString().padLeft(4, '0');
    final m = dt.month.toString().padLeft(2, '0');
    final d = dt.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  static String generateId(String studentId, DateTime dt) {
    return '${studentId}_${normalizeDate(dt)}';
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id.isNotEmpty ? id : generateId(studentId, date),
      'student_id': studentId,
      'group_id': groupId,
      'date': normalizeDate(date),
      'status': status.label,
      'homework_done': (homeworkStatus == 'done' || homeworkDone) ? 1 : 0,
      'homework_status': homeworkStatus,
      'recitation_rating': recitationRating,
      'recitation_points': recitationPoints,
      'participation': participation,
      'exam_score': examScore,
      'note': note,
    };
  }

  factory AttendanceModel.fromMap(Map<String, dynamic> map) {
    final bool hwDone = (map['homework_done'] as int? ?? 0) == 1;
    final String hwStatus = (map['homework_status'] as String?) ?? (hwDone ? 'done' : 'none');
    final rawDateStr = map['date'] as String;
    final parsed = DateTime.parse(rawDateStr);
    final normalizedDate = DateTime(parsed.year, parsed.month, parsed.day);

    return AttendanceModel(
      id: map['id'] as String? ?? '',
      studentId: map['student_id'] as String,
      groupId: map['group_id'] as String,
      date: normalizedDate,
      status: AttendanceStatusExt.fromLabel(map['status'] as String? ?? 'حاضر'),
      homeworkDone: hwDone || hwStatus == 'done',
      homeworkStatus: hwStatus,
      recitationRating: (map['recitation_rating'] as String?) ?? 'none',
      recitationPoints: map['recitation_points'] != null ? (map['recitation_points'] as num).toDouble() : null,
      participation: (map['participation'] as String?) ?? 'none',
      examScore: map['exam_score'] != null ? (map['exam_score'] as num).toDouble() : null,
      note: map['note'] as String? ?? '',
    );
  }

  AttendanceModel copyWith({
    String? id,
    String? studentId,
    String? groupId,
    DateTime? date,
    AttendanceStatus? status,
    bool? homeworkDone,
    String? homeworkStatus,
    String? recitationRating,
    double? recitationPoints,
    String? participation,
    double? examScore,
    String? note,
  }) {
    return AttendanceModel(
      id: id ?? this.id,
      studentId: studentId ?? this.studentId,
      groupId: groupId ?? this.groupId,
      date: date ?? this.date,
      status: status ?? this.status,
      homeworkDone: homeworkDone ?? this.homeworkDone,
      homeworkStatus: homeworkStatus ?? this.homeworkStatus,
      recitationRating: recitationRating ?? this.recitationRating,
      recitationPoints: recitationPoints ?? this.recitationPoints,
      participation: participation ?? this.participation,
      examScore: examScore ?? this.examScore,
      note: note ?? this.note,
    );
  }

  bool get isPresent => status == AttendanceStatus.present;
  bool get isAbsent => status == AttendanceStatus.absent;
  bool get isExcused => status == AttendanceStatus.excused;
  bool get isCancelled => status == AttendanceStatus.cancelled;
}
