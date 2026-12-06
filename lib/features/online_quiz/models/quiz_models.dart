import 'dart:convert';

import '../../../data/models/student_model.dart';

/// نموذج سؤال الكويز الأونلاين
class QuizQuestion {
  final String id;
  String text;
  List<String> options;
  int correctOption; // 0, 1, 2, 3
  double points;
  String? imageUrl;

  QuizQuestion({
    required this.id,
    required this.text,
    required this.options,
    this.correctOption = 0,
    this.points = 1.0,
    this.imageUrl,
  });

  Map<String, dynamic> toMap() => {
    'id': id,
    'text': text,
    'options': options,
    'correctOption': correctOption,
    'points': points,
    'imageUrl': imageUrl,
  };

  factory QuizQuestion.fromMap(Map<String, dynamic> map) {
    return QuizQuestion(
      id: map['id'] as String? ?? '',
      text: map['text'] as String? ?? '',
      options: (map['options'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          ['', '', '', ''],
      correctOption: (map['correctOption'] as num?)?.toInt() ?? 0,
      points: (map['points'] as num?)?.toDouble() ?? 1.0,
      imageUrl: map['imageUrl'] as String?,
    );
  }

  QuizQuestion copyWith({
    String? id,
    String? text,
    List<String>? options,
    int? correctOption,
    double? points,
    String? imageUrl,
  }) {
    return QuizQuestion(
      id: id ?? this.id,
      text: text ?? this.text,
      options: options ?? List.from(this.options),
      correctOption: correctOption ?? this.correctOption,
      points: points ?? this.points,
      imageUrl: imageUrl ?? this.imageUrl,
    );
  }
}

/// نموذج تسليم الطالب في السيرفر السحابي مع تقرير مكافحة الغش
class QuizSubmission {
  final String? studentId;
  final String studentName;
  final double score;
  final double totalScore;
  final String submittedAt;
  final int tabSwitches;

  const QuizSubmission({
    this.studentId,
    required this.studentName,
    required this.score,
    required this.totalScore,
    required this.submittedAt,
    this.tabSwitches = 0,
  });

  double get percentage =>
      totalScore > 0 ? ((score / totalScore) * 100).roundToDouble() : 0.0;

  bool get hasSuspiciousActivity => tabSwitches > 0;

  factory QuizSubmission.fromMap(Map<String, dynamic> map) {
    final rawId = (map['student_id'] ?? map['studentId'])?.toString().trim();
    return QuizSubmission(
      studentId: (rawId != null && rawId.isNotEmpty) ? rawId : null,
      studentName: map['student_name'] as String? ??
          map['studentName'] as String? ??
          'طالب غير معروف',
      score: (map['score'] as num?)?.toDouble() ?? 0.0,
      totalScore: (map['total_score'] as num?)?.toDouble() ??
          (map['totalScore'] as num?)?.toDouble() ??
          0.0,
      submittedAt: map['submitted_at'] as String? ??
          map['submittedAt'] as String? ??
          '',
      tabSwitches: (map['tab_switches'] as num?)?.toInt() ??
          (map['tabSwitches'] as num?)?.toInt() ??
          0,
    );
  }
}

/// مطابقة تسليمات الاختبار الأونلاين مع سجل الطلاب بدون تخمين جزئي (`contains`).
class QuizSubmissionMatcher {
  static String normalizeName(String name) {
    return name
        .trim()
        .replaceAll(RegExp(r'[\u064B-\u065F\u0670]'), '')
        .replaceAll(RegExp(r'\s+'), ' ')
        .toLowerCase();
  }

  /// يطابق عبر `studentId` أولًا؛ وعند غيابه فقط يطابق بالاسم التام الفريد.
  static StudentModel? matchStudent(
    QuizSubmission submission,
    List<StudentModel> students,
  ) {
    final id = submission.studentId?.trim();
    if (id != null && id.isNotEmpty) {
      return students.where((s) => s.id == id).firstOrNull;
    }

    final normalizedTarget = normalizeName(submission.studentName);
    if (normalizedTarget.isEmpty) return null;

    final exactMatches = students
        .where((s) => normalizeName(s.name) == normalizedTarget)
        .toList();
    if (exactMatches.length == 1) {
      return exactMatches.single;
    }
    return null;
  }

  /// إرجاع الطلاب الذين لم يُطابَق لهم تسليم بعد.
  static List<StudentModel> pendingStudents(
    List<QuizSubmission> submissions,
    List<StudentModel> students,
  ) {
    final matchedStudentIds = <String>{};
    for (final sub in submissions) {
      final matched = matchStudent(sub, students);
      if (matched != null) {
        matchedStudentIds.add(matched.id);
      }
    }
    return students.where((st) => !matchedStudentIds.contains(st.id)).toList();
  }
}

/// نموذج بيانات الكويز المحلي المخزن
class OnlineQuizDraft {
  final String id;
  final String groupId;
  final String groupName;
  final String title;
  final int durationMin;
  final List<QuizQuestion> questions;
  final DateTime createdAt;
  final bool isPublished;
  final String? publishedUrl;
  final bool isClosed;
  final bool shuffleQuestions;

  const OnlineQuizDraft({
    required this.id,
    required this.groupId,
    required this.groupName,
    required this.title,
    this.durationMin = 15,
    required this.questions,
    required this.createdAt,
    this.isPublished = false,
    this.publishedUrl,
    this.isClosed = false,
    this.shuffleQuestions = false,
  });

  double get totalPoints =>
      questions.fold(0.0, (sum, q) => sum + q.points);

  OnlineQuizDraft copyWith({
    String? id,
    String? groupId,
    String? groupName,
    String? title,
    int? durationMin,
    List<QuizQuestion>? questions,
    DateTime? createdAt,
    bool? isPublished,
    String? publishedUrl,
    bool? isClosed,
    bool? shuffleQuestions,
  }) {
    return OnlineQuizDraft(
      id: id ?? this.id,
      groupId: groupId ?? this.groupId,
      groupName: groupName ?? this.groupName,
      title: title ?? this.title,
      durationMin: durationMin ?? this.durationMin,
      questions: questions ?? this.questions,
      createdAt: createdAt ?? this.createdAt,
      isPublished: isPublished ?? this.isPublished,
      publishedUrl: publishedUrl ?? this.publishedUrl,
      isClosed: isClosed ?? this.isClosed,
      shuffleQuestions: shuffleQuestions ?? this.shuffleQuestions,
    );
  }

  Map<String, dynamic> toMap() => {
    'id': id,
    'groupId': groupId,
    'groupName': groupName,
    'title': title,
    'durationMin': durationMin,
    'questions': questions.map((q) => q.toMap()).toList(),
    'createdAt': createdAt.toIso8601String(),
    'isPublished': isPublished,
    'publishedUrl': publishedUrl,
    'isClosed': isClosed,
    'shuffleQuestions': shuffleQuestions,
  };

  factory OnlineQuizDraft.fromMap(Map<String, dynamic> map) {
    return OnlineQuizDraft(
      id: map['id'] as String? ?? '',
      groupId: map['groupId'] as String? ?? '',
      groupName: map['groupName'] as String? ?? '',
      title: map['title'] as String? ?? '',
      durationMin: (map['durationMin'] as num?)?.toInt() ?? 15,
      questions: ((map['questions'] as List<dynamic>?) ?? [])
          .map((e) => QuizQuestion.fromMap(e as Map<String, dynamic>))
          .toList(),
      createdAt: DateTime.tryParse(map['createdAt'] as String? ?? '') ??
          DateTime.now(),
      isPublished: map['isPublished'] as bool? ?? false,
      publishedUrl: map['publishedUrl'] as String?,
      isClosed: map['isClosed'] as bool? ?? false,
      shuffleQuestions: map['shuffleQuestions'] as bool? ?? false,
    );
  }

  String toJson() => jsonEncode(toMap());
  factory OnlineQuizDraft.fromJson(String str) =>
      OnlineQuizDraft.fromMap(jsonDecode(str) as Map<String, dynamic>);
}
