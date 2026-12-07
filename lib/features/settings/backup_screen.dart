import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

import '../../core/services/backup_manager.dart';
import '../../core/services/google_drive_cloud_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/app_logger.dart';
import '../../core/utils/arabic_numbers.dart';
import '../../core/utils/backup_crypto.dart';
import '../../core/utils/date_helper.dart';
import '../../core/widgets/app_button.dart';
import '../../core/widgets/app_toast.dart';
import '../../data/repositories/backup_repository.dart';
import '../attendance/attendance_provider.dart';
import '../auth/lock_provider.dart';
import '../exams/exams_provider.dart';
import '../finance/finance_provider.dart';
import '../groups/groups_provider.dart';
import '../home/home_provider.dart';
import '../notes/notes_provider.dart';
import '../pdf_exam/pdf_exams_provider.dart';
import '../reports/activity_log_provider.dart';
import '../reports/reports_provider.dart';
import '../students/students_provider.dart';
import 'cloud_backup_provider.dart';
import 'settings_provider.dart';

/// شاشة النسخ الاحتياطي المشفّر والاستعادة الكاملة (Offline-First · AES-256-GCM).
class BackupScreen extends StatefulWidget {
  final LocalBackupService? backupService;
  final Future<PickedBackupFile?> Function()? onPickBackupFile;
  @visibleForTesting
  final int kdfIterations;

  const BackupScreen({
    super.key,
    this.backupService,
    this.onPickBackupFile,
    this.kdfIterations = BackupCrypto.defaultKdfIterations,
  });

  @override
  State<BackupScreen> createState() => _BackupScreenState();
}

class _BackupScreenState extends State<BackupScreen> {
  final _formKey = GlobalKey<FormState>();
  final _passwordCtrl = TextEditingController();
  final _confirmPasswordCtrl = TextEditingController();

  late final LocalBackupService _backupService;

  bool _loadingOverview = true;
  bool _busySave = false;
  bool _busyShare = false;
  bool _busyRestore = false;
  bool _obscurePassword = true;
  bool _obscureConfirm = true;

  BackupSummary? _summary;
  DateTime? _lastBackupAt;

  @override
  void initState() {
    super.initState();
    _backupService = widget.backupService ?? LocalBackupService();
    _loadOverview();
  }

  @override
  void dispose() {
    _passwordCtrl.dispose();
    _confirmPasswordCtrl.dispose();
    super.dispose();
  }

  bool get _isBusy {
    final cloud = _maybeRead<CloudBackupProvider>(context);
    return _busySave ||
        _busyShare ||
        _busyRestore ||
        (cloud?.busyUpload ?? false) ||
        (cloud?.busyRestore ?? false);
  }

  Future<void> _loadOverview() async {
    setState(() => _loadingOverview = true);
    try {
      final results = await Future.wait([
        _backupService.repository.getCurrentSummary(),
        _backupService.repository.getLastBackupAt(),
      ]);
      if (!mounted) return;
      setState(() {
        _summary = results[0] as BackupSummary;
        _lastBackupAt = results[1] as DateTime?;
      });
    } catch (e, stack) {
      AppLogger.e(
        'Failed to load backup overview',
        tag: 'BackupScreen',
        error: e,
        stackTrace: stack,
      );
    } finally {
      if (mounted) {
        setState(() => _loadingOverview = false);
      }
    }
  }

  Future<void> _handleExport({required bool share}) async {
    if (_isBusy) return;
    if (!(_formKey.currentState?.validate() ?? false)) return;

    FocusScope.of(context).unfocus();
    setState(() {
      if (share) {
        _busyShare = true;
      } else {
        _busySave = true;
      }
    });

    try {
      // ضمان كتابة أي تعديلات معلقة في محرر امتحانات PDF قبل أخذ اللقطة
      await _maybeRead<PdfExamsProvider>(context)?.flush();

      final password = _passwordCtrl.text;
      final result = share
          ? await _backupService.exportAndShare(
              password: password,
              kdfIterations: widget.kdfIterations,
            )
          : await _backupService.exportAndSaveToDevice(
              password: password,
              kdfIterations: widget.kdfIterations,
            );

      if (!mounted) return;
      if (result.cancelled) {
        AppToast.showInfo(context, 'تم إلغاء عملية التصدير');
        return;
      }

      _passwordCtrl.clear();
      _confirmPasswordCtrl.clear();
      await _loadOverview();

      if (!mounted) return;
      final msg = share
          ? 'تم تجهيز ومشاركة النسخة المشفّرة بنجاح'
          : 'تم حفظ النسخة الاحتياطية المشفّرة (${result.fileName}) بنجاح';
      AppToast.showSuccess(context, msg);
    } on BackupCryptoException catch (e) {
      if (mounted) AppToast.showError(context, e.userMessage);
    } catch (e, stack) {
      AppLogger.e(
        'Failed to export backup',
        tag: 'BackupScreen',
        error: e,
        stackTrace: stack,
      );
      if (mounted) {
        AppToast.showError(context, 'تعذر إنشاء النسخة الاحتياطية، يرجى المحاولة مرة أخرى');
      }
    } finally {
      if (mounted) {
        setState(() {
          _busySave = false;
          _busyShare = false;
        });
      }
    }
  }

  Future<void> _handleRestoreFlow() async {
    if (_isBusy) return;
    FocusScope.of(context).unfocus();

    PickedBackupFile? picked;
    try {
      picked = await (widget.onPickBackupFile != null
          ? widget.onPickBackupFile!()
          : _backupService.pickBackupFile());
    } on BackupCryptoException catch (e) {
      if (mounted) AppToast.showError(context, e.userMessage);
      return;
    } catch (e, stack) {
      AppLogger.e(
        'Failed to pick backup file',
        tag: 'BackupScreen',
        error: e,
        stackTrace: stack,
      );
      if (mounted) AppToast.showError(context, 'تعذر فتح منتقي الملفات');
      return;
    }

    if (!mounted || picked == null) return;

    await _decryptPreviewAndRestore(
      fileName: picked.fileName,
      encryptedBytes: picked.bytes,
    );
  }

  Future<void> _decryptPreviewAndRestore({
    required String fileName,
    required Uint8List encryptedBytes,
  }) async {
    final password = await _showRestorePasswordDialog(fileName);
    if (!mounted || password == null) return;

    setState(() => _busyRestore = true);
    BackupSnapshot? snapshot;
    try {
      snapshot = await _backupService.previewEncryptedBackup(
        encryptedBytes: encryptedBytes,
        password: password,
      );
    } on BackupCryptoException catch (e) {
      if (mounted) AppToast.showError(context, e.userMessage);
    } on FormatException catch (e) {
      if (mounted) AppToast.showError(context, e.message);
    } catch (e, stack) {
      AppLogger.e(
        'Failed to decrypt/preview backup',
        tag: 'BackupScreen',
        error: e,
        stackTrace: stack,
      );
      if (mounted) {
        AppToast.showError(context, 'تعذر قراءة النسخة الاحتياطية المختارة');
      }
    } finally {
      if (mounted) {
        setState(() => _busyRestore = false);
      }
    }

    if (!mounted || snapshot == null) return;

    final confirmed = await _showRestorePreviewDialog(fileName, snapshot);
    if (!mounted || confirmed != true) return;

    setState(() => _busyRestore = true);
    try {
      // منع أي حفظ تلقائي متأخر في الذاكرة من الكتابة فوق البيانات المستعادة
      _maybeRead<PdfExamsProvider>(context)?.discardPendingChanges();

      await _backupService.restoreFromEncryptedBytes(
        encryptedBytes: encryptedBytes,
        password: password,
      );

      if (!mounted) return;
      await _reloadAllProvidersAfterRestore(context);
      await _loadOverview();

      if (!mounted) return;
      AppToast.showSuccess(
        context,
        'تمت استعادة النسخة الاحتياطية وتحديث كافة البيانات بنجاح',
      );
    } on BackupCryptoException catch (e) {
      if (mounted) AppToast.showError(context, e.userMessage);
    } on FormatException catch (e) {
      if (mounted) AppToast.showError(context, e.message);
    } catch (e, stack) {
      AppLogger.e(
        'Failed to restore encrypted backup',
        tag: 'BackupScreen',
        error: e,
        stackTrace: stack,
      );
      if (mounted) {
        AppToast.showError(
          context,
          'فشلت الاستعادة بسبب تلف بالبيانات؛ تم الحفاظ على بياناتك الحالية كما هي',
        );
      }
    } finally {
      if (mounted) {
        setState(() => _busyRestore = false);
      }
    }
  }

  Future<void> _handleCloudSignIn(CloudBackupProvider cloud) async {
    if (_isBusy || cloud.isBusy) return;
    FocusScope.of(context).unfocus();

    final signedIn = await cloud.signIn();
    if (!mounted) return;

    if (!signedIn) {
      if (cloud.errorMessage != null) {
        AppToast.showError(context, cloud.errorMessage!);
      }
      return;
    }

    if (cloud.errorMessage != null) {
      AppToast.showInfo(context, cloud.errorMessage!);
    } else {
      AppToast.showSuccess(context, 'تم ربط حساب Google بنجاح');
    }
  }

  Future<void> _handleCloudUpload(CloudBackupProvider cloud) async {
    if (_isBusy || cloud.isBusy) return;

    final hasFormInput =
        _passwordCtrl.text.isNotEmpty || _confirmPasswordCtrl.text.isNotEmpty;
    late final String password;
    if (hasFormInput) {
      if (!(_formKey.currentState?.validate() ?? false)) return;
      password = _passwordCtrl.text;
    } else {
      final promptPassword = await _showCloudUploadPasswordDialog();
      if (!mounted || promptPassword == null) return;
      password = promptPassword;
    }

    FocusScope.of(context).unfocus();
    await _maybeRead<PdfExamsProvider>(context)?.flush();

    final result = await cloud.uploadBackup(
      password: password,
      kdfIterations: widget.kdfIterations,
    );
    if (!mounted) return;

    if (result == null) {
      AppToast.showError(
        context,
        cloud.errorMessage ?? 'تعذّر رفع النسخة السحابية، حاول مرة أخرى',
      );
      return;
    }

    if (hasFormInput) {
      _passwordCtrl.clear();
      _confirmPasswordCtrl.clear();
    }
    await _loadOverview();
    if (!mounted) return;

    AppToast.showSuccess(
      context,
      'تم تشفير ورفع النسخة السحابية (${result.uploaded.name}) بنجاح',
    );
  }

  Future<void> _handleCloudRestore(
    CloudBackupProvider cloud,
    CloudBackupFile file,
  ) async {
    if (_isBusy || cloud.isBusy) return;
    FocusScope.of(context).unfocus();

    final bytes = await cloud.downloadBackupBytes(file.id);
    if (!mounted) return;

    if (bytes == null) {
      AppToast.showError(
        context,
        cloud.errorMessage ?? 'تعذّر تنزيل النسخة السحابية',
      );
      return;
    }

    await _decryptPreviewAndRestore(
      fileName: file.name,
      encryptedBytes: bytes,
    );
  }

  Future<void> _handleCloudDelete(
    CloudBackupProvider cloud,
    CloudBackupFile file,
  ) async {
    if (_isBusy || cloud.isBusy) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) {
        final isDark = Theme.of(ctx).brightness == Brightness.dark;
        return Directionality(
          textDirection: TextDirection.rtl,
          child: AlertDialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
            ),
            title: Text(
              'حذف النسخة السحابية؟',
              style: GoogleFonts.changa(
                fontSize: 17,
                fontWeight: FontWeight.bold,
              ),
            ),
            content: Text(
              'سيتم حذف "${file.name}" من مجلد التطبيقات المخفي في Google Drive، ولن تتأثر بيانات هذا الجهاز.',
              style: GoogleFonts.alexandria(
                fontSize: 13,
                height: 1.5,
                color: isDark ? AppColors.darkText : AppColors.ink,
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('إلغاء'),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor:
                      isDark ? AppColors.darkRed : AppColors.error,
                  foregroundColor: Colors.white,
                ),
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('حذف'),
              ),
            ],
          ),
        );
      },
    );

    if (confirmed != true || !mounted) return;

    final deleted = await cloud.deleteBackup(file.id);
    if (!mounted) return;

    if (deleted) {
      AppToast.showSuccess(context, 'تم حذف النسخة السحابية بنجاح');
    } else {
      AppToast.showError(
        context,
        cloud.errorMessage ?? 'تعذّر حذف النسخة السحابية',
      );
    }
  }

  Future<void> _handleCloudSignOut(
    CloudBackupProvider cloud, {
    required bool disconnect,
  }) async {
    if (_isBusy || cloud.isBusy) return;

    if (disconnect) {
      await cloud.disconnectAccount();
    } else {
      await cloud.signOut();
    }
    if (!mounted) return;

    if (cloud.errorMessage != null) {
      AppToast.showError(context, cloud.errorMessage!);
    } else {
      AppToast.showInfo(
        context,
        disconnect
            ? 'تم إلغاء ربط حساب Google بنجاح'
            : 'تم تسجيل الخروج من الحساب السحابي',
      );
    }
  }

  Future<String?> _showCloudUploadPasswordDialog() {
    return showDialog<String>(
      context: context,
      barrierDismissible: false,
      builder: (_) => const _CloudUploadPasswordDialog(),
    );
  }

  T? _maybeWatch<T>(BuildContext context) {
    try {
      return Provider.of<T>(context, listen: true);
    } on ProviderNotFoundException {
      return null;
    }
  }

  T? _maybeRead<T>(BuildContext context) {
    try {
      return Provider.of<T>(context, listen: false);
    } on ProviderNotFoundException {
      return null;
    }
  }

  Future<void> _reloadAllProvidersAfterRestore(BuildContext context) async {
    _maybeRead<AttendanceProvider>(context)?.resetState();
    _maybeRead<ExamsProvider>(context)?.clearCache();
    _maybeRead<StudentsProvider>(context)?.clearSelectedDetail();

    final settingsP = _maybeRead<SettingsProvider>(context);
    final lockP = _maybeRead<LockProvider>(context);
    final groupsP = _maybeRead<GroupsProvider>(context);
    final studentsP = _maybeRead<StudentsProvider>(context);
    final homeP = _maybeRead<HomeProvider>(context);
    final financeP = _maybeRead<FinanceProvider>(context);
    final notesP = _maybeRead<NotesProvider>(context);
    final reportsP = _maybeRead<ReportsProvider>(context);
    final activityP = _maybeRead<ActivityLogProvider>(context);
    final pdfExamsP = _maybeRead<PdfExamsProvider>(context);

    await Future.wait<void>([
      if (settingsP != null) settingsP.init(),
      if (lockP != null) lockP.loadSettings(),
      if (groupsP != null) groupsP.loadGroups(silent: true),
      if (studentsP != null) studentsP.loadStudents(silent: true),
      if (homeP != null) homeP.loadData(),
      if (financeP != null) financeP.loadPayments(),
      if (notesP != null) notesP.loadNotes(silent: true),
      if (reportsP != null) reportsP.loadReportsData(silent: true),
      if (activityP != null) activityP.loadLogs(silent: true),
      if (pdfExamsP != null) pdfExamsP.load(silent: true),
    ]);
  }

  Future<String?> _showRestorePasswordDialog(String fileName) {
    return showDialog<String>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _RestorePasswordDialog(fileName: fileName),
    );
  }

  Future<bool?> _showRestorePreviewDialog(
    String fileName,
    BackupSnapshot snapshot,
  ) {
    final s = snapshot.summary;
    final formattedDate = _formatArabicDateTime(snapshot.createdAt.toLocal());

    return showDialog<bool>(
      context: context,
      builder: (ctx) {
        final isDark = Theme.of(ctx).brightness == Brightness.dark;
        final warnColor = isDark ? AppColors.darkOrange : AppColors.warning;
        return Directionality(
          textDirection: TextDirection.rtl,
          child: AlertDialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
            ),
            title: Row(
              children: [
                Icon(
                  Icons.restore_page_rounded,
                  color: Theme.of(ctx).primaryColor,
                  size: 22,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'معاينة قبل الاستعادة',
                    style: GoogleFonts.changa(
                      fontSize: 17,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '$fileName · $formattedDate',
                    style: GoogleFonts.alexandria(
                      fontSize: 12,
                      color: isDark ? AppColors.darkMuted : AppColors.muted,
                    ),
                  ),
                  const SizedBox(height: 12),
                  _buildSummaryMetricsWrap(s, isDark),
                  const SizedBox(height: 14),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: warnColor.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      'سيتم استبدال البيانات المحلية الحالية بمحتوى هذه النسخة، مع الحفاظ على إعدادات قفل التطبيق الحالية كما هي.',
                      style: GoogleFonts.alexandria(
                        fontSize: 12,
                        height: 1.5,
                        color: isDark ? AppColors.darkText : AppColors.ink,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('إلغاء'),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: isDark ? AppColors.darkRed : AppColors.error,
                  foregroundColor: Colors.white,
                ),
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('استعادة واستبدال البيانات'),
              ),
            ],
          ),
        );
      },
    );
  }

  String _formatArabicDateTime(DateTime dt) {
    return ArabicNumbers.convert(
      '${AppDateUtils.formatArabicDate(dt)} · ${ArabicNumbers.formatTime(dt)}',
    );
  }

  String _formatArabicBytes(int bytes) {
    if (bytes < 1024) {
      return '${ArabicNumbers.convert(bytes)} بايت';
    }
    if (bytes < 1024 * 1024) {
      return '${ArabicNumbers.convert((bytes / 1024).toStringAsFixed(1))} ك.ب';
    }
    return '${ArabicNumbers.convert((bytes / (1024 * 1024)).toStringAsFixed(2))} م.ب';
  }

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsProvider>();
    final cloud = _maybeWatch<CloudBackupProvider>(context);
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final isExam = settings.examMode;
    final primary = theme.colorScheme.primary;
    final borderColor = isExam
        ? AppColors.examBorder
        : (isDark ? AppColors.darkBorder : AppColors.lightBorder);

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: isExam
            ? AppColors.examBg
            : (isDark ? AppColors.darkBg : AppColors.bg),
        appBar: AppBar(
          title: Text(
            'النسخ الاحتياطي والاستعادة',
            style: GoogleFonts.changa(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          centerTitle: true,
        ),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 36),
          children: [
            _buildOverviewCard(
              isDark: isDark,
              primary: primary,
              borderColor: borderColor,
            ),
            const SizedBox(height: 16),
            _buildSectionTitle(
              title: 'إنشاء نسخة احتياطية مشفّرة',
              icon: Icons.enhanced_encryption_rounded,
              color: primary,
              isDark: isDark,
            ),
            _buildCreateBackupCard(
              isDark: isDark,
              primary: primary,
              borderColor: borderColor,
              cloud: cloud,
            ),
            if (cloud != null) ...[
              const SizedBox(height: 16),
              _buildSectionTitle(
                title: 'النسخ السحابي المشفّر (Google Drive)',
                icon: Icons.cloud_done_rounded,
                color: primary,
                isDark: isDark,
              ),
              _buildCloudBackupCard(
                cloud: cloud,
                isDark: isDark,
                primary: primary,
                borderColor: borderColor,
              ),
            ],
            const SizedBox(height: 16),
            _buildSectionTitle(
              title: 'استعادة نسخة احتياطية',
              icon: Icons.settings_backup_restore_rounded,
              color: isDark ? AppColors.darkOrange : AppColors.warning,
              isDark: isDark,
            ),
            _buildRestoreCard(
              isDark: isDark,
              borderColor: borderColor,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSectionTitle({
    required String title,
    required IconData icon,
    required Color color,
    required bool isDark,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8, right: 4, left: 4),
      child: Row(
        children: [
          Icon(icon, size: 18, color: color),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              title,
              style: GoogleFonts.changa(
                fontSize: 14,
                fontWeight: FontWeight.bold,
                color: isDark ? AppColors.darkText : AppColors.primary,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _cardContainer({
    required Color borderColor,
    required bool isDark,
    required Widget child,
  }) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: borderColor, width: 1),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.2 : 0.03),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: child,
    );
  }

  Widget _buildOverviewCard({
    required bool isDark,
    required Color primary,
    required Color borderColor,
  }) {
    final muted = isDark ? AppColors.darkMuted : AppColors.muted;
    final lastBackupLabel = _lastBackupAt != null
        ? 'آخر نسخة: ${_formatArabicDateTime(_lastBackupAt!.toLocal())}'
        : 'لم يتم إنشاء نسخة احتياطية على هذا الجهاز بعد';

    return _cardContainer(
      borderColor: borderColor,
      isDark: isDark,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: primary.withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(Icons.shield_rounded, color: primary, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'حماية البيانات محلياً بالكامل',
                      style: GoogleFonts.changa(
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Row(
                      children: [
                        Container(
                          width: 6,
                          height: 6,
                          decoration: BoxDecoration(
                            color: primary,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            'تشفير موثّق AES-256-GCM · يعمل بدون إنترنت',
                            style: GoogleFonts.alexandria(
                              fontSize: 11.5,
                              color: muted,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            lastBackupLabel,
            style: GoogleFonts.alexandria(
              fontSize: 12,
              color: _lastBackupAt != null
                  ? (isDark ? AppColors.darkText : AppColors.ink)
                  : muted,
              fontWeight:
                  _lastBackupAt != null ? FontWeight.w600 : FontWeight.normal,
            ),
          ),
          const SizedBox(height: 12),
          if (_loadingOverview)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 12),
              child: Center(child: CircularProgressIndicator(strokeWidth: 2.2)),
            )
          else if (_summary != null)
            _buildSummaryMetricsWrap(_summary!, isDark),
        ],
      ),
    );
  }

  Widget _buildSummaryMetricsWrap(BackupSummary s, bool isDark) {
    final muted = isDark ? AppColors.darkMuted : AppColors.muted;
    final items = <String>[
      ArabicNumbers.formatGroupsCount(s.groups),
      ArabicNumbers.formatStudentsCount(s.students),
      '${ArabicNumbers.convert(s.attendance)} حضور',
      '${ArabicNumbers.convert(s.exams)} امتحان',
      '${ArabicNumbers.convert(s.payments)} اشتراك',
      '${ArabicNumbers.convert(s.expenses)} مصروف',
      '${ArabicNumbers.convert(s.notes)} ملاحظة',
      '${ArabicNumbers.convert(s.pdfExams)} امتحان PDF',
      '${ArabicNumbers.convert(s.onlineQuizDrafts)} اختبار أونلاين',
    ];

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        items.join(' · '),
        style: GoogleFonts.alexandria(
          fontSize: 12,
          height: 1.6,
          color: muted,
        ),
      ),
    );
  }

  Widget _buildCreateBackupCard({
    required bool isDark,
    required Color primary,
    required Color borderColor,
    required CloudBackupProvider? cloud,
  }) {
    final muted = isDark ? AppColors.darkMuted : AppColors.muted;
    final disableExport = _busySave ||
        _busyShare ||
        _busyRestore ||
        (cloud?.busyUpload ?? false) ||
        (cloud?.busyRestore ?? false);

    return _cardContainer(
      borderColor: borderColor,
      isDark: isDark,
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'اختر كلمة مرور لحماية ملف النسخة الاحتياطية (.${LocalBackupService.fileExtension}) للحفظ على الجهاز أو المشاركة عبر Drive وواتساب. لا تُحفظ كلمة المرور في التطبيق أو أي خادم.',
              style: GoogleFonts.alexandria(
                fontSize: 12,
                height: 1.5,
                color: muted,
              ),
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _passwordCtrl,
              obscureText: _obscurePassword,
              enabled: !disableExport,
              textInputAction: TextInputAction.next,
              decoration: InputDecoration(
                labelText: 'كلمة مرور النسخة الاحتياطية',
                hintText: '٦ أحرف على الأقل',
                prefixIcon: Icon(Icons.lock_outline_rounded, color: primary),
                suffixIcon: IconButton(
                  icon: Icon(
                    _obscurePassword
                        ? Icons.visibility_outlined
                        : Icons.visibility_off_outlined,
                  ),
                  onPressed: () =>
                      setState(() => _obscurePassword = !_obscurePassword),
                ),
              ),
              validator: (val) {
                final text = val ?? '';
                if (text.isEmpty) return 'يرجى إدخال كلمة مرور للنسخة';
                if (!BackupCrypto.isValidBackupPassword(text)) {
                  return 'يجب أن تكون كلمة المرور ٦ أحرف على الأقل';
                }
                return null;
              },
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _confirmPasswordCtrl,
              obscureText: _obscureConfirm,
              enabled: !disableExport,
              textInputAction: TextInputAction.done,
              decoration: InputDecoration(
                labelText: 'تأكيد كلمة المرور',
                prefixIcon: Icon(Icons.verified_user_outlined, color: primary),
                suffixIcon: IconButton(
                  icon: Icon(
                    _obscureConfirm
                        ? Icons.visibility_outlined
                        : Icons.visibility_off_outlined,
                  ),
                  onPressed: () =>
                      setState(() => _obscureConfirm = !_obscureConfirm),
                ),
              ),
              validator: (val) {
                if ((val ?? '') != _passwordCtrl.text) {
                  return 'كلمتا المرور غير متطابقتين';
                }
                return null;
              },
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: AppButton(
                label: 'حفظ النسخة على الجهاز',
                icon: Icons.save_alt_rounded,
                loading: _busySave,
                onPressed: disableExport ? null : () => _handleExport(share: false),
              ),
            ),
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: AppButton(
                label: 'مشاركة النسخة الاحتياطية',
                icon: Icons.share_rounded,
                outlined: true,
                loading: _busyShare,
                onPressed: disableExport ? null : () => _handleExport(share: true),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCloudBackupCard({
    required CloudBackupProvider cloud,
    required bool isDark,
    required Color primary,
    required Color borderColor,
  }) {
    final muted = isDark ? AppColors.darkMuted : AppColors.muted;
    final textPrimary = isDark ? AppColors.darkText : AppColors.ink;
    final dangerColor = isDark ? AppColors.darkRed : AppColors.error;
    final anyBlockingBusy = _isBusy || cloud.isBusy;
    final account = cloud.account;

    return _cardContainer(
      borderColor: borderColor,
      isDark: isDark,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (account == null) ...[
            Text(
              'اربط حساب Google لحفظ نسخ احتياطية مشفّرة داخل مجلد التطبيقات المخفي (appDataFolder) في Google Drive مجاناً، دون إمكانية وصول التطبيق أو أي طرف ثالث إلى محتوى النسخة بدون كلمة مرورك.',
              style: GoogleFonts.alexandria(
                fontSize: 12,
                height: 1.5,
                color: muted,
              ),
            ),
            if (cloud.lastCloudBackupAt != null) ...[
              const SizedBox(height: 10),
              Text(
                'آخر رفع سحابي: ${_formatArabicDateTime(cloud.lastCloudBackupAt!.toLocal())}',
                style: GoogleFonts.alexandria(
                  fontSize: 11.5,
                  color: muted,
                ),
              ),
            ],
            if (cloud.errorMessage != null) ...[
              const SizedBox(height: 12),
              _buildCloudErrorNotice(cloud.errorMessage!, dangerColor),
            ],
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              child: AppButton(
                label: 'ربط حساب Google Drive',
                icon: Icons.cloud_sync_rounded,
                outlined: true,
                loading: cloud.loadingAccount,
                onPressed: anyBlockingBusy ? null : () => _handleCloudSignIn(cloud),
              ),
            ),
          ] else ...[
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: primary.withValues(alpha: 0.10),
                    borderRadius: BorderRadius.circular(11),
                  ),
                  child: Icon(
                    Icons.account_circle_rounded,
                    color: primary,
                    size: 22,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 6,
                            height: 6,
                            decoration: BoxDecoration(
                              color: primary,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              account.displayName?.trim().isNotEmpty == true
                                  ? account.displayName!
                                  : 'حساب Google متصل',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: GoogleFonts.changa(
                                fontSize: 14,
                                fontWeight: FontWeight.bold,
                                color: textPrimary,
                              ),
                            ),
                          ),
                        ],
                      ),
                      Text(
                        account.email,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.alexandria(
                          fontSize: 11.5,
                          color: muted,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'تحديث النسخ السحابية',
                  icon: cloud.loadingFiles
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : Icon(Icons.refresh_rounded, color: primary, size: 20),
                  onPressed: anyBlockingBusy
                      ? null
                      : () => cloud.refreshBackups(promptIfNecessary: true),
                ),
                PopupMenuButton<String>(
                  tooltip: 'خيارات الحساب',
                  enabled: !anyBlockingBusy,
                  onSelected: (value) {
                    if (value == 'signOut') {
                      _handleCloudSignOut(cloud, disconnect: false);
                    } else if (value == 'disconnect') {
                      _handleCloudSignOut(cloud, disconnect: true);
                    }
                  },
                  itemBuilder: (_) => const [
                    PopupMenuItem<String>(
                      value: 'signOut',
                      child: Text('تسجيل الخروج'),
                    ),
                    PopupMenuItem<String>(
                      value: 'disconnect',
                      child: Text('إلغاء ربط الصلاحية'),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              cloud.lastCloudBackupAt != null
                  ? 'آخر رفع سحابي: ${_formatArabicDateTime(cloud.lastCloudBackupAt!.toLocal())}'
                  : 'لم يتم رفع نسخة سحابية من هذا الجهاز بعد',
              style: GoogleFonts.alexandria(
                fontSize: 12,
                color: cloud.lastCloudBackupAt != null ? textPrimary : muted,
                fontWeight: cloud.lastCloudBackupAt != null
                    ? FontWeight.w600
                    : FontWeight.normal,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'يُحتفظ تلقائياً بأحدث ${ArabicNumbers.convert(GoogleDriveBackupService.maxRetainedBackups)} نسخ مشفّرة داخل مجلد التطبيقات المخفي.',
              style: GoogleFonts.alexandria(
                fontSize: 11.5,
                height: 1.45,
                color: muted,
              ),
            ),
            if (cloud.errorMessage != null) ...[
              const SizedBox(height: 12),
              _buildCloudErrorNotice(cloud.errorMessage!, dangerColor),
            ],
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              child: AppButton(
                label: 'رفع نسخة مشفّرة إلى Google Drive',
                icon: Icons.cloud_upload_rounded,
                loading: cloud.busyUpload,
                onPressed:
                    anyBlockingBusy ? null : () => _handleCloudUpload(cloud),
              ),
            ),
            const SizedBox(height: 14),
            Divider(height: 1, color: borderColor),
            const SizedBox(height: 12),
            Text(
              'النسخ المحفوظة في Google Drive',
              style: GoogleFonts.changa(
                fontSize: 13.5,
                fontWeight: FontWeight.bold,
                color: textPrimary,
              ),
            ),
            const SizedBox(height: 8),
            if (cloud.loadingFiles && cloud.cloudFiles.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 14),
                child: Center(
                  child: CircularProgressIndicator(strokeWidth: 2.2),
                ),
              )
            else if (cloud.cloudFiles.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Text(
                  'لا توجد نسخ سحابية محفوظة حالياً.',
                  style: GoogleFonts.alexandria(fontSize: 12, color: muted),
                ),
              )
            else
              Column(
                children: [
                  for (var i = 0; i < cloud.cloudFiles.length; i++) ...[
                    if (i > 0) Divider(height: 16, color: borderColor),
                    _buildCloudFileRow(
                      cloud: cloud,
                      file: cloud.cloudFiles[i],
                      primary: primary,
                      muted: muted,
                      textPrimary: textPrimary,
                      dangerColor: dangerColor,
                      anyBlockingBusy: anyBlockingBusy,
                    ),
                  ],
                ],
              ),
          ],
        ],
      ),
    );
  }

  Widget _buildCloudErrorNotice(String message, Color dangerColor) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: dangerColor.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        message,
        style: GoogleFonts.alexandria(
          fontSize: 12,
          height: 1.45,
          color: dangerColor,
        ),
      ),
    );
  }

  Widget _buildCloudFileRow({
    required CloudBackupProvider cloud,
    required CloudBackupFile file,
    required Color primary,
    required Color muted,
    required Color textPrimary,
    required Color dangerColor,
    required bool anyBlockingBusy,
  }) {
    final isDownloadingThis = cloud.activeRestoreFileId == file.id;
    final isDeletingThis = cloud.deletingFileId == file.id;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          file.name,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: GoogleFonts.alexandria(
            fontSize: 12.5,
            fontWeight: FontWeight.w600,
            color: textPrimary,
          ),
        ),
        const SizedBox(height: 3),
        Text(
          '${_formatArabicDateTime(file.createdTime.toLocal())} · ${_formatArabicBytes(file.sizeBytes)}',
          style: GoogleFonts.alexandria(
            fontSize: 11.5,
            color: muted,
          ),
        ),
        const SizedBox(height: 6),
        Row(
          children: [
            TextButton.icon(
              onPressed: anyBlockingBusy
                  ? null
                  : () => _handleCloudRestore(cloud, file),
              style: TextButton.styleFrom(
                foregroundColor: primary,
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                minimumSize: const Size(0, 36),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              icon: isDownloadingThis
                  ? SizedBox(
                      width: 14,
                      height: 14,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: primary,
                      ),
                    )
                  : const Icon(Icons.cloud_download_rounded, size: 17),
              label: Text(
                isDownloadingThis ? 'جاري التنزيل...' : 'استعادة',
                style: GoogleFonts.alexandria(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            const SizedBox(width: 8),
            TextButton.icon(
              onPressed: anyBlockingBusy
                  ? null
                  : () => _handleCloudDelete(cloud, file),
              style: TextButton.styleFrom(
                foregroundColor: dangerColor,
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                minimumSize: const Size(0, 36),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              icon: isDeletingThis
                  ? SizedBox(
                      width: 14,
                      height: 14,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: dangerColor,
                      ),
                    )
                  : const Icon(Icons.delete_outline_rounded, size: 17),
              label: Text(
                'حذف',
                style: GoogleFonts.alexandria(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildRestoreCard({
    required bool isDark,
    required Color borderColor,
  }) {
    final muted = isDark ? AppColors.darkMuted : AppColors.muted;

    return _cardContainer(
      borderColor: borderColor,
      isDark: isDark,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'اختر ملف نسخة احتياطية سابقاً (.${LocalBackupService.fileExtension}). ستُعرض محتوياته للمعاينة أولاً قبل استبدال البيانات، ولن تتأثر إعدادات قفل التطبيق الحالية.',
            style: GoogleFonts.alexandria(
              fontSize: 12,
              height: 1.5,
              color: muted,
            ),
          ),
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            child: AppButton(
              label: 'اختيار ملف للاستعادة',
              icon: Icons.upload_file_rounded,
              outlined: true,
              loading: _busyRestore,
              onPressed: _isBusy ? null : _handleRestoreFlow,
            ),
          ),
        ],
      ),
    );
  }
}

class _RestorePasswordDialog extends StatefulWidget {
  final String fileName;

  const _RestorePasswordDialog({required this.fileName});

  @override
  State<_RestorePasswordDialog> createState() => _RestorePasswordDialogState();
}

class _RestorePasswordDialogState extends State<_RestorePasswordDialog> {
  final _ctrl = TextEditingController();
  bool _obscure = true;
  String? _errorText;

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _submit() {
    if (_ctrl.text.isEmpty) {
      setState(() => _errorText = 'يرجى إدخال كلمة المرور');
      return;
    }
    Navigator.pop(context, _ctrl.text);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Directionality(
      textDirection: TextDirection.rtl,
      child: AlertDialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
        ),
        title: Text(
          'فك تشفير النسخة الاحتياطية',
          style: GoogleFonts.changa(
            fontSize: 17,
            fontWeight: FontWeight.bold,
          ),
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                widget.fileName,
                style: GoogleFonts.alexandria(
                  fontSize: 12,
                  color: isDark ? AppColors.darkMuted : AppColors.muted,
                ),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _ctrl,
                obscureText: _obscure,
                autofocus: true,
                textInputAction: TextInputAction.done,
                onSubmitted: (_) => _submit(),
                onChanged: (_) {
                  if (_errorText != null) {
                    setState(() => _errorText = null);
                  }
                },
                decoration: InputDecoration(
                  labelText: 'كلمة مرور النسخة الاحتياطية',
                  errorText: _errorText,
                  prefixIcon: const Icon(Icons.key_rounded, size: 20),
                  suffixIcon: IconButton(
                    icon: Icon(
                      _obscure
                          ? Icons.visibility_outlined
                          : Icons.visibility_off_outlined,
                      size: 20,
                    ),
                    onPressed: () => setState(() => _obscure = !_obscure),
                  ),
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('إلغاء'),
          ),
          ElevatedButton(
            onPressed: _submit,
            child: const Text('فحص الملف'),
          ),
        ],
      ),
    );
  }
}

class _CloudUploadPasswordDialog extends StatefulWidget {
  const _CloudUploadPasswordDialog();

  @override
  State<_CloudUploadPasswordDialog> createState() =>
      _CloudUploadPasswordDialogState();
}

class _CloudUploadPasswordDialogState extends State<_CloudUploadPasswordDialog> {
  final _formKey = GlobalKey<FormState>();
  final _passCtrl = TextEditingController();
  final _confirmCtrl = TextEditingController();
  bool _obscurePass = true;
  bool _obscureConfirm = true;

  @override
  void dispose() {
    _passCtrl.dispose();
    _confirmCtrl.dispose();
    super.dispose();
  }

  void _submit() {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    Navigator.pop(context, _passCtrl.text);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Directionality(
      textDirection: TextDirection.rtl,
      child: AlertDialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
        ),
        title: Text(
          'تشفير النسخة قبل الرفع السحابي',
          style: GoogleFonts.changa(
            fontSize: 16.5,
            fontWeight: FontWeight.bold,
          ),
        ),
        content: SingleChildScrollView(
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'أدخل كلمة مرور لتشفير النسخة محلياً قبل رفعها إلى Google Drive. ستحتاج إليها عند الاستعادة.',
                  style: GoogleFonts.alexandria(
                    fontSize: 12,
                    height: 1.5,
                    color: isDark ? AppColors.darkMuted : AppColors.muted,
                  ),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _passCtrl,
                  obscureText: _obscurePass,
                  autofocus: true,
                  textInputAction: TextInputAction.next,
                  decoration: InputDecoration(
                    labelText: 'كلمة مرور النسخة الاحتياطية',
                    hintText: '٦ أحرف على الأقل',
                    prefixIcon: const Icon(Icons.lock_outline_rounded, size: 20),
                    suffixIcon: IconButton(
                      icon: Icon(
                        _obscurePass
                            ? Icons.visibility_outlined
                            : Icons.visibility_off_outlined,
                        size: 20,
                      ),
                      onPressed: () =>
                          setState(() => _obscurePass = !_obscurePass),
                    ),
                  ),
                  validator: (val) {
                    final text = val ?? '';
                    if (text.isEmpty) return 'يرجى إدخال كلمة مرور للنسخة';
                    if (!BackupCrypto.isValidBackupPassword(text)) {
                      return 'يجب أن تكون كلمة المرور ٦ أحرف على الأقل';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 10),
                TextFormField(
                  controller: _confirmCtrl,
                  obscureText: _obscureConfirm,
                  textInputAction: TextInputAction.done,
                  onFieldSubmitted: (_) => _submit(),
                  decoration: InputDecoration(
                    labelText: 'تأكيد كلمة المرور',
                    prefixIcon:
                        const Icon(Icons.verified_user_outlined, size: 20),
                    suffixIcon: IconButton(
                      icon: Icon(
                        _obscureConfirm
                            ? Icons.visibility_outlined
                            : Icons.visibility_off_outlined,
                        size: 20,
                      ),
                      onPressed: () =>
                          setState(() => _obscureConfirm = !_obscureConfirm),
                    ),
                  ),
                  validator: (val) {
                    if ((val ?? '') != _passCtrl.text) {
                      return 'كلمتا المرور غير متطابقتين';
                    }
                    return null;
                  },
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('إلغاء'),
          ),
          ElevatedButton(
            onPressed: _submit,
            child: const Text('تشفير ورفع'),
          ),
        ],
      ),
    );
  }
}
