import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:helper/core/constants/app_constants.dart';
import 'package:helper/core/pdf/generation/pdf_components.dart';
import 'package:helper/core/pdf/generation/pdf_exporter.dart';
import 'package:helper/core/pdf/generation/pdf_theme.dart';
import 'package:helper/core/utils/pdf_generator.dart';
import 'package:helper/data/models/group_model.dart';
import 'package:helper/features/pdf_exam/models/pdf_exam_models.dart';
import 'package:helper/features/pdf_exam/services/exam_pdf_builder.dart';
import 'package:helper/features/pdf_exam/services/pdf_exam_prompts.dart';
import 'package:helper/features/pdf_exam/services/gemini_pdf_client.dart';
import 'package:helper/features/pdf_exam/services/pdf_extraction_cache.dart';
import 'package:helper/features/pdf_exam/services/pdf_extraction_service.dart';
import 'package:pdf/widgets.dart' as pw;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('T2 PdfTheme and ExamPdfBuilder', () {
    test('PdfTheme defaults and presets', () {
      const theme = PdfTheme.standard;
      expect(theme.titleSize, 20.0);
      expect(theme.sectionTitleSize, 13.0);
      expect(theme.bodySize, 11.0);
      expect(theme.smallSize, 9.0);
      expect(theme.margin, 28.0);
      expect(PdfTheme.presetAccents.length, 5);

      final custom = PdfTheme.withPrimary(0xFF0E6251);
      expect(custom.primary.toHex(), isNotEmpty);
    });

    test('ExamPdfBuilder exports exam with Arabic, numbers, and English terms', () async {
      final exam = PdfExam(
        id: 'test_e1',
        header: ExamHeader(
          examTitle: 'امتحان تجريبي شامل - مادة العلوم',
          subject: 'العلوم والفيزياء (Science)',
          grade: 'الصف الثالث الإعدادي',
          teacherName: 'أ/ محمد أحمد',
          durationMinutes: 60,
          requestedTotalMarks: 20,
          footer: 'مدرسة التفوق الحديثة · تمنياتنا بالتوفيق',
        ),
        sections: [
          ExamSection(
            id: 's1',
            title: 'اختر الإجابة الصحيحة (MCQ)',
            format: QFormat.mcq,
            questions: [
              ExamQuestion(
                id: 's1-q1',
                text: 'ما هي وحدة قياس السرعة (Speed) في النظام الدولي؟',
                choices: ['متر/ثانية (m/s)', 'كيلومتر/ساعة', 'متر/ثانية² (m/s²)', 'نيوتن (Newton)'],
                marks: 2,
                pdfAnswer: 'متر/ثانية (m/s)',
                answer: 'متر/ثانية (m/s)',
                answerSource: AnswerSource.fromPdf,
              ),
              ExamQuestion(
                id: 's1-q2',
                text: 'عجلة الجاذبية الأرضية g تُقدَّر بحوالي 9.8 م/ث² تقريباً.',
                choices: ['صواب', 'خطأ'],
                marks: 2,
                answer: 'صواب',
                answerSource: AnswerSource.outsidePdf,
                shortExplanation: 'قيمة ثابتة عند سطح البحر.',
              ),
            ],
          ),
          ExamSection(
            id: 's2',
            title: 'القراءة والتحليل العلمي',
            format: QFormat.passage,
            questions: [
              ExamQuestion(
                id: 's2-q3',
                text: 'اقرأ الفقرة التالية ثم أجب:',
                passage: 'تعتبر الطاقة المتجددة (Renewable Energy) من أهم مصادر الطاقة النظيفة في القرن الحادي والعشرين...',
                marks: 4,
                subQuestions: [
                  SubQuestion(
                    id: 's2-q3-a',
                    text: 'اذكر فائدتين للطاقة النظيفة؟',
                    answer: 'تقليل الانبعاثات والحفاظ على البيئة.',
                    answerSource: AnswerSource.needsTeacherReview,
                  ),
                ],
              ),
            ],
          ),
        ],
      );

      // اختبار تصدير الامتحان
      final examBytes = await ExamPdfBuilder.buildExam(exam);
      expect(examBytes, isNotEmpty);
      expect(examBytes.length, greaterThan(1000));

      // اختبار تصدير ورقة الإجابة بالجدول الجديد
      final answersBytes = await ExamPdfBuilder.buildAnswerSheet(exam);
      expect(answersBytes, isNotEmpty);
      expect(answersBytes.length, greaterThan(1000));
    });

    test('T4 Section and Question Marks Calculation and Persistence', () async {
      final s1 = ExamSection(
        id: 's1',
        title: 'اختر الإجابة الصحيحة',
        format: QFormat.mcq,
        perQuestionMarks: 2,
        questions: [
          ExamQuestion(id: 'q1', text: 'سؤال 1', choices: ['أ', 'ب'], marks: 2),
          ExamQuestion(id: 'q2', text: 'سؤال 2', choices: ['أ', 'ب'], marks: 2),
        ],
      );

      final s2 = ExamSection(
        id: 's2',
        title: 'القطعة',
        format: QFormat.passage,
        perQuestionMarks: 2,
        questions: [
          ExamQuestion(
            id: 'q3',
            text: 'اقرأ ثم أجب',
            passage: 'قطعة نصية...',
            marks: 4, // 2 أسئلة فرعية * 2
            subQuestions: [
              SubQuestion(id: 'sq1', text: 'فرعي 1', marks: 2),
              SubQuestion(id: 'sq2', text: 'فرعي 2', marks: 2),
            ],
          ),
        ],
      );

      final exam = PdfExam(
        id: 'e_marks_test',
        header: ExamHeader(examTitle: 'امتحان درجات', subject: 'رياضيات', grade: 'الأول'),
        sections: [s1, s2],
      );

      // 1. المجموع الأولي: 2 + 2 + 4 = 8
      expect(exam.totalMarks, 8.0);
      expect(s1.questions.fold(0.0, (sum, q) => sum + q.marks), 4.0);
      expect(s2.questions.fold(0.0, (sum, q) => sum + q.marks), 4.0);

      // 2. تغيير درجة قسم الاختياري إلى 3
      s1.perQuestionMarks = 3;
      for (final q in s1.questions) {
        q.marks = 3;
      }
      expect(s1.questions.fold(0.0, (sum, q) => sum + q.marks), 6.0);
      expect(exam.totalMarks, 10.0);

      // 3. تغيير درجة قسم القطعة إلى 3 (تنطبق على كل سؤال فرعي)
      s2.perQuestionMarks = 3;
      for (final q in s2.questions) {
        if (q.subQuestions.isNotEmpty) {
          for (final sq in q.subQuestions) {
            sq.marks = 3;
          }
          q.marks = 3.0 * q.subQuestions.length; // 3 * 2 = 6
        } else {
          q.marks = 3;
        }
      }
      expect(s2.questions.fold(0.0, (sum, q) => sum + q.marks), 6.0);
      expect(exam.totalMarks, 12.0);

      // 4. تعديل درجة سؤال واحد (q1 من 3 إلى 5)
      s1.questions.first.marks = 5;
      expect(exam.totalMarks, 14.0); // 5 + 3 + 6 = 14

      // 5. إضافة سؤال يدوي (درجته 3)
      s1.questions.add(ExamQuestion(id: 'q_new', text: 'سؤال جديد', marks: 3));
      expect(exam.totalMarks, 17.0);

      // 6. حذف سؤال
      s1.questions.removeAt(1); // حذف q2 (3 درجات)
      expect(exam.totalMarks, 14.0);

      // 7. التحقق من الحفظ والاسترجاع (Persistence via JSON)
      final json = exam.toJson();
      final restored = PdfExam.fromJson(json);

      expect(restored.totalMarks, 14.0);
      expect(restored.sections.first.perQuestionMarks, 3.0);
      expect(restored.sections.first.questions.first.marks, 5.0);
      expect(restored.sections[1].questions.first.subQuestions.first.marks, 3.0);

      // 8. تصدير PDF بنجاح مع الدرجات الجديدة
      final pdfBytes = await ExamPdfBuilder.buildExam(restored);
      expect(pdfBytes, isNotEmpty);
    });

    test('T5 Prompts and Schemas optimization (Tokens & Time)', () {
      // 1. فحص schema الاستخراج بدون صعوبة: لا تحتوي على difficulty ولا report ولا difficulty_reason
      final schemaNoDiff = PdfExamPrompts.buildExtractionResponseSchema(includeDifficulty: false);
      expect(schemaNoDiff['properties']['sections']['items']['properties'].containsKey('report'), isFalse);
      final qPropsNoDiff = schemaNoDiff['properties']['sections']['items']['properties']['questions']['items']['properties'];
      expect(qPropsNoDiff.containsKey('difficulty'), isFalse);
      expect(qPropsNoDiff.containsKey('difficulty_reason'), isFalse);

      // 2. فحص schema الاستخراج مع الصعوبة: تحتوي فقط على difficulty وبدون difficulty_reason أو report
      final schemaWithDiff = PdfExamPrompts.buildExtractionResponseSchema(includeDifficulty: true);
      final qPropsWithDiff = schemaWithDiff['properties']['sections']['items']['properties']['questions']['items']['properties'];
      expect(qPropsWithDiff.containsKey('difficulty'), isTrue);
      expect(qPropsWithDiff.containsKey('difficulty_reason'), isFalse);

      // 3. فحص schema الإجابات: افتراضياً بدون short_explanation
      final answersDefault = PdfExamPrompts.buildAnswersResponseSchema(includeExplanation: false);
      final aPropsDefault = answersDefault['properties']['answers']['items']['properties'];
      expect(aPropsDefault.containsKey('short_explanation'), isFalse);

      // 4. فحص schema الإجابات عند تفعيل الشرح
      final answersWithExp = PdfExamPrompts.buildAnswersResponseSchema(includeExplanation: true);
      final aPropsWithExp = answersWithExp['properties']['answers']['items']['properties'];
      expect(aPropsWithExp.containsKey('short_explanation'), isTrue);

      // 5. فحص schema تصنيف الصعوبة المنفصل
      final diffSchema = PdfExamPrompts.difficultyClassificationSchema;
      expect(diffSchema['properties']['items']['items']['properties'].containsKey('id'), isTrue);
      expect(diffSchema['properties']['items']['items']['properties'].containsKey('difficulty'), isTrue);
    });

    test('T5 PdfExtractionCache and ExamQuestion difficulty classification', () async {
      final sampleBytes = Uint8List.fromList([1, 2, 3, 4, 5, 6, 7, 8, 9]);
      final hash1 = PdfExtractionCache.computeHash(sampleBytes);
      final hash2 = PdfExtractionCache.computeHash(sampleBytes);
      expect(hash1, equals(hash2));
      expect(hash1.length, 64); // SHA-256 hex length

      final section = ExamSection(
        id: 's1',
        title: 'قسم 1',
        questions: [
          ExamQuestion(id: 'q1', text: 'سؤال 1', difficulty: Difficulty.easy, isDifficultyClassified: true),
          ExamQuestion(id: 'q2', text: 'سؤال 2', isDifficultyClassified: false),
        ],
      );
      final result = ExtractionResult([section], ['ملاحظة 1']);

      // تخزين واسترجاع من الـ Cache
      await PdfExtractionCache.put(hash1, result);
      final cached = await PdfExtractionCache.get(hash1);
      expect(cached, isNotNull);
      expect(cached!.sections.first.questions.first.difficulty, Difficulty.easy);
      expect(cached.sections.first.questions.first.isDifficultyClassified, isTrue);
      expect(cached.sections.first.questions[1].isDifficultyClassified, isFalse);

      // التأكد من استقلالية النسخة (deep clone)
      cached.sections.first.questions[1].difficulty = Difficulty.hard;
      cached.sections.first.questions[1].isDifficultyClassified = true;
      final cachedAgain = await PdfExtractionCache.get(hash1);
      expect(cachedAgain!.sections.first.questions[1].isDifficultyClassified, isFalse);
    });

    test('T6 PdfComponents report widgets build valid trees', () {
      const theme = PdfTheme.standard;

      // 1. reportHeader
      final header = PdfComponents.reportHeader(
        title: 'تقرير مالي شامل',
        subtitle: 'المجموعة الأولى',
        metaItems: [
          (label: 'المعلم', value: 'أ/ محمد'),
          (label: 'التاريخ', value: '2026/10/03'),
        ],
        theme: theme,
      );
      expect(header, isA<pw.Widget>());

      // 2. summaryCards (4 cards)
      final cards = PdfComponents.summaryCards(
        cards: [
          (label: 'نسبة الحضور', value: '95%', valueColor: theme.success, subtext: 'حاضر: 19'),
          (label: 'التحصيل المالي', value: '80%', valueColor: theme.warning, subtext: 'محصل: 4000ج'),
          (label: 'الاختبارات', value: '4', valueColor: theme.primary, subtext: 'اختبارات منجزة'),
          (label: 'إجمالي الطلاب', value: '20', valueColor: theme.primary, subtext: 'طالب مقيد'),
        ],
        theme: theme,
      );
      expect(cards, isA<pw.Widget>());

      // 3. reportTable with totalRow
      final table = PdfComponents.reportTable(
        headers: ['#', 'الاسم', 'المبلغ', 'الحالة'],
        data: [
          ['1', 'علي حسن', '300 ج', 'مسدد'],
          ['2', 'خالد عمر', '300 ج', 'مسدد جزئياً'],
        ],
        totalRow: ['الإجمالي', '2 طالب', '600 ج', '-'],
        theme: theme,
      );
      expect(table, isA<pw.Widget>());
    });

    test('T6 PdfGenerator.generateSchedulePdf exports valid PDF timetable bytes', () async {
      final group1 = GroupModel(
        id: 'g1',
        name: 'مجموعة الثانوية العامة',
        type: GroupType.center,
        subject: 'فيزياء',
        monthlyPrice: 350,
        days: [
          const GroupDay(day: 'السبت', time: '14:00', durationMinutes: 90),
          const GroupDay(day: 'الثلاثاء', time: '14:00', durationMinutes: 90),
        ],
        createdAt: DateTime(2026, 10, 1),
      );

      final weeklyBytes = await PdfGenerator.generateSchedulePdf(
        groups: [group1],
        teacherName: 'أ/ مصطفى كمال',
        teacherPhone: '01000000000',
        isWeekly: true,
      );
      expect(weeklyBytes, isNotEmpty);
      expect(weeklyBytes.length, greaterThan(1500));

      final dailyBytes = await PdfGenerator.generateSchedulePdf(
        groups: [group1],
        teacherName: 'أ/ مصطفى كمال',
        teacherPhone: '01000000000',
        selectedDate: DateTime(2026, 10, 3),
        isWeekly: false,
      );
      expect(dailyBytes, isNotEmpty);
      expect(dailyBytes.length, greaterThan(1500));
    });

    test('GeminiPdfClient maps 404 and deprecated model to modelUnavailable with Arabic message', () {
      final err404 = GeminiPdfClient.mapHttpError(404, '{"error":{"message":"models/gemini-2.0-flash is no longer available."}}');
      expect(err404.kind, PdfExamErrorKind.modelUnavailable);
      expect(err404.message, contains('غير متاح حاليًا'));

      final errNotFound = GeminiPdfClient.mapHttpError(404, '{"error":{"message":"Model not found"}}');
      expect(errNotFound.kind, PdfExamErrorKind.modelUnavailable);
      expect(errNotFound.message, contains('غير متاح حاليًا'));

      final errKey = GeminiPdfClient.mapHttpError(400, '{"error":{"message":"API key not valid"}}');
      expect(errKey.kind, PdfExamErrorKind.apiKey);
      expect(errKey.message, contains('غير صالح'));

      final errRate = GeminiPdfClient.mapHttpError(429, '{"error":{"message":"Resource has been exhausted"}}');
      expect(errRate.kind, PdfExamErrorKind.rateLimit);

      expect(GeminiPdfClient.fallbackModels, contains('gemini-3.8-flash'));
      expect(GeminiPdfClient.fallbackModels, contains('gemini-3.5-flash'));
      expect(GeminiPdfClient.fallbackModels, contains('gemini-3.5-flash-lite'));
    });

    test('PdfExporter cleans filenames safely and preserves Arabic', () {
      expect(PdfExporter.cleanFileName('  امتحان العلوم / شهر أكتوبر: مراجعة  '), 'امتحان العلوم _ شهر أكتوبر_ مراجعة.pdf');
      expect(PdfExporter.cleanFileName('test_exam.pdf'), 'test_exam.pdf');
      expect(PdfExporter.cleanFileName(''), 'document.pdf');
      expect(PdfExporter.cleanFileName('question? "marks" <100> | safe'), 'question_ _marks_ _100_ _ safe.pdf');
    });
  });
}
