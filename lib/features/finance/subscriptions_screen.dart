import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_constants.dart';
import '../../core/services/finance_pdf_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/arabic_numbers.dart';
import '../../core/utils/date_helper.dart';
import '../../core/utils/finance_calculator.dart';
import '../../core/widgets/app_scale_button.dart';
import '../../core/widgets/app_toast.dart';
import '../../core/widgets/pdf_viewer_screen.dart';
import 'finance_provider.dart';
import 'session_payment_screen.dart';
import 'student_financial_details_screen.dart';
import 'widgets/payment_method_selector.dart';

/// خيار المعلم في حوار «تم سداد بالفعل».
enum _AlreadyPaidAction {
  /// إلغاء العملية — لا يتغيّر شيء.
  cancel,

  /// المتابعة — فتح نافذة تحديد المبلغ.
  proceed,
}

class SubscriptionsScreen extends StatefulWidget {
  final String? initialGroupId;
  final String? groupName;

  const SubscriptionsScreen({
    super.key,
    this.initialGroupId,
    this.groupName,
  });

  @override
  State<SubscriptionsScreen> createState() => _SubscriptionsScreenState();
}

class _SubscriptionsScreenState extends State<SubscriptionsScreen> {
  final Set<String> _expandedGroups = {};
  String? _selectedGroupId;
  String _selectedTab = 'all'; // 'all', 'unpaid', 'paid', 'discounts'
  String _searchQuery = '';
  final TextEditingController _searchController = TextEditingController();
  bool _exporting = false;

  bool _selectionMode = false;
  final Set<String> _selectedStudentIds = {};

  @override
  void initState() {
    super.initState();
    if (widget.initialGroupId != null) {
      _selectedGroupId = widget.initialGroupId;
      _expandedGroups.add(widget.initialGroupId!);
    }
    // الكارت يقرأ من البيانات الفعلية: إعادة تحميل الملخصات من قاعدة البيانات
    // عند فتح الصفحة — المزوّد عالمي وقد تكون بياناته قديمة بعد تعديل من شاشة أخرى.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final provider = context.read<FinanceProvider>();
      provider.loadForMonth(provider.month, provider.year);
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<GroupPaymentSummary> _getFilteredSummaries(FinanceProvider provider) {
    List<GroupPaymentSummary> source = provider.summaries;
    final targetGroupId = widget.initialGroupId ?? _selectedGroupId;
    if (targetGroupId != null) {
      source = source.where((s) => s.groupId == targetGroupId).toList();
    }

    if (_searchQuery.isEmpty && _selectedTab == 'all') {
      return source;
    }

    return source.map((summary) {
      final filteredStatuses = summary.studentStatuses.where((status) {
        if (_searchQuery.isNotEmpty) {
          final query = _searchQuery.toLowerCase();
          final matchesName = status.student.name.toLowerCase().contains(query);
          final matchesPhone = status.student.phone.contains(query) ||
              status.student.parentPhone.contains(query);
          if (!matchesName && !matchesPhone) return false;
        }

        switch (_selectedTab) {
          case 'unpaid':
            return !status.isPaid(summary.basePrice);
          case 'paid':
            return status.isPaid(summary.basePrice);
          case 'discounts':
            return status.student.hasDiscount || status.student.isExempt;
          default:
            return true;
        }
      }).toList();

      return GroupPaymentSummary(
        groupId: summary.groupId,
        groupName: summary.groupName,
        paymentMode: summary.paymentMode,
        monthlyPrice: summary.monthlyPrice,
        sessionPrice: summary.sessionPrice,
        studentStatuses: filteredStatuses,
      );
    }).where((s) => s.studentStatuses.isNotEmpty).toList();
  }

  Future<void> _exportToPdf(FinanceProvider provider) async {
    setState(() => _exporting = true);
    try {
      final currentSummaries = _getFilteredSummaries(provider);
      final double totalExp = currentSummaries.fold(0.0, (sum, s) => sum + s.expected);
      final double totalCol = currentSummaries.fold(0.0, (sum, s) => sum + s.collected);
      final double totalRem = currentSummaries.fold(0.0, (sum, s) => sum + s.remaining);

      final file = await FinancePdfService().exportFinanceReport(
        month: provider.month,
        year: provider.year,
        summaries: currentSummaries,
        totalExpected: totalExp,
        totalCollected: totalCol,
        totalRemaining: totalRem,
      );

      if (mounted) {
        final title = widget.groupName != null
            ? 'التقرير المالي - ${widget.groupName} - ${AppDateUtils.arabicMonthName(provider.month)} ${ArabicNumbers.convert(provider.year)}'
            : (widget.initialGroupId != null && currentSummaries.isNotEmpty
                ? 'التقرير المالي - ${currentSummaries.first.groupName} - ${AppDateUtils.arabicMonthName(provider.month)} ${ArabicNumbers.convert(provider.year)}'
                : 'التقرير المالي - ${AppDateUtils.arabicMonthName(provider.month)} ${ArabicNumbers.convert(provider.year)}');
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => PdfViewerScreen(
              filePath: file.path,
              title: title,
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        AppToast.showError(
          context,
          'فشل في تصدير التقرير: $e',
          belowAppBar: true,
        );
      }
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  /// 1-Tap Quick Full Payment (نقرة سريعة لدفع كامل المبلغ فوراً)
  Future<void> _payFullRemaining(
    StudentPaymentStatus status,
    GroupPaymentSummary summary,
    FinanceProvider provider,
  ) async {
    final s = status.student;

    // 1. If exempt: inform gently
    if (s.isExempt) {
      AppToast.showInfo(
        context,
        'الطالب ${s.name} معفى تماماً من المصروفات ولا يوجد عليه مستحقات',
        belowAppBar: true,
      );
      return;
    }

    final due = status.effectiveDue(summary.basePrice);
    final remaining = status.remaining(summary.basePrice);

    // 2. If already paid: open payment dialog directly to adjust or view without extra blocking dialog
    if (status.isPaid(summary.basePrice) && remaining <= 0) {
      _openPaymentDialog(status, summary, isContinuation: true);
      return;
    }

    // 3. Perform 1-tap full payment
    HapticFeedback.mediumImpact();
    final previousAmount = status.amountPaid;
    final previousType = status.paymentType;

    final result = await provider.setPaymentExact(
      studentId: s.id,
      groupId: summary.groupId,
      type: PaymentType.full,
      totalDue: due,
      exactAmountPaid: due,
      paymentDate: DateTime.now(),
    );

    if (!mounted) return;

    // FIN-01: لم يتغيّر المبلغ ⇒ لا حركة جديدة في السجل (لا تكرار)
    if (result == PaymentSaveResult.unchanged) {
      AppToast.showInfo(
        context,
        'هذا المبلغ مسجَّل بالفعل للطالب ${s.name} — لم تُسجَّل حركة جديدة',
        duration: const Duration(milliseconds: 2000),
        belowAppBar: true,
        enableHaptics: false,
      );
      return;
    }
    if (result == PaymentSaveResult.blocked) return;

    AppSnackBar.show(
      context,
      message: 'تم سداد كامل المبلغ (${ArabicNumbers.formatCurrency(due)}) للطالب ${s.name} بنجاح',
      textStyle: GoogleFonts.ibmPlexSansArabic(fontWeight: FontWeight.bold, fontSize: 13),
      backgroundColor: AppColors.green,
      duration: const Duration(milliseconds: 2000),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      action: SnackBarAction(
        label: 'تراجع',
        textColor: Colors.white,
        onPressed: () async {
          await provider.setPaymentExact(
            studentId: s.id,
            groupId: summary.groupId,
            type: previousType,
            totalDue: due,
            exactAmountPaid: previousAmount,
            paymentDate: DateTime.now(),
          );
        },
      ),
    );
  }

  /// رسالة قصيرة موحّدة لنتائج السداد (نجاح / بلا تغيير / متجاهَل).
  void _showPaymentMessage(String message, {required bool isSuccess}) {
    if (isSuccess) {
      AppToast.showSuccess(
        context,
        message,
        duration: const Duration(milliseconds: 1800),
        belowAppBar: true,
      );
    } else {
      AppToast.showInfo(
        context,
        message,
        duration: const Duration(milliseconds: 1800),
        belowAppBar: true,
      );
    }
  }

  /// حوار «تم سداد بالفعل» — يظهر عند الضغط على «سداد» لطالب محصَّل بالفعل.
  /// الخياران: **إلغاء العملية** (لا تغيير) أو **المتابعة** (فتح نافذة تحديد المبلغ).
  Future<void> _showAlreadyPaidDialog({
    required StudentPaymentStatus status,
    required GroupPaymentSummary summary,
  }) async {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final paid = status.amountPaid;

    final action = await showDialog<_AlreadyPaidAction>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Theme.of(ctx).cardColor,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: isDark ? AppColors.darkBorder : AppColors.lightBorder),
        ),
        title: Row(
          children: [
            const Icon(Icons.check_circle_rounded, color: AppColors.green, size: 22),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'تم سداد بالفعل',
                style: GoogleFonts.ibmPlexSansArabic(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: isDark ? AppColors.darkText : AppColors.lightInk,
                ),
              ),
            ),
          ],
        ),
        content: Text(
          'الطالب «${status.student.name}» مسدَّد بالكامل بمبلغ '
          '${ArabicNumbers.formatCurrency(paid)} في مجموعة «${summary.groupName}».\n\n'
          'لن يُسجَّل أي مبلغ مرتين في سجل المدفوعات. هل تريد المتابعة لتعديل المبلغ؟',
          style: GoogleFonts.ibmPlexSansArabic(
            fontSize: 13,
            height: 1.6,
            color: isDark ? AppColors.darkMuted : AppColors.lightMuted,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, _AlreadyPaidAction.cancel),
            child: Text(
              'إلغاء العملية',
              style: GoogleFonts.ibmPlexSansArabic(
                fontWeight: FontWeight.bold,
                fontSize: 13,
                color: isDark ? AppColors.darkMuted : AppColors.lightMuted,
              ),
            ),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: isDark ? const Color(0xFF2F6B4D) : Theme.of(ctx).primaryColor,
              elevation: 0,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            ),
            onPressed: () => Navigator.pop(ctx, _AlreadyPaidAction.proceed),
            child: Text(
              'المتابعة',
              style: GoogleFonts.ibmPlexSansArabic(
                color: Colors.white,
                fontWeight: FontWeight.bold,
                fontSize: 13,
              ),
            ),
          ),
        ],
      ),
    );

    if (action == _AlreadyPaidAction.proceed && mounted) {
      _openPaymentDialog(status, summary, isContinuation: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<FinanceProvider>();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final summaries = _getFilteredSummaries(provider);

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        title: Text(
          widget.groupName != null
              ? 'ماليات: ${widget.groupName}'
              : (widget.initialGroupId != null && summaries.isNotEmpty
                  ? 'ماليات: ${summaries.first.groupName}'
                  : 'التحصيل واشتراكات الطلاب'),
          style: GoogleFonts.ibmPlexSansArabic(fontSize: 17, fontWeight: FontWeight.bold),
        ),
        actions: [
          if (_selectionMode)
            IconButton(
              icon: const Icon(Icons.select_all_rounded),
              tooltip: 'تحديد كافة المتبقي',
              onPressed: () {
                setState(() {
                  _selectedStudentIds.clear();
                  final targetSummaries = _getFilteredSummaries(provider);
                  for (final summary in targetSummaries) {
                    for (final status in summary.studentStatuses) {
                      if (!status.isPaid(summary.basePrice) && !status.student.isExempt) {
                        _selectedStudentIds.add(status.student.id);
                      }
                    }
                  }
                });
              },
            ),
          IconButton(
            icon: Icon(_selectionMode ? Icons.close_rounded : Icons.checklist_rounded),
            tooltip: _selectionMode ? 'إلغاء التحديد' : 'تحديد متعدد',
            onPressed: () {
              setState(() {
                _selectionMode = !_selectionMode;
                _selectedStudentIds.clear();
              });
            },
          ),
          IconButton(
            icon: _exporting
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                  )
                : const Icon(Icons.picture_as_pdf_rounded),
            tooltip: 'تصدير PDF',
            onPressed: _exporting ? null : () => _exportToPdf(provider),
          ),
        ],
      ),
      bottomNavigationBar: _selectionMode && _selectedStudentIds.isNotEmpty
          ? _buildBulkActionBar(provider, isDark)
          : null,
      body: RefreshIndicator(
        onRefresh: () => provider.loadForMonth(provider.month, provider.year),
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
          slivers: [
            // Top Controls (Month Nav, Daily Slider, Search & Tabs)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 12.0),
                child: Column(
                  children: [
                    // 1. Month Navigator Bar (السلايد الشهري)
                    _buildMonthNavigatorBar(provider, isDark),
                    const SizedBox(height: 12),

                    // 3. Search Field
                    TextField(
                      controller: _searchController,
                      style: GoogleFonts.ibmPlexSansArabic(
                        fontSize: 13.5,
                        color: isDark ? AppColors.darkText : AppColors.lightInk,
                      ),
                      decoration: InputDecoration(
                        hintText: 'بحث باسم الطالب أو الهاتف...',
                        hintStyle: GoogleFonts.ibmPlexSansArabic(
                          fontSize: 13,
                          color: isDark ? AppColors.darkMuted : AppColors.lightMuted,
                        ),
                        prefixIcon: Icon(
                          Icons.search_rounded,
                          color: isDark ? AppColors.darkMuted : AppColors.lightMuted,
                        ),
                        suffixIcon: _searchQuery.isNotEmpty
                            ? IconButton(
                                icon: Icon(
                                  Icons.clear_rounded,
                                  color: isDark ? AppColors.darkMuted : AppColors.lightMuted,
                                ),
                                onPressed: () {
                                  _searchController.clear();
                                  setState(() => _searchQuery = '');
                                },
                              )
                            : null,
                        filled: true,
                        fillColor: isDark ? const Color(0xFF133224) : AppColors.lightBg,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: BorderSide(
                            color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
                          ),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: BorderSide(
                            color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
                          ),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: BorderSide(
                            color: isDark ? const Color(0xFF2F6B4D) : Theme.of(context).primaryColor,
                            width: 1.5,
                          ),
                        ),
                        contentPadding: const EdgeInsets.symmetric(vertical: 0, horizontal: 16),
                      ),
                      onChanged: (val) => setState(() => _searchQuery = val),
                    ),
                    const SizedBox(height: 12),

                    // 4. Group Filter Chips (شريط فلترة المجموعات)
                    if (widget.initialGroupId == null && provider.summaries.length > 1) ...[
                      _buildGroupFilterChips(provider, isDark),
                      const SizedBox(height: 10),
                    ],

                    // 5. Status Filter Tabs
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      physics: const BouncingScrollPhysics(),
                      child: Row(
                        children: [
                          _buildFilterTab('all', 'الكل', null, isDark),
                          _buildFilterTab('unpaid', 'غير مسدد', Icons.error_outline_rounded, isDark),
                          _buildFilterTab('paid', 'مسدد', Icons.check_circle_outline_rounded, isDark),
                          _buildFilterTab('discounts', 'خصومات وإعفاءات', Icons.card_giftcard_rounded, isDark),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // Groups & Students List
            if (summaries.isEmpty)
              SliverFillRemaining(
                hasScrollBody: false,
                child: Center(
                  child: provider.loading
                      ? const CircularProgressIndicator(color: AppColors.primary)
                      : Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.payments_outlined,
                              size: 56,
                              color: isDark ? AppColors.darkMuted : AppColors.lightMuted,
                            ),
                            const SizedBox(height: 12),
                            Text(
                              _searchQuery.isNotEmpty
                                  ? 'لا توجد نتائج مطابقة لبحثك'
                                  : 'لا توجد بيانات اشتراكات لهذا الشهر',
                              style: GoogleFonts.ibmPlexSansArabic(
                                fontSize: 15,
                                fontWeight: FontWeight.bold,
                                color: isDark ? AppColors.darkMuted : Colors.black54,
                              ),
                            ),
                          ],
                        ),
                ),
              )
            else
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 80),
                sliver: SliverList(
                  delegate: SliverChildBuilderDelegate(
                    (context, index) {
                      final summary = summaries[index];
                      return _buildGroupCard(summary, provider, isDark);
                    },
                    childCount: summaries.length,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  /// Month Selector Bar (سلايد الشهر)
  Widget _buildMonthNavigatorBar(FinanceProvider provider, bool isDark) {
    final primary = Theme.of(context).primaryColor;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkCard : AppColors.lightCard,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.2 : 0.04),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          IconButton(
            icon: Icon(
              Icons.chevron_right_rounded,
              textDirection: TextDirection.ltr,
              color: isDark ? const Color(0xFFF3EBD6) : primary,
            ),
            tooltip: 'الشهر السابق',
            onPressed: provider.prevMonth,
          ),
          Row(
            children: [
              Icon(
                Icons.calendar_month_rounded,
                size: 20,
                color: isDark ? const Color(0xFFF3EBD6) : primary,
              ),
              const SizedBox(width: 8),
              Text(
                '${AppDateUtils.arabicMonthName(provider.month)} ${ArabicNumbers.convert(provider.year)}',
                style: GoogleFonts.ibmPlexSansArabic(
                  fontSize: 15,
                  fontWeight: FontWeight.bold,
                  color: isDark ? AppColors.darkText : AppColors.lightInk,
                ),
              ),
            ],
          ),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconButton(
                icon: Icon(
                  Icons.chevron_left_rounded,
                  textDirection: TextDirection.ltr,
                  color: isDark ? const Color(0xFFF3EBD6) : primary,
                ),
                tooltip: 'الشهر التالي',
                onPressed: provider.nextMonth,
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// بطاقة مواعيد الحصة ونظام الدفع اليومي وزر فتح كشف تحصيل الحصة
  Widget _buildPerSessionInfoCard(GroupPaymentSummary summary, FinanceProvider provider, bool isDark) {
    final group = provider.groups.where((g) => g.id == summary.groupId).firstOrNull;
    final theme = Theme.of(context);
    final primaryCol = theme.colorScheme.primary;
    final onPrimaryCol = theme.colorScheme.onPrimary;
    final cardBorder = isDark ? AppColors.darkBorder : context.customColors.cardBorder;
    final mutedCol = isDark ? AppColors.darkMuted : AppColors.lightMuted;

    final scheduleText = (group != null && group.days.isNotEmpty)
        ? group.days.map((d) => '${d.day} ${ArabicNumbers.formatTime12(d.time)}').join(' · ')
        : 'لم يتم تحديد مواعيد أسبوعية';

    final sessionPriceText = '${ArabicNumbers.formatCurrency(summary.sessionPrice)} / حصة';

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: primaryCol.withValues(alpha: isDark ? 0.12 : 0.06),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: primaryCol.withValues(alpha: isDark ? 0.28 : 0.16),
          width: 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: primaryCol.withValues(alpha: isDark ? 0.18 : 0.10),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(Icons.timelapse_rounded, color: primaryCol, size: 19),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'نظام الدفع: بالحصة (يومي)',
                      style: GoogleFonts.ibmPlexSansArabic(
                        fontSize: 13,
                        fontWeight: FontWeight.bold,
                        color: isDark ? AppColors.darkText : AppColors.lightInk,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '$sessionPriceText · $scheduleText',
                      style: GoogleFonts.ibmPlexSansArabic(
                        fontSize: 11.5,
                        color: mutedCol,
                        fontWeight: FontWeight.w500,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: AppScaleButton(
                  onTap: () {
                    if (group != null) {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => SessionPaymentScreen(
                            group: group,
                            sessionDate: DateTime.now(),
                          ),
                        ),
                      ).then((_) => provider.loadPayments());
                    } else {
                      AppToast.showError(
                        context,
                        'تعذر تحميل بيانات المجموعة',
                        belowAppBar: true,
                      );
                    }
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 12),
                    decoration: BoxDecoration(
                      color: primaryCol,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.payments_outlined, size: 16, color: onPrimaryCol),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            'تحصيل حصة اليوم (${AppDateUtils.arabicDayName(DateTime.now()).split(' ').first})',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.ibmPlexSansArabic(
                              fontSize: 12.5,
                              fontWeight: FontWeight.bold,
                              color: onPrimaryCol,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              InkWell(
                onTap: () async {
                  if (group == null) return;
                  final picked = await showDatePicker(
                    context: context,
                    initialDate: DateTime.now(),
                    firstDate: DateTime(DateTime.now().year - 1),
                    lastDate: DateTime.now(),
                    locale: const Locale('ar'),
                    helpText: 'اختر تاريخ الحصة',
                    cancelText: 'إلغاء',
                    confirmText: 'تأكيد',
                  );
                  if (picked != null && mounted) {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => SessionPaymentScreen(
                          group: group,
                          sessionDate: picked,
                        ),
                      ),
                    ).then((_) => provider.loadPayments());
                  }
                },
                borderRadius: BorderRadius.circular(10),
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 12),
                  decoration: BoxDecoration(
                    color: theme.cardColor,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: cardBorder),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.edit_calendar_rounded, size: 16, color: primaryCol),
                      const SizedBox(width: 5),
                      Text(
                        'تاريخ آخر',
                        style: GoogleFonts.ibmPlexSansArabic(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: primaryCol,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildGroupFilterChips(FinanceProvider provider, bool isDark) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      physics: const BouncingScrollPhysics(),
      child: Row(
        children: [
          _buildGroupChip(
            label: 'كل المجموعات (${ArabicNumbers.convert(provider.summaries.length)})',
            isSelected: _selectedGroupId == null,
            onTap: () {
              setState(() {
                _selectedGroupId = null;
              });
            },
            isDark: isDark,
          ),
          ...provider.summaries.map((summary) {
            final isSel = _selectedGroupId == summary.groupId;
            return _buildGroupChip(
              label: '${summary.groupName} (${ArabicNumbers.convert(summary.totalCount)})',
              isSelected: isSel,
              onTap: () {
                setState(() {
                  _selectedGroupId = isSel ? null : summary.groupId;
                  if (_selectedGroupId != null) {
                    _expandedGroups.add(_selectedGroupId!);
                  }
                });
              },
              isDark: isDark,
            );
          }),
        ],
      ),
    );
  }

  Widget _buildGroupChip({
    required String label,
    required bool isSelected,
    required VoidCallback onTap,
    required bool isDark,
  }) {
    final primary = Theme.of(context).primaryColor;
    return Padding(
      padding: const EdgeInsets.only(left: 6.0),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
          decoration: BoxDecoration(
            color: isSelected
                ? (isDark ? const Color(0xFF2F6B4D) : primary)
                : (isDark ? AppColors.darkCard : AppColors.lightCard),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: isSelected
                  ? (isDark ? const Color(0xFF81C784) : primary)
                  : (isDark ? AppColors.darkBorder : AppColors.lightBorder),
              width: isSelected ? 1.4 : 1.0,
            ),
          ),
          child: Text(
            label,
            style: GoogleFonts.ibmPlexSansArabic(
              fontSize: 11.5,
              fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
              color: isSelected ? Colors.white : (isDark ? AppColors.darkText : AppColors.lightInk),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildFilterTab(String id, String label, IconData? icon, bool isDark) {
    final isSel = _selectedTab == id;
    final primary = Theme.of(context).colorScheme.primary;
    final cardBorder = isDark ? AppColors.darkBorder : context.customColors.cardBorder;
    final Color selectedColor;
    if (id == 'unpaid') {
      selectedColor = isDark ? AppColors.darkRed : AppColors.lightRed;
    } else if (id == 'paid') {
      selectedColor = primary;
    } else if (id == 'discounts') {
      selectedColor = isDark ? AppColors.darkOrange : AppColors.lightOrange;
    } else {
      selectedColor = primary;
    }

    return Padding(
      padding: const EdgeInsets.only(left: 8.0),
      child: InkWell(
        onTap: () => setState(() => _selectedTab = id),
        borderRadius: BorderRadius.circular(12),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: EdgeInsets.symmetric(horizontal: icon == null ? 16 : 13, vertical: 8),
          decoration: BoxDecoration(
            color: isSel
                ? selectedColor.withValues(alpha: isDark ? 0.18 : 0.10)
                : (isDark ? AppColors.darkCard : AppColors.lightCard),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: isSel ? selectedColor : cardBorder,
              width: isSel ? 1.4 : 1.0,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                Icon(
                  icon,
                  size: 15,
                  color: isSel
                      ? selectedColor
                      : (isDark ? AppColors.darkMuted : AppColors.lightMuted),
                ),
                const SizedBox(width: 6),
              ],
              Text(
                label,
                style: GoogleFonts.ibmPlexSansArabic(
                  fontSize: 12.5,
                  fontWeight: isSel ? FontWeight.bold : FontWeight.w500,
                  color: isSel
                      ? (isDark ? AppColors.darkText : AppColors.lightInk)
                      : (isDark ? AppColors.darkMuted : AppColors.lightInk),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _formatSessionCountArabic(int count) {
    if (count == 0) return '٠ حصة';
    if (count == 1) return 'حصة واحدة';
    if (count == 2) return 'حصتان';
    final numStr = ArabicNumbers.convert(count);
    return count <= 10 ? '$numStr حصص' : '$numStr حصة';
  }

  String _formatStudentsPaidProgress(int paid, int total) {
    final p = ArabicNumbers.convert(paid);
    final t = ArabicNumbers.convert(total);
    final noun = total == 1
        ? 'طالب'
        : (total == 2 ? 'طالبين' : (total <= 10 ? 'طلاب' : 'طالبًا'));
    final verb = paid == 1 ? 'سدد' : 'سددوا';
    return '$p من $t $noun $verb';
  }

  String _formatStudentsCountLabel(int count) {
    if (count == 0) return '٠ طلاب';
    if (count == 1) return 'طالب واحد';
    if (count == 2) return 'طالبان';
    final numStr = ArabicNumbers.convert(count);
    return count <= 10 ? '$numStr طلاب' : '$numStr طالبًا';
  }

  Widget _buildGroupCard(
    GroupPaymentSummary summary,
    FinanceProvider provider,
    bool isDark,
  ) {
    final isExpanded = _expandedGroups.contains(summary.groupId);
    final isPerSession = summary.paymentMode == 'per_session';

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkCard : AppColors.lightCard,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
        ),
      ),
      child: Column(
        children: [
          // Group Header
          InkWell(
            onTap: () {
              setState(() {
                if (isExpanded) {
                  _expandedGroups.remove(summary.groupId);
                } else {
                  _expandedGroups.add(summary.groupId);
                }
              });
            },
            borderRadius: BorderRadius.circular(20),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: isDark ? const Color(0xFF172B21) : const Color(0xFFF3F6F4),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: isDark ? AppColors.darkBorder : AppColors.lightBorder, width: 0.9),
                        ),
                        child: Icon(
                          isPerSession
                              ? Icons.timer_rounded
                              : Icons.groups_rounded,
                          color: isDark ? AppColors.darkPrimary : const Color(0xFF1A422F),
                          size: 22,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Flexible(
                                  child: Text(
                                    summary.groupName,
                                    style: GoogleFonts.ibmPlexSansArabic(
                                      fontSize: 15.5,
                                      fontWeight: FontWeight.bold,
                                      color: isDark ? AppColors.darkText : AppColors.lightInk,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: isPerSession
                                        ? (isDark ? const Color(0xFF2A2216) : const Color(0xFFFBF6EE))
                                        : (isDark ? const Color(0xFF172B21) : const Color(0xFFE8F4EE)),
                                    borderRadius: BorderRadius.circular(8),
                                    border: Border.all(
                                      color: isPerSession
                                          ? (isDark ? AppColors.darkBorder : const Color(0xFFE8D5B5))
                                          : (isDark ? AppColors.darkBorder : const Color(0xFFC4DBCF)),
                                      width: 0.8,
                                    ),
                                  ),
                                  child: Text(
                                    isPerSession ? 'بالحصة' : 'شهري',
                                    style: GoogleFonts.ibmPlexSansArabic(
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.bold,
                                      color: isPerSession
                                          ? (isDark ? AppColors.darkOrange : AppColors.lightOrange)
                                          : (isDark ? AppColors.darkPrimary : AppColors.primary),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 3),
                            Text(
                              _formatStudentsPaidProgress(summary.paidCount, summary.totalCount),
                              style: GoogleFonts.ibmPlexSansArabic(
                                fontSize: 12,
                                color: isDark ? AppColors.darkMuted : AppColors.lightMuted,
                              ),
                            ),
                          ],
                        ),
                      ),

                      // Expand Icon
                      Icon(
                        isExpanded
                            ? Icons.keyboard_arrow_up_rounded
                            : Icons.keyboard_arrow_down_rounded,
                        color: isDark ? AppColors.darkMuted : AppColors.lightMuted,
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),

                  // Progress Bar
                  ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: LinearProgressIndicator(
                      value: summary.collectionRate.clamp(0.0, 1.0),
                      minHeight: 6,
                      backgroundColor:
                          isDark ? const Color(0xFF133224) : Theme.of(context).colorScheme.outline.withValues(alpha: 0.2),
                      valueColor: AlwaysStoppedAnimation<Color>(
                        summary.collectionRate >= 1.0
                            ? Theme.of(context).colorScheme.primary
                            : (isDark ? const Color(0xFFF3EBD6) : Theme.of(context).primaryColor),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),

                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Flexible(
                        child: Text(
                          'المحصل: ${ArabicNumbers.formatCurrency(summary.collected)}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.ibmPlexSansArabic(
                            fontSize: 11.5,
                            fontWeight: FontWeight.bold,
                            color: isDark ? const Color(0xFF81C784) : AppColors.green,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          'المتبقي: ${ArabicNumbers.formatCurrency(summary.remaining)}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.ibmPlexSansArabic(
                            fontSize: 11.5,
                            fontWeight: FontWeight.bold,
                            color: isDark ? const Color(0xFFFF8A80) : Theme.of(context).colorScheme.error,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),

          // Expanded Students List
          if (isExpanded) ...[
            Divider(height: 1, color: isDark ? AppColors.darkBorder : AppColors.lightBorder),
            if (isPerSession) ...[
              Padding(
                padding: const EdgeInsets.all(12),
                child: _buildPerSessionInfoCard(summary, provider, isDark),
              ),
              Divider(height: 1, color: isDark ? AppColors.darkBorder : AppColors.lightBorder),
            ],
            ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: summary.studentStatuses.length,
              separatorBuilder: (_, _) => Divider(
                height: 1,
                indent: 60,
                color: isDark ? AppColors.darkBorder.withValues(alpha: 0.5) : AppColors.lightBorder.withValues(alpha: 0.5),
              ),
              itemBuilder: (context, idx) {
                final status = summary.studentStatuses[idx];
                return _buildStudentPaymentTile(
                  status: status,
                  summary: summary,
                  provider: provider,
                  isDark: isDark,
                );
              },
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildStudentPaymentTile({
    required StudentPaymentStatus status,
    required GroupPaymentSummary summary,
    required FinanceProvider provider,
    required bool isDark,
  }) {
    final s = status.student;
    final isSelected = _selectedStudentIds.contains(s.id);
    final due = status.effectiveDue(summary.basePrice);
    final remaining = status.remaining(summary.basePrice);
    final isPaid = status.isPaid(summary.basePrice);
    final isExempt = s.isExempt;
    final hasDiscount = s.hasDiscount && !isExempt;
    final isPerSession = summary.paymentMode == 'per_session' || s.paymentMode == 'per_session';
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final primaryCol = colorScheme.primary;
    final onPrimaryCol = colorScheme.onPrimary;
    final cardBorder = isDark ? AppColors.darkBorder : context.customColors.cardBorder;

    return InkWell(
      onTap: () => _payFullRemaining(status, summary, provider),
      onLongPress: () => _openPaymentDialog(status, summary),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        child: Row(
          children: [
            if (_selectionMode) ...[
              Checkbox(
                value: isSelected,
                activeColor: primaryCol,
                checkColor: onPrimaryCol,
                onChanged: isExempt
                    ? null
                    : (val) {
                        setState(() {
                          if (val == true) {
                            _selectedStudentIds.add(s.id);
                          } else {
                            _selectedStudentIds.remove(s.id);
                          }
                        });
                      },
              ),
              const SizedBox(width: 4),
            ],

            // Student Avatar with Exemption / Paid / Unpaid indicator
            CircleAvatar(
              radius: 19,
              backgroundColor: isExempt
                  ? (isDark ? const Color(0xFF362814) : const Color(0xFFFEF3C7))
                  : isPaid
                      ? primaryCol.withValues(alpha: isDark ? 0.18 : 0.12)
                      : (isDark ? const Color(0xFF381414) : colorScheme.error.withValues(alpha: 0.15)),
              child: isExempt
                  ? const Icon(Icons.workspace_premium_rounded, size: 20, color: Color(0xFFD97706))
                  : Text(
                      s.name.isNotEmpty ? s.name[0] : 'ط',
                      style: GoogleFonts.ibmPlexSansArabic(
                        fontSize: 13,
                        fontWeight: FontWeight.bold,
                        color: isPaid
                            ? primaryCol
                            : (isDark ? const Color(0xFFFF8A80) : colorScheme.error),
                      ),
                    ),
            ),
            const SizedBox(width: 10),

            // Student Name, Badges & Payment Info
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text.rich(
                          TextSpan(
                            children: [
                              TextSpan(
                                text: s.name,
                                style: GoogleFonts.ibmPlexSansArabic(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.bold,
                                  color: isDark ? AppColors.darkText : AppColors.lightInk,
                                ),
                              ),
                              if (isPerSession && !isExempt)
                                TextSpan(
                                  text: ' · ${_formatSessionCountArabic(status.attendedSessionsCount)}',
                                  style: GoogleFonts.ibmPlexSansArabic(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w500,
                                    color: isDark ? AppColors.darkMuted : AppColors.lightMuted,
                                  ),
                                ),
                            ],
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),

                      // 1. Prominent Exemption Badge
                      if (isExempt) ...[
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
                          decoration: BoxDecoration(
                            color: isDark ? const Color(0xFF362814) : const Color(0xFFFEF3C7),
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(color: const Color(0xFFD97706).withValues(alpha: 0.35)),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.verified_rounded, size: 11, color: Color(0xFFD97706)),
                              const SizedBox(width: 3),
                              Text(
                                'إعفاء كامل',
                                style: GoogleFonts.ibmPlexSansArabic(
                                  fontSize: 10,
                                  fontWeight: FontWeight.bold,
                                  color: isDark ? const Color(0xFFFFD54F) : const Color(0xFFB45309),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ]
                      // 2. Prominent Discount Badge
                      else if (hasDiscount) ...[
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
                          decoration: BoxDecoration(
                            color: isDark ? const Color(0xFF362414) : const Color(0xFFFFEDD5),
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(color: const Color(0xFFEA580C).withValues(alpha: 0.35)),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.discount_rounded, size: 11, color: Color(0xFFEA580C)),
                              const SizedBox(width: 3),
                              Text(
                                s.discountType == 'percent'
                                    ? 'خصم ${ArabicNumbers.formatPercent(s.discountAmount.round())}'
                                    : s.discountType == 'sibling'
                                        ? 'خصم إخوة (${ArabicNumbers.formatCurrency(s.discountAmount)})'
                                        : 'خصم ${ArabicNumbers.formatCurrency(s.discountAmount)}',
                                style: GoogleFonts.ibmPlexSansArabic(
                                  fontSize: 10,
                                  fontWeight: FontWeight.bold,
                                  color: isDark ? const Color(0xFFFB923C) : const Color(0xFFC2410C),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 3),

                  // Subtitle: Financial Details (full width so paid amount never truncates)
                  if (isExempt)
                    Text(
                      'معفى من الاشتراك ${s.discountReason.isNotEmpty ? "(${s.discountReason})" : ""}',
                      style: GoogleFonts.ibmPlexSansArabic(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: const Color(0xFFD97706),
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    )
                  else
                    Text.rich(
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      TextSpan(
                        style: GoogleFonts.ibmPlexSansArabic(
                          fontSize: 11.5,
                          height: 1.4,
                          color: isDark ? AppColors.darkMuted : AppColors.lightMuted,
                        ),
                        children: [
                          TextSpan(
                            text: 'المستحق: ${ArabicNumbers.formatCurrency(due)}',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              color: isDark ? AppColors.darkText : AppColors.lightInk,
                            ),
                          ),
                          if (hasDiscount)
                            TextSpan(
                              text: ' (بدل ${ArabicNumbers.formatCurrency(summary.basePrice)})',
                              style: const TextStyle(
                                decoration: TextDecoration.lineThrough,
                                fontSize: 10.5,
                              ),
                            ),
                          TextSpan(
                            text: ' · المدفوع: ${ArabicNumbers.formatCurrency(status.amountPaid)}',
                            style: TextStyle(
                              fontWeight: status.amountPaid > 0 ? FontWeight.w600 : FontWeight.w500,
                              color: status.amountPaid > 0
                                  ? primaryCol
                                  : (isDark ? AppColors.darkMuted : AppColors.lightMuted),
                            ),
                          ),
                          // تاريخ السداد كما هو مسجَّل فعليًا في قاعدة البيانات
                          if (status.storedPaymentDate != null && status.amountPaid > 0)
                            TextSpan(
                              text:
                                  ' · سُدِّد في ${ArabicNumbers.convert(status.storedPaymentDate!.day)}/${ArabicNumbers.convert(status.storedPaymentDate!.month)}',
                              style: const TextStyle(fontSize: 10.5),
                            ),
                          if (isPerSession && remaining > 0)
                            TextSpan(
                              text: ' · متبقي الشهر: ${ArabicNumbers.formatCurrency(remaining)}',
                              style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w600,
                                color: isDark ? AppColors.darkOrange : AppColors.lightOrange,
                              ),
                            ),
                        ],
                      ),
                    ),
                  if (status.priorArrears > 0) ...[
                    const SizedBox(height: 5),
                    InkWell(
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => StudentFinancialDetailsScreen(
                              student: s,
                              initialGroupId: summary.groupId,
                            ),
                          ),
                        ).then((_) => provider.loadPayments());
                      },
                      borderRadius: BorderRadius.circular(8),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: isDark
                              ? const Color(0xFF362814)
                              : const Color(0xFFFEF3C7),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: const Color(0xFFD97706).withValues(alpha: 0.35),
                            width: 0.8,
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.history_rounded,
                              size: 12,
                              color: isDark ? AppColors.darkOrange : const Color(0xFFB45309),
                            ),
                            const SizedBox(width: 4),
                            Flexible(
                              child: Text(
                                'متأخرات سابقة: ${ArabicNumbers.formatCurrency(status.priorArrears)}',
                                style: GoogleFonts.ibmPlexSansArabic(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.bold,
                                  color: isDark
                                      ? const Color(0xFFFFD54F)
                                      : const Color(0xFFB45309),
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            const SizedBox(width: 2),
                            Icon(
                              Icons.chevron_left_rounded,
                              size: 13,
                              color: isDark
                                  ? const Color(0xFFFFD54F)
                                  : const Color(0xFFB45309),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 8),

            // Action / Status: EXEMPT vs ZERO SESSIONS vs PAID vs 1-TAP PAY BUTTON
            if (isExempt)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: isDark ? const Color(0xFF362814) : const Color(0xFFFEF3C7),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: const Color(0xFFD97706).withValues(alpha: 0.4),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.verified_rounded, size: 13, color: Color(0xFFD97706)),
                    const SizedBox(width: 4),
                    Text(
                      'إعفاء',
                      style: GoogleFonts.ibmPlexSansArabic(
                        fontSize: 11.5,
                        fontWeight: FontWeight.bold,
                        color: isDark ? const Color(0xFFFFD54F) : const Color(0xFFB45309),
                      ),
                    ),
                  ],
                ),
              )
            // 2. Per-session with 0 sessions and 0 paid: calm neutral tag
            else if (isPerSession && status.attendedSessionsCount == 0 && status.amountPaid == 0)
              InkWell(
                onTap: () => _openPaymentDialog(status, summary),
                onLongPress: () => _openPaymentDialog(status, summary),
                borderRadius: BorderRadius.circular(10),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                  decoration: BoxDecoration(
                    color: colorScheme.onSurface.withValues(alpha: isDark ? 0.08 : 0.05),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: cardBorder),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.timelapse_rounded,
                        color: isDark ? AppColors.darkMuted : AppColors.lightMuted,
                        size: 14,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        'لا توجد حصص',
                        style: GoogleFonts.ibmPlexSansArabic(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: isDark ? AppColors.darkMuted : AppColors.lightMuted,
                        ),
                      ),
                    ],
                  ),
                ),
              )
            // 2b. Per-session advance/credit with 0 due but non-zero paid
            else if (isPerSession && due <= 0 && status.amountPaid > 0)
              InkWell(
                onTap: () => _openPaymentDialog(status, summary),
                onLongPress: () => _openPaymentDialog(status, summary),
                borderRadius: BorderRadius.circular(10),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                  decoration: BoxDecoration(
                    color: (isDark ? AppColors.darkOrange : AppColors.lightOrange)
                        .withValues(alpha: isDark ? 0.14 : 0.10),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: (isDark ? AppColors.darkOrange : AppColors.lightOrange)
                          .withValues(alpha: 0.28),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.account_balance_wallet_rounded,
                        color: isDark ? AppColors.darkOrange : AppColors.lightOrange,
                        size: 14,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        'رصيد مقدم',
                        style: GoogleFonts.ibmPlexSansArabic(
                          fontSize: 11.5,
                          fontWeight: FontWeight.bold,
                          color: isDark ? AppColors.darkOrange : AppColors.lightOrange,
                        ),
                      ),
                    ],
                  ),
                ),
              )
            // 3. PAID: Calm Status Pill
            else if (isPaid && remaining <= 0)
              InkWell(
                onTap: () => _payFullRemaining(status, summary, provider),
                onLongPress: () => _openPaymentDialog(status, summary),
                borderRadius: BorderRadius.circular(10),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                  decoration: BoxDecoration(
                    color: primaryCol.withValues(alpha: isDark ? 0.14 : 0.10),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: primaryCol.withValues(alpha: 0.25),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.check_circle_rounded,
                        color: primaryCol,
                        size: 14,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        'مسدد',
                        style: GoogleFonts.ibmPlexSansArabic(
                          fontSize: 11.5,
                          fontWeight: FontWeight.bold,
                          color: primaryCol,
                        ),
                      ),
                    ],
                  ),
                ),
              )
            // 4. UNPAID or PARTIAL: Solid 1-Tap Quick Pay Button (no lightning bolt, no neon fill)
            else
              AppScaleButton(
                enableHaptics: false,
                onTap: () => _payFullRemaining(status, summary, provider),
                onLongPress: () => _openPaymentDialog(status, summary),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
                  decoration: BoxDecoration(
                    color: primaryCol,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    isPerSession
                        ? 'سداد الشهر (${ArabicNumbers.formatCurrency(remaining)})'
                        : 'سداد ${ArabicNumbers.formatCurrency(remaining)}',
                    style: GoogleFonts.ibmPlexSansArabic(
                      fontSize: 11.5,
                      fontWeight: FontWeight.bold,
                      color: onPrimaryCol,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  /// Detailed Payment Dialog (يفتح بالضغطة المطولة لتحديد المبلغ أو الإلغاء)
  ///
  /// [isContinuation] = تأتي من حوار «تم سداد بالفعل» (خيار المتابعة):
  /// لن يُعاد فتح ذلك الحوار مرة أخرى، بل تظهر رسالة واضحة فقط.
  void _openPaymentDialog(
    StudentPaymentStatus status,
    GroupPaymentSummary summary, {
    bool isContinuation = false,
  }) {
    final provider = context.read<FinanceProvider>();
    final s = status.student;
    final isPerSession =
        summary.paymentMode == 'per_session' || s.paymentMode == 'per_session';
    final monthlyFallbackDue = s.calculateDueAmount(summary.monthlyPrice);
    final due = (!s.isExempt && !isPerSession)
        ? (monthlyFallbackDue > 0
            ? monthlyFallbackDue
            : (status.storedTotalDue ?? 0.0))
        : status.effectiveDue(summary.basePrice);
    final dialogDue = (status.storedTotalDue != null && status.storedTotalDue! > 0)
        ? (isPerSession && due > status.storedTotalDue! ? due : status.storedTotalDue!)
        : due;
    final remaining = FinanceCalculator.calculateRemaining(due, status.amountPaid);
    // القيمة الابتدائية من البيانات الفعلية: المتبقي، أو المحصَّل فعلًا، أو المستحق
    final initialValue = remaining > 0
        ? remaining
        : (status.amountPaid > 0 ? status.amountPaid : due);
    final controller = TextEditingController(
      text: initialValue.toStringAsFixed(0),
    );
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primary = Theme.of(context).primaryColor;
    String selectedMethod = 'cash';

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          backgroundColor: Theme.of(ctx).cardColor,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: BorderSide(color: isDark ? AppColors.darkBorder : AppColors.lightBorder),
          ),
          title: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: primary.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(Icons.payments_rounded, color: primary, size: 20),
              ),
              const SizedBox(width: 10),
              Flexible(
                child: Text(
                  isPerSession ? 'سداد رصيد الشهر للطالب' : 'تحديد سداد اشتراك الطالب',
                  style: GoogleFonts.ibmPlexSansArabic(
                    fontSize: 16,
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
                // Student & Group Info Card
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: isDark ? const Color(0xFF132A1F) : AppColors.lightBg,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: isDark ? AppColors.darkBorder : AppColors.lightBorder),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Text(
                              s.name,
                              style: GoogleFonts.ibmPlexSansArabic(
                                fontWeight: FontWeight.bold,
                                fontSize: 14,
                                color: isDark ? AppColors.darkText : AppColors.lightInk,
                              ),
                            ),
                          ),
                          if (s.isExempt)
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                              decoration: BoxDecoration(
                                color: const Color(0xFFFEF3C7),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                'إعفاء',
                                style: GoogleFonts.ibmPlexSansArabic(fontSize: 10, fontWeight: FontWeight.bold, color: const Color(0xFFB45309)),
                              ),
                            )
                          else if (s.hasDiscount)
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                              decoration: BoxDecoration(
                                color: const Color(0xFFFFEDD5),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                s.discountType == 'percent'
                                    ? 'خصم ${ArabicNumbers.formatPercent(s.discountAmount.round())}'
                                    : 'خصم ${ArabicNumbers.formatCurrency(s.discountAmount)}',
                                style: GoogleFonts.ibmPlexSansArabic(fontSize: 10, fontWeight: FontWeight.bold, color: const Color(0xFFC2410C)),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'المجموعة: ${summary.groupName} (${summary.paymentMode == 'per_session' ? 'نظام الحصة' : 'نظام شهري'})',
                        style: GoogleFonts.ibmPlexSansArabic(
                          fontSize: 11.5,
                          color: isDark ? AppColors.darkMuted : AppColors.lightMuted,
                        ),
                      ),
                      const Divider(height: 14),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Flexible(
                            child: Text(
                              isPerSession
                                  ? 'مستحق الشهر: ${ArabicNumbers.formatCurrency(dialogDue)}'
                                  : 'المستحق: ${ArabicNumbers.formatCurrency(dialogDue)}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: GoogleFonts.ibmPlexSansArabic(fontSize: 12, fontWeight: FontWeight.bold),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Flexible(
                            child: Text(
                              'المدفوع حالياً: ${ArabicNumbers.formatCurrency(status.amountPaid)}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: GoogleFonts.ibmPlexSansArabic(
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                                color: isDark ? AppColors.darkPrimary : AppColors.green,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),

                // Date Info
                Row(
                  children: [
                    Icon(Icons.event_available_rounded, size: 16, color: primary),
                    const SizedBox(width: 6),
                    Text(
                      'تاريخ السداد: ${AppDateUtils.arabicDayName(DateTime.now())} (${ArabicNumbers.convert(DateTime.now().day)} ${AppDateUtils.arabicMonthName(DateTime.now().month)})',
                      style: GoogleFonts.ibmPlexSansArabic(fontSize: 11.5, fontWeight: FontWeight.bold, color: primary),
                    ),
                  ],
                ),
                const SizedBox(height: 12),

                // Amount Input
                TextField(
                  controller: controller,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  autofocus: true,
                  inputFormatters: [
                    FilteringTextInputFormatter.allow(RegExp(r'[0-9\u0660-\u0669.]')),
                  ],
                  style: GoogleFonts.ibmPlexSansArabic(fontSize: 16, fontWeight: FontWeight.bold),
                  decoration: InputDecoration(
                    labelText: 'المبلغ المراد سداده (ج.م)',
                    labelStyle: GoogleFonts.ibmPlexSansArabic(fontSize: 13),
                    suffixText: 'ج.م',
                    suffixStyle: GoogleFonts.ibmPlexSansArabic(fontWeight: FontWeight.bold),
                    filled: true,
                    fillColor: isDark ? const Color(0xFF133224) : AppColors.lightBg,
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide(color: primary, width: 1.5),
                    ),
                  ),
                ),
                const SizedBox(height: 10),

                // Quick Amount Presets
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                          padding: const EdgeInsets.symmetric(vertical: 6),
                        ),
                        onPressed: () {
                          controller.text = due.toStringAsFixed(0);
                        },
                        child: Text(
                          isPerSession
                              ? 'كامل الشهر (${ArabicNumbers.formatCurrency(due)})'
                              : 'كامل (${ArabicNumbers.formatCurrency(due)})',
                          style: GoogleFonts.ibmPlexSansArabic(fontSize: 11, fontWeight: FontWeight.bold),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                          padding: const EdgeInsets.symmetric(vertical: 6),
                        ),
                        onPressed: () {
                          controller.text = (due / 2).toStringAsFixed(0);
                        },
                        child: Text(
                          'النصف (${ArabicNumbers.formatCurrency(due / 2)})',
                          style: GoogleFonts.ibmPlexSansArabic(fontSize: 11, fontWeight: FontWeight.bold),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),

                // Payment Method Selector
                PaymentMethodSelector(
                  selectedMethod: selectedMethod,
                  onSelected: (method) => setDialogState(() => selectedMethod = method),
                ),
              ],
            ),
          ),
          actions: [
            // Cancel / Reset Payment Button
            TextButton(
              onPressed: () async {
                Navigator.pop(ctx);
                await provider.setPaymentExact(
                  studentId: status.student.id,
                  groupId: summary.groupId,
                  type: PaymentType.unpaid,
                  totalDue: due,
                  exactAmountPaid: 0.0,
                  paymentDate: DateTime.now(),
                  paymentMethod: selectedMethod,
                );
                if (mounted) {
                  AppToast.showInfo(
                    context,
                    'تم إلغاء سداد الطالب واعتباره غير مسدد',
                    duration: const Duration(milliseconds: 1500),
                    belowAppBar: true,
                  );
                }
              },
              child: Text(
                'إلغاء السداد',
                style: GoogleFonts.ibmPlexSansArabic(
                  fontWeight: FontWeight.bold,
                  color: isDark ? const Color(0xFFFF8A80) : Theme.of(context).colorScheme.error,
                ),
              ),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: Theme.of(ctx).colorScheme.primary,
                foregroundColor: Theme.of(ctx).colorScheme.onPrimary,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
              ),
              onPressed: () async {
                final paid = FinanceCalculator.parseAmount(controller.text) ?? 0.0;
                Navigator.pop(ctx);

                // FIN-01: المبلغ مطابق للمحصل فعليًا ⇒ لا حركة جديدة في السجل
                if (paid > 0 &&
                    FinanceCalculator.round(paid) ==
                        FinanceCalculator.round(status.amountPaid)) {
                  if (!mounted) return;
                  if (isContinuation) {
                    _showPaymentMessage(
                      'المبلغ مطابق للمحصل بالفعل — لم تُسجَّل حركة جديدة',
                      isSuccess: false,
                    );
                  } else {
                    await _showAlreadyPaidDialog(status: status, summary: summary);
                  }
                  return;
                }

                final type = paid <= 0
                    ? PaymentType.unpaid
                    : (paid >= due ? PaymentType.full : PaymentType.partial);
                final result = await provider.setPaymentExact(
                  studentId: status.student.id,
                  groupId: summary.groupId,
                  type: type,
                  totalDue: due,
                  exactAmountPaid: paid,
                  paymentDate: DateTime.now(),
                  paymentMethod: selectedMethod,
                );
                if (!mounted) return;

                switch (result) {
                  case PaymentSaveResult.recorded:
                    _showPaymentMessage(
                      'تم حفظ السداد بنجاح (${ArabicNumbers.formatCurrency(paid)})',
                      isSuccess: true,
                    );
                  case PaymentSaveResult.unchanged:
                    _showPaymentMessage(
                      'المبلغ مطابق للمحصل بالفعل — لم تُسجَّل حركة جديدة',
                      isSuccess: false,
                    );
                  case PaymentSaveResult.blocked:
                    _showPaymentMessage(
                      'توجد عملية جارية لنفس الطالب — تم تجاهل الطلب',
                      isSuccess: false,
                    );
                }
              },
              child: Text(
                'تأكيد السداد',
                style: GoogleFonts.ibmPlexSansArabic(
                  color: Theme.of(ctx).colorScheme.onPrimary,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBulkActionBar(FinanceProvider provider, bool isDark) {
    final primary = Theme.of(context).primaryColor;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkCard : AppColors.lightCard,
        border: Border(
          top: BorderSide(
            color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
          ),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.3 : 0.1),
            blurRadius: 10,
            offset: const Offset(0, -3),
          ),
        ],
      ),
      child: SafeArea(
        child: Row(
          children: [
            Expanded(
              child: Text(
                'تم تحديد: ${_formatStudentsCountLabel(_selectedStudentIds.length)}',
                style: GoogleFonts.ibmPlexSansArabic(
                  fontWeight: FontWeight.bold,
                  fontSize: 13,
                  color: isDark ? AppColors.darkText : AppColors.lightInk,
                ),
              ),
            ),
            AppScaleButton(
              onTap: () async {
                final confirm = await showDialog<bool>(
                  context: context,
                  builder: (ctx) => AlertDialog(
                    backgroundColor: Theme.of(ctx).cardColor,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(20),
                      side: BorderSide(color: isDark ? AppColors.darkBorder : AppColors.lightBorder),
                    ),
                    title: Text(
                      'سداد مجمع',
                      style: GoogleFonts.ibmPlexSansArabic(
                        fontWeight: FontWeight.bold,
                        color: isDark ? AppColors.darkText : AppColors.lightInk,
                      ),
                    ),
                    content: Text(
                      'هل تريد تسجيل سداد كامل لجميع الطلاب المحددين (${_formatStudentsCountLabel(_selectedStudentIds.length)})؟',
                      style: GoogleFonts.ibmPlexSansArabic(
                        color: isDark ? AppColors.darkText : AppColors.lightInk,
                      ),
                    ),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(ctx, false),
                        child: Text(
                          'إلغاء',
                          style: GoogleFonts.ibmPlexSansArabic(
                            color: isDark ? AppColors.darkMuted : AppColors.lightMuted,
                          ),
                        ),
                      ),
                      ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Theme.of(ctx).colorScheme.primary,
                          foregroundColor: Theme.of(ctx).colorScheme.onPrimary,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        ),
                        onPressed: () => Navigator.pop(ctx, true),
                        child: Text(
                          'تأكيد السداد',
                          style: GoogleFonts.ibmPlexSansArabic(
                            color: Theme.of(ctx).colorScheme.onPrimary,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ],
                  ),
                );
                if (confirm == true) {
                  final selectedStatuses = <StudentPaymentStatus>[];
                  for (final s in provider.summaries) {
                    for (final st in s.studentStatuses) {
                      if (_selectedStudentIds.contains(st.student.id) && !st.student.isExempt) {
                        selectedStatuses.add(st);
                      }
                    }
                  }
                  await provider.bulkMarkAsPaid(selectedStatuses);
                  setState(() {
                    _selectedStudentIds.clear();
                    _selectionMode = false;
                  });
                }
              },
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                decoration: BoxDecoration(
                  color: isDark ? AppColors.darkPrimary : primary,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: [
                    Icon(Icons.done_all_rounded, color: isDark ? AppColors.darkOnPrimary : Colors.white, size: 18),
                    const SizedBox(width: 6),
                    Text(
                      'سداد كامل للمحددين',
                      style: GoogleFonts.ibmPlexSansArabic(
                        color: isDark ? AppColors.darkOnPrimary : Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
