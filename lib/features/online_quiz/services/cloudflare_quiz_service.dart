import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../../../core/utils/app_logger.dart';
import '../models/quiz_models.dart';

/// خدمة الاتصال بـ Cloudflare Workers لإدارة الامتحانات الأونلاين
class CloudflareQuizService {
  static const String baseUrl = 'https://tutorlies.app';
  static const String _draftsPrefsKey = 'online_quiz_drafts_v1';

  static final CloudflareQuizService _instance =
      CloudflareQuizService._internal();
  factory CloudflareQuizService() => _instance;
  CloudflareQuizService._internal();

  /// إرجاع الرابط المباشر للامتحان للطلاب
  static String getExamUrl(String examId) => '$baseUrl/exam/$examId';

  /// إنشاء ونشر الامتحان على سيرفر Cloudflare
  Future<Map<String, dynamic>> createOnlineExam({
    required String examId,
    required String teacherId,
    required String title,
    required int durationMin,
    required List<QuizQuestion> questions,
    required List<Map<String, dynamic>> students,
    bool shuffleQuestions = false,
  }) async {
    final uri = Uri.parse('$baseUrl/api/create-exam');

    final payload = {
      'examId': examId,
      'teacherId': teacherId.isNotEmpty ? teacherId : 'teacher_default',
      'title': title,
      'durationMin': durationMin > 0 ? durationMin : 15,
      'shuffleQuestions': shuffleQuestions,
      'questions': questions
          .map((q) => {
                'text': q.text.trim(),
                'options': q.options.map((o) => o.trim()).toList(),
                'correctOption': q.correctOption,
                'points': q.points,
                'imageUrl': q.imageUrl ?? '',
              })
          .toList(),
      'students': students
          .map((s) => {
                'id': s['id']?.toString() ?? '',
                'name': s['name']?.toString() ?? '',
              })
          .toList(),
    };

    try {
      AppLogger.i('Publishing exam $examId to Cloudflare...', tag: 'CloudflareQuiz');
      final response = await http
          .post(
            uri,
            headers: {
              'Content-Type': 'application/json; charset=utf-8',
              'Accept': 'application/json',
            },
            body: jsonEncode(payload),
          )
          .timeout(const Duration(seconds: 15));

      if (response.statusCode >= 200 && response.statusCode < 300) {
        final data = jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
        if (data['ok'] == true) {
          AppLogger.i('Exam $examId published successfully: ${data['url']}', tag: 'CloudflareQuiz');
          return {
            'success': true,
            'url': data['url']?.toString() ?? getExamUrl(examId),
            'examId': data['examId']?.toString() ?? examId,
          };
        } else {
          final errorMsg = data['error']?.toString() ?? 'حدث خطأ في معالجة الامتحان على السيرفر';
          AppLogger.w('Cloudflare API returned error: $errorMsg', tag: 'CloudflareQuiz');
          return {'success': false, 'error': errorMsg};
        }
      } else {
        AppLogger.w('Cloudflare HTTP error ${response.statusCode}: ${response.body}', tag: 'CloudflareQuiz');
        return {
          'success': false,
          'error': 'فشل الاتصال بالسيرفر (كود الخطأ: ${response.statusCode})',
        };
      }
    } catch (e) {
      AppLogger.e('Failed to publish exam to Cloudflare', tag: 'CloudflareQuiz', error: e);
      return {
        'success': false,
        'error': 'تعذر الاتصال بالإنترنت، يرجى التحقق من الشبكة والمحاولة مرة أخرى',
      };
    }
  }

  /// جلب نتائج وتسليمات الطلاب الحية للامتحان
  Future<List<QuizSubmission>> fetchExamResults(String examId) async {
    final uri = Uri.parse('$baseUrl/api/results?exam_id=$examId');

    try {
      final response = await http
          .get(
            uri,
            headers: {'Accept': 'application/json'},
          )
          .timeout(const Duration(seconds: 12));

      if (response.statusCode == 200) {
        final data = jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
        if (data['ok'] == true) {
          final submissionsRaw = (data['submissions'] as List<dynamic>?) ?? [];
          return submissionsRaw
              .map((s) => QuizSubmission.fromMap(s as Map<String, dynamic>))
              .toList();
        }
      }
      return [];
    } catch (e) {
      AppLogger.w('Failed to fetch exam results from Cloudflare: $e', tag: 'CloudflareQuiz');
      rethrow;
    }
  }

  /// إيقاف أو إعادة فتح استقبال الإجابات للامتحان سحابياً
  Future<bool> toggleExamStatus(String examId, bool isClosed) async {
    final uri = Uri.parse('$baseUrl/api/toggle-exam-status');
    try {
      final response = await http
          .post(
            uri,
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'examId': examId,
              'status': isClosed ? 'closed' : 'active',
            }),
          )
          .timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        final data =
            jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
        return data['ok'] == true;
      }
      return false;
    } catch (e) {
      AppLogger.w('Failed to toggle exam status: $e', tag: 'CloudflareQuiz');
      return false;
    }
  }

  /// مسح كافة التسليمات وإعادة تصفير نتائج الامتحان من السيرفر
  Future<bool> clearExamSubmissions(String examId) async {
    final uri = Uri.parse('$baseUrl/api/clear-submissions');
    try {
      final response = await http
          .post(
            uri,
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({'examId': examId}),
          )
          .timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        final data =
            jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
        return data['ok'] == true;
      }
      return false;
    } catch (e) {
      AppLogger.w('Failed to clear exam submissions: $e', tag: 'CloudflareQuiz');
      return false;
    }
  }

  /// حذف الامتحان بالكامل من سيرفر Cloudflare مع كافة أسئلته ونتائجه
  Future<bool> deleteExamFromServer(String examId) async {
    final uri = Uri.parse('$baseUrl/api/delete-exam');
    try {
      final response = await http
          .post(
            uri,
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({'examId': examId}),
          )
          .timeout(const Duration(seconds: 12));

      if (response.statusCode == 200) {
        final data =
            jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
        return data['ok'] == true;
      }
      return false;
    } catch (e) {
      AppLogger.w('Failed to delete exam from server: $e', tag: 'CloudflareQuiz');
      return false;
    }
  }

  // ═════════════════════════════════════════════════════════════════════════
  // إدارة المسودات والامتحانات المنشورة محلياً (Offline Local Drafts)
  // ═════════════════════════════════════════════════════════════════════════

  /// حفظ أو تحديث مسودة كويز محلياً
  Future<void> saveDraft(OnlineQuizDraft draft) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final drafts = await loadDrafts();
      final index = drafts.indexWhere((d) => d.id == draft.id);
      if (index >= 0) {
        drafts[index] = draft;
      } else {
        drafts.insert(0, draft);
      }
      final encoded = jsonEncode(drafts.map((d) => d.toMap()).toList());
      await prefs.setString(_draftsPrefsKey, encoded);
    } catch (e) {
      AppLogger.w('Failed to save quiz draft: $e', tag: 'CloudflareQuiz');
    }
  }

  /// جلب كافة المسودات المحفوظة
  Future<List<OnlineQuizDraft>> loadDrafts() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_draftsPrefsKey);
      if (raw == null || raw.isEmpty) return [];
      final list = jsonDecode(raw) as List<dynamic>;
      return list
          .map((m) => OnlineQuizDraft.fromMap(m as Map<String, dynamic>))
          .toList();
    } catch (e) {
      AppLogger.w('Failed to load quiz drafts: $e', tag: 'CloudflareQuiz');
      return [];
    }
  }

  /// حذف مسودة كويز محلياً
  Future<void> deleteDraft(String id) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final drafts = await loadDrafts();
      drafts.removeWhere((d) => d.id == id);
      final encoded = jsonEncode(drafts.map((d) => d.toMap()).toList());
      await prefs.setString(_draftsPrefsKey, encoded);
    } catch (e) {
      AppLogger.w('Failed to delete quiz draft: $e', tag: 'CloudflareQuiz');
    }
  }
}
