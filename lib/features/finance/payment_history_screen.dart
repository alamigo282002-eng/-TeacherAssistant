import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/arabic_numbers.dart';
import '../../core/utils/date_helper.dart';
import '../../core/widgets/shared_widgets.dart';
import '../../data/models/group_model.dart';
import '../../data/repositories/group_repository.dart';
import '../../data/repositories/payment_repository.dart';
import '../../data/repositories/student_repository.dart';
import 'student_financial_details_screen.dart';
import 'widgets/payment_method_selector.dart';

class PaymentHistoryScreen extends StatefulWidget {
  final String? initialStudentId;
  final String? initialGroupId;

  const PaymentHistoryScreen({
    super.key,
    this.initialStudentId,
    this.initialGroupId,
  });

  @override
  State<PaymentHistoryScreen> createState() => _PaymentHistoryScreenState();
}

class _PaymentHistoryScreenState extends State<PaymentHistoryScreen> {
  final PaymentRepository _paymentRepo = PaymentRepository();
  final GroupRepository _groupRepo = GroupRepository();
  final StudentRepository _studentRepo = StudentRepository();
  final ScrollController _scrollController = ScrollController();
  final TextEditingController _searchController = TextEditingController();

  static const int _pageSize = 40;
  int _offset = 0;
  bool _hasMore = true;
  bool _loading = true;
  bool _loadingMore = false;
  String? _errorMessage;

  List<Map<String, dynamic>> _transactions = [];
  int _totalCount = 0;
  double _totalAmount = 0.0;

  List<GroupModel> _groups = [];
  String? _selectedGroupId;
  String _dateFilter = 'all'; // 'today', 'week', 'month', 'all', 'custom'
  DateTimeRange? _customDateRange;
  String _methodFilter = 'all'; // 'all', 'cash', 'vodafone_cash', 'instapay', 'bank_transfer', 'other'
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    _selectedGroupId = widget.initialGroupId;
    _scrollController.addListener(_onScroll);
    _loadInitialData();
  }

  @override
  void dispose() {
    _scrollController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (_scrollController.position.pixels >= _scrollController.position.maxScrollExtent - 200) {
      if (!_loadingMore && _hasMore && !_loading) {
        _loadMoreTransactions();
      }
    }
  }

  Future<void> _loadInitialData() async {
    setState(() {
      _loading = true;
      _errorMessage = null;
      _offset = 0;
    });

    try {
      final groups = await _groupRepo.getActive();
      _groups = groups;

      final (startDate, endDate) = _calculateDateRange();

      final stats = await _paymentRepo.getTransactionStats(
        searchQuery: _searchQuery,
        studentId: widget.initialStudentId,
        groupId: _selectedGroupId,
        paymentMethod: _methodFilter,
        startDate: startDate,
        endDate: endDate,
      );

      final rows = await _paymentRepo.getTransactionsWithDetails(
        searchQuery: _searchQuery,
        studentId: widget.initialStudentId,
        groupId: _selectedGroupId,
        paymentMethod: _methodFilter,
        startDate: startDate,
        endDate: endDate,
        limit: _pageSize,
        offset: 0,
      );

      setState(() {
        _totalCount = stats.count;
        _totalAmount = stats.totalAmount;
        _transactions = List.from(rows);
        _hasMore = rows.length >= _pageSize;
        _offset = rows.length;
      });
    } catch (e) {
      setState(() => _errorMessage = 'تعذر تحميل سجل المعاملات المالية: $e');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _loadMoreTransactions() async {
    setState(() => _loadingMore = true);
    try {
      final (startDate, endDate) = _calculateDateRange();

      final rows = await _paymentRepo.getTransactionsWithDetails(
        searchQuery: _searchQuery,
        studentId: widget.initialStudentId,
        groupId: _selectedGroupId,
        paymentMethod: _methodFilter,
        startDate: startDate,
        endDate: endDate,
        limit: _pageSize,
        offset: _offset,
      );

      setState(() {
        _transactions.addAll(rows);
        _hasMore = rows.length >= _pageSize;
        _offset += rows.length;
      });
    } catch (_) {
      // Keep existing list on pagination error
    } finally {
      if (mounted) setState(() => _loadingMore = false);
    }
  }

  (DateTime?, DateTime?) _calculateDateRange() {
    final now = DateTime.now();
    switch (_dateFilter) {
      case 'today':
        final start = DateTime(now.year, now.month, now.day);
        final end = DateTime(now.year, now.month, now.day, 23, 59, 59);
        return (start, end);
      case 'week':
        final start = now.subtract(Duration(days: now.weekday % 7));
        final startOfWeek = DateTime(start.year, start.month, start.day);
        final endOfWeek = DateTime(now.year, now.month, now.day, 23, 59, 59);
        return (startOfWeek, endOfWeek);
      case 'month':
        final start = DateTime(now.year, now.month, 1);
        final end = DateTime(now.year, now.month + 1, 0, 23, 59, 59);
        return (start, end);
      case 'custom':
        if (_customDateRange != null) {
          final start = DateTime(_customDateRange!.start.year, _customDateRange!.start.month, _customDateRange!.start.day);
          final end = DateTime(_customDateRange!.end.year, _customDateRange!.end.month, _customDateRange!.end.day, 23, 59, 59);
          return (start, end);
        }
        return (null, null);
      case 'all':
      default:
        return (null, null);
    }
  }

  void _resetFilters() {
    setState(() {
      _dateFilter = 'all';
      _customDateRange = null;
      _methodFilter = 'all';
      _selectedGroupId = null;
      _searchQuery = '';
      _searchController.clear();
    });
    _loadInitialData();
  }

  String _formatOperationsCount(int count) {
    if (count == 0) return '٠ عمليات';
    if (count == 1) return 'عملية واحدة';
    if (count == 2) return 'عمليتان';
    final n = ArabicNumbers.convert(count);
    return count <= 10 ? '$n عمليات' : '$n عملية';
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        title: Text(
          'سجل المدفوعات والمعاملات',
          style: GoogleFonts.ibmPlexSansArabic(fontSize: 17, fontWeight: FontWeight.bold),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            tooltip: 'تحديث السجل',
            onPressed: _loading ? null : _loadInitialData,
          ),
        ],
      ),
      body: Column(
        children: [
          // 1. Search Bar
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
            child: _buildSearchBar(isDark),
          ),

          // 2. Filter Pills (Date ranges & Methods)
          _buildFilterChips(isDark),

          const SizedBox(height: 6),

          // 3. Summary Stats Banner (Soft-primary tinted strip)
          if (!_loading && _errorMessage == null)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              child: _buildSummaryBanner(isDark),
            ),

          const SizedBox(height: 6),

          // 4. Main Transactions List
          Expanded(
            child: _buildContent(isDark),
          ),
        ],
      ),
    );
  }

  Widget _buildSearchBar(bool isDark) {
    final theme = Theme.of(context);
    final cardBorder = isDark ? AppColors.darkBorder : context.customColors.cardBorder;
    final mutedCol = isDark ? AppColors.darkMuted : AppColors.lightMuted;

    return Container(
      height: 44,
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: cardBorder),
      ),
      child: TextField(
        controller: _searchController,
        textDirection: TextDirection.rtl,
        style: GoogleFonts.ibmPlexSansArabic(
          fontSize: 13.5,
          fontWeight: FontWeight.w600,
          color: theme.colorScheme.onSurface,
        ),
        decoration: InputDecoration(
          hintText: 'ابحث باسم الطالب، رقم الهاتف، أو ملاحظة المعاملة...',
          hintStyle: GoogleFonts.ibmPlexSansArabic(
            fontSize: 12,
            color: mutedCol,
          ),
          prefixIcon: Icon(
            Icons.search_rounded,
            color: mutedCol,
            size: 20,
          ),
          suffixIcon: _searchQuery.isNotEmpty
              ? IconButton(
                  icon: Icon(
                    Icons.close_rounded,
                    size: 18,
                    color: mutedCol,
                  ),
                  onPressed: () {
                    _searchController.clear();
                    setState(() => _searchQuery = '');
                    _loadInitialData();
                  },
                )
              : null,
          border: InputBorder.none,
          contentPadding: const EdgeInsets.symmetric(vertical: 9, horizontal: 12),
        ),
        onSubmitted: (val) {
          setState(() => _searchQuery = val.trim());
          _loadInitialData();
        },
      ),
    );
  }

  Widget _buildFilterChips(bool isDark) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final primaryCol = colorScheme.primary;
    final onPrimaryCol = colorScheme.onPrimary;
    final cardBorder = isDark ? AppColors.darkBorder : context.customColors.cardBorder;

    final dateFilters = [
      {'key': 'all', 'label': 'كل الأوقات'},
      {'key': 'today', 'label': 'اليوم'},
      {'key': 'week', 'label': 'هذا الأسبوع'},
      {'key': 'month', 'label': 'هذا الشهر'},
      {'key': 'custom', 'label': _customDateRange != null ? 'نطاق مخصص' : 'تاريخ مخصص'},
    ];

    final methods = [
      {'key': 'all', 'label': 'كل الطرق'},
      for (final opt in PaymentMethodSelector.options)
        {'key': opt.key, 'label': opt.label},
    ];

    return Column(
      children: [
        // Date filters row
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            children: dateFilters.map((df) {
              final isSelected = _dateFilter == df['key'];
              return Padding(
                padding: const EdgeInsets.only(left: 8),
                child: FilterChip(
                  showCheckmark: false,
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  label: Text(
                    df['label'] as String,
                    style: GoogleFonts.ibmPlexSansArabic(
                      fontSize: 12,
                      fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                      color: isSelected ? onPrimaryCol : colorScheme.onSurface,
                    ),
                  ),
                  selected: isSelected,
                  selectedColor: primaryCol,
                  backgroundColor: theme.cardColor,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  side: BorderSide(
                    color: isSelected ? primaryCol : cardBorder,
                  ),
                  onSelected: (val) async {
                    if (df['key'] == 'custom') {
                      final picked = await showDateRangePicker(
                        context: context,
                        firstDate: DateTime(2020),
                        lastDate: DateTime.now().add(const Duration(days: 30)),
                        locale: const Locale('ar'),
                        helpText: 'اختر الفترة الزمنية',
                        cancelText: 'إلغاء',
                        confirmText: 'تأكيد',
                        initialDateRange: _customDateRange ??
                            DateTimeRange(
                              start: DateTime.now().subtract(const Duration(days: 7)),
                              end: DateTime.now(),
                            ),
                      );
                      if (picked != null) {
                        setState(() {
                          _dateFilter = 'custom';
                          _customDateRange = picked;
                        });
                        _loadInitialData();
                      }
                    } else {
                      setState(() {
                        _dateFilter = df['key'] as String;
                        _customDateRange = null;
                      });
                      _loadInitialData();
                    }
                  },
                ),
              );
            }).toList(),
          ),
        ),

        const SizedBox(height: 6),

        // Method & Group filters row
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            children: [
              // Group Dropdown Chip (clean & airy without tiny leading icon)
              if (_groups.isNotEmpty) ...[
                PopupMenuButton<String?>(
                  initialValue: _selectedGroupId,
                  tooltip: 'تصفية حسب المجموعة',
                  onSelected: (val) {
                    setState(() => _selectedGroupId = val);
                    _loadInitialData();
                  },
                  itemBuilder: (ctx) => [
                    const PopupMenuItem(
                      value: null,
                      child: Text('جميع المجموعات الدراسية'),
                    ),
                    ..._groups.map((g) => PopupMenuItem(
                          value: g.id,
                          child: Text(g.name),
                        )),
                  ],
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                    decoration: BoxDecoration(
                      color: _selectedGroupId != null ? primaryCol : theme.cardColor,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: _selectedGroupId != null ? primaryCol : cardBorder,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          _selectedGroupId != null
                              ? (_groups.where((g) => g.id == _selectedGroupId).firstOrNull?.name ?? 'مجموعة')
                              : 'المجموعة: الكل',
                          style: GoogleFonts.ibmPlexSansArabic(
                            fontSize: 12,
                            fontWeight: _selectedGroupId != null ? FontWeight.bold : FontWeight.w500,
                            color: _selectedGroupId != null ? onPrimaryCol : colorScheme.onSurface,
                          ),
                        ),
                        const SizedBox(width: 4),
                        Icon(
                          Icons.arrow_drop_down_rounded,
                          size: 18,
                          color: _selectedGroupId != null
                              ? onPrimaryCol
                              : (isDark ? AppColors.darkMuted : AppColors.lightMuted),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 8),
              ],

              // Method chips
              ...methods.map((m) {
                final isSelected = _methodFilter == m['key'];
                return Padding(
                  padding: const EdgeInsets.only(left: 8),
                  child: FilterChip(
                    showCheckmark: false,
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    label: Text(
                      m['label'] as String,
                      style: GoogleFonts.ibmPlexSansArabic(
                        fontSize: 12,
                        color: isSelected ? onPrimaryCol : colorScheme.onSurface,
                        fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                      ),
                    ),
                    selected: isSelected,
                    selectedColor: primaryCol,
                    backgroundColor: theme.cardColor,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    side: BorderSide(
                      color: isSelected ? primaryCol : cardBorder,
                    ),
                    onSelected: (val) {
                      setState(() => _methodFilter = m['key'] as String);
                      _loadInitialData();
                    },
                  ),
                );
              }),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildSummaryBanner(bool isDark) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final primaryCol = colorScheme.primary;
    final errorCol = colorScheme.error;
    final mutedCol = isDark ? AppColors.darkMuted : AppColors.lightMuted;
    final avg = _totalCount > 0 ? (_totalAmount / _totalCount) : 0.0;
    final isPositive = _totalAmount >= 0;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: primaryCol.withValues(alpha: isDark ? 0.14 : 0.07),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: primaryCol.withValues(alpha: isDark ? 0.30 : 0.18),
        ),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Flexible(
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.payments_outlined,
                  size: 17,
                  color: isPositive ? primaryCol : errorCol,
                ),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    'المحصل: ${ArabicNumbers.formatCurrency(_totalAmount)}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.ibmPlexSansArabic(
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                      color: isPositive ? primaryCol : errorCol,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              '${_formatOperationsCount(_totalCount)} · متوسط: ${ArabicNumbers.formatCurrency(avg.toInt())}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.ibmPlexSansArabic(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: mutedCol,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildContent(bool isDark) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final primaryCol = colorScheme.primary;
    final onPrimaryCol = colorScheme.onPrimary;
    final mutedCol = isDark ? AppColors.darkMuted : AppColors.lightMuted;

    if (_loading) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(color: primaryCol),
            const SizedBox(height: 12),
            Text('جاري استرجاع سجل المعاملات...', style: TextStyle(color: mutedCol)),
          ],
        ),
      );
    }

    if (_errorMessage != null) {
      return AppErrorState(
        message: _errorMessage!,
        onRetry: _loadInitialData,
      );
    }

    if (_transactions.isEmpty) {
      final isFiltered = _searchQuery.isNotEmpty || _dateFilter != 'all' || _methodFilter != 'all' || _selectedGroupId != null;
      if (isFiltered) {
        return Center(
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.search_off_rounded, size: 52, color: mutedCol),
                const SizedBox(height: 12),
                Text(
                  'لم يتم العثور على معاملات مطابقة للفلتر',
                  style: GoogleFonts.ibmPlexSansArabic(
                    fontSize: 15.5,
                    fontWeight: FontWeight.bold,
                    color: isDark ? AppColors.darkText : AppColors.lightInk,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'جرّب تغيير التاريخ، أو طريقة الدفع، أو إزالة نص البحث',
                  style: GoogleFonts.ibmPlexSansArabic(fontSize: 12.5, color: mutedCol),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 16),
                ElevatedButton.icon(
                  onPressed: _resetFilters,
                  icon: Icon(Icons.clear_all_rounded, color: onPrimaryCol),
                  label: Text(
                    'مسح الفلاتر وعرض الكل',
                    style: GoogleFonts.ibmPlexSansArabic(fontWeight: FontWeight.bold, color: onPrimaryCol),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: primaryCol,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                ),
              ],
            ),
          ),
        );
      }

      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.receipt_long_outlined, size: 54, color: mutedCol),
              const SizedBox(height: 12),
              Text(
                'لا توجد معاملات مالية مسجلة بعد',
                style: GoogleFonts.ibmPlexSansArabic(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: isDark ? AppColors.darkText : AppColors.lightInk,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'ستظهر هنا كافة المدفوعات المسجلة للطلاب بالتفصيل والتاريخ وطريقة الدفع',
                style: GoogleFonts.ibmPlexSansArabic(fontSize: 13, color: mutedCol),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      );
    }

    return ListView.separated(
      controller: _scrollController,
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 30),
      itemCount: _transactions.length + (_hasMore ? 1 : 0),
      separatorBuilder: (_, _) => const SizedBox(height: 8),
      itemBuilder: (context, idx) {
        if (idx == _transactions.length) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: _loadingMore
                  ? CircularProgressIndicator(strokeWidth: 2, color: primaryCol)
                  : const SizedBox.shrink(),
            ),
          );
        }

        final t = _transactions[idx];
        return _buildTransactionCard(t, isDark);
      },
    );
  }

  Widget _buildTransactionCard(Map<String, dynamic> t, bool isDark) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final primaryCol = colorScheme.primary;
    final errorCol = colorScheme.error;
    final cardBorder = isDark ? AppColors.darkBorder : context.customColors.cardBorder;
    final mutedCol = isDark ? AppColors.darkMuted : AppColors.lightMuted;

    final studentName = t['student_name'] as String? ?? 'طالب';
    final groupName = t['group_name'] as String? ?? 'بدون مجموعة';
    final amount = (t['amount'] as num?)?.toDouble() ?? 0.0;
    final dateStr = t['date'] as String? ?? '';
    final method = t['payment_method'] as String? ?? 'cash';
    final note = t['note'] as String? ?? '';
    final studentId = t['student_id'] as String? ?? '';

    DateTime? dt;
    try {
      dt = DateTime.parse(dateStr);
    } catch (_) {}

    final formattedDateTime = dt != null
        ? '${ArabicNumbers.convert(dt.day)} ${AppDateUtils.arabicMonthName(dt.month)} ${ArabicNumbers.convert(dt.year)} · ${ArabicNumbers.formatTime(dt)}'
        : ArabicNumbers.convert(dateStr);

    final methodLabel = PaymentMethodSelector.labelFor(method);

    final isRefund = amount < 0 || note.contains('إلغاء');

    return InkWell(
      onTap: studentId.isNotEmpty
          ? () async {
              final student = await _studentRepo.getById(studentId);
              if (student != null && mounted) {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => StudentFinancialDetailsScreen(
                      student: student,
                      initialGroupId: t['group_id'] as String?,
                    ),
                  ),
                ).then((_) => _loadInitialData());
              }
            }
          : null,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: theme.cardColor,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: cardBorder),
        ),
        child: Row(
          children: [
            CircleAvatar(
              radius: 19,
              backgroundColor: isRefund
                  ? errorCol.withValues(alpha: isDark ? 0.18 : 0.10)
                  : primaryCol.withValues(alpha: isDark ? 0.18 : 0.10),
              child: isRefund
                  ? Icon(Icons.undo_rounded, size: 18, color: errorCol)
                  : Text(
                      studentName.isNotEmpty ? studentName[0] : 'ط',
                      style: GoogleFonts.ibmPlexSansArabic(
                        fontWeight: FontWeight.bold,
                        fontSize: 13.5,
                        color: primaryCol,
                      ),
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
                          studentName,
                          style: GoogleFonts.ibmPlexSansArabic(
                            fontWeight: FontWeight.bold,
                            fontSize: 13.5,
                            color: colorScheme.onSurface,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
                        decoration: BoxDecoration(
                          color: colorScheme.onSurface.withValues(alpha: isDark ? 0.06 : 0.04),
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(color: cardBorder),
                        ),
                        child: Text(
                          groupName,
                          style: GoogleFonts.ibmPlexSansArabic(
                            fontSize: 10,
                            color: mutedCol,
                          ),
                        ),
                      ),
                      if (isRefund) ...[
                        const SizedBox(width: 5),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
                          decoration: BoxDecoration(
                            color: errorCol.withValues(alpha: isDark ? 0.18 : 0.10),
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(
                              color: errorCol.withValues(alpha: 0.30),
                            ),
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
                  Wrap(
                    spacing: 6,
                    runSpacing: 2,
                    children: [
                      Text(
                        formattedDateTime,
                        style: GoogleFonts.ibmPlexSansArabic(
                          fontSize: 11,
                          color: mutedCol,
                        ),
                      ),
                      Text(
                        '· $methodLabel',
                        style: GoogleFonts.ibmPlexSansArabic(
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                          color: primaryCol,
                        ),
                      ),
                    ],
                  ),
                  if (note.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      'ملاحظة: ${ArabicNumbers.convert(note)}',
                      style: GoogleFonts.ibmPlexSansArabic(
                        fontSize: 11,
                        color: mutedCol,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 8),
            Row(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Text(
                  isRefund
                      ? '-${ArabicNumbers.formatCurrency(amount.abs())}'
                      : ArabicNumbers.formatCurrency(amount),
                  style: GoogleFonts.ibmPlexSansArabic(
                    fontWeight: FontWeight.bold,
                    fontSize: 13.5,
                    color: isRefund ? errorCol : primaryCol,
                  ),
                ),
                const SizedBox(width: 4),
                Icon(
                  Icons.chevron_left_rounded,
                  size: 18,
                  color: mutedCol,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
