import 'dart:io';
import 'dart:typed_data';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:printing/printing.dart';

import '../theme/app_theme.dart';
import '../pdf/generation/pdf_exporter.dart';
import 'app_toast.dart';

/// شاشة مستعرض وقارئ ملفات PDF المتكاملة مع إمكانية التكبير والتصغير التفاعلي
class PdfViewerScreen extends StatefulWidget {
  final String? filePath;
  final File? file;
  final Uint8List? bytes;
  final String title;
  final String? defaultFileName;

  const PdfViewerScreen({
    super.key,
    this.filePath,
    this.file,
    this.bytes,
    this.title = 'مستعرض PDF',
    this.defaultFileName,
  });

  @override
  State<PdfViewerScreen> createState() => _PdfViewerScreenState();
}

class _PdfViewerScreenState extends State<PdfViewerScreen>
    with SingleTickerProviderStateMixin {
  Uint8List? _pdfBytes;
  String? _currentPath;
  String _currentTitle = 'مستعرض PDF';
  String _fileName = 'document.pdf';
  bool _isLoading = true;
  String? _errorMessage;

  late TransformationController _transformationController;
  late AnimationController _animController;
  Animation<Matrix4>? _animation;
  double _currentScale = 1.0;

  @override
  void initState() {
    super.initState();
    _currentTitle = widget.title;
    _currentPath = widget.filePath ?? widget.file?.path;
    _fileName = widget.defaultFileName ??
        (_currentPath != null
            ? _currentPath!.split(Platform.pathSeparator).last
            : 'document.pdf');

    _transformationController = TransformationController();
    _transformationController.addListener(_onTransformationChanged);

    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 240),
    )..addListener(() {
        if (_animation != null) {
          _transformationController.value = _animation!.value;
        }
      });

    _loadPdf();
  }

  void _onTransformationChanged() {
    final scale = _transformationController.value.getMaxScaleOnAxis();
    if ((scale - _currentScale).abs() > 0.02) {
      setState(() {
        _currentScale = scale;
      });
    }
  }

  @override
  void dispose() {
    _transformationController.removeListener(_onTransformationChanged);
    _transformationController.dispose();
    _animController.dispose();
    super.dispose();
  }

  void _animateToMatrix(Matrix4 targetMatrix) {
    _animation = Matrix4Tween(
      begin: _transformationController.value,
      end: targetMatrix,
    ).animate(CurvedAnimation(
      parent: _animController,
      curve: Curves.easeOutCubic,
    ));

    _animController.forward(from: 0);
  }

  void _zoomIn() {
    final double targetScale = (_currentScale + 0.35).clamp(0.75, 4.0);
    final matrix = Matrix4.diagonal3Values(targetScale, targetScale, 1.0);
    _animateToMatrix(matrix);
  }

  void _zoomOut() {
    final double targetScale = (_currentScale - 0.35).clamp(0.75, 4.0);
    final matrix = Matrix4.diagonal3Values(targetScale, targetScale, 1.0);
    _animateToMatrix(matrix);
  }

  void _resetZoom() {
    _animateToMatrix(Matrix4.identity());
  }

  void _handleDoubleTap() {
    if (_currentScale > 1.25) {
      _resetZoom();
    } else {
      final matrix = Matrix4.diagonal3Values(2.2, 2.2, 1.0);
      _animateToMatrix(matrix);
    }
  }

  Future<void> _loadPdf() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      if (widget.bytes != null) {
        _pdfBytes = widget.bytes;
      } else if (widget.file != null) {
        _pdfBytes = await widget.file!.readAsBytes();
      } else if (widget.filePath != null && widget.filePath!.isNotEmpty) {
        final f = File(widget.filePath!);
        if (await f.exists()) {
          _pdfBytes = await f.readAsBytes();
        } else {
          _errorMessage = 'الملف غير موجود في المسار المحدد: ${widget.filePath}';
        }
      }
    } catch (e) {
      _errorMessage = 'تعذر فتح ملف الـ PDF: $e';
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _pickPdfFile() async {
    try {
      final result = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['pdf'],
      );

      if (result != null && result.files.single.path != null) {
        final path = result.files.single.path!;
        final file = File(path);
        final bytes = await file.readAsBytes();
        final name = result.files.single.name;

        setState(() {
          _currentPath = path;
          _fileName = name;
          _currentTitle = name;
          _pdfBytes = bytes;
          _errorMessage = null;
        });
        _resetZoom();
      }
    } catch (e) {
      if (mounted) {
        AppToast.showError(
          context,
          'فشل في اختيار الملف: $e',
          belowAppBar: true,
        );
      }
    }
  }

  Future<void> _shareCurrentPdf() async {
    if (_pdfBytes == null) return;
    try {
      await PdfExporter.share(
        _pdfBytes!,
        fileName: _fileName,
        subject: _currentTitle,
      );
    } catch (e) {
      if (mounted) {
        AppToast.showError(context, 'تعذر مشاركة الملف: $e');
      }
    }
  }

  Future<void> _printCurrentPdf() async {
    if (_pdfBytes == null) return;
    try {
      await PdfExporter.printPdf(
        _pdfBytes!,
        name: _fileName,
      );
    } catch (e) {
      if (mounted) {
        AppToast.showError(context, 'تعذر بدء الطباعة: $e');
      }
    }
  }

  Future<void> _saveCurrentPdf() async {
    if (_pdfBytes == null) return;
    try {
      final file = await PdfExporter.saveToDevice(
        _pdfBytes!,
        fileName: _fileName,
      );
      if (mounted) {
        if (file != null) {
          AppToast.showSuccess(context, 'تم حفظ المستند بنجاح في:\n${file.path}');
        } else {
          AppToast.showError(context, 'تعذر حفظ المستند في الجهاز');
        }
      }
    } catch (e) {
      if (mounted) {
        AppToast.showError(context, 'تعذر حفظ المستند: $e');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: isDark ? AppColors.darkBg : const Color(0xFFF8FAFC),
      appBar: AppBar(
        backgroundColor: isDark ? AppColors.darkCard : AppColors.primary,
        foregroundColor: Colors.white,
        elevation: 1,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              _currentTitle,
              style: GoogleFonts.changa(fontSize: 16, fontWeight: FontWeight.bold),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            if (_pdfBytes != null)
              Text(
                _fileName,
                style: GoogleFonts.alexandria(fontSize: 11, color: Colors.white70),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
          ],
        ),
        actions: [
          if (_pdfBytes != null) ...[
            IconButton(
              tooltip: 'طباعة المستند',
              icon: const Icon(Icons.print_rounded, size: 21),
              onPressed: _printCurrentPdf,
            ),
            IconButton(
              tooltip: 'مشاركة الملف (واتساب، إلخ)',
              icon: const Icon(Icons.share_rounded, size: 20),
              onPressed: _shareCurrentPdf,
            ),
            IconButton(
              tooltip: 'حفظ في ذاكرة الهاتف',
              icon: const Icon(Icons.download_rounded, size: 22),
              onPressed: _saveCurrentPdf,
            ),
          ],
          IconButton(
            tooltip: 'فتح ملف PDF آخر',
            icon: const Icon(Icons.folder_open_rounded, size: 22),
            onPressed: _pickPdfFile,
          ),
        ],
      ),
      body: _buildBody(isDark),
    );
  }

  Widget _buildBody(bool isDark) {
    if (_isLoading) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const CircularProgressIndicator(color: AppColors.primary),
            const SizedBox(height: 16),
            Text(
              'جارٍ تحميل واستعراض الملف...',
              style: GoogleFonts.alexandria(
                fontSize: 14,
                color: isDark ? AppColors.darkMuted : AppColors.muted,
              ),
            ),
          ],
        ),
      );
    }

    if (_errorMessage != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppColors.red.withValues(alpha: 0.12),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.error_outline_rounded, color: AppColors.red, size: 40),
              ),
              const SizedBox(height: 16),
              Text(
                'تعذر فتح الملف',
                style: GoogleFonts.changa(fontSize: 18, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              Text(
                _errorMessage!,
                textAlign: TextAlign.center,
                style: GoogleFonts.alexandria(fontSize: 13, color: isDark ? AppColors.darkMuted : AppColors.muted),
              ),
              const SizedBox(height: 20),
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                onPressed: _pickPdfFile,
                icon: const Icon(Icons.file_open_rounded, size: 20),
                label: Text('اختيار ملف PDF من الهاتف', style: GoogleFonts.alexandria(fontWeight: FontWeight.bold)),
              ),
            ],
          ),
        ),
      );
    }

    if (_pdfBytes == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: 0.1),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.picture_as_pdf_rounded, color: AppColors.primary, size: 54),
              ),
              const SizedBox(height: 20),
              Text(
                'مستعرض وقارئ الـ PDF',
                style: GoogleFonts.changa(fontSize: 20, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              Text(
                'يمكنك فتح واستعراض أي ملف PDF أو تقرير أو مذكرة مخزنة في هاتفك وقراءتها وطباعتها بسهولة.',
                textAlign: TextAlign.center,
                style: GoogleFonts.alexandria(
                  fontSize: 13.5,
                  height: 1.5,
                  color: isDark ? AppColors.darkMuted : AppColors.muted,
                ),
              ),
              const SizedBox(height: 24),
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  elevation: 2,
                ),
                onPressed: _pickPdfFile,
                icon: const Icon(Icons.add_circle_outline_rounded, size: 20),
                label: Text(
                  'اختيار وفتح ملف PDF من الهاتف',
                  style: GoogleFonts.alexandria(fontWeight: FontWeight.bold, fontSize: 14),
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Stack(
      children: [
        // Interactive Zoomable PDF Content Container
        Positioned.fill(
          child: GestureDetector(
            onDoubleTap: _handleDoubleTap,
            child: InteractiveViewer(
              transformationController: _transformationController,
              minScale: 0.75,
              maxScale: 4.5,
              panEnabled: true,
              scaleEnabled: true,
              clipBehavior: Clip.none,
              child: PdfPreview(
                build: (format) async => _pdfBytes!,
                canChangeOrientation: false,
                canChangePageFormat: false,
                canDebug: false,
                allowPrinting: false,
                allowSharing: false,
                useActions: false,
                maxPageWidth: 800,
                pdfFileName: _fileName,
                onError: (ctx, err) => Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(
                      'تعذر عرض الصفحة: $err',
                      textAlign: TextAlign.center,
                      style: GoogleFonts.alexandria(color: AppColors.red, fontSize: 13),
                    ),
                  ),
                ),
                loadingWidget: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const CircularProgressIndicator(color: AppColors.primary),
                      const SizedBox(height: 12),
                      Text('جارٍ تحضير الصفحات...', style: GoogleFonts.alexandria(fontSize: 13, color: isDark ? AppColors.darkMuted : AppColors.muted)),
                    ],
                  ),
                ),
                scrollViewDecoration: BoxDecoration(
                  color: isDark ? AppColors.darkBg : const Color(0xFFE2E8F0),
                ),
              ),
            ),
          ),
        ),

        // Floating Zoom Toolbar Overlay
        _buildZoomControlBar(isDark),
      ],
    );
  }

  Widget _buildZoomControlBar(bool isDark) {
    final scalePercent = (_currentScale * 100).round();

    return Positioned(
      bottom: 20,
      left: 0,
      right: 0,
      child: Center(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
          decoration: BoxDecoration(
            color: (isDark ? AppColors.darkCard : Colors.white).withValues(alpha: 0.94),
            borderRadius: BorderRadius.circular(30),
            border: Border.all(
              color: isDark ? AppColors.darkBorder : AppColors.border,
              width: 1.2,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: isDark ? 0.45 : 0.16),
                blurRadius: 14,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Zoom Out (-)
              IconButton(
                icon: const Icon(Icons.remove_rounded, size: 20),
                tooltip: 'تصغير',
                color: isDark ? Colors.white70 : Colors.black87,
                constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
                padding: EdgeInsets.zero,
                onPressed: _currentScale <= 0.75 ? null : _zoomOut,
              ),

              // Current Zoom % Badge (Tap to reset)
              InkWell(
                onTap: _resetZoom,
                borderRadius: BorderRadius.circular(16),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: (isDark ? AppColors.darkPrimary : AppColors.primary).withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.zoom_in_rounded, size: 14, color: AppColors.primary),
                      const SizedBox(width: 4),
                      Text(
                        '$scalePercent%',
                        style: GoogleFonts.alexandria(
                          fontSize: 12.5,
                          fontWeight: FontWeight.bold,
                          color: isDark ? AppColors.darkPrimary : AppColors.primary,
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              // Zoom In (+)
              IconButton(
                icon: const Icon(Icons.add_rounded, size: 20),
                tooltip: 'تكبير',
                color: isDark ? Colors.white70 : Colors.black87,
                constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
                padding: EdgeInsets.zero,
                onPressed: _currentScale >= 4.0 ? null : _zoomIn,
              ),

              const SizedBox(width: 4),
              Container(width: 1, height: 20, color: isDark ? AppColors.darkBorder : AppColors.border),
              const SizedBox(width: 4),

              // Reset Fit-Screen Button
              IconButton(
                icon: const Icon(Icons.fit_screen_rounded, size: 18),
                tooltip: 'الحجم الطبيعي 100%',
                color: _currentScale != 1.0
                    ? (isDark ? AppColors.darkPrimary : AppColors.primary)
                    : (isDark ? Colors.white38 : Colors.black38),
                constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
                padding: EdgeInsets.zero,
                onPressed: _resetZoom,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
