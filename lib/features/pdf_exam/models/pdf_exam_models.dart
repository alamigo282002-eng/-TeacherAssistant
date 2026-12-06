/// نماذج بيانات ميزة "تجهيز امتحان من PDF".
///
/// نفس النماذج تُستخدم لقراءة رد Gemini (حقول snake_case) ولحفظ الامتحان محليًا،
/// لذلك الـ fromJson متسامح مع القيم الناقصة / null.
library;

import 'dart:convert';

/// مصادر الإجابة.
class AnswerSource {
  static const String fromPdf = 'from_pdf';
  static const String explanationFile = 'explanation_file';
  static const String outsidePdf = 'outside_pdf';
  static const String needsTeacherReview = 'needs_teacher_review';
  static const String manual = 'manual';

  /// النص الثابت الذي يرجعه الموديل عند عدم التأكد.
  static const String needsReviewAnswerText = 'محتاج مراجعة المعلم';
}

/// أنواع الأقسام.
class QFormat {
  static const String mcq = 'mcq';
  static const String trueFalse = 'true_false';
  static const String fillBlank = 'fill_blank';
  static const String matching = 'matching';
  static const String passage = 'passage';
  static const String open = 'open';

  static const List<String> all = [mcq, trueFalse, fillBlank, matching, passage, open];

  static String normalize(String? v) => all.contains(v) ? v! : open;
}

class Difficulty {
  static const String easy = 'easy';
  static const String medium = 'medium';
  static const String hard = 'hard';
  static const List<String> all = [easy, medium, hard];

  static String normalize(String? v) => all.contains(v) ? v! : medium;

  static String label(String v) {
    switch (v) {
      case easy:
        return 'سهل';
      case hard:
        return 'صعب';
      default:
        return 'متوسط';
    }
  }
}

List<String> _strList(dynamic v) {
  if (v is List) return v.where((e) => e != null).map((e) => e.toString()).toList();
  return <String>[];
}

String? _nullableStr(dynamic v) {
  if (v == null) return null;
  final s = v.toString();
  return s.trim().isEmpty ? null : s;
}

/// سؤال فرعي داخل قطعة.
class SubQuestion {
  String id;
  String originalNumber;
  String text;
  List<String> choices;
  String? pdfAnswer;

  /// الإجابة النهائية المعروضة (من PDF أو من الذكاء الاصطناعي أو يدوية).
  String? answer;
  String? answerSource;

  /// درجة السؤال الفرعي (اختياري، في حالة تقسيم درجة القطعة).
  double? marks;

  SubQuestion({
    required this.id,
    this.originalNumber = '',
    this.text = '',
    List<String>? choices,
    this.pdfAnswer,
    this.answer,
    this.answerSource,
    this.marks,
  }) : choices = choices ?? <String>[];

  factory SubQuestion.fromJson(Map<String, dynamic> j) => SubQuestion(
        id: (j['id'] ?? '').toString(),
        originalNumber: (j['original_number'] ?? '').toString(),
        text: (j['text'] ?? '').toString(),
        choices: _strList(j['choices']),
        pdfAnswer: _nullableStr(j['pdf_answer']),
        answer: _nullableStr(j['answer']),
        answerSource: _nullableStr(j['answer_source']),
        marks: j['marks'] is num ? (j['marks'] as num).toDouble() : null,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'original_number': originalNumber,
        'text': text,
        'choices': choices,
        'pdf_answer': pdfAnswer,
        'answer': answer,
        'answer_source': answerSource,
        if (marks != null) 'marks': marks,
      };

  SubQuestion clone() => SubQuestion.fromJson(toJson());
}

/// سؤال (أو قطعة تحتوي أسئلة فرعية تُعامل كوحدة واحدة).
class ExamQuestion {
  String id;
  String originalNumber;
  int page;
  String text;
  List<String> choices;
  List<String> left;
  List<String> right;
  String passage;
  List<SubQuestion> subQuestions;
  bool hasFigure;
  String figureNote;
  String? pdfAnswer;
  String difficulty;
  bool isDifficultyClassified;
  String difficultyReason;
  bool needsReview;
  String reviewReason;

  /// جاء من صفحة ممسوحة (OCR عبر الموديل) ويحتاج مراجعة النص.
  bool fromScan;

  /// أضافه المعلم يدويًا.
  bool manual;

  /// درجة السؤال (أو القطعة كاملة).
  double marks;

  String? answer;
  String? answerSource;
  String? shortExplanation;

  ExamQuestion({
    required this.id,
    this.originalNumber = '',
    this.page = 0,
    this.text = '',
    List<String>? choices,
    List<String>? left,
    List<String>? right,
    this.passage = '',
    List<SubQuestion>? subQuestions,
    this.hasFigure = false,
    this.figureNote = '',
    this.pdfAnswer,
    this.difficulty = Difficulty.medium,
    this.isDifficultyClassified = false,
    this.difficultyReason = '',
    this.needsReview = false,
    this.reviewReason = '',
    this.fromScan = false,
    this.manual = false,
    this.marks = 2,
    this.answer,
    this.answerSource,
    this.shortExplanation,
  })  : choices = choices ?? <String>[],
        left = left ?? <String>[],
        right = right ?? <String>[],
        subQuestions = subQuestions ?? <SubQuestion>[];

  bool get isPassage => passage.trim().isNotEmpty || subQuestions.isNotEmpty;

  factory ExamQuestion.fromJson(Map<String, dynamic> j) {
    final subs = <SubQuestion>[];
    if (j['sub_questions'] is List) {
      for (final s in (j['sub_questions'] as List)) {
        if (s is Map) subs.add(SubQuestion.fromJson(Map<String, dynamic>.from(s)));
      }
    }
    final status = (j['status'] ?? '').toString();
    final hasDiff = j['difficulty'] != null && j['difficulty'].toString().trim().isNotEmpty;
    final isClassified = j['is_difficulty_classified'] is bool
        ? (j['is_difficulty_classified'] as bool)
        : hasDiff;
    return ExamQuestion(
      id: (j['id'] ?? '').toString(),
      originalNumber: (j['original_number'] ?? '').toString(),
      page: j['page'] is num ? (j['page'] as num).toInt() : int.tryParse('${j['page']}') ?? 0,
      text: (j['text'] ?? '').toString(),
      choices: _strList(j['choices']),
      left: _strList(j['left']),
      right: _strList(j['right']),
      passage: (j['passage'] ?? '').toString(),
      subQuestions: subs,
      hasFigure: j['has_figure'] == true,
      figureNote: (j['figure_note'] ?? '').toString(),
      pdfAnswer: _nullableStr(j['pdf_answer']),
      difficulty: Difficulty.normalize(j['difficulty']?.toString()),
      isDifficultyClassified: isClassified,
      difficultyReason: (j['difficulty_reason'] ?? '').toString(),
      needsReview: j['needs_review'] == true || status == 'needs_review',
      reviewReason: (j['review_reason'] ?? '').toString(),
      fromScan: j['from_scan'] == true,
      manual: j['manual'] == true,
      marks: j['marks'] is num ? (j['marks'] as num).toDouble() : 2,
      answer: _nullableStr(j['answer']),
      answerSource: _nullableStr(j['answer_source']),
      shortExplanation: _nullableStr(j['short_explanation']),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'original_number': originalNumber,
        'page': page,
        'text': text,
        'choices': choices,
        'left': left,
        'right': right,
        'passage': passage,
        'sub_questions': subQuestions.map((e) => e.toJson()).toList(),
        'has_figure': hasFigure,
        'figure_note': figureNote,
        'pdf_answer': pdfAnswer,
        'difficulty': difficulty,
        'is_difficulty_classified': isDifficultyClassified,
        'difficulty_reason': difficultyReason,
        'needs_review': needsReview,
        'review_reason': reviewReason,
        'from_scan': fromScan,
        'manual': manual,
        'marks': marks,
        'answer': answer,
        'answer_source': answerSource,
        'short_explanation': shortExplanation,
      };

  ExamQuestion clone() => ExamQuestion.fromJson(toJson());
}

/// قسم من الامتحان (بنفس عنوان القسم في الـ PDF).
class ExamSection {
  String id;
  String title;
  String format;
  /// درجة السؤال الموحدة للقسم (الافتراضي 2، تنطبق على كل سؤال فرعي في القطعة).
  double? perQuestionMarks;

  List<ExamQuestion> questions;

  ExamSection({
    required this.id,
    required this.title,
    this.format = QFormat.open,
    this.perQuestionMarks,
    List<ExamQuestion>? questions,
  }) : questions = questions ?? <ExamQuestion>[];

  /// استنتاج درجة السؤال الحالية في القسم (الافتراضي 2.0).
  double get currentPerQuestionMarks {
    if (perQuestionMarks != null && perQuestionMarks! > 0) return perQuestionMarks!;
    if (questions.isNotEmpty) {
      final first = questions.first;
      if (first.subQuestions.isNotEmpty) {
        final sqWithMarks = first.subQuestions.firstWhere(
          (sq) => sq.marks != null && sq.marks! > 0,
          orElse: () => first.subQuestions.first,
        );
        if (sqWithMarks.marks != null && sqWithMarks.marks! > 0) {
          return sqWithMarks.marks!;
        }
        return first.marks / first.subQuestions.length;
      }
      return first.marks;
    }
    return 2.0;
  }

  factory ExamSection.fromJson(Map<String, dynamic> j) {
    final qs = <ExamQuestion>[];
    if (j['questions'] is List) {
      for (final q in (j['questions'] as List)) {
        if (q is Map) qs.add(ExamQuestion.fromJson(Map<String, dynamic>.from(q)));
      }
    }
    return ExamSection(
      id: (j['id'] ?? '').toString(),
      title: (j['title'] ?? '').toString(),
      format: QFormat.normalize(j['format']?.toString()),
      perQuestionMarks: j['per_question_marks'] is num ? (j['per_question_marks'] as num).toDouble() : null,
      questions: qs,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'format': format,
        if (perQuestionMarks != null) 'per_question_marks': perQuestionMarks,
        'questions': questions.map((e) => e.toJson()).toList(),
      };

  ExamSection clone() => ExamSection.fromJson(toJson());
}

/// ترويسة وفوتر الامتحان (كلها قابلة للتعديل).
class ExamHeader {
  String orgTitle;
  String subject;
  String teacherName;
  String date;
  String grade;
  int? durationMinutes;

  /// الدرجة الكلية التي كتبها المعلم (اختياري) — للتنبيه فقط.
  double? requestedTotalMarks;
  String examTitle;
  String footer;

  ExamHeader({
    this.orgTitle = '',
    this.subject = '',
    this.teacherName = '',
    this.date = '',
    this.grade = '',
    this.durationMinutes,
    this.requestedTotalMarks,
    this.examTitle = '',
    this.footer = '',
  });

  factory ExamHeader.fromJson(Map<String, dynamic> j) => ExamHeader(
        orgTitle: (j['org_title'] ?? '').toString(),
        subject: (j['subject'] ?? '').toString(),
        teacherName: (j['teacher_name'] ?? '').toString(),
        date: (j['date'] ?? '').toString(),
        grade: (j['grade'] ?? '').toString(),
        durationMinutes: j['duration'] is num ? (j['duration'] as num).toInt() : null,
        requestedTotalMarks: j['requested_total'] is num ? (j['requested_total'] as num).toDouble() : null,
        examTitle: (j['exam_title'] ?? '').toString(),
        footer: (j['footer'] ?? '').toString(),
      );

  Map<String, dynamic> toJson() => {
        'org_title': orgTitle,
        'subject': subject,
        'teacher_name': teacherName,
        'date': date,
        'grade': grade,
        'duration': durationMinutes,
        'requested_total': requestedTotalMarks,
        'exam_title': examTitle,
        'footer': footer,
      };

  ExamHeader clone() => ExamHeader.fromJson(toJson());
}

/// الامتحان الكامل المحفوظ محليًا.
class PdfExam {
  String id;
  ExamHeader header;
  List<ExamSection> sections;
  bool hasAnswerSheet;
  List<String> warnings;
  DateTime createdAt;
  DateTime updatedAt;

  PdfExam({
    required this.id,
    required this.header,
    List<ExamSection>? sections,
    this.hasAnswerSheet = false,
    List<String>? warnings,
    DateTime? createdAt,
    DateTime? updatedAt,
  })  : sections = sections ?? <ExamSection>[],
        warnings = warnings ?? <String>[],
        createdAt = createdAt ?? DateTime.now(),
        updatedAt = updatedAt ?? DateTime.now();

  /// عدد الأسئلة (القطعة تُحسب سؤالًا واحدًا).
  int get questionCount => sections.fold(0, (a, s) => a + s.questions.length);

  /// الدرجة الكلية = مجموع الدرجات (تُعاد تلقائيًا مع كل تعديل).
  double get totalMarks => sections.fold(0.0, (a, s) => a + s.questions.fold(0.0, (b, q) => b + q.marks));

  /// الترقيم المتسلسل الجديد: id السؤال -> رقمه.
  Map<String, int> get numbering {
    final m = <String, int>{};
    var n = 1;
    for (final s in sections) {
      for (final q in s.questions) {
        m[q.id] = n++;
      }
    }
    return m;
  }

  /// تنبيه لو الدرجة الكلية التي كتبها المعلم تختلف عن المجموع الفعلي (بدون تغيير).
  String? get totalMarksMismatchWarning {
    final r = header.requestedTotalMarks;
    if (r == null) return null;
    if ((r - totalMarks).abs() < 0.001) return null;
    return 'الدرجة الكلية المكتوبة (${fmtMarks(r)}) تختلف عن مجموع درجات الأسئلة (${fmtMarks(totalMarks)}). لم يتم تغيير أي شيء.';
  }

  /// عدد الإجابات التي تحتاج مراجعة قبل الطباعة (برتقالي/أحمر).
  int get answersNeedingReviewCount {
    var c = 0;
    bool flagged(String? s) => s == AnswerSource.outsidePdf || s == AnswerSource.needsTeacherReview;
    for (final s in sections) {
      for (final q in s.questions) {
        if (q.subQuestions.isNotEmpty) {
          for (final sq in q.subQuestions) {
            if (flagged(sq.answerSource)) c++;
          }
          if (q.subQuestions.every((sq) => sq.answerSource == null) && flagged(q.answerSource)) c++;
        } else if (flagged(q.answerSource)) {
          c++;
        }
      }
    }
    return c;
  }

  factory PdfExam.fromJson(Map<String, dynamic> j) {
    final secs = <ExamSection>[];
    if (j['sections'] is List) {
      for (final s in (j['sections'] as List)) {
        if (s is Map) secs.add(ExamSection.fromJson(Map<String, dynamic>.from(s)));
      }
    }
    return PdfExam(
      id: (j['id'] ?? '').toString(),
      header: ExamHeader.fromJson(Map<String, dynamic>.from((j['header'] as Map?) ?? {})),
      sections: secs,
      hasAnswerSheet: j['has_answer_sheet'] == true,
      warnings: _strList(j['warnings']),
      createdAt: DateTime.fromMillisecondsSinceEpoch((j['created_at'] as num?)?.toInt() ?? 0),
      updatedAt: DateTime.fromMillisecondsSinceEpoch((j['updated_at'] as num?)?.toInt() ?? 0),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'header': header.toJson(),
        'sections': sections.map((e) => e.toJson()).toList(),
        'has_answer_sheet': hasAnswerSheet,
        'warnings': warnings,
        'created_at': createdAt.millisecondsSinceEpoch,
        'updated_at': updatedAt.millisecondsSinceEpoch,
      };

  String encode() => jsonEncode(toJson());

  PdfExam clone({String? newId}) {
    final c = PdfExam.fromJson(jsonDecode(encode()) as Map<String, dynamic>);
    if (newId != null) c.id = newId;
    return c;
  }
}

/// تنسيق الدرجة: 2 -> "2"، 1.5 -> "1.5".
String fmtMarks(double v) => v == v.roundToDouble() ? v.toInt().toString() : v.toString();

/// "[2 درجات]".
String marksLabel(double v) {
  final s = fmtMarks(v);
  if (v == 1) return '[1 درجة]';
  if (v == 2) return '[2 درجات]';
  return v >= 3 && v <= 10 && v == v.roundToDouble() ? '[$s درجات]' : '[$s درجة]';
}
