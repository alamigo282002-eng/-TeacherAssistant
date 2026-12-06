import 'dart:convert';
import 'dart:typed_data';

import '../models/pdf_exam_models.dart';
import 'gemini_pdf_client.dart';

/// طلب الإجابات (القسم 5) — يُرسل فقط للأسئلة المختارة التي لا إجابة لها في الـ PDF.
class AnswersService {
  static const int chunkSize = 25;
  static const int maxExplanationBytes = 15 * 1024 * 1024;

  static bool _has(String? s) => s != null && s.trim().isNotEmpty;

  /// ينقل بالكود الإجابات الموجودة في الـ PDF (source = from_pdf) دون أي طلب للموديل.
  static void applyPdfAnswers(PdfExam exam) {
    for (final s in exam.sections) {
      for (final q in s.questions) {
        if (q.subQuestions.isNotEmpty) {
          for (final sq in q.subQuestions) {
            if (sq.answer == null && _has(sq.pdfAnswer)) {
              sq.answer = sq.pdfAnswer;
              sq.answerSource = AnswerSource.fromPdf;
            }
          }
        } else if (q.answer == null && _has(q.pdfAnswer)) {
          q.answer = q.pdfAnswer;
          q.answerSource = AnswerSource.fromPdf;
        }
      }
    }
  }

  /// الأسئلة التي ما زالت تحتاج إجابة.
  static List<MapEntry<ExamSection, ExamQuestion>> pending(PdfExam exam) {
    final out = <MapEntry<ExamSection, ExamQuestion>>[];
    for (final s in exam.sections) {
      for (final q in s.questions) {
        final needs = q.subQuestions.isNotEmpty ? q.subQuestions.any((x) => x.answer == null) : q.answer == null;
        if (needs) out.add(MapEntry(s, q));
      }
    }
    return out;
  }

  static Map<String, dynamic> _payload(ExamSection s, ExamQuestion q) => {
        'id': q.id,
        'format': s.format,
        'text': q.isPassage && q.text.trim().isEmpty ? q.passage : q.text,
        if (q.choices.isNotEmpty) 'choices': q.choices,
        if (q.left.isNotEmpty) 'left': q.left,
        if (q.right.isNotEmpty) 'right': q.right,
        if (q.subQuestions.isNotEmpty)
          'sub_questions': q.subQuestions
              .where((x) => x.answer == null)
              .map((x) => {'id': x.id, 'text': x.text, if (x.choices.isNotEmpty) 'choices': x.choices})
              .toList(),
      };

  /// يحل الأسئلة المتبقية على دفعات. كل دفعة تُطبَّق فور نجاحها، فإعادة المحاولة تكمل من حيث توقفت.
  static Future<void> solve({
    required GeminiPdfClient client,
    required PdfExam exam,
    required String subject,
    required String grade,
    Uint8List? explanationPdf,
    bool includeExplanation = false,
    CancelToken? cancel,
    void Function(int done, int total)? onProgress,
  }) async {
    if (explanationPdf != null && explanationPdf.length > maxExplanationBytes) {
      throw PdfExamException(PdfExamErrorKind.unreadable, 'ملف الشرح كبير جدًا (أكثر من 15 ميجا). اختر ملفًا أصغر.');
    }
    final todo = pending(exam);
    final total = todo.length;
    var done = 0;
    onProgress?.call(0, total);

    for (var i = 0; i < todo.length; i += chunkSize) {
      cancel?.throwIfCancelled();
      final chunk = todo.sublist(i, (i + chunkSize).clamp(0, todo.length).toInt());
      final hasExplanation = explanationPdf != null;

      final parts = <Map<String, dynamic>>[];
      if (hasExplanation) {
        parts.add(GeminiPdfClient.textPart('ملف الشرح المرفق من المعلم (احل منه فقط وسجّل source = "explanation_file"):'));
        parts.add(GeminiPdfClient.inlinePart('application/pdf', explanationPdf));
      }
      parts.add(GeminiPdfClient.textPart(jsonEncode({
        'subject': subject,
        'grade': grade,
        if (hasExplanation) 'has_explanation_file': true,
        'questions': chunk.map((e) => _payload(e.key, e.value)).toList(),
      })));

      final res = await client.solve(parts, includeExplanation: includeExplanation, cancel: cancel);
      _apply(chunk.map((e) => e.value).toList(), res);
      done += chunk.length;
      onProgress?.call(done, total);
    }
  }

  static void _apply(List<ExamQuestion> chunk, Map<String, dynamic> res) {
    final err = res['error'];
    final raw = res['answers'];
    final byId = <String, Map<String, dynamic>>{};
    if (raw is List) {
      for (final a in raw) {
        if (a is Map && a['id'] != null) byId[a['id'].toString()] = Map<String, dynamic>.from(a);
      }
    }
    if (byId.isEmpty && err is Map && (err['message'] ?? '').toString().isNotEmpty) {
      throw PdfExamException(PdfExamErrorKind.badResponse, 'تعذر حل الأسئلة: ${err['message']}');
    }

    void set(String id, void Function(String answer, String source, String? expl) apply) {
      final a = byId[id];
      if (a == null) {
        apply(AnswerSource.needsReviewAnswerText, AnswerSource.needsTeacherReview, null);
        return;
      }
      var answer = (a['answer'] ?? '').toString().trim();
      var source = (a['source'] ?? '').toString();
      const allowed = [AnswerSource.explanationFile, AnswerSource.outsidePdf, AnswerSource.needsTeacherReview];
      if (!allowed.contains(source)) source = AnswerSource.needsTeacherReview;
      if (answer.isEmpty || answer == AnswerSource.needsReviewAnswerText) {
        answer = AnswerSource.needsReviewAnswerText;
        source = AnswerSource.needsTeacherReview;
      }
      final ex = (a['short_explanation'] ?? '').toString().trim();
      apply(answer, source, ex.isEmpty ? null : ex);
    }

    for (final q in chunk) {
      if (q.subQuestions.isNotEmpty) {
        for (final sq in q.subQuestions) {
          if (sq.answer != null) continue;
          set(sq.id, (a, s, _) {
            sq.answer = a;
            sq.answerSource = s;
          });
        }
      } else if (q.answer == null) {
        set(q.id, (a, s, e) {
          q.answer = a;
          q.answerSource = s;
          q.shortExplanation = e;
        });
      }
    }
  }
}
