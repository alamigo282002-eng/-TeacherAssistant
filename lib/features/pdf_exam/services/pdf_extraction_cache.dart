import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:path_provider/path_provider.dart';
import 'package:pointycastle/digests/sha256.dart';

import '../models/pdf_exam_models.dart';
import 'pdf_extraction_service.dart';

/// تخزين نتائج استخراج الـ PDF محلياً ببصمة الملف (SHA-256)
/// لتجنب تكرار استدعاء الذكاء الاصطناعي عند اختيار نفس الملف أو تعديل الأعداد.
class PdfExtractionCache {
  PdfExtractionCache._();

  static final Map<String, ExtractionResult> _memoryCache = {};

  /// حساب بصمة SHA-256 لبيانات ملف الـ PDF.
  static String computeHash(Uint8List bytes) {
    final digest = SHA256Digest();
    final out = digest.process(bytes);
    return out.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
  }

  /// استرجاع النتيجة من الذاكرة أو القرص المحلي.
  static Future<ExtractionResult?> get(String hash) async {
    // 1. فحص الذاكرة المؤقتة (الأسرع)
    final mem = _memoryCache[hash];
    if (mem != null) {
      return _cloneResult(mem);
    }

    // 2. فحص التخزين المحلي المؤقت
    try {
      final dir = await getTemporaryDirectory();
      final file = File('${dir.path}/pdf_extraction_$hash.json');
      if (await file.exists()) {
        final content = await file.readAsString();
        final json = jsonDecode(content) as Map<String, dynamic>;
        final secsRaw = json['sections'] as List? ?? [];
        final secs = secsRaw.map((s) => ExamSection.fromJson(Map<String, dynamic>.from(s as Map))).toList();
        final notesRaw = json['notes'] as List? ?? [];
        final notes = notesRaw.map((e) => e.toString()).toList();
        final res = ExtractionResult(secs, notes);
        _memoryCache[hash] = _cloneResult(res);
        return res;
      }
    } catch (_) {}

    return null;
  }

  /// حفظ النتيجة محلياً.
  static Future<void> put(String hash, ExtractionResult result) async {
    _memoryCache[hash] = _cloneResult(result);
    try {
      final dir = await getTemporaryDirectory();
      final file = File('${dir.path}/pdf_extraction_$hash.json');
      final data = {
        'sections': result.sections.map((s) => s.toJson()).toList(),
        'notes': result.notes,
      };
      await file.writeAsString(jsonEncode(data));
    } catch (_) {}
  }

  static ExtractionResult _cloneResult(ExtractionResult r) {
    return ExtractionResult(
      r.sections.map((s) => s.clone()).toList(),
      List<String>.from(r.notes),
    );
  }

  static void clear() {
    _memoryCache.clear();
  }
}
