import 'dart:math';

import '../models/pdf_exam_models.dart';

enum DifficultyMode { easy, medium, hard, graded, none }

extension DifficultyModeLabel on DifficultyMode {
  String get label {
    switch (this) {
      case DifficultyMode.easy:
        return 'سهل';
      case DifficultyMode.medium:
        return 'متوسط';
      case DifficultyMode.hard:
        return 'صعب';
      case DifficultyMode.graded:
        return 'متدرج';
      case DifficultyMode.none:
        return 'بدون';
    }
  }
}

/// اختيار المعلم لقسم واحد قبل البناء.
class SectionPlan {
  final ExamSection source;
  bool included = true;
  int count;

  /// درجة السؤال في هذا القسم (null = الافتراضي).
  double? marks;

  SectionPlan(this.source) : count = source.questions.length;

  int get available => source.questions.length;
}

class BuildResult {
  final PdfExam exam;
  final List<String> warnings;
  BuildResult(this.exam, this.warnings);
}

/// منطق الاختيار والترتيب والترقيم والدرجات — بالكود وليس بالموديل.
class ExamBuilder {
  static const double defaultMarks = 2;

  /// نسب المتدرج: سهل / متوسط / صعب.
  static const List<double> gradedRatios = [0.3, 0.5, 0.2];

  /// يوزّع [n] على النسب بطريقة أكبر باقي. يرجع [easy, medium, hard].
  static List<int> largestRemainder(int n, List<double> ratios) {
    final exact = ratios.map((r) => r * n).toList();
    final result = exact.map((e) => e.floor()).toList();
    var left = n - result.fold(0, (a, b) => a + b);
    final order = List<int>.generate(ratios.length, (i) => i)
      ..sort((a, b) => (exact[b] - exact[b].floor()).compareTo(exact[a] - exact[a].floor()));
    for (var i = 0; left > 0; i = (i + 1) % order.length) {
      result[order[i]]++;
      left--;
    }
    return result;
  }

  static BuildResult build({
    required String id,
    required List<SectionPlan> plans,
    required ExamHeader header,
    required DifficultyMode mode,
    required bool hasAnswerSheet,
    Random? random,
  }) {
    final rnd = random ?? Random();
    final warnings = <String>[];
    final sections = <ExamSection>[];

    for (final plan in plans) {
      if (!plan.included || plan.count <= 0) continue;
      final src = plan.source;
      final pool = src.questions;
      var want = plan.count;
      if (want > pool.length) {
        warnings.add('قسم "${src.title}": المطلوب $want والمتاح ${pool.length} فقط — تم استخدام الموجود.');
        want = pool.length;
      }

      List<ExamQuestion> picked;
      switch (mode) {
        case DifficultyMode.none:
          picked = _take(pool, want, rnd);
          break;
        case DifficultyMode.easy:
        case DifficultyMode.medium:
        case DifficultyMode.hard:
          final level = mode == DifficultyMode.easy
              ? Difficulty.easy
              : mode == DifficultyMode.medium
                  ? Difficulty.medium
                  : Difficulty.hard;
          final filtered = pool.where((q) => q.difficulty == level).toList();
          if (filtered.length < want) {
            warnings.add('قسم "${src.title}": المتاح من مستوى "${Difficulty.label(level)}" ${filtered.length} فقط من المطلوب $want — لم يتم التعويض من مستوى آخر.');
          }
          picked = _take(filtered, want, rnd);
          break;
        case DifficultyMode.graded:
          final targets = largestRemainder(want, gradedRatios);
          picked = [];
          for (var i = 0; i < Difficulty.all.length; i++) {
            final level = Difficulty.all[i];
            final avail = pool.where((q) => q.difficulty == level).toList();
            if (avail.length < targets[i]) {
              warnings.add('قسم "${src.title}": مستوى "${Difficulty.label(level)}" ناقص — المطلوب ${targets[i]} والمتاح ${avail.length} (لم يتم تعديل التوزيع).');
            }
            picked.addAll(_take(avail, targets[i], rnd));
          }
          break;
      }

      // الترتيب عشوائي داخل القسم
      picked.shuffle(rnd);
      if (picked.isEmpty) continue;

      final per = plan.marks ?? defaultMarks;
      final out = picked.map((q) {
        final c = q.clone();
        if (c.subQuestions.isNotEmpty) {
          for (final sq in c.subQuestions) {
            sq.marks = per;
          }
          c.marks = per * c.subQuestions.length;
        } else {
          c.marks = per;
        }
        return c;
      }).toList();
      sections.add(ExamSection(
        id: src.id,
        title: src.title,
        format: src.format,
        perQuestionMarks: per,
        questions: out,
      ));
    }

    if (mode != DifficultyMode.none) {
      warnings.add('تصنيف الصعوبة اجتهاد من الذكاء الاصطناعي — راجع مستوى الأسئلة قبل الاعتماد.');
    }

    final exam = PdfExam(id: id, header: header, sections: sections, hasAnswerSheet: hasAnswerSheet);
    final review = exam.sections.fold(0, (a, s) => a + s.questions.where((q) => q.needsReview).length);
    if (review > 0) warnings.add('$review سؤال معلّم "يحتاج مراجعة" — راجعه أو عدّله أو احذفه.');
    final scans = exam.sections.fold(0, (a, s) => a + s.questions.where((q) => q.fromScan).length);
    if (scans > 0) warnings.add('$scans سؤال من صفحات ممسوحة (سكان) — راجع النص.');
    final mismatch = exam.totalMarksMismatchWarning;
    if (mismatch != null) warnings.add(mismatch);
    exam.warnings = warnings;
    return BuildResult(exam, warnings);
  }

  static List<ExamQuestion> _take(List<ExamQuestion> from, int n, Random rnd) {
    final copy = List<ExamQuestion>.from(from)..shuffle(rnd);
    return copy.take(n).toList();
  }
}
