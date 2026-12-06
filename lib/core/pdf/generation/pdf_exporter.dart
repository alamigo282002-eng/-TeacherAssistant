import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:share_plus/share_plus.dart';
import '../../utils/app_logger.dart';
import '../../widgets/pdf_viewer_screen.dart';

/// تصدير ومشاركة وحفظ وطباعة مستندات PDF من مكان مركزي موحد.
class PdfExporter {
  /// تنظيف اسم الملف ليكون مناسباً لجميع أنظمة الملفات وحفظ الامتداد .pdf
  static String cleanFileName(String name) {
    var n = name.trim();
    if (n.isEmpty) n = 'document';
    if (!n.toLowerCase().endsWith('.pdf')) {
      n = '$n.pdf';
    }
    return n.replaceAll(RegExp(r'[\\/:*?"<>|]+'), '_');
  }

  /// حفظ المستند في المجلد المؤقت باسم آمن ومتوافق مع جميع الأنظمة.
  static Future<File> saveToTemp(Uint8List bytes, {required String fileName}) async {
    final cleanName = cleanFileName(fileName);
    final tempDir = await getTemporaryDirectory();

    // نستخدم اسم آمن مع بادئة زمنية لتجنب أي تعارض في مسارات الروابط في أندرويد
    final safeTime = DateTime.now().millisecondsSinceEpoch;
    final sanitizedBase = cleanName.replaceAll(RegExp(r'[\\/:*?"<>|\s]+'), '_');
    final file = File('${tempDir.path}/${safeTime}_$sanitizedBase');
    await file.writeAsBytes(bytes, flush: true);
    return file;
  }

  /// مشاركة ملف الـ PDF عبر تطبيقات النظام (WhatsApp، Telegram، Gmail، إلخ).
  /// تستخدم SharePlus كخيار أول فائق الاعتمادية مع الاحتياط لـ Printing.sharePdf
  static Future<bool> share(
    Uint8List bytes, {
    required String fileName,
    String? subject,
  }) async {
    final cleanName = cleanFileName(fileName);
    final displayTitle = subject ?? cleanName.replaceAll(RegExp(r'\.pdf$', caseSensitive: false), '').replaceAll('_', ' ');

    try {
      // 1. كتابة البايتات في ملف مؤقت بمسار آمن تماماً
      final tempFile = await saveToTemp(bytes, fileName: cleanName);

      // 2. المشاركة عبر SharePlus المعتمد للأندرويد والأنظمة الحديثة
      final xFile = XFile(
        tempFile.path,
        mimeType: 'application/pdf',
        name: cleanName,
      );

      final shareResult = await SharePlus.instance.share(
        ShareParams(
          files: [xFile],
          subject: displayTitle,
          text: displayTitle,
        ),
      );

      AppLogger.i('Shared PDF via SharePlus: status=${shareResult.status}', tag: 'PdfExporter');
      return true;
    } catch (e) {
      AppLogger.w('SharePlus failed, trying Printing.sharePdf fallback: $e', tag: 'PdfExporter', error: e);
      try {
        return await Printing.sharePdf(
          bytes: bytes,
          filename: cleanName,
          subject: displayTitle,
        );
      } catch (e2, stack2) {
        AppLogger.e('Printing.sharePdf also failed', tag: 'PdfExporter', error: e2, stackTrace: stack2);
        rethrow;
      }
    }
  }

  /// إرسال المستند إلى الطابعة مباشرة أو حفظه عبر حوار الطباعة في النظام.
  static Future<bool> printPdf(
    Uint8List bytes, {
    required String name,
  }) async {
    final cleanName = cleanFileName(name);
    // إزالة الامتداد .pdf والرموز الخاصة من اسم مهمة الطباعة لتجنب مشاكل Android Print Spooler
    final jobName = cleanName
        .replaceAll(RegExp(r'\.pdf$', caseSensitive: false), '')
        .replaceAll(RegExp(r'[\\/:*?"<>|]+'), ' ')
        .trim();

    try {
      AppLogger.i('Sending PDF to Printing.layoutPdf: jobName="$jobName"', tag: 'PdfExporter');
      final result = await Printing.layoutPdf(
        onLayout: (PdfPageFormat format) async => bytes,
        name: jobName.isEmpty ? 'Exam_Document' : jobName,
        format: PdfPageFormat.a4,
      );
      return result;
    } catch (e, stack) {
      AppLogger.e('Printing.layoutPdf failed', tag: 'PdfExporter', error: e, stackTrace: stack);
      rethrow;
    }
  }

  /// حفظ وتصدير ملف الـ PDF مباشرة إلى مجلد التنزيلات أو المستندات بالجهاز
  static Future<File?> saveToDevice(
    Uint8List bytes, {
    required String fileName,
  }) async {
    final cleanName = cleanFileName(fileName);
    final safeBase = cleanName.replaceAll(RegExp(r'[\\/:*?"<>|]+'), '_');

    // محاولة الحفظ في مسارات متعددة حسب صلاحيات النظام ونوع الجهاز
    final candidateDirs = <Future<Directory?> Function()>[
      () async {
        try {
          final d = Directory('/storage/emulated/0/Download');
          if (await d.exists()) return d;
        } catch (_) {}
        return null;
      },
      () => getDownloadsDirectory(),
      () => getExternalStorageDirectory(),
      () => getApplicationDocumentsDirectory(),
    ];

    for (final getDir in candidateDirs) {
      try {
        final dir = await getDir();
        if (dir == null) continue;

        final targetFolder = Directory('${dir.path}/TeacherAssistant_PDFs');
        if (!await targetFolder.exists()) {
          await targetFolder.create(recursive: true);
        }
        final targetFile = File('${targetFolder.path}/$safeBase');
        await targetFile.writeAsBytes(bytes, flush: true);
        if (await targetFile.exists()) {
          AppLogger.i('PDF successfully saved to: ${targetFile.path}', tag: 'PdfExporter');
          return targetFile;
        }
      } catch (e) {
        AppLogger.w('Failed saving to candidate directory, trying next: $e', tag: 'PdfExporter');
      }
    }
    return null;
  }

  /// فتح المستند داخل عارض الـ PDF المدمج في التطبيق.
  static Future<void> view(
    BuildContext context, {
    required Uint8List bytes,
    required String title,
    required String defaultFileName,
  }) async {
    final cleanName = cleanFileName(defaultFileName);
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => PdfViewerScreen(
          bytes: bytes,
          title: title,
          defaultFileName: cleanName,
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // آلية بديلة: تحويل صفحات Flutter Widgets إلى صور عالية الدقة (pixelRatio ≈ 3)
  // لحل أي مشكلة تشكيل أو انعكاس حروف في حال وجود قيود على معالجة الخطوط.
  // ---------------------------------------------------------------------------

  /// التقاط عنصر RepaintBoundary وتحويله إلى بايتات صورة PNG عالية الدقة.
  static Future<Uint8List> captureBoundaryToPng(
    GlobalKey boundaryKey, {
    double pixelRatio = 3.0,
  }) async {
    final boundary = boundaryKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;
    if (boundary == null) {
      throw StateError('تعذر العثور على RenderRepaintBoundary للمفتاح المعطى.');
    }
    final image = await boundary.toImage(pixelRatio: pixelRatio);
    final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
    if (byteData == null) {
      throw StateError('تعذر تحويل صورة الصفحة إلى بايتات PNG.');
    }
    return byteData.buffer.asUint8List();
  }

  /// تجميع قائمة من صور الصفحات في مستند PDF بحجم A4 بدون هوامش (خارج خيط الواجهة).
  static Future<Uint8List> buildPdfFromPageImages(List<Uint8List> pagePngList) {
    final pages = List<Uint8List>.from(pagePngList);
    return Isolate.run(() async {
      final pdf = pw.Document();

      for (final pageBytes in pages) {
        final img = pw.MemoryImage(pageBytes);
        pdf.addPage(
          pw.Page(
            pageFormat: PdfPageFormat.a4,
            margin: pw.EdgeInsets.zero,
            build: (_) => pw.FullPage(
              ignoreMargins: true,
              child: pw.Center(
                child: pw.Image(img, fit: pw.BoxFit.contain),
              ),
            ),
          ),
        );
      }

      return await pdf.save();
    });
  }
}
