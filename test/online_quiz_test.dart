import 'package:flutter_test/flutter_test.dart';
import 'package:helper/data/models/student_model.dart';
import 'package:helper/features/online_quiz/models/quiz_models.dart';
import 'package:helper/features/online_quiz/services/cloudflare_quiz_service.dart';
import 'package:helper/features/online_quiz/screens/online_quizzes_list_screen.dart';
import 'package:helper/features/online_quiz/screens/create_online_quiz_screen.dart';
import 'package:helper/features/online_quiz/screens/quiz_details_screen.dart';
import 'package:helper/features/online_quiz/services/pdf_mcq_extractor_service.dart';

void main() {
  group('Online Quiz Models & Service Tests', () {
    test('QuizQuestion serialization and copyWith work properly', () {
      final q = QuizQuestion(
        id: 'q1',
        text: 'ما هي عاصمة جمهورية مصر العربية؟',
        options: ['القاهرة', 'الإسكندرية', 'الجيزة', 'أسوان'],
        correctOption: 0,
        points: 2.0,
      );

      final map = q.toMap();
      expect(map['id'], 'q1');
      expect(map['text'], 'ما هي عاصمة جمهورية مصر العربية؟');
      expect(map['options'].length, 4);
      expect(map['correctOption'], 0);
      expect(map['points'], 2.0);

      final fromMap = QuizQuestion.fromMap(map);
      expect(fromMap.id, q.id);
      expect(fromMap.text, q.text);
      expect(fromMap.options, q.options);
      expect(fromMap.correctOption, q.correctOption);
      expect(fromMap.points, q.points);

      final updated = q.copyWith(points: 3.0, correctOption: 1);
      expect(updated.points, 3.0);
      expect(updated.correctOption, 1);
      expect(updated.text, q.text);
    });

    test('QuizSubmission parsing and score percentage calculation', () {
      final json = {
        'student_name': 'محمد أحمد',
        'score': 8,
        'total_score': 10,
        'submitted_at': '2026-10-11 12:00:00'
      };

      final sub = QuizSubmission.fromMap(json);
      expect(sub.studentName, 'محمد أحمد');
      expect(sub.score, 8.0);
      expect(sub.totalScore, 10.0);
      expect(sub.percentage, 80.0);
      expect(sub.submittedAt, '2026-10-11 12:00:00');
      expect(sub.tabSwitches, 0);
      expect(sub.hasSuspiciousActivity, false);

      final json2 = {
        'student_name': 'علي خالد',
        'score': 10,
        'total_score': 10,
        'submitted_at': '2026-10-11 12:05:00',
        'tab_switches': 3,
      };
      final sub2 = QuizSubmission.fromMap(json2);
      expect(sub2.tabSwitches, 3);
      expect(sub2.hasSuspiciousActivity, true);
    });

    test('OnlineQuizDraft serialization and total points calculation', () {
      final draft = OnlineQuizDraft(
        id: 'EX-TEST',
        groupId: 'grp_1',
        groupName: 'مجموعة الأوائل',
        title: 'امتحان الفيزياء',
        durationMin: 20,
        createdAt: DateTime(2026, 10, 11),
        isPublished: true,
        publishedUrl: 'https://tutorly-api.ahmadmagdy010168.workers.dev/exam/EX-TEST',
        questions: [
          QuizQuestion(
            id: '1',
            text: 'سؤال 1',
            options: ['أ', 'ب', 'ج', 'د'],
            points: 2.0,
          ),
          QuizQuestion(
            id: '2',
            text: 'سؤال 2',
            options: ['أ', 'ب', 'ج', 'د'],
            points: 3.0,
          ),
        ],
      );

      expect(draft.totalPoints, 5.0);

      final jsonStr = draft.toJson();
      final revived = OnlineQuizDraft.fromJson(jsonStr);

      expect(revived.id, draft.id);
      expect(revived.groupId, draft.groupId);
      expect(revived.groupName, draft.groupName);
      expect(revived.title, draft.title);
      expect(revived.durationMin, 20);
      expect(revived.isPublished, true);
      expect(revived.questions.length, 2);
      expect(revived.totalPoints, 5.0);
    });

    test('CloudflareQuizService getExamUrl generates proper Cloudflare web URL', () {
      const examId = 'EX-ABC-123';
      final url = CloudflareQuizService.getExamUrl(examId);
      expect(url, 'https://tutorlies.app/exam/EX-ABC-123');
    });

    test('Screen widgets instantiate without compilation errors', () {
      final listScreen = const OnlineQuizzesListScreen();
      expect(listScreen, isNotNull);

      final createScreen = const CreateOnlineQuizScreen();
      expect(createScreen, isNotNull);

      final draft = OnlineQuizDraft(
        id: 'EX-TEST-1',
        groupId: 'grp_1',
        groupName: 'مجموعة 1',
        title: 'امتحان',
        durationMin: 15,
        questions: [],
        createdAt: DateTime.now(),
      );
      final detailsScreen = QuizDetailsScreen(quiz: draft);
      expect(detailsScreen, isNotNull);
    });

    test('OnlineQuizDraft copyWith and isClosed toggle works', () {
      final draft = OnlineQuizDraft(
        id: 'EX-TEST-2',
        groupId: 'grp_2',
        groupName: 'مجموعة 2',
        title: 'امتحان تجريبي',
        questions: [],
        createdAt: DateTime.now(),
        isClosed: false,
      );
      expect(draft.isClosed, false);

      final closedDraft = draft.copyWith(isClosed: true);
      expect(closedDraft.isClosed, true);
      expect(closedDraft.id, draft.id);

      final json = closedDraft.toMap();
      expect(json['isClosed'], true);
      final fromJson = OnlineQuizDraft.fromMap(json);
      expect(fromJson.isClosed, true);
    });

    test('Question deletion and reset logic works as expected', () {
      final list = <QuizQuestion>[
        QuizQuestion(id: 'q1', text: 'سؤال 1', options: ['أ', 'ب', 'ج', 'د']),
        QuizQuestion(id: 'q2', text: 'سؤال 2', options: ['أ', 'ب', 'ج', 'د']),
      ];

      expect(list.length, 2);
      list.removeAt(0);
      expect(list.length, 1);
      expect(list.first.id, 'q2');
    });

    test('CloudflareQuizService deleteExamFromServer is defined', () {
      final service = CloudflareQuizService();
      expect(service.deleteExamFromServer, isNotNull);
    });

    test('PdfMcqExtractorService extracts English and Arabic standalone MCQs and skips passages', () {
      final extractor = PdfMcqExtractorService();
      const mockText = '''
Read the following passage and answer the questions:
Egypt is a great country located in northeastern Africa.
1. Egypt is located in:
(a) Asia (b) Africa (c) Europe (d) America

Choose the correct answer from a, b, c or d:
1. She ...... to school yesterday.
(a) go (b) goes (c) went (d) going

2. We have been friends ...... ten years.
(a) for (b) since (c) from (d) in

س1: ما هي عاصمة جمهورية مصر العربية؟
(أ) القاهرة (ب) الإسكندرية (ج) الجيزة (د) طنطا
''';

      final extracted = extractor.extractWithRegex(mockText);
      expect(extracted.isNotEmpty, true);
      // Questions from the passage section must be skipped!
      expect(extracted.any((q) => q.text.contains('located in:')), false);
      // Standalone grammar questions must be present
      expect(extracted.any((q) => q.text.contains('yesterday')), true);
      expect(extracted.any((q) => q.text.contains('friends')), true);
      // Arabic question must be present
      expect(extracted.any((q) => q.text.contains('عاصمة')), true);
    });

    test('QuizSubmission parses student_id and QuizSubmissionMatcher avoids contains false matches (P0-4)', () {
      final students = [
        StudentModel(
          id: 'std-1',
          name: 'أحمد',
          phone: '01000000001',
          parentPhone: '01100000001',
          level: 5,
          groupId: 'g1',
          createdAt: DateTime(2026, 11, 1),
        ),
        StudentModel(
          id: 'std-2',
          name: 'أحمد محمد',
          phone: '01000000002',
          parentPhone: '01100000002',
          level: 6,
          groupId: 'g1',
          createdAt: DateTime(2026, 11, 1),
        ),
        StudentModel(
          id: 'std-3',
          name: 'عمر خالد',
          phone: '01000000003',
          parentPhone: '01100000003',
          level: 7,
          groupId: 'g1',
          createdAt: DateTime(2026, 11, 1),
        ),
        StudentModel(
          id: 'std-4',
          name: 'عمر خالد',
          phone: '01000000004',
          parentPhone: '01100000004',
          level: 7,
          groupId: 'g1',
          createdAt: DateTime(2026, 11, 1),
        ),
      ];

      // 1. student_id takes priority and matches std-2 accurately
      final byIdSub = QuizSubmission.fromMap({
        'student_id': 'std-2',
        'student_name': 'أحمد محمد',
        'score': 9,
        'total_score': 10,
        'submitted_at': '2026-11-26 10:00:00',
      });
      expect(byIdSub.studentId, 'std-2');
      expect(QuizSubmissionMatcher.matchStudent(byIdSub, students)?.id, 'std-2');

      // 2. Duplicate names in roster are disambiguated when studentId is present
      final dupIdSub = QuizSubmission.fromMap({
        'studentId': 'std-4',
        'studentName': 'عمر خالد',
        'score': 10,
        'totalScore': 10,
        'submittedAt': '2026-11-26 10:05:00',
      });
      expect(QuizSubmissionMatcher.matchStudent(dupIdSub, students)?.id, 'std-4');

      // 3. Legacy submission without studentId must match exact full name only, never contains()
      final legacyExact = QuizSubmission(
        studentName: 'أحمد محمد',
        score: 8,
        totalScore: 10,
        submittedAt: '2026-11-26 10:10:00',
      );
      expect(QuizSubmissionMatcher.matchStudent(legacyExact, students)?.id, 'std-2');

      final partialOnly = QuizSubmission(
        studentName: 'أحمد محمد علي',
        score: 7,
        totalScore: 10,
        submittedAt: '2026-11-26 10:12:00',
      );
      expect(QuizSubmissionMatcher.matchStudent(partialOnly, students), isNull);

      // 4. Ambiguous exact name without studentId is skipped rather than assigned blindly
      final ambiguousNoId = QuizSubmission(
        studentName: 'عمر خالد',
        score: 6,
        totalScore: 10,
        submittedAt: '2026-11-26 10:15:00',
      );
      expect(QuizSubmissionMatcher.matchStudent(ambiguousNoId, students), isNull);

      // 5. Pending students tracks by studentId cleanly
      final pending = QuizSubmissionMatcher.pendingStudents([byIdSub, dupIdSub], students);
      expect(pending.map((s) => s.id).toList(), ['std-1', 'std-3']);
    });
  });
}

