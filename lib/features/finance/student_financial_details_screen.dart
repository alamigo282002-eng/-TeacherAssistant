import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/constants/app_constants.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/arabic_numbers.dart';
import '../../core/utils/date_helper.dart';
import '../../core/utils/finance_calculator.dart';
import '../../core/widgets/app_toast.dart';
import '../../core/widgets/shared_widgets.dart';
import '../../data/models/group_model.dart';
import '../../data/models/payment_model.dart';
import '../../data/models/payment_transaction_model.dart';
import '../../data/models/student_model.dart';
import '../../data/repositories/attendance_repository.dart';
import '../../data/repositories/group_repository.dart';
import '../../data/repositories/payment_repository.dart';
import '../../data/repositories/student_repository.dart';
import 'finance_provider.dart';
import 'widgets/payment_method_selector.dart';

class StudentFinancialDetailsScreen extends StatefulWidget {
  final StudentModel student;
  final String? initialGroupId;

  const StudentFinancialDetailsScreen({
    super.key,
    required this.student,
    this.initialGroupId,
  });

  @override
  State<StudentFinancialDetailsScreen> createState() => _StudentFinancialDetailsScreenState();
}

class _StudentFinancialDetailsScreenState extends State<StudentFinancialDetailsScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final PaymentRepository _paymentRepo = PaymentRepository();
  final GroupRepository _groupRepo = GroupRepository();
  final StudentRepository _studentRepo = StudentRepository();
  final AttendanceRepository _attendanceRepo = AttendanceRepository();

  bool _loading = true;
  String? _errorMessage;
  bool _isSubmitting = false;

  late StudentModel _currentStudent;
  GroupModel? _group;
  Map<String, GroupModel> _groupsById = {};
  List<PaymentModel> _payments = [];
  List<PaymentTransactionModel> _transactions = [];
  Map<String, int> _attendedSessionsByMonth = {};
  double _totalDue = 0.0;
  double _totalPaid = 0.0;
  double _remaining = 0.0;

  @override
  void initState() {
    super.initState();
    _currentStudent = widget.student;
    _tabController = TabController(length: 2, vsync: this);
    _loadData();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _loadData() async {
    setState(() {
      _loading = true;
      _errorMessage = null;
    });

    try {
      // 1. Fetch fresh student data
      final freshStudent = await _studentRepo.getById(_currentStudent.id);
      if (freshStudent != null) {
        _currentStudent = freshStudent;
      }

      // 2. Fetch group data
      final groupsMap = <String, GroupModel>{};
      final effectiveGroupId = widget.initialGroupId ?? _currentStudent.groupId;
      if (effectiveGroupId.isNotEmpty) {
        _group = await _groupRepo.getById(effectiveGroupId);
        if (_group != null) {
          groupsMap[_group!.id] = _group!;
        }
      }

      // 3. Fetch financial summary
      final summary = await _paymentRepo.getStudentFinancialSummary(_currentStudent.id);
      _payments = (summary['payments'] as List<PaymentModel>?) ?? [];
      for (final p in _payments) {
        if (p.groupId.isNotEmpty && !groupsMap.containsKey(p.groupId)) {
          final rowGroup = await _groupRepo.getById(p.groupId);
          if (rowGroup != null) {
            groupsMap[rowGroup.id] = rowGroup;
          }
        }
      }
      _groupsById = groupsMap;
      _transactions = (summary['transactions'] as List<PaymentTransactionModel>?) ?? [];
      _totalDue = (summary['totalDue'] as double?) ?? 0.0;
      _totalPaid = (summary['totalPaid'] as double?) ?? 0.0;
      _remaining = (summary['remaining'] as double?) ?? 0.0;
      final attendedMap = summary['attendedSessionsByMonth'];
      _attendedSessionsByMonth = attendedMap is Map<String, int>
          ? Map<String, int>.from(attendedMap)
          : {};
    } catch (e) {
      _errorMessage = 'تعذر تحميل السجل المالي للطالب: $e';
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        title: Text(
          'كشف الحساب والمالية',
          style: GoogleFonts.ibmPlexSansArabic(fontSize: 17, fontWeight: FontWeight.bold),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.share_rounded),
            tooltip: 'مشاركة كشف الحساب',
            onPressed: _loading || _errorMessage != null ? null : _shareStatement,
          ),
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            tooltip: 'تحديث',
            onPressed: _loading ? null : _loadData,
          ),
        ],
      ),
      body: _buildBody(isDark),
    );
  }

  Widget _buildBody(bool isDark) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final primaryCol = colorScheme.primary;
    final onPrimaryCol = colorScheme.onPrimary;
    final cardBorder = isDark ? AppColors.darkBorder : context.customColors.cardBorder;
    final mutedCol = isDark ? AppColors.darkMuted : AppColors.lightMuted;

    if (_loading) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(color: primaryCol),
            const SizedBox(height: 12),
            Text('جاري تحميل الحسابات والمدفوعات...', style: TextStyle(color: mutedCol)),
          ],
        ),
      );
    }

    if (_errorMessage != null) {
      return AppErrorState(
        message: _errorMessage!,
        onRetry: _loadData,
      );
    }

    return Column(
      children: [
        // 1. Balance Summary Card (Calm surface + subtle cardBorder)
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: _buildBalanceSummaryCard(isDark),
        ),

        // 2. Quick Action Bar
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          child: _buildQuickActionBar(isDark),
        ),

        const SizedBox(height: 6),

        // 3. Tab Bar (Cohesive Warm Segmented Control, zero black underline)
        Container(
          margin: const EdgeInsets.symmetric(horizontal: 16),
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            color: colorScheme.onSurface.withValues(alpha: isDark ? 0.08 : 0.06),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: cardBorder),
          ),
          child: TabBar(
            controller: _tabController,
            indicatorSize: TabBarIndicatorSize.tab,
            dividerColor: Colors.transparent,
            indicator: BoxDecoration(
              color: primaryCol,
              borderRadius: BorderRadius.circular(10),
            ),
            labelColor: onPrimaryCol,
            unselectedLabelColor: mutedCol,
            labelStyle: GoogleFonts.ibmPlexSansArabic(fontWeight: FontWeight.bold, fontSize: 12.5),
            unselectedLabelStyle: GoogleFonts.ibmPlexSansArabic(fontWeight: FontWeight.w500, fontSize: 12.5),
            tabs: [
              Tab(
                height: 38,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.calendar_month_rounded, size: 16),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        'السجل الشهري (${ArabicNumbers.convert(_payments.length)})',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
              Tab(
                height: 38,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.receipt_long_rounded, size: 16),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        'سجل المعاملات (${ArabicNumbers.convert(_transactions.length)})',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),

        const SizedBox(height: 8),

        // 4. Tab Views
        Expanded(
          child: TabBarView(
            controller: _tabController,
            children: [
              _buildMonthlyTab(isDark),
              _buildTransactionsTab(isDark),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildBalanceSummaryCard(bool isDark) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final primaryCol = colorScheme.primary;
    final errorCol = colorScheme.error;
    final warningCol = isDark ? AppColors.darkOrange : AppColors.lightOrange;
    final cardBorder = isDark ? AppColors.darkBorder : context.customColors.cardBorder;
    final mutedCol = isDark ? AppColors.darkMuted : AppColors.lightMuted;
    final hasDiscount = _currentStudent.hasDiscount;

    final isExempt = _currentStudent.discountType == 'exempt';
    final hasNoDues = !isExempt && _totalDue <= 0 && _totalPaid <= 0;
    final hasAdvanceSurplus = !isExempt && _totalDue <= 0 && _totalPaid > 0;
    final isFullyPaid = !isExempt && !hasNoDues && !hasAdvanceSurplus && _remaining <= 0 && _totalPaid > 0;
    final hasRemaining = !isExempt && !hasNoDues && !hasAdvanceSurplus && !isFullyPaid;

    final Color badgeBg;
    final Color badgeFg;
    final IconData badgeIcon;
    final String badgeLabel;

    if (isExempt) {
      badgeBg = colorScheme.onSurface.withValues(alpha: isDark ? 0.10 : 0.06);
      badgeFg = mutedCol;
      badgeIcon = Icons.verified_rounded;
      badgeLabel = 'معفى';
    } else if (hasNoDues) {
      badgeBg = colorScheme.onSurface.withValues(alpha: isDark ? 0.10 : 0.06);
      badgeFg = mutedCol;
      badgeIcon = Icons.remove_circle_outline_rounded;
      badgeLabel = 'لا توجد مستحقات';
    } else if (hasAdvanceSurplus) {
      badgeBg = warningCol.withValues(alpha: isDark ? 0.16 : 0.12);
      badgeFg = warningCol;
      badgeIcon = Icons.account_balance_wallet_rounded;
      badgeLabel = 'رصيد مقدم ${ArabicNumbers.formatCurrency(_totalPaid)}';
    } else if (isFullyPaid) {
      badgeBg = primaryCol.withValues(alpha: isDark ? 0.16 : 0.10);
      badgeFg = primaryCol;
      badgeIcon = Icons.check_circle_rounded;
      badgeLabel = 'مسدد بالكامل';
    } else {
      badgeBg = warningCol.withValues(alpha: isDark ? 0.16 : 0.12);
      badgeFg = warningCol;
      badgeIcon = Icons.pending_rounded;
      badgeLabel = 'متبقي ${ArabicNumbers.formatCurrency(_remaining)}';
    }

    final Color avatarBg;
    final Color avatarFg;
    if (isExempt || hasNoDues) {
      avatarBg = colorScheme.onSurface.withValues(alpha: isDark ? 0.10 : 0.06);
      avatarFg = mutedCol;
    } else if (isFullyPaid) {
      avatarBg = primaryCol.withValues(alpha: isDark ? 0.18 : 0.10);
      avatarFg = primaryCol;
    } else {
      avatarBg = warningCol.withValues(alpha: isDark ? 0.18 : 0.12);
      avatarFg = warningCol;
    }

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: cardBorder),
      ),
      child: Column(
        children: [
          // Row 1: Student info & Settlement Pill
          Row(
            children: [
              CircleAvatar(
                radius: 20,
                backgroundColor: avatarBg,
                child: Text(
                  _currentStudent.initial,
                  style: GoogleFonts.ibmPlexSansArabic(
                    fontWeight: FontWeight.bold,
                    color: avatarFg,
                    fontSize: 16,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _currentStudent.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.ibmPlexSansArabic(
                        fontWeight: FontWeight.bold,
                        fontSize: 15.5,
                        color: colorScheme.onSurface,
                      ),
                    ),
                    Text(
                      _group?.name ?? 'بدون مجموعة',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.ibmPlexSansArabic(
                        fontSize: 12,
                        color: mutedCol,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              // Calm Status Pill (mutually exclusive)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: badgeBg,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      badgeIcon,
                      size: 14,
                      color: badgeFg,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      badgeLabel,
                      style: GoogleFonts.ibmPlexSansArabic(
                        fontSize: 11.5,
                        fontWeight: FontWeight.bold,
                        color: badgeFg,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),

          if (hasDiscount) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: warningCol.withValues(alpha: isDark ? 0.16 : 0.10),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: warningCol.withValues(alpha: 0.25)),
              ),
              child: Row(
                children: [
                  Icon(Icons.discount_rounded, size: 14, color: warningCol),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      'الخصم المعتمد: ${ArabicNumbers.convert(_currentStudent.discountDescription)}',
                      style: GoogleFonts.ibmPlexSansArabic(
                        fontSize: 11.5,
                        fontWeight: FontWeight.bold,
                        color: warningCol,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],

          const SizedBox(height: 14),

          // Row 2: 3 Calm Balance Stat Boxes
          Row(
            children: [
              // 1. Total Due
              Expanded(
                child: _buildMetricTile(
                  label: 'إجمالي المطلوب',
                  value: _totalDue,
                  bgColor: colorScheme.onSurface.withValues(alpha: isDark ? 0.06 : 0.04),
                  borderColor: cardBorder,
                  textColor: colorScheme.onSurface,
                  labelColor: mutedCol,
                ),
              ),
              const SizedBox(width: 6),

              // 2. Total Paid
              Expanded(
                child: _buildMetricTile(
                  label: 'إجمالي المسدد',
                  value: _totalPaid,
                  bgColor: primaryCol.withValues(alpha: isDark ? 0.12 : 0.06),
                  borderColor: cardBorder,
                  textColor: primaryCol,
                  labelColor: mutedCol,
                ),
              ),
              const SizedBox(width: 6),

              // 3. Remaining Balance (muted neutral when 0/exempt, soft red when > 0)
              Expanded(
                child: _buildMetricTile(
                  label: 'الرصيد المتبقي',
                  value: _remaining,
                  bgColor: !hasRemaining
                      ? colorScheme.onSurface.withValues(alpha: isDark ? 0.06 : 0.04)
                      : errorCol.withValues(alpha: isDark ? 0.12 : 0.06),
                  borderColor: !hasRemaining ? cardBorder : errorCol.withValues(alpha: 0.22),
                  textColor: !hasRemaining ? mutedCol : errorCol,
                  labelColor: !hasRemaining ? mutedCol : errorCol,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildMetricTile({
    required String label,
    required double value,
    required Color bgColor,
    required Color borderColor,
    required Color textColor,
    required Color labelColor,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 6),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: borderColor),
      ),
      child: Column(
        children: [
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: GoogleFonts.ibmPlexSansArabic(fontSize: 11, fontWeight: FontWeight.bold, color: labelColor),
          ),
          const SizedBox(height: 3),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              ArabicNumbers.formatCurrency(value),
              style: GoogleFonts.ibmPlexSansArabic(fontSize: 13.5, fontWeight: FontWeight.bold, color: textColor),
              maxLines: 1,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildQuickActionBar(bool isDark) {
    final colorScheme = Theme.of(context).colorScheme;
    final primaryCol = colorScheme.primary;
    final onPrimaryCol = colorScheme.onPrimary;

    return Row(
      children: [
        // Add Payment button
        Expanded(
          flex: 3,
          child: ElevatedButton.icon(
            onPressed: _isSubmitting ? null : () => _showAddPaymentDialog(),
            icon: _isSubmitting
                ? SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: onPrimaryCol))
                : const Icon(Icons.add_card_rounded, size: 18),
            label: Text(
              'تسجيل دفعة',
              style: GoogleFonts.ibmPlexSansArabic(fontWeight: FontWeight.bold, fontSize: 13),
            ),
            style: ElevatedButton.styleFrom(
              backgroundColor: primaryCol,
              foregroundColor: onPrimaryCol,
              elevation: 0,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              padding: const EdgeInsets.symmetric(vertical: 10),
            ),
          ),
        ),
        if (_remaining > 0) ...[
          const SizedBox(width: 8),
          Expanded(
            flex: 2,
            child: OutlinedButton.icon(
              onPressed: _isSubmitting ? null : _confirmSettleFull,
              icon: const Icon(Icons.done_all_rounded, size: 16),
              label: Text(
                'سداد المتبقي',
                style: GoogleFonts.ibmPlexSansArabic(fontWeight: FontWeight.bold, fontSize: 12),
              ),
              style: OutlinedButton.styleFrom(
                foregroundColor: primaryCol,
                side: BorderSide(color: primaryCol.withValues(alpha: 0.45)),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                padding: const EdgeInsets.symmetric(vertical: 10),
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildMonthlyTab(bool isDark) {
    final mutedCol = isDark ? AppColors.darkMuted : AppColors.lightMuted;
    if (_payments.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.calendar_month_outlined, size: 48, color: mutedCol),
              const SizedBox(height: 10),
              Text(
                'لا توجد سجلات شهرية مسجلة بعد',
                style: GoogleFonts.ibmPlexSansArabic(fontSize: 15, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 6),
              Text(
                'اضغط على "تسجيل دفعة" لبدء رصد أول شهر للطالب',
                style: GoogleFonts.ibmPlexSansArabic(color: mutedCol, fontSize: 12.5),
              ),
            ],
          ),
        ),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
      itemCount: _payments.length,
      separatorBuilder: (_, _) => const SizedBox(height: 8),
      itemBuilder: (context, idx) {
        final payment = _payments[idx];
        return _buildMonthlyCard(payment, isDark);
      },
    );
  }

  ({double effectiveDue, bool isPerSession}) _resolveEffectiveDueForPayment(
    PaymentModel payment,
  ) {
    final rowGroup = _groupsById[payment.groupId] ?? _group;
    final isPerSession = (rowGroup?.isPerSession ?? false) ||
        _currentStudent.paymentMode == 'per_session';

    if (_currentStudent.isExempt) {
      return (effectiveDue: 0.0, isPerSession: isPerSession);
    }

    if (isPerSession) {
      final currentGroupId = _group?.id ?? _currentStudent.groupId;
      final attendedCount = payment.groupId == currentGroupId
          ? (_attendedSessionsByMonth['${payment.year}-${payment.month}'] ?? 0)
          : 0;
      if (attendedCount > 0 && rowGroup != null) {
        final sessionRate = rowGroup.effectiveSessionRate;
        return (
          effectiveDue: _currentStudent.calculateDueAmount(attendedCount * sessionRate),
          isPerSession: true,
        );
      }
      return (
        effectiveDue: payment.totalDue > 0 ? payment.totalDue : 0.0,
        isPerSession: true,
      );
    }

    if (payment.totalDue > 0) {
      return (effectiveDue: payment.totalDue, isPerSession: false);
    }
    if (rowGroup != null) {
      return (
        effectiveDue: _currentStudent.calculateDueAmount(rowGroup.monthlyPrice),
        isPerSession: false,
      );
    }
    return (effectiveDue: 0.0, isPerSession: false);
  }

  Widget _buildMonthlyCard(PaymentModel payment, bool isDark) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final primaryCol = colorScheme.primary;
    final errorCol = colorScheme.error;
    final warningCol = isDark ? AppColors.darkOrange : AppColors.lightOrange;
    final cardBorder = isDark ? AppColors.darkBorder : context.customColors.cardBorder;
    final mutedCol = isDark ? AppColors.darkMuted : AppColors.lightMuted;

    final monthName = AppDateUtils.arabicMonth(payment.month);
    final resolved = _resolveEffectiveDueForPayment(payment);
    final effectiveDue = FinanceCalculator.round(resolved.effectiveDue);
    final paidAmount = FinanceCalculator.round(payment.amount);

    final Color statusBg;
    final Color statusBorder;
    final Color statusText;
    final String statusLabel;

    if (effectiveDue <= 0 && paidAmount <= 0) {
      statusBg = colorScheme.onSurface.withValues(alpha: isDark ? 0.08 : 0.05);
      statusBorder = cardBorder;
      statusText = mutedCol;
      if (_currentStudent.isExempt) {
        statusLabel = 'معفى';
      } else if (resolved.isPerSession) {
        statusLabel = 'لا توجد حصص';
      } else {
        statusLabel = 'لا توجد مستحقات';
      }
    } else if (effectiveDue <= 0 && paidAmount > 0) {
      statusBg = warningCol.withValues(alpha: isDark ? 0.16 : 0.12);
      statusBorder = warningCol.withValues(alpha: 0.28);
      statusText = warningCol;
      statusLabel = resolved.isPerSession ? 'مدفوع بدون حصص' : 'رصيد مقدم';
    } else if (paidAmount >= effectiveDue) {
      statusBg = primaryCol.withValues(alpha: isDark ? 0.16 : 0.10);
      statusBorder = primaryCol.withValues(alpha: 0.25);
      statusText = primaryCol;
      statusLabel = 'مدفوع بالكامل';
    } else if (paidAmount > 0) {
      statusBg = warningCol.withValues(alpha: isDark ? 0.16 : 0.12);
      statusBorder = warningCol.withValues(alpha: 0.28);
      statusText = warningCol;
      statusLabel = 'دفع جزئي';
    } else {
      statusBg = errorCol.withValues(alpha: isDark ? 0.16 : 0.10);
      statusBorder = errorCol.withValues(alpha: 0.25);
      statusText = errorCol;
      statusLabel = 'غير مدفوع';
    }

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: cardBorder),
      ),
      child: Row(
        children: [
          CircleAvatar(
            backgroundColor: colorScheme.onSurface.withValues(alpha: isDark ? 0.08 : 0.05),
            child: Icon(
              Icons.date_range_rounded,
              color: primaryCol,
              size: 20,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        '$monthName ${ArabicNumbers.convert(payment.year)}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.ibmPlexSansArabic(
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                          color: colorScheme.onSurface,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: statusBg,
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(color: statusBorder),
                      ),
                      child: Text(
                        statusLabel,
                        style: GoogleFonts.ibmPlexSansArabic(fontSize: 10, fontWeight: FontWeight.bold, color: statusText),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 3),
                Text(
                  effectiveDue <= 0 && paidAmount > 0
                      ? 'المدفوع: ${ArabicNumbers.formatCurrency(paidAmount)} (بدون حصص مستحقة)'
                      : 'المدفوع: ${ArabicNumbers.formatCurrency(paidAmount)} / ${ArabicNumbers.formatCurrency(effectiveDue)}',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.ibmPlexSansArabic(fontSize: 11.5, color: mutedCol),
                ),
              ],
            ),
          ),
          IconButton(
            icon: Icon(
              Icons.edit_note_rounded,
              color: primaryCol,
            ),
            tooltip: 'تعديل إجمالي سداد الشهر',
            onPressed: _isSubmitting
                ? null
                : () => _showAddPaymentDialog(
                      targetMonth: payment.month,
                      targetYear: payment.year,
                      targetGroupId: payment.groupId,
                      isEditMode: true,
                    ),
          ),
        ],
      ),
    );
  }

  Widget _buildTransactionsTab(bool isDark) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final primaryCol = colorScheme.primary;
    final errorCol = colorScheme.error;
    final cardBorder = isDark ? AppColors.darkBorder : context.customColors.cardBorder;
    final mutedCol = isDark ? AppColors.darkMuted : AppColors.lightMuted;

    if (_transactions.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.receipt_long_outlined, size: 48, color: mutedCol),
              const SizedBox(height: 10),
              Text(
                'لا توجد حركات دفع مسجلة حتى الآن',
                style: GoogleFonts.ibmPlexSansArabic(
                  fontSize: 15,
                  fontWeight: FontWeight.bold,
                  color: colorScheme.onSurface,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'أي مبالغ يتم استلامها ستظهر هنا بالتاريخ والوقت وطريقة الدفع',
                style: GoogleFonts.ibmPlexSansArabic(color: mutedCol, fontSize: 12.5),
              ),
            ],
          ),
        ),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
      itemCount: _transactions.length,
      separatorBuilder: (_, _) => const SizedBox(height: 8),
      itemBuilder: (context, idx) {
        final t = _transactions[idx];
        final formattedDateTime =
            '${ArabicNumbers.convert(t.date.day)} ${AppDateUtils.arabicMonthName(t.date.month)} ${ArabicNumbers.convert(t.date.year)} · ${ArabicNumbers.formatTime(t.date)}';

        final isRefund = t.amount < 0 || t.note.contains('إلغاء');

        return Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: theme.cardColor,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: cardBorder),
          ),
          child: Row(
            children: [
              CircleAvatar(
                backgroundColor: isRefund
                    ? errorCol.withValues(alpha: isDark ? 0.18 : 0.10)
                    : colorScheme.onSurface.withValues(alpha: isDark ? 0.08 : 0.05),
                child: Icon(
                  isRefund ? Icons.undo_rounded : Icons.check_circle_outline_rounded,
                  color: isRefund ? errorCol : primaryCol,
                  size: 20,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          isRefund
                              ? '-${ArabicNumbers.formatCurrency(t.amount.abs())}'
                              : ArabicNumbers.formatCurrency(t.amount),
                          style: GoogleFonts.ibmPlexSansArabic(
                            fontWeight: FontWeight.bold,
                            fontSize: 14,
                            color: isRefund ? errorCol : primaryCol,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
                          decoration: BoxDecoration(
                            color: colorScheme.onSurface.withValues(alpha: isDark ? 0.08 : 0.04),
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(color: cardBorder),
                          ),
                          child: Text(
                            t.paymentMethodLabel,
                            style: GoogleFonts.ibmPlexSansArabic(
                              fontSize: 10,
                              fontWeight: FontWeight.w600,
                              color: colorScheme.onSurface,
                            ),
                          ),
                        ),
                        if (isRefund) ...[
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
                            decoration: BoxDecoration(
                              color: errorCol.withValues(alpha: isDark ? 0.18 : 0.10),
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(color: errorCol.withValues(alpha: 0.30)),
                            ),
                            child: Text(
                              'إلغاء سداد',
                              style: GoogleFonts.ibmPlexSansArabic(
                                fontSize: 9.5,
                                fontWeight: FontWeight.bold,
                                color: errorCol,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      formattedDateTime,
                      style: GoogleFonts.ibmPlexSansArabic(fontSize: 11, color: mutedCol),
                    ),
                    if (t.note.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        'ملاحظة: ${ArabicNumbers.convert(t.note)}',
                        style: GoogleFonts.ibmPlexSansArabic(fontSize: 11, color: mutedCol),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  ({
    double existingPaid,
    double monthDue,
    double monthRemaining,
    int attendedCount,
    bool isPerSession,
  }) _resolveMonthSnapshot(int month, int year, {String? targetGroupId}) {
    final effectiveGroupId = targetGroupId ?? _group?.id ?? _currentStudent.groupId;
    final rowGroup = _groupsById[effectiveGroupId] ?? _group;
    PaymentModel? existingPayment;
    for (final p in _payments) {
      if (p.month == month &&
          p.year == year &&
          (effectiveGroupId.isEmpty || p.groupId == effectiveGroupId)) {
        existingPayment = p;
        break;
      }
    }

    final existingPaid = existingPayment?.amount ?? 0.0;
    final isPerSession =
        (rowGroup?.isPerSession ?? false) || _currentStudent.paymentMode == 'per_session';
    final currentGroupId = _group?.id ?? _currentStudent.groupId;
    final attendedCount = effectiveGroupId == currentGroupId
        ? (_attendedSessionsByMonth['$year-$month'] ?? 0)
        : 0;

    final double monthDue;
    if (existingPayment != null) {
      monthDue = _resolveEffectiveDueForPayment(existingPayment).effectiveDue;
    } else if (_currentStudent.isExempt) {
      monthDue = 0.0;
    } else if (isPerSession) {
      final sessionRate = rowGroup?.effectiveSessionRate ?? 0.0;
      monthDue = attendedCount > 0
          ? _currentStudent.calculateDueAmount(attendedCount * sessionRate)
          : 0.0;
    } else if (rowGroup != null) {
      monthDue = _currentStudent.calculateDueAmount(rowGroup.monthlyPrice);
    } else {
      monthDue = 0.0;
    }

    final monthRemaining = FinanceCalculator.calculateRemaining(monthDue, existingPaid);
    return (
      existingPaid: existingPaid,
      monthDue: monthDue,
      monthRemaining: monthRemaining,
      attendedCount: attendedCount,
      isPerSession: isPerSession,
    );
  }

  String _formatEditableAmount(double value) {
    if (value <= 0) return '0';
    return value == value.roundToDouble()
        ? value.toInt().toString()
        : value.toString();
  }

  void _confirmSettleFull() {
    if (_remaining <= 0) return;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final primaryCol = colorScheme.primary;
    final onPrimaryCol = colorScheme.onPrimary;
    final cardBorder = isDark ? AppColors.darkBorder : context.customColors.cardBorder;
    final mutedCol = isDark ? AppColors.darkMuted : AppColors.lightMuted;

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: theme.cardColor,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: cardBorder),
        ),
        title: Text(
          'تسوية كامل الرصيد',
          style: GoogleFonts.ibmPlexSansArabic(
            fontWeight: FontWeight.bold,
            color: colorScheme.onSurface,
          ),
        ),
        content: Text(
          'هل تريد تسجيل سداد كامل الرصيد المتبقي بقيمة ${ArabicNumbers.formatCurrency(_remaining)} للطالب "${_currentStudent.name}" (بترتيب الأشهر الأقدم أولاً)؟',
          style: GoogleFonts.ibmPlexSansArabic(
            color: colorScheme.onSurface,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(
              'إلغاء',
              style: GoogleFonts.ibmPlexSansArabic(color: mutedCol),
            ),
          ),
          ElevatedButton(
            onPressed: () async {
              Navigator.pop(ctx);
              await _executeSettleFull();
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: primaryCol,
              foregroundColor: onPrimaryCol,
              elevation: 0,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
            child: Text('تأكيد السداد', style: GoogleFonts.ibmPlexSansArabic(fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }

  Future<void> _executeSettleFull() async {
    if (_isSubmitting || _remaining <= 0) return;
    setState(() => _isSubmitting = true);

    try {
      final financeProvider = context.read<FinanceProvider>();
      final results = await financeProvider.settleStudentArrearsFIFO(
        studentId: _currentStudent.id,
        amount: _remaining,
        groupId: _group?.id ?? _currentStudent.groupId,
        paymentDate: DateTime.now(),
        paymentMethod: 'cash',
        note: 'تسوية كامل الرصيد المتبقي',
      );

      if (mounted) {
        final totalSettled = FinanceCalculator.round(
          results.fold(0.0, (sum, r) => sum + r.movementAmount),
        );
        if (totalSettled > 0) {
          AppToast.showSuccess(
            context,
            'تمت تسوية المتبقي بقيمة ${ArabicNumbers.formatCurrency(totalSettled)} لـ ${_currentStudent.name}',
            belowAppBar: true,
          );
        } else {
          AppToast.showInfo(
            context,
            'الحساب مسدد بالفعل — لم تُسجَّل حركات جديدة',
            belowAppBar: true,
          );
        }
        await _loadData();
      }
    } catch (e) {
      if (mounted) {
        AppToast.showError(
          context,
          'تعذر تسوية الرصيد: $e',
          belowAppBar: true,
        );
      }
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  void _showAddPaymentDialog({
    int? targetMonth,
    int? targetYear,
    String? targetGroupId,
    bool isEditMode = false,
  }) {
    final now = DateTime.now();
    int selectedMonth = targetMonth ?? now.month;
    int selectedYear = targetYear ?? now.year;
    DateTime selectedDate = now;
    String paymentMethod = 'cash';

    final initialSnapshot = _resolveMonthSnapshot(
      selectedMonth,
      selectedYear,
      targetGroupId: targetGroupId,
    );

    String suggestedAddAmount(double remainingVal) =>
        remainingVal > 0 ? _formatEditableAmount(remainingVal) : '';

    String lastAutoText = isEditMode
        ? _formatEditableAmount(initialSnapshot.existingPaid)
        : suggestedAddAmount(initialSnapshot.monthRemaining);

    final amountCtrl = TextEditingController(text: lastAutoText);
    final noteCtrl = TextEditingController();

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          final theme = Theme.of(ctx);
          final colorScheme = theme.colorScheme;
          final isDark = theme.brightness == Brightness.dark;
          final primaryCol = colorScheme.primary;
          final onPrimaryCol = colorScheme.onPrimary;
          final cardBorder = isDark ? AppColors.darkBorder : ctx.customColors.cardBorder;
          final mutedCol = isDark ? AppColors.darkMuted : AppColors.lightMuted;
          final warmNeutralBg = colorScheme.onSurface.withValues(alpha: isDark ? 0.08 : 0.04);

          final snapshot = _resolveMonthSnapshot(
            selectedMonth,
            selectedYear,
            targetGroupId: targetGroupId,
          );

          final monthLabel = '${AppDateUtils.arabicMonth(selectedMonth)} ${ArabicNumbers.convert(selectedYear)}';
          final dateStr =
              '${ArabicNumbers.convert(selectedDate.day)} ${AppDateUtils.arabicMonthName(selectedDate.month)} ${ArabicNumbers.convert(selectedDate.year)}';

          void updateMonth(int delta) {
            setDialogState(() {
              selectedMonth += delta;
              if (selectedMonth < 1) {
                selectedMonth = 12;
                selectedYear--;
              } else if (selectedMonth > 12) {
                selectedMonth = 1;
                selectedYear++;
              }
              if (!isEditMode && amountCtrl.text == lastAutoText) {
                final nextSnap = _resolveMonthSnapshot(
                  selectedMonth,
                  selectedYear,
                  targetGroupId: targetGroupId,
                );
                lastAutoText = suggestedAddAmount(nextSnap.monthRemaining);
                amountCtrl.text = lastAutoText;
              }
            });
          }

          return AlertDialog(
            backgroundColor: theme.cardColor,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
              side: BorderSide(color: cardBorder),
            ),
            actionsPadding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
            title: isEditMode
                ? Text(
                    'تعديل إجمالي سداد الشهر',
                    style: GoogleFonts.ibmPlexSansArabic(
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                      color: colorScheme.onSurface,
                    ),
                    textAlign: TextAlign.center,
                  )
                : Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'تسجيل دفعة للطالب',
                        style: GoogleFonts.ibmPlexSansArabic(
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                          color: colorScheme.onSurface,
                        ),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 4),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                        decoration: BoxDecoration(
                          color: primaryCol.withValues(alpha: isDark ? 0.16 : 0.10),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          'تسجيل دفعة جديدة',
                          style: GoogleFonts.ibmPlexSansArabic(
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            color: primaryCol,
                          ),
                        ),
                      ),
                    ],
                  ),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    _currentStudent.name,
                    style: GoogleFonts.ibmPlexSansArabic(
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                      color: colorScheme.onSurface,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 12),

                  // Month selector (warm neutral surface + outward RTL chevrons in Add mode)
                  Container(
                    padding: EdgeInsets.symmetric(
                      horizontal: isEditMode ? 12 : 4,
                      vertical: isEditMode ? 10 : 2,
                    ),
                    decoration: BoxDecoration(
                      color: warmNeutralBg,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: cardBorder),
                    ),
                    child: isEditMode
                        ? Text(
                            'عن شهر: $monthLabel',
                            textAlign: TextAlign.center,
                            style: GoogleFonts.ibmPlexSansArabic(
                              fontSize: 13,
                              fontWeight: FontWeight.bold,
                              color: colorScheme.onSurface,
                            ),
                          )
                        : Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              IconButton(
                                icon: Icon(
                                  Icons.chevron_right_rounded,
                                  textDirection: TextDirection.ltr,
                                  size: 20,
                                  color: primaryCol,
                                ),
                                tooltip: 'الشهر السابق',
                                onPressed: () => updateMonth(-1),
                              ),
                              Flexible(
                                child: Text(
                                  'عن شهر: $monthLabel',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: GoogleFonts.ibmPlexSansArabic(
                                    fontSize: 13,
                                    fontWeight: FontWeight.bold,
                                    color: colorScheme.onSurface,
                                  ),
                                ),
                              ),
                              IconButton(
                                icon: Icon(
                                  Icons.chevron_left_rounded,
                                  textDirection: TextDirection.ltr,
                                  size: 20,
                                  color: primaryCol,
                                ),
                                tooltip: 'الشهر التالي',
                                onPressed: () => updateMonth(1),
                              ),
                            ],
                          ),
                  ),

                  const SizedBox(height: 10),

                  // Current month paid & remaining summary
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                    decoration: BoxDecoration(
                      color: primaryCol.withValues(alpha: isDark ? 0.12 : 0.06),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: primaryCol.withValues(alpha: 0.20)),
                    ),
                    child: Column(
                      children: [
                        Text(
                          'المدفوع حالياً: ${ArabicNumbers.formatCurrency(snapshot.existingPaid)} · المتبقي: ${ArabicNumbers.formatCurrency(snapshot.monthRemaining)}',
                          textAlign: TextAlign.center,
                          style: GoogleFonts.ibmPlexSansArabic(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            color: colorScheme.onSurface,
                          ),
                        ),
                        if (snapshot.isPerSession || snapshot.monthDue > 0) ...[
                          const SizedBox(height: 2),
                          Text(
                            snapshot.isPerSession
                                ? 'الحصص الحاضرة: ${ArabicNumbers.convert(snapshot.attendedCount)} · المطلوب: ${ArabicNumbers.formatCurrency(snapshot.monthDue)}'
                                : 'المطلوب للشهر: ${ArabicNumbers.formatCurrency(snapshot.monthDue)}',
                            textAlign: TextAlign.center,
                            style: GoogleFonts.ibmPlexSansArabic(
                              fontSize: 11,
                              color: mutedCol,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),

                  const SizedBox(height: 12),

                  // Amount input (Icons.payments_outlined + Western & Eastern Arabic digits + autofocus)
                  TextField(
                    controller: amountCtrl,
                    autofocus: true,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    inputFormatters: [
                      FilteringTextInputFormatter.allow(RegExp(r'[0-9٠-٩.,٫٬،]')),
                    ],
                    textAlign: TextAlign.center,
                    style: GoogleFonts.ibmPlexSansArabic(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: colorScheme.onSurface,
                    ),
                    decoration: InputDecoration(
                      labelText: isEditMode
                          ? 'إجمالي المدفوع لهذا الشهر'
                          : 'مبلغ الدفعة الجديدة (ج.م)',
                      labelStyle: GoogleFonts.ibmPlexSansArabic(color: mutedCol),
                      suffixText: isEditMode ? 'ج.م' : null,
                      hintText: isEditMode ? 'مثال: ٢٠٠' : 'مثال: ١٥٠',
                      helperText: isEditMode
                          ? 'سيتم ضبط إجمالي سداد هذا الشهر على المبلغ المدخل'
                          : (snapshot.existingPaid > 0
                              ? 'سيُضاف هذا المبلغ إلى المدفوع حالياً للشهر'
                              : null),
                      helperStyle: GoogleFonts.ibmPlexSansArabic(fontSize: 11, color: mutedCol),
                      filled: true,
                      fillColor: warmNeutralBg,
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide(color: cardBorder),
                      ),
                      prefixIcon: const Icon(Icons.payments_outlined),
                    ),
                  ),

                  const SizedBox(height: 12),

                  // Payment method selector
                  PaymentMethodSelector(
                    selectedMethod: paymentMethod,
                    onSelected: (method) {
                      setDialogState(() => paymentMethod = method);
                    },
                  ),

                  const SizedBox(height: 12),

                  // Payment Date Picker (Arabic Eastern numerals + locale: ar)
                  InkWell(
                    onTap: () async {
                      final picked = await showDatePicker(
                        context: ctx,
                        initialDate: selectedDate,
                        firstDate: DateTime(2020),
                        lastDate: DateTime.now().add(const Duration(days: 30)),
                        locale: const Locale('ar'),
                        helpText: 'اختر تاريخ الدفع',
                        cancelText: 'إلغاء',
                        confirmText: 'تأكيد',
                      );
                      if (picked != null && ctx.mounted) {
                        setDialogState(() => selectedDate = picked);
                      }
                    },
                    borderRadius: BorderRadius.circular(12),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                      decoration: BoxDecoration(
                        color: warmNeutralBg,
                        border: Border.all(color: cardBorder),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        children: [
                          Icon(Icons.event_rounded, size: 20, color: primaryCol),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'تاريخ الدفع: $dateStr',
                              style: GoogleFonts.ibmPlexSansArabic(
                                fontSize: 13,
                                color: colorScheme.onSurface,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  const SizedBox(height: 12),

                  // Note input
                  TextField(
                    controller: noteCtrl,
                    style: GoogleFonts.ibmPlexSansArabic(
                      fontSize: 13,
                      color: colorScheme.onSurface,
                    ),
                    decoration: InputDecoration(
                      labelText: 'ملاحظات (اختياري)',
                      labelStyle: GoogleFonts.ibmPlexSansArabic(color: mutedCol),
                      hintText: 'رقم المعاملة أو إشعار التحويل...',
                      filled: true,
                      fillColor: warmNeutralBg,
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide(color: cardBorder),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              Row(
                children: [
                  Expanded(
                    flex: 3,
                    child: ElevatedButton(
                      onPressed: _isSubmitting
                          ? null
                          : () async {
                              final val = FinanceCalculator.parseAmount(amountCtrl.text);
                              if (isEditMode) {
                                if (val == null || val < 0) {
                                  AppToast.showWarning(
                                    ctx,
                                    'يرجى إدخال مبلغ صحيح',
                                    belowAppBar: true,
                                  );
                                  return;
                                }
                              } else {
                                if (val == null || val <= 0) {
                                  AppToast.showWarning(
                                    ctx,
                                    'يرجى إدخال مبلغ صحيح أكبر من الصفر',
                                    belowAppBar: true,
                                  );
                                  return;
                                }
                              }
                              Navigator.pop(ctx);
                              await _executePayment(
                                amount: val,
                                month: selectedMonth,
                                year: selectedYear,
                                targetGroupId: targetGroupId,
                                isEditMode: isEditMode,
                                paymentDate: selectedDate,
                                paymentMethod: paymentMethod,
                                note: noteCtrl.text.trim(),
                              );
                            },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: primaryCol,
                        foregroundColor: onPrimaryCol,
                        elevation: 0,
                        padding: const EdgeInsets.symmetric(vertical: 11),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      child: Text(
                        isEditMode ? 'حفظ تعديل الشهر' : 'حفظ وتأكيد الدفعة',
                        style: GoogleFonts.ibmPlexSansArabic(fontWeight: FontWeight.bold, fontSize: 12.5),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    flex: 2,
                    child: OutlinedButton(
                      onPressed: () => Navigator.pop(ctx),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: mutedCol,
                        side: BorderSide(color: cardBorder),
                        padding: const EdgeInsets.symmetric(vertical: 11),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      child: Text(
                        'إلغاء',
                        style: GoogleFonts.ibmPlexSansArabic(fontWeight: FontWeight.w600, fontSize: 12.5),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _executePayment({
    required double amount,
    required int month,
    required int year,
    String? targetGroupId,
    bool isEditMode = false,
    DateTime? paymentDate,
    String paymentMethod = 'cash',
    String? note,
  }) async {
    if (_isSubmitting) return; // Prevent duplicate tap
    final financeProvider = context.read<FinanceProvider>();
    setState(() => _isSubmitting = true);

    try {
      final effectiveGroupId = targetGroupId ?? _group?.id ?? _currentStudent.groupId;
      final targetGroup = (_group != null && _group!.id == effectiveGroupId)
          ? _group
          : (effectiveGroupId.isNotEmpty
              ? await _groupRepo.getById(effectiveGroupId)
              : null);

      final existingPayment = effectiveGroupId.isNotEmpty
          ? await _paymentRepo.getByStudentGroupMonth(
              _currentStudent.id,
              effectiveGroupId,
              month,
              year,
            )
          : await _paymentRepo.getForStudent(_currentStudent.id, month, year);

      final existingPaid = existingPayment?.amount ?? 0.0;
      final newTotal = isEditMode
          ? FinanceCalculator.round(amount)
          : FinanceCalculator.safeAdd(existingPaid, amount);

      final isPerSession = (targetGroup?.isPerSession ?? false) ||
          _currentStudent.paymentMode == 'per_session';

      final double due;
      if (_currentStudent.isExempt) {
        due = 0.0;
      } else if (isPerSession) {
        final sessionRate = targetGroup?.effectiveSessionRate ?? 0.0;
        final monthAttendance = await _attendanceRepo.getByStudentAndMonth(
          _currentStudent.id,
          month,
          year,
        );
        final attendedCount = monthAttendance
            .where((a) =>
                (effectiveGroupId.isEmpty || a.groupId == effectiveGroupId) &&
                a.status != AttendanceStatus.absent &&
                a.status != AttendanceStatus.excused &&
                a.status != AttendanceStatus.cancelled)
            .length;

        if (attendedCount > 0) {
          due = _currentStudent.calculateDueAmount(attendedCount * sessionRate);
        } else if (existingPayment != null && existingPayment.totalDue > 0) {
          due = existingPayment.totalDue;
        } else if (newTotal <= 0) {
          due = 0.0;
        } else {
          final singleSessionDue = _currentStudent.calculateDueAmount(sessionRate);
          due = singleSessionDue > 0
              ? (newTotal > singleSessionDue ? newTotal : singleSessionDue)
              : newTotal;
        }
      } else {
        final monthlyBase = targetGroup?.monthlyPrice ?? 0.0;
        final calculatedDue = _currentStudent.calculateDueAmount(monthlyBase);
        due = (calculatedDue <= 0 &&
                existingPayment != null &&
                existingPayment.totalDue > 0)
            ? existingPayment.totalDue
            : calculatedDue;
      }

      final paymentType = newTotal <= 0
          ? PaymentType.unpaid
          : (newTotal >= due ? PaymentType.full : PaymentType.partial);

      final result = await financeProvider.setPaymentExact(
        studentId: _currentStudent.id,
        groupId: effectiveGroupId,
        type: paymentType,
        totalDue: due,
        exactAmountPaid: newTotal,
        overrideMonth: month,
        overrideYear: year,
        paymentDate: paymentDate,
        paymentMethod: paymentMethod,
        note: note,
      );

      if (mounted) {
        switch (result) {
          case PaymentSaveResult.recorded:
            AppToast.showSuccess(
              context,
              isEditMode
                  ? 'تم تحديث إجمالي سداد الشهر إلى ${ArabicNumbers.formatCurrency(newTotal)} لـ ${_currentStudent.name}'
                  : 'تم تسجيل دفعة بقيمة ${ArabicNumbers.formatCurrency(amount)} لـ ${_currentStudent.name}',
              belowAppBar: true,
            );
          case PaymentSaveResult.unchanged:
            AppToast.showInfo(
              context,
              'المبلغ مطابق للمحصل بالفعل — لم تُسجَّل حركة جديدة',
              belowAppBar: true,
            );
          case PaymentSaveResult.blocked:
            AppToast.showWarning(
              context,
              'توجد عملية جارية لنفس الطالب — يرجى الانتظار',
              belowAppBar: true,
            );
        }
        await _loadData();
      }
    } catch (e) {
      if (mounted) {
        AppToast.showError(
          context,
          'تعذر حفظ الدفعة: $e',
          belowAppBar: true,
        );
      }
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  void _shareStatement() {
    final String statusText;
    if (_currentStudent.discountType == 'exempt') {
      statusText = 'معفى';
    } else if (_totalDue <= 0 && _totalPaid <= 0) {
      statusText = 'لا توجد مستحقات';
    } else if (_remaining <= 0 && _totalPaid > 0) {
      statusText = 'مسدد بالكامل';
    } else {
      statusText = 'متبقي ${ArabicNumbers.formatCurrency(_remaining)}';
    }

    final buffer = StringBuffer();
    buffer.writeln('كشف الحساب والمدفوعات');
    buffer.writeln('الطالب: ${_currentStudent.name}');
    if (_group != null) buffer.writeln('المجموعة: ${_group!.name}');
    if (_currentStudent.hasDiscount) {
      buffer.writeln('الخصم المعتمد: ${ArabicNumbers.convert(_currentStudent.discountDescription)}');
    }
    buffer.writeln('--------------------------------');
    buffer.writeln('إجمالي المطلوب: ${ArabicNumbers.formatCurrency(_totalDue)}');
    buffer.writeln('إجمالي المسدد: ${ArabicNumbers.formatCurrency(_totalPaid)}');
    buffer.writeln('الرصيد المتبقي: ${ArabicNumbers.formatCurrency(_remaining)}');
    buffer.writeln('حالة الحساب: $statusText');
    buffer.writeln('--------------------------------');
    if (_transactions.isNotEmpty) {
      buffer.writeln('آخر العمليات المسجلة:');
      for (final t in _transactions.take(3)) {
        final d = '${ArabicNumbers.convert(t.date.day)} ${AppDateUtils.arabicMonthName(t.date.month)} ${ArabicNumbers.convert(t.date.year)}';
        buffer.writeln('• $d: ${ArabicNumbers.formatCurrency(t.amount)} (${t.paymentMethodLabel})');
      }
    }
    SharePlus.instance.share(ShareParams(text: buffer.toString()));
  }
}
