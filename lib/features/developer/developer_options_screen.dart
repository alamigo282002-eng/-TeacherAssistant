import 'dart:async';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/arabic_numbers.dart';
import '../../core/utils/mock_data_generator.dart';
import '../../core/widgets/app_toast.dart';
import '../../core/widgets/confirmation_dialog.dart';
import '../finance/finance_provider.dart';
import '../groups/groups_provider.dart';
import '../home/home_provider.dart';
import '../notes/notes_provider.dart';
import '../settings/settings_provider.dart';
import '../students/students_provider.dart';

/// ═══════════════════════════════════════════════════════════════════════════════
/// 🛠️ DEVELOPER OPTIONS & TESTING SUITE (خيارات المطور وبيئة الاختبار)
/// Robust suite for mock data injection, stress testing, edge-cases, and resets.
/// ═══════════════════════════════════════════════════════════════════════════════
class DeveloperOptionsScreen extends StatefulWidget {
  const DeveloperOptionsScreen({super.key});

  @override
  State<DeveloperOptionsScreen> createState() => _DeveloperOptionsScreenState();
}

class _DeveloperOptionsScreenState extends State<DeveloperOptionsScreen> {
  Map<String, int> _dbStats = {};
  bool _isLoadingStats = true;
  bool _isProcessingAction = false;
  String? _processingMessage;

  @override
  void initState() {
    super.initState();
    _loadStats();
  }

  Future<void> _loadStats() async {
    setState(() => _isLoadingStats = true);
    try {
      final stats = await MockDataGenerator.getDatabaseStats();
      if (mounted) {
        setState(() {
          _dbStats = stats;
          _isLoadingStats = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoadingStats = false);
      }
    }
  }

  Future<void> _refreshProviders() async {
    try {
      context.read<StudentsProvider>().loadStudents();
    } catch (_) {}
    try {
      context.read<GroupsProvider>().loadGroups();
    } catch (_) {}
    try {
      context.read<FinanceProvider>().loadPayments();
    } catch (_) {}
    try {
      context.read<NotesProvider>().loadNotes();
    } catch (_) {}
    try {
      context.read<HomeProvider>().loadHomeData();
    } catch (_) {}
  }

  Future<void> _runAction(String title, Future<dynamic> Function() action, {String? successMessage}) async {
    setState(() {
      _isProcessingAction = true;
      _processingMessage = title;
    });

    try {
      final result = await action();
      await _refreshProviders();
      await _loadStats();

      if (mounted) {
        AppToast.showSuccess(
          context,
          successMessage ?? (result != null ? 'اكتملت العملية بنجاح: $result' : 'تم تنفيذ العملية بنجاح'),
        );
      }
    } catch (e) {
      if (mounted) {
        AppToast.showError(context, 'حدث خطأ أثناء تنفيذ العملية: $e');
      }
    } finally {
      if (mounted) {
        setState(() {
          _isProcessingAction = false;
          _processingMessage = null;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: isDark ? AppColors.darkBg : AppColors.bg,
      appBar: AppBar(
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: const Color(0xFFF59E0B).withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: const Color(0xFFF59E0B), width: 1),
              ),
              child: Text(
                'أدوات المطور',
                style: GoogleFonts.changa(
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                  color: const Color(0xFFD97706),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Text(
              'خيارات المطور والتجريب',
              style: GoogleFonts.changa(fontSize: 16.5, fontWeight: FontWeight.bold),
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            tooltip: 'تحديث الإحصائيات',
            onPressed: _isLoadingStats ? null : _loadStats,
          ),
        ],
      ),
      body: Stack(
        children: [
          ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 40),
            children: [
              // 1. Prominent Warning / Developer Banner
              _buildWarningBanner(isDark),
              const SizedBox(height: 16),

              // 2. Real-time Live Database Telemetry Card
              _buildTelemetryCard(isDark),
              const SizedBox(height: 20),

              // 3. Section: Quick Test Data Generators
              _buildSectionHeader('توليد البيانات التجريبية', isDark),
              _buildGeneratorsSection(isDark),
              const SizedBox(height: 20),

              // 4. Section: Edge-Cases & Stress Testing
              _buildSectionHeader('اختبار الحالات الحدية والضغط', isDark),
              _buildEdgeCasesSection(isDark),
              const SizedBox(height: 20),

              // 5. Section: Reset Settings & Preferences
              _buildSectionHeader('تصفير وإعادة ضبط الإعدادات', isDark),
              _buildResetsSection(isDark),
              const SizedBox(height: 20),

              // 6. Section: Destructive Operations (Clear Test Data)
              _buildSectionHeader('العمليات الحساسة والتدميرية', isDark),
              _buildDestructiveSection(isDark),
            ],
          ),

          // Loading overlay
          if (_isProcessingAction)
            Container(
              color: Colors.black54,
              child: Center(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
                  decoration: BoxDecoration(
                    color: isDark ? AppColors.darkCard : Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    boxShadow: const [
                      BoxShadow(color: Colors.black26, blurRadius: 15, offset: Offset(0, 4)),
                    ],
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const CircularProgressIndicator(),
                      const SizedBox(height: 16),
                      Text(
                        _processingMessage ?? 'جارٍ معالجة البيانات...',
                        style: GoogleFonts.alexandria(
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                          color: isDark ? AppColors.darkText : AppColors.ink,
                        ),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'يرجى الانتظار حتى اكتمال المعالجة بأمان',
                        style: GoogleFonts.alexandria(
                          fontSize: 12,
                          color: isDark ? AppColors.darkMuted : AppColors.muted,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  // ===========================================================================
  // SECTION HEADERS & GROUPED CONTAINERS
  // ===========================================================================
  Widget _buildSectionHeader(String title, bool isDark) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10, right: 4),
      child: Text(
        title,
        style: GoogleFonts.changa(
          fontSize: 13.5,
          fontWeight: FontWeight.bold,
          color: isDark ? AppColors.darkText : AppColors.primary,
        ),
      ),
    );
  }

  Widget _buildGroupedCard({required List<Widget> children, required bool isDark}) {
    return Container(
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: isDark ? const Color(0xFF2A352E) : const Color(0xFFE2E8F0),
          width: 1.0,
        ),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(18),
        child: Column(
          children: [
            for (int i = 0; i < children.length; i++) ...[
              children[i],
              if (i < children.length - 1)
                Divider(
                  height: 1,
                  thickness: 0.8,
                  indent: 58,
                  endIndent: 14,
                  color: isDark ? const Color(0xFF2A352E) : const Color(0xFFF1F5F9),
                ),
            ],
          ],
        ),
      ),
    );
  }

  // ===========================================================================
  // 1. WARNING BANNER
  // ===========================================================================
  Widget _buildWarningBanner(bool isDark) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF2B1D0E) : const Color(0xFFFFFBEB),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isDark ? const Color(0xFF78350F) : const Color(0xFFFDE68A),
          width: 1.2,
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: const Color(0xFFF59E0B).withValues(alpha: 0.2),
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Icon(Icons.warning_amber_rounded, color: Color(0xFFD97706), size: 24),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'بيئة اختبار تجريبية للمطور',
                  style: GoogleFonts.alexandria(
                    fontSize: 13.5,
                    fontWeight: FontWeight.bold,
                    color: const Color(0xFFB45309),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'هذه الأدوات مخصصة لاختبار متانة التطبيق، وسرعة استجابة الشاشات مع البيانات الضخمة، واختبار حالات الأسماء الطويلة والحالات الفارغة. جميع العمليات الحساسة مؤمنة بنوافذ تأكيد صريحة.',
                  style: GoogleFonts.alexandria(
                    fontSize: 11.5,
                    height: 1.45,
                    color: isDark ? const Color(0xFFFCD34D) : const Color(0xFF92400E),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ===========================================================================
  // 2. LIVE DATABASE TELEMETRY
  // ===========================================================================
  Widget _buildTelemetryCard(bool isDark) {
    Widget statItem({
      required String title,
      required int count,
      required IconData icon,
      required Color color,
      required Color bg,
    }) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF1E2420) : const Color(0xFFF8FAFC),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isDark ? const Color(0xFF2A352E) : const Color(0xFFE2E8F0),
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                color: bg,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(icon, color: color, size: 18),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    title,
                    style: GoogleFonts.alexandria(
                      fontSize: 11,
                      color: isDark ? AppColors.darkMuted : AppColors.muted,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  Text(
                    ArabicNumbers.convert(count),
                    style: GoogleFonts.changa(
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                      color: isDark ? Colors.white : AppColors.ink,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: isDark ? const Color(0xFF2A352E) : const Color(0xFFE2E8F0),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  const Icon(Icons.storage_rounded, color: Color(0xFF2563EB), size: 20),
                  const SizedBox(width: 8),
                  Text(
                    'إحصائيات قاعدة البيانات الحالية',
                    style: GoogleFonts.changa(fontSize: 13.5, fontWeight: FontWeight.bold),
                  ),
                ],
              ),
              if (_isLoadingStats)
                const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
            ],
          ),
          const SizedBox(height: 12),
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 8,
            crossAxisSpacing: 8,
            childAspectRatio: 2.2,
            children: [
              statItem(
                title: 'الطلاب',
                count: _dbStats['students'] ?? 0,
                icon: Icons.people_alt_rounded,
                color: const Color(0xFF2563EB),
                bg: isDark ? const Color(0xFF1E293B) : const Color(0xFFDBEAFE),
              ),
              statItem(
                title: 'المجموعات',
                count: _dbStats['groups'] ?? 0,
                icon: Icons.groups_rounded,
                color: const Color(0xFF16A34A),
                bg: isDark ? const Color(0xFF143526) : const Color(0xFFDCFCE7),
              ),
              statItem(
                title: 'سجلات الحضور',
                count: _dbStats['attendance'] ?? 0,
                icon: Icons.how_to_reg_rounded,
                color: const Color(0xFF0D9488),
                bg: isDark ? const Color(0xFF042F2E) : const Color(0xFFCCFBF1),
              ),
              statItem(
                title: 'الاختبارات',
                count: _dbStats['exams'] ?? 0,
                icon: Icons.assignment_turned_in_rounded,
                color: const Color(0xFF9333EA),
                bg: isDark ? const Color(0xFF2E1065) : const Color(0xFFF3E8FF),
              ),
              statItem(
                title: 'المدفوعات والمعاملات',
                count: (_dbStats['payments'] ?? 0) + (_dbStats['transactions'] ?? 0),
                icon: Icons.account_balance_wallet_rounded,
                color: const Color(0xFFEA580C),
                bg: isDark ? const Color(0xFF2A1B0E) : const Color(0xFFFFF7ED),
              ),
              statItem(
                title: 'الملاحظات والمهام',
                count: _dbStats['notes'] ?? 0,
                icon: Icons.note_alt_rounded,
                color: const Color(0xFFD97706),
                bg: isDark ? const Color(0xFF2A2000) : const Color(0xFFFEF3C7),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ===========================================================================
  // 3. SECTION: FAKE DATA GENERATORS
  // ===========================================================================
  Widget _buildGeneratorsSection(bool isDark) {
    return _buildGroupedCard(
      isDark: isDark,
      children: [
        // Generate Fake Students
        ListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
          leading: _buildLeadingIcon(
            Icons.person_add_alt_1_rounded,
            const Color(0xFF2563EB),
            isDark ? const Color(0xFF172554) : const Color(0xFFDBEAFE),
          ),
          title: Text('توليد طلاب تجريبيين', style: GoogleFonts.alexandria(fontSize: 13.5, fontWeight: FontWeight.bold)),
          subtitle: Text('إضافة طلاب بأسماء واقعية، أرقام هواتف، وأولياء أمور', style: GoogleFonts.alexandria(fontSize: 11.5, color: isDark ? AppColors.darkMuted : AppColors.muted)),
          trailing: const Icon(Icons.add_rounded, size: 22),
          onTap: () => _showGenerateStudentsDialog(isDark),
        ),

        // Generate Fake Groups
        ListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
          leading: _buildLeadingIcon(
            Icons.group_add_rounded,
            const Color(0xFF16A34A),
            isDark ? const Color(0xFF143526) : const Color(0xFFDCFCE7),
          ),
          title: Text('توليد مجموعات تجريبية', style: GoogleFonts.alexandria(fontSize: 13.5, fontWeight: FontWeight.bold)),
          subtitle: Text('إنشاء 4 مجموعات بمواد ومراحل ومواعيد متنوعة (سنتر وأونلاين)', style: GoogleFonts.alexandria(fontSize: 11.5, color: isDark ? AppColors.darkMuted : AppColors.muted)),
          trailing: const Icon(Icons.add_rounded, size: 22),
          onTap: () {
            _runAction(
              'جارٍ توليد مجموعات تجريبية جديدة...',
              () => MockDataGenerator.generateMockGroups(4),
              successMessage: 'تم توليد 4 مجموعات تجريبية بنجاح',
            );
          },
        ),

        // Generate Fake Attendance
        ListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
          leading: _buildLeadingIcon(
            Icons.event_available_rounded,
            const Color(0xFF0D9488),
            isDark ? const Color(0xFF042F2E) : const Color(0xFFCCFBF1),
          ),
          title: Text('توليد سجلات حضور وغياب', style: GoogleFonts.alexandria(fontSize: 13.5, fontWeight: FontWeight.bold)),
          subtitle: Text('توليد سجل حضور لـ 4 حصص سابقة لجميع المجموعات والطلاب', style: GoogleFonts.alexandria(fontSize: 11.5, color: isDark ? AppColors.darkMuted : AppColors.muted)),
          trailing: const Icon(Icons.add_rounded, size: 22),
          onTap: () {
            _runAction(
              'جارٍ توليد سجلات الحضور والغياب...',
              () => MockDataGenerator.generateMockAttendanceHistory(sessionsCount: 4),
              successMessage: 'تم توليد سجلات الحضور بنجاح',
            );
          },
        ),

        // Generate Fake Notes
        ListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
          leading: _buildLeadingIcon(
            Icons.note_alt_outlined,
            const Color(0xFFD97706),
            isDark ? const Color(0xFF2A2000) : const Color(0xFFFEF3C7),
          ),
          title: Text('توليد ملاحظات تجريبية', style: GoogleFonts.alexandria(fontSize: 13.5, fontWeight: FontWeight.bold)),
          subtitle: Text('إضافة 10 ملاحظات ملونة، مثبتة، وتصنيفات متنوعة', style: GoogleFonts.alexandria(fontSize: 11.5, color: isDark ? AppColors.darkMuted : AppColors.muted)),
          trailing: const Icon(Icons.add_rounded, size: 22),
          onTap: () {
            _runAction(
              'جارٍ توليد الملاحظات التجريبية...',
              () => MockDataGenerator.generateMockNotes(count: 10),
              successMessage: 'تم توليد 10 ملاحظات تجريبية بنجاح',
            );
          },
        ),

        // Generate Fake Financial Records
        ListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
          leading: _buildLeadingIcon(
            Icons.receipt_long_rounded,
            const Color(0xFFEA580C),
            isDark ? const Color(0xFF2A1B0E) : const Color(0xFFFFF7ED),
          ),
          title: Text('توليد سجلات مالية ومعاملات', style: GoogleFonts.alexandria(fontSize: 13.5, fontWeight: FontWeight.bold)),
          subtitle: Text('إنشاء 15 دفعة ومعاملة مسجَّلة نقداً', style: GoogleFonts.alexandria(fontSize: 11.5, color: isDark ? AppColors.darkMuted : AppColors.muted)),
          trailing: const Icon(Icons.add_rounded, size: 22),
          onTap: () {
            _runAction(
              'جارٍ توليد السجلات المالية والمعاملات...',
              () => MockDataGenerator.generateMockFinancialRecords(count: 15),
              successMessage: 'تم توليد السجلات المالية بنجاح',
            );
          },
        ),

        // Generate Complete Demo Data
        ListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
          leading: _buildLeadingIcon(
            Icons.auto_awesome_rounded,
            const Color(0xFF9333EA),
            isDark ? const Color(0xFF2E1065) : const Color(0xFFF3E8FF),
          ),
          title: Text('توليد بيانات متكاملة بضغطة واحدة', style: GoogleFonts.alexandria(fontSize: 13.5, fontWeight: FontWeight.bold, color: const Color(0xFF9333EA))),
          subtitle: Text('إنشاء منظومة كاملة: 5 مجموعات، 50 طالباً، حضور، اختبارات، وماليات', style: GoogleFonts.alexandria(fontSize: 11.5, color: isDark ? AppColors.darkMuted : AppColors.muted)),
          trailing: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: const Color(0xFF9333EA),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              'بضغطة واحدة',
              style: GoogleFonts.changa(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.white),
            ),
          ),
          onTap: () {
            _runAction(
              'جارٍ بناء وتوليد المنظومة الكاملة...',
              () => MockDataGenerator.generateFullScenario('standard'),
              successMessage: 'تم توليد المنظومة التجريبية المتكاملة بنجاح',
            );
          },
        ),
      ],
    );
  }

  void _showGenerateStudentsDialog(bool isDark) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
        decoration: BoxDecoration(
          color: isDark ? AppColors.darkCard : Colors.white,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: isDark ? const Color(0xFF334155) : const Color(0xFFCBD5E1),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 18),
            Text(
              'اختر عدد الطلاب المطلوب توليدهم',
              style: GoogleFonts.changa(fontSize: 16, fontWeight: FontWeight.bold),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    onPressed: () {
                      Navigator.pop(ctx);
                      _runAction(
                        'جارٍ توليد 10 طلاب...',
                        () => MockDataGenerator.generateMockStudents(count: 10),
                        successMessage: 'تم إضافة 10 طلاب تجريبيين بنجاح',
                      );
                    },
                    child: Text('+10 طلاب', style: GoogleFonts.alexandria(fontWeight: FontWeight.bold)),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    onPressed: () {
                      Navigator.pop(ctx);
                      _runAction(
                        'جارٍ توليد 25 طالباً...',
                        () => MockDataGenerator.generateMockStudents(count: 25),
                        successMessage: 'تم إضافة 25 طالباً تجريبياً بنجاح',
                      );
                    },
                    child: Text('+25 طالباً', style: GoogleFonts.alexandria(fontWeight: FontWeight.bold)),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    onPressed: () {
                      Navigator.pop(ctx);
                      _runAction(
                        'جارٍ توليد 50 طالباً...',
                        () => MockDataGenerator.generateMockStudents(count: 50),
                        successMessage: 'تم إضافة 50 طالباً تجريبياً بنجاح',
                      );
                    },
                    child: Text('+50 طالباً', style: GoogleFonts.alexandria(fontWeight: FontWeight.bold)),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  // ===========================================================================
  // 4. SECTION: EDGE CASES & STRESS TESTING
  // ===========================================================================
  Widget _buildEdgeCasesSection(bool isDark) {
    return _buildGroupedCard(
      isDark: isDark,
      children: [
        // Large Datasets Stress Test
        ListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
          leading: _buildLeadingIcon(
            Icons.speed_rounded,
            const Color(0xFFEF4444),
            isDark ? const Color(0xFF3B1212) : const Color(0xFFFEE2E2),
          ),
          title: Text('اختبار البيانات الضخمة', style: GoogleFonts.alexandria(fontSize: 13.5, fontWeight: FontWeight.bold)),
          subtitle: Text('حقن 150 طالباً، 12 مجموعة، ومئات العمليات لاختبار سلاسة الأداء', style: GoogleFonts.alexandria(fontSize: 11.5, color: isDark ? AppColors.darkMuted : AppColors.muted)),
          trailing: const Icon(Icons.play_arrow_rounded, size: 24, color: Color(0xFFEF4444)),
          onTap: () => _confirmLargeDataset(isDark),
        ),

        // Long Names Stress Test
        ListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
          leading: _buildLeadingIcon(
            Icons.text_fields_rounded,
            const Color(0xFF6366F1),
            isDark ? const Color(0xFF1E1B4B) : const Color(0xFFEEF2FF),
          ),
          title: Text('اختبار الأسماء الطويلة جداً', style: GoogleFonts.alexandria(fontSize: 13.5, fontWeight: FontWeight.bold)),
          subtitle: Text('إنشاء طلاب ومجموعات بأسماء خماسية ومركبة لاختبار الالتفاف والتنسيق', style: GoogleFonts.alexandria(fontSize: 11.5, color: isDark ? AppColors.darkMuted : AppColors.muted)),
          trailing: const Icon(Icons.play_arrow_rounded, size: 24),
          onTap: () {
            _runAction(
              'جارٍ حقن سيناريو الأسماء الطويلة...',
              () => MockDataGenerator.generateLongNamesScenario(count: 10),
              successMessage: 'تم إضافة 10 طلاب ومجموعات بأسماء مركبة فائقة الطول',
            );
          },
        ),

        // Long Notes Stress Test
        ListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
          leading: _buildLeadingIcon(
            Icons.format_align_right_rounded,
            const Color(0xFF0EA5E9),
            isDark ? const Color(0xFF082F49) : const Color(0xFFE0F2FE),
          ),
          title: Text('اختبار الملاحظات والفقرات الطويلة', style: GoogleFonts.alexandria(fontSize: 13.5, fontWeight: FontWeight.bold)),
          subtitle: Text('إنشاء ملاحظات متعددة الفقرات تحتوي على قوائم وروابط وتنبيهات', style: GoogleFonts.alexandria(fontSize: 11.5, color: isDark ? AppColors.darkMuted : AppColors.muted)),
          trailing: const Icon(Icons.play_arrow_rounded, size: 24),
          onTap: () {
            _runAction(
              'جارٍ حقن سيناريو الملاحظات الطويلة...',
              () => MockDataGenerator.generateLongNotesScenario(count: 6),
              successMessage: 'تم توليد ملاحظات غنية بنصوص وقوائم وروابط مفصلة',
            );
          },
        ),

        // Test Empty States
        ListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
          leading: _buildLeadingIcon(
            Icons.inbox_rounded,
            const Color(0xFF8B5CF6),
            isDark ? const Color(0xFF2E1065) : const Color(0xFFEDE9FE),
          ),
          title: Text('اختبار الشاشات والحالات الفارغة', style: GoogleFonts.alexandria(fontSize: 13.5, fontWeight: FontWeight.bold)),
          subtitle: Text('تفريغ البيانات مؤقتاً لمعاينة وفحص شكل الواجهات الفارغة لجميع الأقسام', style: GoogleFonts.alexandria(fontSize: 11.5, color: isDark ? AppColors.darkMuted : AppColors.muted)),
          trailing: const Icon(Icons.chevron_left_rounded, size: 22),
          onTap: () => _confirmEmptyStateTest(isDark),
        ),
      ],
    );
  }

  void _confirmLargeDataset(bool isDark) async {
    final confirmed = await ConfirmationDialog.show(
      context,
      title: 'بدء اختبار البيانات الضخمة',
      message: 'سيتم توليد 150 طالباً و 12 مجموعة وجميع سجلات الحضور والامتحانات والمدفوعات الخاصة بهم لاختبار أداء الرندر واستجابة التطبيق. هل ترغب في المتابعة؟',
      confirmLabel: 'بدء الاختبار الضخم',
      danger: false,
    );

    if (confirmed == true) {
      final stopwatch = Stopwatch()..start();
      await _runAction(
        'جارٍ توليد 150 طالباً و 12 مجموعة مع سجلاتهم...',
        () async {
          final res = await MockDataGenerator.generateLargeDatasetScenario();
          stopwatch.stop();
          return 'استغرق التوليد ${(stopwatch.elapsedMilliseconds / 1000).toStringAsFixed(2)} ثانية (${res['students']} طالب، ${res['groups']} مجموعات)';
        },
      );
    }
  }

  void _confirmEmptyStateTest(bool isDark) async {
    final confirmed = await ConfirmationDialog.show(
      context,
      title: 'اختبار الحالات الفارغة',
      message: 'لاختبار الحالات الفارغة بشكل حقيقي، يلزم مسح بيانات الاختبار الحالية من الجداول حتى تتمكن من معاينة شاشات الطلاب، المجموعات، والماليات في حالتها الأولية. هل تريد المتابعة؟',
      confirmLabel: 'تفريغ لاختبار الحالات الفارغة',
      danger: true,
    );

    if (confirmed == true) {
      await _runAction(
        'جارٍ تفريغ البيانات لمعاينة الحالات الفارغة...',
        () => MockDataGenerator.clearAllData(),
        successMessage: 'تم تفريغ البيانات! يمكنك الآن تصفح كافة أقسام التطبيق لمشاهدة رسائل وتصميمات الحالات الفارغة',
      );
    }
  }

  // ===========================================================================
  // 5. SECTION: RESET SETTINGS & PREFERENCES
  // ===========================================================================
  Widget _buildResetsSection(bool isDark) {
    final settings = context.watch<SettingsProvider>();

    return _buildGroupedCard(
      isDark: isDark,
      children: [
        // Reset Theme Settings
        ListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
          leading: _buildLeadingIcon(
            Icons.palette_outlined,
            const Color(0xFF6366F1),
            isDark ? const Color(0xFF1E1B4B) : const Color(0xFFEEF2FF),
          ),
          title: Text('إعادة ضبط المظهر والألوان', style: GoogleFonts.alexandria(fontSize: 13.5, fontWeight: FontWeight.bold)),
          subtitle: Text('استعادة النمط الزمردي الافتراضي وحذف تخصيصات الألوان المخصصة', style: GoogleFonts.alexandria(fontSize: 11.5, color: isDark ? AppColors.darkMuted : AppColors.muted)),
          trailing: const Icon(Icons.restore_rounded, size: 22),
          onTap: () => _confirmResetTheme(settings),
        ),

        // Reset Font Settings
        ListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
          leading: _buildLeadingIcon(
            Icons.format_size_rounded,
            const Color(0xFF2563EB),
            isDark ? const Color(0xFF172554) : const Color(0xFFDBEAFE),
          ),
          title: Text('إعادة ضبط إعدادات الخط', style: GoogleFonts.alexandria(fontSize: 13.5, fontWeight: FontWeight.bold)),
          subtitle: Text('استعادة مقاس الخط القياسي (100%) ونمط الخط المتوازن', style: GoogleFonts.alexandria(fontSize: 11.5, color: isDark ? AppColors.darkMuted : AppColors.muted)),
          trailing: const Icon(Icons.restore_rounded, size: 22),
          onTap: () => _confirmResetFont(settings),
        ),

        // Reset All Preferences
        ListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
          leading: _buildLeadingIcon(
            Icons.tune_rounded,
            const Color(0xFFD97706),
            isDark ? const Color(0xFF2A2000) : const Color(0xFFFEF3C7),
          ),
          title: Text('إعادة ضبط كافة التفضيلات', style: GoogleFonts.alexandria(fontSize: 13.5, fontWeight: FontWeight.bold)),
          subtitle: Text('إرجاع جميع خيارات الإعدادات والعرض إلى الإعدادات الأولية للمصنع', style: GoogleFonts.alexandria(fontSize: 11.5, color: isDark ? AppColors.darkMuted : AppColors.muted)),
          trailing: const Icon(Icons.restore_rounded, size: 22),
          onTap: () => _confirmResetPreferences(settings),
        ),
      ],
    );
  }

  void _confirmResetTheme(SettingsProvider settings) async {
    final confirmed = await ConfirmationDialog.show(
      context,
      title: 'إعادة ضبط المظهر',
      message: 'هل تريد إعادة ضبط المظهر العام، أنماط الألوان، والباليتات إلى النمط الافتراضي للتطبيق؟',
      confirmLabel: 'إعادة ضبط المظهر',
      danger: false,
    );

    if (confirmed == true) {
      await settings.resetTheme();
      if (mounted) {
        AppToast.showSuccess(context, 'تمت استعادة المظهر الافتراضي للتطبيق بنجاح');
      }
    }
  }

  void _confirmResetFont(SettingsProvider settings) async {
    final confirmed = await ConfirmationDialog.show(
      context,
      title: 'إعادة ضبط إعدادات الخط',
      message: 'هل تريد إعادة مقاس وحجم الخط إلى الحجم القياسي (100%) وتعطيل الخط العريض؟',
      confirmLabel: 'إعادة ضبط الخط',
      danger: false,
    );

    if (confirmed == true) {
      await settings.resetFontSettings();
      if (mounted) {
        AppToast.showSuccess(context, 'تمت إعادة ضبط إعدادات الخط إلى الوضع القياسي');
      }
    }
  }

  void _confirmResetPreferences(SettingsProvider settings) async {
    final confirmed = await ConfirmationDialog.show(
      context,
      title: 'إعادة ضبط كافة التفضيلات',
      message: 'هل ترغب في إعادة جميع تفضيلات التطبيق وخيارات العرض إلى الوضع المبدئي؟ لن يتم مسح بيانات الطلاب أو المجموعات.',
      confirmLabel: 'إعادة ضبط التفضيلات',
      danger: true,
    );

    if (confirmed == true) {
      await settings.resetAllPreferences();
      if (mounted) {
        AppToast.showSuccess(context, 'تمت استعادة كافة تفضيلات التطبيق الافتراضية بنجاح');
      }
    }
  }

  // ===========================================================================
  // 6. SECTION: DESTRUCTIVE OPERATIONS
  // ===========================================================================
  Widget _buildDestructiveSection(bool isDark) {
    return Container(
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF2A1515) : const Color(0xFFFFF1F2),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: isDark ? const Color(0xFF7F1D1D) : const Color(0xFFFECDD3),
          width: 1.2,
        ),
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        leading: _buildLeadingIcon(
          Icons.delete_forever_rounded,
          const Color(0xFFDC2626),
          isDark ? const Color(0xFF3B1212) : const Color(0xFFFEE2E2),
        ),
        title: Text(
          'مسح كافة بيانات الاختبار',
          style: GoogleFonts.alexandria(
            fontSize: 14,
            fontWeight: FontWeight.bold,
            color: const Color(0xFFDC2626),
          ),
        ),
        subtitle: Text(
          'حذف شامل لجميع جداول الطلاب، المجموعات، الحضور، الدرجات، والمدفوعات لتفريغ مساحة التطبيق.',
          style: GoogleFonts.alexandria(
            fontSize: 11.5,
            color: isDark ? const Color(0xFFFCA5A5) : const Color(0xFF991B1B),
          ),
        ),
        trailing: ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFFDC2626),
            foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            visualDensity: VisualDensity.compact,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          ),
          onPressed: () => _confirmClearAllData(),
          child: Text(
            'مسح شامل',
            style: GoogleFonts.alexandria(fontSize: 12, fontWeight: FontWeight.bold),
          ),
        ),
        onTap: () => _confirmClearAllData(),
      ),
    );
  }

  void _confirmClearAllData() async {
    final confirmed = await ConfirmationDialog.show(
      context,
      title: 'تحذير: مسح شامل لبيانات الاختبار',
      message: 'هذا الإجراء سيقوم بحذف جميع الطلاب والمجموعات وسجلات الحضور والماليات والملاحظات نهائياً من قاعدة البيانات المحلية. هل أنت متأكد تماماً من المتابعة؟',
      confirmLabel: 'نعم، امسح كل البيانات',
      danger: true,
    );

    if (confirmed == true) {
      await _runAction(
        'جارٍ مسح كافة بيانات الاختبار...',
        () => MockDataGenerator.clearAllData(),
        successMessage: 'تم مسح وتفريغ كافة بيانات الاختبار من قاعدة البيانات بنجاح',
      );
    }
  }

  Widget _buildLeadingIcon(IconData icon, Color color, Color bg) {
    return Container(
      width: 38,
      height: 38,
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Center(
        child: Icon(icon, color: color, size: 20),
      ),
    );
  }
}
