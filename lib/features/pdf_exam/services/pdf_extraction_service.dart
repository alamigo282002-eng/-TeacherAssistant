import 'dart:async';

import '../models/pdf_exam_models.dart';
import 'gemini_pdf_client.dart';
import 'pdf_source.dart';
import '../../../core/pdf/reading/pdf_reader.dart';

/// تقدم الاستخراج لعرضه في شريط "قرأت X من Y صفحات".
class ExtractionProgress {
  final int pagesRead;
  final int totalPages;
  final int doneBatches;
  final int totalBatches;
  final int failedBatches;
  const ExtractionProgress(this.pagesRead, this.totalPages, this.doneBatches, this.totalBatches, this.failedBatches);
}

/// نتيجة الاستخراج بعد الدمج والتحقق وإعطاء الـ ids.
class ExtractionResult {
  final List<ExamSection> sections;
  final List<String> notes;
  const ExtractionResult(this.sections, this.notes);
}

enum _BatchStatus { pending, done, failed }

class _Batch {
  final int index;
  final int start; // 0-based شامل
  final int end; // 0-based غير شامل
  _BatchStatus status = _BatchStatus.pending;
  Map<String, dynamic>? result;
  PdfExamException? error;
  _Batch(this.index, this.start, this.end);
  int get firstPage => start + 1;
  int get lastPage => end;
}

/// خدمة الاستخراج: تقسيم لدفعات، طلبات متوازية، إعادة محاولة الدفعة الفاشلة وحدها، ثم دمج وتحقق.
class PdfExtractionService {
  GeminiPdfClient client;
  final PdfSource source;
  final bool includeDifficulty;
  late final List<_Batch> _batches;

  PdfExtractionService({
    required this.client,
    required this.source,
    this.includeDifficulty = false,
  }) {
    _batches = _plan(source.pageCount);
  }

  void updateClient(GeminiPdfClient newClient) {
    client = newClient;
  }

  bool get hasCompletedBatches => _batches.any((b) => b.status == _BatchStatus.done);

  static List<_Batch> _plan(int n) {
    final list = PdfReader.createBatches(
      totalPages: n,
      batchSize: PdfExamConfig.batchSize,
      overlap: PdfExamConfig.batchOverlap,
    );
    return list.map((b) => _Batch(b.batchIndex, b.startPageIndex, b.endPageIndex)).toList();
  }

  int get totalBatches => _batches.length;

  ExtractionProgress _progress() {
    final pages = <int>{};
    var done = 0, failed = 0;
    for (final b in _batches) {
      if (b.status == _BatchStatus.done) {
        done++;
        for (var p = b.firstPage; p <= b.lastPage; p++) {
          pages.add(p);
        }
      } else if (b.status == _BatchStatus.failed) {
        failed++;
      }
    }
    return ExtractionProgress(pages.length, source.pageCount, done, _batches.length, failed);
  }

  /// يشغّل الدفعات غير المنتهية فقط (الأولى أو الفاشلة). يرمي [PdfExamException] لو بقيت دفعة فاشلة،
  /// وتبقى نتائج الدفعات الناجحة محفوظة لإعادة المحاولة دون إعادة العمل.
  Future<ExtractionResult> run({CancelToken? cancel, void Function(ExtractionProgress)? onProgress}) async {
    final queue = _batches.where((b) => b.status != _BatchStatus.done).map((b) => b.index).toList();
    for (final i in queue) {
      _batches[i].status = _BatchStatus.pending;
      _batches[i].error = null;
    }
    onProgress?.call(_progress());

    var abort = false;
    var cursor = 0;
    PdfExamException? fatal;

    Future<void> worker() async {
      while (!abort) {
        if (cancel?.isCancelled ?? false) return;
        if (cursor >= queue.length) return;
        final batch = _batches[queue[cursor++]];
        try {
          batch.result = await _runBatch(batch, cancel);
          batch.status = _BatchStatus.done;
        } on PdfExamException catch (e) {
          if (e.kind == PdfExamErrorKind.cancelled) return;
          batch.status = _BatchStatus.failed;
          batch.error = e;
          if (e.kind == PdfExamErrorKind.apiKey || e.kind == PdfExamErrorKind.noInternet) {
            abort = true;
            fatal ??= e;
          }
        }
        onProgress?.call(_progress());
      }
    }

    final workers = List.generate(
      PdfExamConfig.maxParallelRequests.clamp(1, 3).toInt(),
      (_) => worker(),
    );
    await Future.wait(workers);
    cancel?.throwIfCancelled();

    final failed = _batches.where((b) => b.status != _BatchStatus.done).toList();
    if (failed.isNotEmpty) {
      throw fatal ?? failed.first.error ?? PdfExamException(PdfExamErrorKind.other, 'تعذر إكمال قراءة بعض الصفحات. أعد المحاولة.');
    }
    return _mergeAndValidate();
  }

  Future<Map<String, dynamic>> _runBatch(_Batch b, CancelToken? cancel) async {
    final parts = <Map<String, dynamic>>[
      GeminiPdfClient.textPart(
        'هذا الجزء يحتوي الصفحات من ${b.firstPage} إلى ${b.lastPage} من الملف '
        '(من إجمالي ${source.pageCount} صفحة). رقم الصفحة المطلوب في الحقل page هو الرقم الأصلي في الملف. '
        'استخرج الأسئلة حسب القواعد وبنفس الـ schema.',
      ),
    ];
    for (var i = b.start; i < b.end; i++) {
      cancel?.throwIfCancelled();
      final p = source.pages[i];
      if (p.textOk) {
        parts.add(GeminiPdfClient.textPart('=== صفحة ${p.pageNumber} (نص مستخرج من الـ PDF) ===\n${p.text}'));
      }
      if (p.needsImage) {
        await source.ensureImage(p);
        parts.add(GeminiPdfClient.textPart(
          p.isScan
              ? '=== صفحة ${p.pageNumber} (صفحة ممسوحة — صورة) ==='
              : '=== صفحة ${p.pageNumber} (صورة نفس الصفحة — هي المرجع عند أي اختلاف مع النص) ===',
        ));
        parts.add(GeminiPdfClient.inlinePart('image/jpeg', p.jpeg!));
        if (p.ocrText != null) {
          parts.add(GeminiPdfClient.textPart('=== نص OCR لصفحة ${p.pageNumber} (الصورة هي المرجع) ===\n${p.ocrText}'));
        }
      }
    }
    return client.extract(parts, includeDifficulty: includeDifficulty, cancel: cancel);
  }

  // ---------------------------------------------------------------------------
  // الدمج والتحقق
  // ---------------------------------------------------------------------------

  ExtractionResult _mergeAndValidate() {
    final notes = <String>[];
    final merged = <_MSection>[];
    String? modelError;

    for (final b in _batches) {
      final r = b.result ?? const <String, dynamic>{};
      final err = r['error'];
      final secsRaw = r['sections'];
      final hasSections = secsRaw is List && secsRaw.isNotEmpty;
      if (err is Map && (err['message'] ?? '').toString().trim().isNotEmpty) {
        final msg = err['message'].toString();
        if (!hasSections) {
          modelError ??= msg;
          notes.add('الصفحات ${b.firstPage}-${b.lastPage}: $msg');
        }
      }
      final rep = r['report'];
      if (rep is Map && rep['notes'] is List) {
        for (final n in (rep['notes'] as List)) {
          final s = n?.toString().trim() ?? '';
          if (s.isNotEmpty) notes.add('الصفحات ${b.firstPage}-${b.lastPage}: $s');
        }
      }
      if (secsRaw is! List) continue;

      for (final sRaw in secsRaw) {
        if (sRaw is! Map) continue;
        final title = (sRaw['title'] ?? '').toString().trim();
        final format = QFormat.normalize(sRaw['format']?.toString());
        final key = _norm(title);
        _MSection? ms;
        for (final m in merged) {
          if (m.key == key) {
            ms = m;
            break;
          }
        }
        if (ms == null) {
          ms = _MSection(key, ExamSection(id: '', title: title, format: format));
          merged.add(ms);
        }
        final qs = sRaw['questions'];
        if (qs is! List) continue;
        for (final qRaw in qs) {
          if (qRaw is! Map) continue;
          final q = ExamQuestion.fromJson(Map<String, dynamic>.from(qRaw));
          if (q.text.trim().isEmpty && q.passage.trim().isEmpty) continue;
          // رقم الصفحة: لو خارج نطاق الدفعة نرجعه لأول صفحة فيها.
          if (q.page < b.firstPage || q.page > b.lastPage) q.page = b.firstPage;
          _addMerged(ms, q, b.index);
        }
      }
    }

    // حذف الأقسام الفارغة + التحقق من النص + إعطاء الـ ids
    final sections = <ExamSection>[];
    for (final ms in merged) {
      if (ms.section.questions.isEmpty) continue;
      sections.add(ms.section);
    }

    if (sections.isEmpty) {
      throw PdfExamException(
        PdfExamErrorKind.unreadable,
        modelError != null && modelError.isNotEmpty
            ? 'لم أجد أسئلة في الملف: $modelError'
            : 'لم أجد أي أسئلة قابلة للاستخراج في هذا الملف. تأكد أنه ملف امتحان مقروء.',
      );
    }

    for (var si = 0; si < sections.length; si++) {
      final s = sections[si];
      s.id = 's${si + 1}';
      for (var qi = 0; qi < s.questions.length; qi++) {
        final q = s.questions[qi];
        q.id = '${s.id}-q${qi + 1}';
        for (var k = 0; k < q.subQuestions.length; k++) {
          q.subQuestions[k].id = '${q.id}-${_letter(k)}';
        }
        _tagSourceAndValidate(q);
      }
    }
    return ExtractionResult(sections, notes);
  }

  static String _letter(int k) => k < 26 ? String.fromCharCode(97 + k) : '${k + 1}';

  void _addMerged(_MSection ms, ExamQuestion q, int batchIndex) {
    final nNum = _norm(q.originalNumber);
    final nText = _norm(q.isPassage ? (q.passage.isEmpty ? q.text : q.passage) : q.text);

    for (var i = 0; i < ms.items.length; i++) {
      final old = ms.items[i];
      if (old.batch == batchIndex) continue; // التكرار المقصود داخل نفس الدفعة لا يُشال
      final oNum = _norm(old.q.originalNumber);
      final oText = _norm(old.q.isPassage ? (old.q.passage.isEmpty ? old.q.text : old.q.passage) : old.q.text);
      if (nNum != oNum) continue;

      if (nText == oText) {
        // مكرر بسبب التداخل: نحتفظ بالنسخة غير المقطوعة وغير المعلّمة.
        final keepNew = _isCut(old.q) && !_isCut(q);
        if (keepNew) {
          ms.section.questions[i] = q;
          old.q = q;
          old.batch = batchIndex;
        }
        return;
      }
      // نفس الرقم ونص متقارب → سؤال مقطوع بين دفعتين: نحتفظ بالأطول ونعلّمه للمراجعة.
      if (nText.isNotEmpty && oText.isNotEmpty && (nText.startsWith(oText) || oText.startsWith(nText) || _wordOverlap(nText, oText) >= 0.7)) {
        final newer = nText.length > oText.length ? q : old.q;
        final other = identical(newer, q) ? old.q : q;
        if (q.isPassage && other.subQuestions.length > newer.subQuestions.length) {
          newer.subQuestions = other.subQuestions;
        }
        newer.needsReview = true;
        newer.reviewReason = _joinReasons(newer.reviewReason, 'مقطوعة بين أجزاء (دُمجت نسختان متداخلتان) — راجع النص');
        ms.section.questions[i] = newer;
        old.q = newer;
        old.batch = batchIndex;
        return;
      }
    }
    ms.items.add(_MItem(q, batchIndex));
    ms.section.questions.add(q);
  }

  static bool _isCut(ExamQuestion q) => q.needsReview && q.reviewReason.contains('مقطوعة');

  static String _joinReasons(String a, String b) => a.trim().isEmpty ? b : (a.contains(b) ? a : '$a — $b');

  static double _wordOverlap(String a, String b) {
    // a و b منظّفان (بدون مسافات) → مقارنة على مستوى الأحرف المتتالية (3-grams)
    Set<String> grams(String s) {
      final out = <String>{};
      for (var i = 0; i + 3 <= s.length; i++) {
        out.add(s.substring(i, i + 3));
      }
      return out;
    }

    final ga = grams(a), gb = grams(b);
    if (ga.isEmpty || gb.isEmpty) return 0;
    final inter = ga.intersection(gb).length;
    return inter / (ga.length < gb.length ? ga.length : gb.length);
  }

  /// تعليم الأسئلة الممسوحة + التحقق أن النص موجود فعلًا في نص الـ PDF للصفحات النصية.
  void _tagSourceAndValidate(ExamQuestion q) {
    final idx = (q.page - 1).clamp(0, source.pageCount - 1).toInt();
    final page = source.pages[idx];
    if (page.isScan) {
      q.fromScan = true;
      return; // لا يوجد نص محلي للمقارنة؛ تُعرض بعلامة "من سكان، راجع النص".
    }
    final pool = StringBuffer();
    final words = <String>{};
    final lo = (idx - 1).clamp(0, source.pageCount - 1).toInt();
    final hi = (idx + 1).clamp(0, source.pageCount - 1).toInt();
    for (var i = lo; i <= hi; i++) {
      final p = source.pages[i];
      if (!p.textOk) continue;
      pool.write(_norm(p.text));
      words.addAll(_words(p.text));
    }
    final poolStr = pool.toString();
    final poolRev = poolStr.split('').reversed.join(); // بعض ملفات PDF العربية تُستخرج بترتيب معكوس

    bool present(String t) {
      final n = _norm(t);
      if (n.isEmpty) return true;
      if (poolStr.contains(n) || poolRev.contains(n)) return true;
      final w = _words(t);
      if (w.isEmpty) return true;
      final hit = w.where(words.contains).length;
      return hit / w.length >= 0.8;
    }

    final missing = <String>[];
    if (q.text.trim().isNotEmpty && !present(q.text)) missing.add('نص السؤال');
    if (q.passage.trim().isNotEmpty && !present(q.passage)) missing.add('نص القطعة');
    for (final sq in q.subQuestions) {
      if (sq.text.trim().isNotEmpty && !present(sq.text)) {
        missing.add('سؤال فرعي');
        break;
      }
    }
    if (missing.isNotEmpty) {
      q.needsReview = true;
      q.reviewReason = _joinReasons(q.reviewReason, 'لم يُعثر على ${missing.join(' / ')} داخل نص الـ PDF — راجع');
    }
  }

  // ---- تطبيع النص العربي للمقارنة ----
  static final RegExp _diacritics = RegExp(r'[\u064B-\u0652\u0670\u0640]');
  static final RegExp _nonAlnum = RegExp(r'[^\p{L}\p{N}]', unicode: true);

  static String _norm(String s) => _fold(s).replaceAll(_nonAlnum, '');

  static String _fold(String s) {
    var t = s.replaceAll(_diacritics, '');
    t = t
        .replaceAll(RegExp('[أإآٱ]'), 'ا')
        .replaceAll('ى', 'ي')
        .replaceAll('ة', 'ه')
        .replaceAll('ؤ', 'و')
        .replaceAll('ئ', 'ي');
    const ar = '٠١٢٣٤٥٦٧٨٩';
    for (var i = 0; i < ar.length; i++) {
      t = t.replaceAll(ar[i], '$i');
    }
    return t.toLowerCase();
  }

  static List<String> _words(String s) =>
      _fold(s).split(_nonAlnum).where((w) => w.length >= 2).toList();
}

class _MItem {
  ExamQuestion q;
  int batch;
  _MItem(this.q, this.batch);
}

class _MSection {
  final String key;
  final ExamSection section;
  final List<_MItem> items = [];
  _MSection(this.key, this.section);
}
