import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/arabic_numbers.dart';
import '../../core/utils/date_helper.dart';
import '../../core/widgets/app_scale_button.dart';
import '../../core/widgets/app_toast.dart';
import '../../data/models/expense_model.dart';
import '../../data/repositories/expense_repository.dart';
import 'finance_provider.dart';

class ExpensesScreen extends StatefulWidget {
  const ExpensesScreen({super.key});

  @override
  State<ExpensesScreen> createState() => _ExpensesScreenState();
}

class _ExpensesScreenState extends State<ExpensesScreen> {
  final ExpenseRepository _expenseRepo = ExpenseRepository();

  String _selectedCategoryFilter = 'all'; // 'all' or category id or custom category name
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
  List<String> _customCategories = [];

  @override
  void initState() {
    super.initState();
    _loadCustomCategories();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadCustomCategories() async {
    final saved = await _expenseRepo.getCustomCategories();
    if (mounted) {
      setState(() {
        _customCategories = saved;
      });
    }
  }

  Future<void> _saveCustomCategory(String name) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty || _customCategories.contains(trimmed)) return;

    final updated = List<String>.from(_customCategories)..add(trimmed);
    setState(() {
      _customCategories = updated;
    });

    await _expenseRepo.addCustomCategory(trimmed);
  }

  Future<void> _deleteCustomCategory(String name) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return;

    await _expenseRepo.deleteCustomCategory(trimmed);
    if (!mounted) return;
    setState(() {
      _customCategories.remove(trimmed);
      if (_selectedCategoryFilter == trimmed) {
        _selectedCategoryFilter = 'all';
      }
    });
    _showCalmSnackBar('تم حذف تصنيف "$trimmed"');
  }

  Future<void> _confirmDeleteCustomCategory(String name) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dlgCtx) => AlertDialog(
        title: Text(
          'حذف التصنيف المخصص',
          style: GoogleFonts.ibmPlexSansArabic(fontWeight: FontWeight.bold, fontSize: 16),
        ),
        content: Text(
          'هل تريد حذف التصنيف "$name" من قائمة التصنيفات المخصصة؟ ستبقى المصروفات المسجلة به كما هي.',
          style: GoogleFonts.ibmPlexSansArabic(fontSize: 13),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dlgCtx, false),
            child: Text('إلغاء', style: GoogleFonts.ibmPlexSansArabic()),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dlgCtx, true),
            child: Text(
              'حذف',
              style: GoogleFonts.ibmPlexSansArabic(
                fontWeight: FontWeight.bold,
                color: Theme.of(dlgCtx).colorScheme.error,
              ),
            ),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await _deleteCustomCategory(name);
    }
  }

  void _showAddCategoryDialog([VoidCallback? onCategoryAdded]) {
    final catController = TextEditingController();

    showDialog(
      context: context,
      builder: (dlgCtx) {
        final theme = Theme.of(dlgCtx);
        final colorScheme = theme.colorScheme;
        final isDark = theme.brightness == Brightness.dark;
        final primaryCol = colorScheme.primary;
        final onPrimaryCol = colorScheme.onPrimary;
        final cardBorder = isDark ? AppColors.darkBorder : context.customColors.cardBorder;
        final mutedCol = isDark ? AppColors.darkMuted : AppColors.lightMuted;
        final warmFill = isDark
            ? AppColors.darkBg
            : theme.scaffoldBackgroundColor.withValues(alpha: 0.45);

        return AlertDialog(
          backgroundColor: theme.cardColor,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
            side: BorderSide(color: cardBorder),
          ),
          actionsPadding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
          title: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: primaryCol.withValues(alpha: isDark ? 0.18 : 0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(Icons.category_rounded, color: primaryCol, size: 20),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'إضافة تصنيف جديد',
                  style: GoogleFonts.ibmPlexSansArabic(fontSize: 16, fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'اكتب اسم التصنيف (مثال: سكرتارية، باقات إنترنت، بوفيه):',
                style: GoogleFonts.ibmPlexSansArabic(fontSize: 12.5, color: mutedCol),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: catController,
                autofocus: true,
                style: GoogleFonts.ibmPlexSansArabic(fontWeight: FontWeight.bold, fontSize: 14),
                decoration: InputDecoration(
                  hintText: 'اسم التصنيف...',
                  hintStyle: GoogleFonts.ibmPlexSansArabic(fontSize: 13),
                  filled: true,
                  fillColor: warmFill,
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide(color: cardBorder),
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide(color: cardBorder),
                  ),
                ),
              ),
            ],
          ),
          actions: [
            Row(
              children: [
                Expanded(
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: primaryCol,
                      foregroundColor: onPrimaryCol,
                      elevation: 0,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      padding: const EdgeInsets.symmetric(vertical: 11),
                    ),
                    onPressed: () async {
                      final val = catController.text.trim();
                      if (val.isNotEmpty) {
                        await _saveCustomCategory(val);
                        if (dlgCtx.mounted) Navigator.pop(dlgCtx);
                        if (onCategoryAdded != null) onCategoryAdded();
                        _showCalmSnackBar('تمت إضافة تصنيف "$val" بنجاح');
                      }
                    },
                    child: Text(
                      'إضافة التصنيف',
                      style: GoogleFonts.ibmPlexSansArabic(fontWeight: FontWeight.bold),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: mutedCol,
                      side: BorderSide(color: cardBorder),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      padding: const EdgeInsets.symmetric(vertical: 11),
                    ),
                    onPressed: () => Navigator.pop(dlgCtx),
                    child: Text(
                      'إلغاء',
                      style: GoogleFonts.ibmPlexSansArabic(fontWeight: FontWeight.w600),
                    ),
                  ),
                ),
              ],
            ),
          ],
        );
      },
    );
  }

  Widget _buildExpenseDatePresetButton({
    required String label,
    required bool isSelected,
    required VoidCallback onTap,
    required Color primaryCol,
    required Color onPrimaryCol,
    required Color unselectedFill,
    required Color cardBorder,
    required Color onSurfaceCol,
    IconData? icon,
  }) {
    final fg = isSelected ? onPrimaryCol : onSurfaceCol;
    return Expanded(
      child: AppScaleButton(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
          decoration: BoxDecoration(
            color: isSelected ? primaryCol : unselectedFill,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: isSelected ? primaryCol : cardBorder,
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (icon != null) ...[
                Icon(icon, size: 15, color: fg),
                const SizedBox(width: 5),
              ],
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.ibmPlexSansArabic(
                    fontSize: 12,
                    fontWeight: isSelected ? FontWeight.bold : FontWeight.w600,
                    color: fg,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // =========================================================================
  // الديلوج فائق البساطة: بند المصروف + المبلغ + اليوم + التصنيف
  // =========================================================================
  void _openAddOrEditExpenseDialog([ExpenseModel? existingExpense]) {
    final provider = context.read<FinanceProvider>();
    final isEdit = existingExpense != null;

    final titleController = TextEditingController(text: existingExpense?.title ?? '');
    final amountController = TextEditingController(
      text: existingExpense != null ? existingExpense.amount.toInt().toString() : '',
    );

    // Initial Category selection
    ExpenseCategory selectedCat = existingExpense?.category ?? ExpenseCategory.general;
    String? selectedCustomCategory = existingExpense?.customCategory;

    // Initial Date selection (Today by default!)
    DateTime selectedDate = existingExpense?.date ?? DateTime.now();

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (dialogCtx, setDialogState) {
            final theme = Theme.of(ctx);
            final colorScheme = theme.colorScheme;
            final isDark = theme.brightness == Brightness.dark;
            final bg = theme.cardColor;
            final primaryCol = colorScheme.primary;
            final onPrimaryCol = colorScheme.onPrimary;
            final errorCol = colorScheme.error;
            final warningCol = isDark ? AppColors.darkOrange : AppColors.lightOrange;
            final cardBorder = isDark ? AppColors.darkBorder : context.customColors.cardBorder;
            final mutedCol = isDark ? AppColors.darkMuted : AppColors.lightMuted;
            final warmFill = isDark
                ? AppColors.darkBg
                : theme.scaffoldBackgroundColor.withValues(alpha: 0.45);

            final now = DateTime.now();
            final yesterday = now.subtract(const Duration(days: 1));

            final isSelectedToday = DateUtils.isSameDay(selectedDate, now);
            final isSelectedYesterday = DateUtils.isSameDay(selectedDate, yesterday);
            final isCustomDate = !isSelectedToday && !isSelectedYesterday;

            return Container(
              padding: EdgeInsets.only(
                bottom: MediaQuery.of(ctx).viewInsets.bottom + 20,
                left: 20,
                right: 20,
                top: 16,
              ),
              decoration: BoxDecoration(
                color: bg,
                borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
              ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Handle Bar
                    Center(
                      child: Container(
                        width: 40,
                        height: 4,
                        decoration: BoxDecoration(
                          color: colorScheme.onSurface.withValues(alpha: 0.18),
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),

                    // Dialog Header
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: errorCol.withValues(alpha: isDark ? 0.18 : 0.10),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Icon(Icons.receipt_long_rounded, color: errorCol, size: 22),
                            ),
                            const SizedBox(width: 10),
                            Text(
                              isEdit ? 'تعديل المصروف' : 'تسجيل مصروف',
                              style: GoogleFonts.ibmPlexSansArabic(
                                fontSize: 17,
                                fontWeight: FontWeight.bold,
                                color: colorScheme.onSurface,
                              ),
                            ),
                          ],
                        ),
                        IconButton(
                          icon: const Icon(Icons.close_rounded),
                          onPressed: () => Navigator.pop(ctx),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),

                    // 1. عنوان / بند المصروف
                    TextField(
                      controller: titleController,
                      style: GoogleFonts.ibmPlexSansArabic(fontWeight: FontWeight.bold, fontSize: 14),
                      decoration: InputDecoration(
                        labelText: 'بند المصروف',
                        hintText: 'مثال: إيجار قاعة، تصوير مذكرات، مستلزمات...',
                        labelStyle: GoogleFonts.ibmPlexSansArabic(fontSize: 13),
                        hintStyle: GoogleFonts.ibmPlexSansArabic(fontSize: 12),
                        prefixIcon: const Icon(Icons.edit_note_rounded),
                        filled: true,
                        fillColor: warmFill,
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: BorderSide(color: cardBorder),
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: BorderSide(color: cardBorder),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),

                    // 2. المبلغ (ج.م)
                    TextField(
                      controller: amountController,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'^\d+\.?\d{0,2}'))],
                      style: GoogleFonts.ibmPlexSansArabic(fontSize: 20, fontWeight: FontWeight.bold),
                      decoration: InputDecoration(
                        labelText: 'المبلغ (ج.م)',
                        hintText: '٠',
                        labelStyle: GoogleFonts.ibmPlexSansArabic(fontSize: 13),
                        prefixIcon: const Icon(Icons.payments_outlined),
                        filled: true,
                        fillColor: warmFill,
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: BorderSide(color: cardBorder),
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: BorderSide(color: cardBorder),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),

                    // 3. اليوم (النهاردة أو أمس أو يوم آخر)
                    Text(
                      'تاريخ المصروف',
                      style: GoogleFonts.ibmPlexSansArabic(fontSize: 13, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        _buildExpenseDatePresetButton(
                          label: 'النهاردة',
                          isSelected: isSelectedToday,
                          onTap: () => setDialogState(() => selectedDate = now),
                          primaryCol: primaryCol,
                          onPrimaryCol: onPrimaryCol,
                          unselectedFill: warmFill,
                          cardBorder: cardBorder,
                          onSurfaceCol: colorScheme.onSurface,
                        ),
                        const SizedBox(width: 8),
                        _buildExpenseDatePresetButton(
                          label: 'أمس',
                          isSelected: isSelectedYesterday,
                          onTap: () => setDialogState(() => selectedDate = yesterday),
                          primaryCol: primaryCol,
                          onPrimaryCol: onPrimaryCol,
                          unselectedFill: warmFill,
                          cardBorder: cardBorder,
                          onSurfaceCol: colorScheme.onSurface,
                        ),
                        const SizedBox(width: 8),
                        _buildExpenseDatePresetButton(
                          label: isCustomDate
                              ? '${ArabicNumbers.convert(selectedDate.day)}/${ArabicNumbers.convert(selectedDate.month)}'
                              : 'يوم آخر',
                          icon: Icons.calendar_today_outlined,
                          isSelected: isCustomDate,
                          onTap: () async {
                            final today = DateTime(now.year, now.month, now.day);
                            final initial = selectedDate.isAfter(today) ? today : selectedDate;
                            final picked = await showDatePicker(
                              context: ctx,
                              initialDate: initial,
                              firstDate: DateTime(2020),
                              lastDate: today,
                              locale: const Locale('ar'),
                              helpText: 'اختر التاريخ',
                              cancelText: 'إلغاء',
                              confirmText: 'تأكيد',
                              builder: (pickerCtx, child) {
                                return Theme(
                                  data: Theme.of(pickerCtx).copyWith(
                                    colorScheme: Theme.of(pickerCtx).colorScheme.copyWith(
                                      primary: primaryCol,
                                    ),
                                  ),
                                  child: child!,
                                );
                              },
                            );
                            if (picked != null) {
                              setDialogState(() => selectedDate = picked);
                            }
                          },
                          primaryCol: primaryCol,
                          onPrimaryCol: onPrimaryCol,
                          unselectedFill: warmFill,
                          cardBorder: cardBorder,
                          onSurfaceCol: colorScheme.onSurface,
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),

                    // 4. التصنيف
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'تصنيف المصروف',
                          style: GoogleFonts.ibmPlexSansArabic(fontSize: 13, fontWeight: FontWeight.bold),
                        ),
                        InkWell(
                          onTap: () => _showAddCategoryDialog(() {
                            setDialogState(() {});
                          }),
                          borderRadius: BorderRadius.circular(8),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            child: Row(
                              children: [
                                Icon(Icons.add_circle_outline_rounded, size: 15, color: primaryCol),
                                const SizedBox(width: 4),
                                Text(
                                  'إضافة تصنيف',
                                  style: GoogleFonts.ibmPlexSansArabic(
                                    fontSize: 11.5,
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
                    const SizedBox(height: 8),

                    // Category Chips (الأساسية + المخصصة)
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        // التصنيفات الأساسية
                        ...ExpenseCategory.values.map((cat) {
                          final isSel = selectedCustomCategory == null && selectedCat == cat;
                          final catColor = cat == ExpenseCategory.general ? primaryCol : cat.color;
                          return InkWell(
                            onTap: () => setDialogState(() {
                              selectedCat = cat;
                              selectedCustomCategory = null;
                            }),
                            borderRadius: BorderRadius.circular(12),
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 150),
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                              decoration: BoxDecoration(
                                color: isSel
                                    ? catColor.withValues(alpha: isDark ? 0.18 : 0.12)
                                    : warmFill,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: isSel
                                      ? catColor.withValues(alpha: isDark ? 0.45 : 0.35)
                                      : cardBorder,
                                  width: isSel ? 1.2 : 1.0,
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    cat.icon,
                                    size: 15,
                                    color: isSel ? catColor : mutedCol,
                                  ),
                                  const SizedBox(width: 5),
                                  Text(
                                    cat.label,
                                    style: GoogleFonts.ibmPlexSansArabic(
                                      fontSize: 11.5,
                                      fontWeight: isSel ? FontWeight.bold : FontWeight.w500,
                                      color: isSel ? catColor : colorScheme.onSurface,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        }),

                        // التصنيفات المخصصة المضافة
                        ...{
                          ..._customCategories,
                          if (selectedCustomCategory != null) selectedCustomCategory!,
                        }.map((customName) {
                          final isSel = selectedCustomCategory == customName;
                          const customColor = Color(0xFF0284C7);
                          return InkWell(
                            onTap: () => setDialogState(() {
                              selectedCustomCategory = customName;
                            }),
                            borderRadius: BorderRadius.circular(12),
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 150),
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                              decoration: BoxDecoration(
                                color: isSel
                                    ? customColor.withValues(alpha: isDark ? 0.18 : 0.12)
                                    : warmFill,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: isSel
                                      ? customColor.withValues(alpha: isDark ? 0.45 : 0.35)
                                      : cardBorder,
                                  width: isSel ? 1.2 : 1.0,
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.label_rounded,
                                    size: 15,
                                    color: isSel ? customColor : mutedCol,
                                  ),
                                  const SizedBox(width: 5),
                                  Text(
                                    customName,
                                    style: GoogleFonts.ibmPlexSansArabic(
                                      fontSize: 11.5,
                                      fontWeight: isSel ? FontWeight.bold : FontWeight.w500,
                                      color: isSel ? customColor : colorScheme.onSurface,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        }),
                      ],
                    ),
                    const SizedBox(height: 22),

                    // زر الحفظ الهادئ المتناسق مع هوية التطبيق
                    AppScaleButton(
                      onTap: () async {
                        final title = titleController.text.trim();
                        final amount = double.tryParse(amountController.text.trim()) ?? 0.0;

                        if (title.isEmpty) {
                          _showCalmSnackBar('برجاء كتابة بند أو عنوان المصروف', isError: true);
                          return;
                        }
                        if (amount <= 0) {
                          _showCalmSnackBar('برجاء إدخال مبلغ صحيح أكبر من صفر', isError: true);
                          return;
                        }

                        final currentNow = DateTime.now();
                        final todayMidnight = DateTime(currentNow.year, currentNow.month, currentNow.day);
                        final selectedDateMidnight = DateTime(selectedDate.year, selectedDate.month, selectedDate.day);
                        if (selectedDateMidnight.isAfter(todayMidnight)) {
                          _showCalmSnackBar('مينفعش تسجل مصروف بتاريخ في المستقبل', isError: true);
                          return;
                        }

                        // التحقق من كفاية الرصيد النقدي قبل تسجيل المصروف
                        final previousExpenseAmount = isEdit ? existingExpense.amount : 0.0;
                        final currentExpensesExcludingThis = provider.totalExpenses - previousExpenseAmount;
                        final availableCash = provider.totalCollected - currentExpensesExcludingThis;

                        if (amount > availableCash) {
                          final shouldProceed = await showDialog<bool>(
                            context: ctx,
                            builder: (alertCtx) => AlertDialog(
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(20),
                                side: BorderSide(color: cardBorder),
                              ),
                              backgroundColor: Theme.of(alertCtx).cardColor,
                              actionsPadding: const EdgeInsets.fromLTRB(20, 4, 20, 18),
                              title: Row(
                                children: [
                                  Container(
                                    padding: const EdgeInsets.all(8),
                                    decoration: BoxDecoration(
                                      color: warningCol.withValues(alpha: isDark ? 0.18 : 0.14),
                                      shape: BoxShape.circle,
                                    ),
                                    child: Icon(Icons.warning_amber_rounded, color: warningCol, size: 22),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Text(
                                      'الرصيد المتوفر غير كافٍ',
                                      style: GoogleFonts.ibmPlexSansArabic(fontSize: 16, fontWeight: FontWeight.bold),
                                    ),
                                  ),
                                ],
                              ),
                              content: Text(
                                'المبلغ المطلوب صرفه (${ArabicNumbers.formatCurrency(amount)}) أكبر من الرصيد المتوفر حالياً (${ArabicNumbers.formatCurrency(availableCash.clamp(0.0, double.infinity))}).\n\nهل ترغب في متابعة الصرف وتسجيل عجز مالي؟',
                                style: GoogleFonts.ibmPlexSansArabic(fontSize: 13, height: 1.5),
                              ),
                              actions: [
                                Column(
                                  mainAxisSize: MainAxisSize.min,
                                  crossAxisAlignment: CrossAxisAlignment.stretch,
                                  children: [
                                    SizedBox(
                                      width: double.infinity,
                                      height: 44,
                                      child: ElevatedButton(
                                        onPressed: () => Navigator.pop(alertCtx, true),
                                        style: ElevatedButton.styleFrom(
                                          backgroundColor: errorCol,
                                          foregroundColor: colorScheme.onError,
                                          elevation: 0,
                                          shape: RoundedRectangleBorder(
                                            borderRadius: BorderRadius.circular(12),
                                          ),
                                        ),
                                        child: Text(
                                          'متابعة الصرف بالدين',
                                          style: GoogleFonts.ibmPlexSansArabic(fontWeight: FontWeight.bold),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(height: 8),
                                    SizedBox(
                                      width: double.infinity,
                                      height: 42,
                                      child: TextButton(
                                        onPressed: () => Navigator.pop(alertCtx, false),
                                        style: TextButton.styleFrom(
                                          foregroundColor: mutedCol,
                                          shape: RoundedRectangleBorder(
                                            borderRadius: BorderRadius.circular(12),
                                            side: BorderSide(color: cardBorder),
                                          ),
                                        ),
                                        child: Text(
                                          'تعديل المبلغ',
                                          style: GoogleFonts.ibmPlexSansArabic(fontWeight: FontWeight.bold),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          );

                          if (shouldProceed != true) return;
                        }

                        if (isEdit) {
                          final updated = existingExpense.copyWith(
                            title: title,
                            amount: amount,
                            category: selectedCustomCategory != null ? ExpenseCategory.other : selectedCat,
                            customCategory: selectedCustomCategory,
                            date: selectedDate,
                          );
                          await provider.updateExpense(updated);
                        } else {
                          final expense = ExpenseModel(
                            id: const Uuid().v4(),
                            title: title,
                            amount: amount,
                            category: selectedCustomCategory != null ? ExpenseCategory.other : selectedCat,
                            customCategory: selectedCustomCategory,
                            date: selectedDate,
                            createdAt: DateTime.now(),
                          );
                          await provider.addExpense(expense);
                        }

                        if (selectedDate.month != provider.month || selectedDate.year != provider.year) {
                          await provider.loadForMonth(selectedDate.month, selectedDate.year);
                        }

                        if (ctx.mounted) Navigator.pop(ctx);
                        _showCalmSnackBar(
                          isEdit ? 'تم تحديث المصروف بنجاح' : 'تم تسجيل المصروف بنجاح',
                        );
                      },
                      child: Container(
                        height: 48,
                        decoration: BoxDecoration(
                          color: primaryCol,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Center(
                          child: Text(
                            isEdit ? 'حفظ التعديلات' : 'حفظ المصروف',
                            style: GoogleFonts.ibmPlexSansArabic(
                              fontSize: 15,
                              fontWeight: FontWeight.bold,
                              color: onPrimaryCol,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  void _showCalmSnackBar(String message, {bool isError = false}) {
    if (!mounted) return;
    if (isError) {
      AppToast.showError(context, message, belowAppBar: true);
    } else {
      AppToast.showSuccess(context, message, belowAppBar: true);
    }
  }

  String _formatExpensesCountArabic(int count) {
    if (count == 0) return '٠ حركة صرف';
    if (count == 1) return 'حركة صرف واحدة';
    if (count == 2) return 'حركتا صرف';
    final numStr = ArabicNumbers.convert(count);
    return count <= 10 ? '$numStr حركات صرف' : '$numStr حركة صرف';
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<FinanceProvider>();
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final primaryCol = colorScheme.primary;
    final onPrimaryCol = colorScheme.onPrimary;
    final errorCol = colorScheme.error;
    final cardBorder = isDark ? AppColors.darkBorder : context.customColors.cardBorder;
    final mutedCol = isDark ? AppColors.darkMuted : AppColors.lightMuted;

    // Filter expenses (Support enum categories + custom categories)
    final filteredExpenses = provider.expenses.where((e) {
      if (_selectedCategoryFilter != 'all') {
        if (e.customCategory != null) {
          if (e.customCategory != _selectedCategoryFilter) return false;
        } else {
          if (e.category.id != _selectedCategoryFilter) return false;
        }
      }
      if (_searchQuery.isNotEmpty) {
        final query = _searchQuery.toLowerCase();
        final matchesTitle = e.title.toLowerCase().contains(query);
        final matchesCat = e.categoryLabel.toLowerCase().contains(query);
        if (!matchesTitle && !matchesCat) return false;
      }
      return true;
    }).toList();

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        title: Text(
          'إدارة المصروفات',
          style: GoogleFonts.ibmPlexSansArabic(fontSize: 18, fontWeight: FontWeight.bold),
        ),
      ),
      floatingActionButton: AppScaleButton(
        onTap: () => _openAddOrEditExpenseDialog(),
        child: IgnorePointer(
          child: FloatingActionButton.extended(
            onPressed: () {},
            elevation: 2,
            icon: Icon(Icons.add_rounded, color: onPrimaryCol),
            label: Text(
              'تسجيل مصروف',
              style: GoogleFonts.ibmPlexSansArabic(fontWeight: FontWeight.bold, color: onPrimaryCol),
            ),
            backgroundColor: primaryCol,
          ),
        ),
      ),
      body: RefreshIndicator(
        onRefresh: () => provider.loadForMonth(provider.month, provider.year),
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
          slivers: [
            // Month Header & Overview Card
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 12.0),
                child: Column(
                  children: [
                    // Month Navigator Bar
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: theme.cardColor,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: cardBorder),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: isDark ? 0.14 : 0.04),
                            blurRadius: 8,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          IconButton(
                            icon: Icon(Icons.chevron_right_rounded, textDirection: TextDirection.ltr, color: primaryCol),
                            tooltip: 'الشهر السابق',
                            onPressed: provider.prevMonth,
                          ),
                          Row(
                            children: [
                              Icon(Icons.calendar_month_rounded, size: 20, color: errorCol),
                              const SizedBox(width: 8),
                              Text(
                                '${AppDateUtils.arabicMonthName(provider.month)} ${ArabicNumbers.convert(provider.year)}',
                                style: GoogleFonts.ibmPlexSansArabic(
                                  fontSize: 15,
                                  fontWeight: FontWeight.bold,
                                  color: colorScheme.onSurface,
                                ),
                              ),
                            ],
                          ),
                          IconButton(
                            icon: Icon(Icons.chevron_left_rounded, textDirection: TextDirection.ltr, color: primaryCol),
                            tooltip: 'الشهر التالي',
                            onPressed: provider.nextMonth,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),

                    // Total Expenses Banner (calm soft-red tint without harsh borders)
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: errorCol.withValues(alpha: isDark ? 0.12 : 0.06),
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(
                          color: errorCol.withValues(alpha: isDark ? 0.28 : 0.16),
                          width: 1.0,
                        ),
                      ),
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: errorCol.withValues(alpha: isDark ? 0.18 : 0.10),
                              shape: BoxShape.circle,
                            ),
                            child: Icon(Icons.account_balance_wallet_rounded, color: errorCol, size: 24),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'إجمالي المصروفات لشهر ${AppDateUtils.arabicMonthName(provider.month)}',
                                  style: GoogleFonts.ibmPlexSansArabic(
                                    fontSize: 12,
                                    color: mutedCol,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                const SizedBox(height: 3),
                                FittedBox(
                                  fit: BoxFit.scaleDown,
                                  alignment: AlignmentDirectional.centerStart,
                                  child: Text(
                                    ArabicNumbers.formatCurrency(provider.totalExpenses),
                                    style: GoogleFonts.ibmPlexSansArabic(
                                      fontSize: 24,
                                      fontWeight: FontWeight.bold,
                                      color: errorCol,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                            decoration: BoxDecoration(
                              color: errorCol.withValues(alpha: isDark ? 0.18 : 0.10),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text(
                              _formatExpensesCountArabic(provider.expenses.length),
                              style: GoogleFonts.ibmPlexSansArabic(
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                                color: errorCol,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),

                    // Search Field
                    TextField(
                      controller: _searchController,
                      style: GoogleFonts.ibmPlexSansArabic(fontSize: 13),
                      decoration: InputDecoration(
                        hintText: 'بحث في بنود وتصنيفات المصروفات...',
                        hintStyle: GoogleFonts.ibmPlexSansArabic(fontSize: 13),
                        prefixIcon: const Icon(Icons.search_rounded),
                        suffixIcon: _searchQuery.isNotEmpty
                            ? IconButton(
                                icon: const Icon(Icons.clear_rounded),
                                onPressed: () {
                                  _searchController.clear();
                                  setState(() => _searchQuery = '');
                                },
                              )
                            : null,
                        filled: true,
                        fillColor: theme.cardColor,
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: BorderSide(color: cardBorder),
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: BorderSide(color: cardBorder),
                        ),
                        contentPadding: const EdgeInsets.symmetric(vertical: 0, horizontal: 16),
                      ),
                      onChanged: (val) => setState(() => _searchQuery = val),
                    ),
                    const SizedBox(height: 12),

                    // Categories Horizontal Filter Strip (+ Add Category Button)
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      physics: const BouncingScrollPhysics(),
                      child: Row(
                        children: [
                          _buildFilterChip(
                            id: 'all',
                            label: 'الكل (${ArabicNumbers.convert(provider.expenses.length)})',
                            icon: null,
                            color: primaryCol,
                            cardBorder: cardBorder,
                            isDark: isDark,
                          ),
                          // Built-in categories
                          ...ExpenseCategory.values.map((cat) {
                            final count = provider.expenses
                                .where((e) => e.category == cat && e.customCategory == null)
                                .length;
                            final catColor = cat == ExpenseCategory.general ? primaryCol : cat.color;
                            return _buildFilterChip(
                              id: cat.id,
                              label: '${cat.label} (${ArabicNumbers.convert(count)})',
                              icon: cat.icon,
                              color: catColor,
                              cardBorder: cardBorder,
                              isDark: isDark,
                            );
                          }),
                          // Custom categories added by user + any legacy custom categories
                          ...{
                            ..._customCategories,
                            ...provider.expenses.map((e) => e.customCategory).whereType<String>(),
                          }.map((customCat) {
                            final count = provider.expenses.where((e) => e.customCategory == customCat).length;
                            return _buildFilterChip(
                              id: customCat,
                              label: '$customCat (${ArabicNumbers.convert(count)})',
                              icon: Icons.label_rounded,
                              color: const Color(0xFF0284C7),
                              cardBorder: cardBorder,
                              isDark: isDark,
                              onLongPress: _customCategories.contains(customCat)
                                  ? () => _confirmDeleteCustomCategory(customCat)
                                  : null,
                            );
                          }),
                          // + Add Category Button
                          Padding(
                            padding: const EdgeInsets.only(left: 8),
                            child: AppScaleButton(
                              onTap: () => _showAddCategoryDialog(),
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                                decoration: BoxDecoration(
                                  color: primaryCol.withValues(alpha: isDark ? 0.14 : 0.08),
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                    color: primaryCol.withValues(alpha: isDark ? 0.35 : 0.25),
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    Icon(Icons.add_rounded, size: 16, color: primaryCol),
                                    const SizedBox(width: 4),
                                    Text(
                                      'إضافة تصنيف',
                                      style: GoogleFonts.ibmPlexSansArabic(
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.bold,
                                        color: primaryCol,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // List of Expenses
            if (filteredExpenses.isEmpty)
              SliverFillRemaining(
                hasScrollBody: false,
                child: Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.receipt_long_rounded,
                        size: 56,
                        color: mutedCol.withValues(alpha: 0.45),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        'لا توجد مصروفات مسجلة',
                        style: GoogleFonts.ibmPlexSansArabic(
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                          color: mutedCol,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'اضغط على زر "تسجيل مصروف" بالأسفل لإضافة مصروف جديد',
                        style: GoogleFonts.ibmPlexSansArabic(
                          fontSize: 12,
                          color: mutedCol,
                        ),
                      ),
                    ],
                  ),
                ),
              )
            else
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 84),
                sliver: SliverList(
                  delegate: SliverChildBuilderDelegate(
                    (context, index) {
                      final item = filteredExpenses[index];
                      return _buildExpenseCard(item, isDark);
                    },
                    childCount: filteredExpenses.length,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildFilterChip({
    required String id,
    required String label,
    required IconData? icon,
    required Color color,
    required Color cardBorder,
    required bool isDark,
    VoidCallback? onLongPress,
  }) {
    final isSel = _selectedCategoryFilter == id;
    return Padding(
      padding: const EdgeInsets.only(left: 8),
      child: InkWell(
        onTap: () => setState(() => _selectedCategoryFilter = id),
        onLongPress: onLongPress,
        borderRadius: BorderRadius.circular(12),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          padding: EdgeInsets.symmetric(horizontal: icon == null ? 14 : 11, vertical: 7),
          decoration: BoxDecoration(
            color: isSel
                ? color.withValues(alpha: isDark ? 0.18 : 0.12)
                : Theme.of(context).cardColor,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: isSel
                  ? color.withValues(alpha: isDark ? 0.45 : 0.35)
                  : cardBorder,
              width: isSel ? 1.2 : 1.0,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                Icon(
                  icon,
                  size: 14,
                  color: isSel ? color : Theme.of(context).colorScheme.onSurfaceVariant,
                ),
                const SizedBox(width: 5),
              ],
              Text(
                label,
                style: GoogleFonts.ibmPlexSansArabic(
                  fontSize: 12,
                  fontWeight: isSel ? FontWeight.bold : FontWeight.w500,
                  color: isSel ? color : Theme.of(context).colorScheme.onSurface,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildExpenseCard(ExpenseModel item, bool isDark) {
    final provider = context.read<FinanceProvider>();
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final primaryCol = colorScheme.primary;
    final errorCol = colorScheme.error;
    final cardBorder = isDark ? AppColors.darkBorder : context.customColors.cardBorder;
    final mutedCol = isDark ? AppColors.darkMuted : AppColors.lightMuted;
    final isCustom = item.customCategory != null;
    final catColor = isCustom
        ? const Color(0xFF0284C7)
        : (item.category == ExpenseCategory.general ? primaryCol : item.category.color);
    final catIcon = isCustom ? Icons.label_rounded : item.category.icon;

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.12 : 0.03),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
        border: Border.all(color: cardBorder, width: 1.0),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Category Icon Badge
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: catColor.withValues(alpha: isDark ? 0.18 : 0.12),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(catIcon, color: catColor, size: 22),
          ),
          const SizedBox(width: 12),

          // Content
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        item.title,
                        style: GoogleFonts.ibmPlexSansArabic(
                          fontSize: 14.5,
                          fontWeight: FontWeight.bold,
                          color: colorScheme.onSurface,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(width: 8),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        ArabicNumbers.formatCurrency(item.amount),
                        style: GoogleFonts.ibmPlexSansArabic(
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                          color: errorCol,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),

                // Tags & Eastern Arabic Date
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                      decoration: BoxDecoration(
                        color: catColor.withValues(alpha: isDark ? 0.16 : 0.10),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        item.categoryLabel,
                        style: GoogleFonts.ibmPlexSansArabic(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w600,
                          color: catColor,
                        ),
                      ),
                    ),
                    Text(
                      '· ${ArabicNumbers.convert(AppDateUtils.formatArabicDate(item.date))}',
                      style: GoogleFonts.ibmPlexSansArabic(
                        fontSize: 11,
                        color: mutedCol,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),

          // Options Menu (تعديل / حذف)
          PopupMenuButton<String>(
            icon: Icon(Icons.more_vert_rounded, size: 20, color: mutedCol),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            onSelected: (action) async {
              if (action == 'edit') {
                _openAddOrEditExpenseDialog(item);
              } else if (action == 'delete') {
                final confirm = await showDialog<bool>(
                  context: context,
                  builder: (ctx) => AlertDialog(
                    backgroundColor: Theme.of(ctx).cardColor,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(18),
                      side: BorderSide(color: cardBorder),
                    ),
                    title: Text(
                      'تأكيد الحذف',
                      style: GoogleFonts.ibmPlexSansArabic(fontWeight: FontWeight.bold),
                    ),
                    content: Text(
                      'هل أنت متأكد من حذف هذا المصروف؟',
                      style: GoogleFonts.ibmPlexSansArabic(),
                    ),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(ctx, false),
                        child: Text(
                          'إلغاء',
                          style: GoogleFonts.ibmPlexSansArabic(color: mutedCol),
                        ),
                      ),
                      ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: errorCol,
                          foregroundColor: colorScheme.onError,
                          elevation: 0,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        ),
                        onPressed: () => Navigator.pop(ctx, true),
                        child: Text(
                          'حذف',
                          style: GoogleFonts.ibmPlexSansArabic(fontWeight: FontWeight.bold),
                        ),
                      ),
                    ],
                  ),
                );
                if (confirm == true) {
                  await provider.deleteExpense(item.id);
                }
              }
            },
            itemBuilder: (ctx) => [
              PopupMenuItem(
                value: 'edit',
                child: Row(
                  children: [
                    Icon(Icons.edit_rounded, size: 18, color: primaryCol),
                    const SizedBox(width: 8),
                    Text('تعديل', style: GoogleFonts.ibmPlexSansArabic(fontSize: 12.5)),
                  ],
                ),
              ),
              PopupMenuItem(
                value: 'delete',
                child: Row(
                  children: [
                    Icon(Icons.delete_outline_rounded, size: 18, color: errorCol),
                    const SizedBox(width: 8),
                    Text('حذف', style: GoogleFonts.ibmPlexSansArabic(fontSize: 12.5, color: errorCol)),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
