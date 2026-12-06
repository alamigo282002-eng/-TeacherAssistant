import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';

import '../../core/constants/app_strings.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/arabic_numbers.dart';
import '../../core/utils/validators.dart';
import '../../core/widgets/app_button.dart';
import '../../core/widgets/app_toast.dart';
import '../../core/widgets/confirmation_dialog.dart';
import '../../data/models/group_model.dart';
import '../settings/settings_provider.dart';
import 'groups_provider.dart';

class AddEditGroupScreen extends StatefulWidget {
  final GroupModel? group;

  const AddEditGroupScreen({super.key, this.group});

  @override
  State<AddEditGroupScreen> createState() => _AddEditGroupScreenState();
}

class _AddEditGroupScreenState extends State<AddEditGroupScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _priceController = TextEditingController();
  final _customLocationController = TextEditingController();
  final _whatsappLinkController = TextEditingController();
  final _notesController = TextEditingController();
  final _uuid = const Uuid();

  GroupType _type = GroupType.center;
  String? _selectedSubject;
  bool _subjectError = false;
  GroupStatus _status = GroupStatus.active;
  List<GroupDay> _days = [];
  bool _saving = false;
  final _sessionPriceController = TextEditingController();
  final _onlineMeetingUrlController = TextEditingController();
  String _paymentMode = 'monthly'; // 'monthly' | 'per_session'
  String _onlinePlatform = 'zoom'; // 'zoom' | 'teams' | 'meet' | 'custom'

  bool get isEditing => widget.group != null;

  int get _estimatedMonthlySessions => _days.isNotEmpty ? _days.length * 4 : 8;

  @override
  void initState() {
    super.initState();
    if (isEditing) {
      final g = widget.group!;
      _nameController.text = g.name;
      _priceController.text = g.monthlyPrice.toInt().toString();
      _type = g.type;
      _selectedSubject = g.subject;
      _status = g.status;
      _days = List.from(g.days);
      _paymentMode = g.paymentMode;
      _whatsappLinkController.text = g.whatsappLink ?? '';
      _onlinePlatform = g.onlinePlatform ?? 'zoom';
      _onlineMeetingUrlController.text = g.onlineMeetingUrl ?? '';
      if (g.sessionPrice > 0) {
        _sessionPriceController.text = g.sessionPrice.toInt().toString();
      } else if (g.monthlyPrice > 0) {
        _sessionPriceController.text =
            (g.monthlyPrice / g.estimatedMonthlySessions).toInt().toString();
      }

      // Clean notes for display
      _notesController.text = (g.notes ?? '')
          .replaceAll(RegExp(r'\[سعة:\s*\d+\]'), '')
          .replaceAll(RegExp(r'\[إنذار غياب:\s*\d+\]'), '')
          .replaceAll(RegExp(r'\[قاعة:\s*[^\]]+\]'), '')
          .replaceAll(RegExp(r'\[تنبيه مسبق:\s*\d+\]'), '')
          .trim();
    } else {
      _days = [const GroupDay(day: AppStrings.saturday, time: '17:00')];
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _priceController.dispose();
    _customLocationController.dispose();
    _sessionPriceController.dispose();
    _whatsappLinkController.dispose();
    _onlineMeetingUrlController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  void _addNewSubjectDialog() {
    final textController = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('إضافة مادة جديدة', style: GoogleFonts.changa(fontSize: 16)),
        content: TextField(
          controller: textController,
          textDirection: TextDirection.rtl,
          autofocus: true,
          decoration: const InputDecoration(
            hintText: 'اسم المادة (مثال: جيولوجيا)',
            labelText: 'المادة الجديدة',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('إلغاء'),
          ),
          ElevatedButton(
            onPressed: () async {
              final newSubject = textController.text.trim();
              if (newSubject.isNotEmpty) {
                await context.read<SettingsProvider>().addSubject(newSubject);
                setState(() {
                  _selectedSubject = newSubject;
                  _subjectError = false;
                });
                if (ctx.mounted) Navigator.pop(ctx);
              }
            },
            child: const Text('إضافة وتحديد'),
          ),
        ],
      ),
    );
  }

  bool _isFormDirty() {
    if (isEditing) {
      final g = widget.group!;
      return _nameController.text.trim() != g.name ||
          _priceController.text.trim() != g.monthlyPrice.toInt().toString() ||
          _type != g.type ||
          _selectedSubject != g.subject ||
          _status != g.status ||
          _paymentMode != g.paymentMode;
    }
    return _nameController.text.trim().isNotEmpty ||
        _priceController.text.trim().isNotEmpty ||
        _customLocationController.text.trim().isNotEmpty;
  }

  Future<bool> _handlePopScope() async {
    if (!_isFormDirty() || _saving) return true;
    final confirmed = await ConfirmationDialog.show(
      context,
      title: 'تراجع عن التعديلات؟',
      message: 'لديك بيانات غير محفوظة للمجموعة، هل أنت متأكد من الخروج دون حفظ؟',
      confirmLabel: 'تراجع وخروج',
      danger: true,
    );
    return confirmed ?? false;
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final mySubjects = context.watch<SettingsProvider>().mySubjects;

    if (_selectedSubject == null && mySubjects.isNotEmpty && !isEditing) {
      _selectedSubject = mySubjects.first;
    }

    // Auto calculate per session price based on configured schedule days (fallback 8 when empty)
    final monthlyPrice = double.tryParse(_priceController.text) ?? 0;
    final sessionsCount = _estimatedMonthlySessions;
    final perSessionPrice = (sessionsCount > 0 && monthlyPrice > 0)
        ? (monthlyPrice / sessionsCount)
        : 0.0;

    final groupFormStyle = context.watch<SettingsProvider>().groupFormStyle;

    return PopScope(
      canPop: !_isFormDirty() || _saving,
      onPopInvokedWithResult: (didPop, result) async {
        if (didPop) return;
        final shouldPop = await _handlePopScope();
        if (shouldPop && context.mounted) {
          Navigator.pop(context);
        }
      },
      child: Scaffold(
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        appBar: AppBar(
          title: Text(
            isEditing ? 'تعديل المجموعة' : 'إضافة مجموعة جديدة',
            style: GoogleFonts.changa(fontSize: 18, fontWeight: FontWeight.bold),
          ),
        ),
        body: Form(
          key: _formKey,
          child: groupFormStyle == 'compact'
              ? _buildCompactForm(isDark, mySubjects, perSessionPrice)
              : _buildClassicForm(isDark, mySubjects, perSessionPrice),
        ),
        bottomNavigationBar: _buildStickyBottomActionBar(isDark),
      ),
    );
  }

  Widget _buildClassicForm(bool isDark, List<String> mySubjects, double perSessionPrice) {
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        // 1. Group Name
        _section('اسم المجموعة *'),
        _buildTextField(
          controller: _nameController,
          label: 'اسم المجموعة',
          hint: 'مثال: ثانوية عامة - سنتر النور',
          icon: Icons.drive_file_rename_outline,
          validator: (v) => AppValidators.required(v, 'اسم المجموعة'),
        ),

        const SizedBox(height: 20),

        // 2. Mandatory Subject Selection
        Row(
          children: [
            _section('المادة الدراسية * (إجباري)'),
            if (_subjectError)
              Padding(
                padding: const EdgeInsets.only(right: 8, bottom: 8),
                child: Text(
                  'يرجى تحديد مادة',
                  style: GoogleFonts.alexandria(color: AppColors.red, fontSize: 12, fontWeight: FontWeight.bold),
                ),
              ),
          ],
        ),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Theme.of(context).cardColor,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: _subjectError
                  ? AppColors.red
                  : (isDark ? AppColors.darkBorder : AppColors.border),
              width: _subjectError ? 1.5 : 1,
            ),
          ),
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              ...mySubjects.map((s) {
                final isSelected = _selectedSubject == s;
                return FilterChip(
                  label: Text(s),
                  selected: isSelected,
                  onSelected: (selected) {
                    setState(() {
                      _selectedSubject = selected ? s : null;
                      if (selected) _subjectError = false;
                    });
                  },
                  selectedColor: isDark ? AppColors.darkPrimary : AppColors.primary,
                  checkmarkColor: Theme.of(context).colorScheme.onPrimary,
                  backgroundColor: isDark ? AppColors.darkSurface : AppColors.chipTeal,
                  labelStyle: GoogleFonts.alexandria(
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                    color: isSelected
                        ? Theme.of(context).colorScheme.onPrimary
                        : (isDark ? AppColors.darkText : AppColors.chipTealText),
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                );
              }),
              ActionChip(
                avatar: Icon(Icons.add_rounded, size: 16, color: isDark ? AppColors.darkPrimary : AppColors.primary),
                label: Text('مادة جديدة', style: GoogleFonts.alexandria(fontWeight: FontWeight.bold, color: isDark ? AppColors.darkPrimary : AppColors.primary)),
                backgroundColor: isDark ? AppColors.darkSurface : Colors.white,
                side: BorderSide(color: isDark ? AppColors.darkPrimary : AppColors.primary),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                onPressed: _addNewSubjectDialog,
              ),
            ],
          ),
        ),

        const SizedBox(height: 20),

        // ── Section Divider: Location ──
        _sectionDivider('المكان والنوع', isDark),
        const SizedBox(height: 12),

        // 3. Type Selector (سنتر / أونلاين / أخرى)
        _section('نوع المجموعة / المكان'),
        _buildTypeSelector(isDark),

        if (_type == GroupType.other) ...[
          const SizedBox(height: 12),
          _buildTextField(
            controller: _customLocationController,
            label: 'حدد المكان أو نوع المجموعة',
            hint: 'مثال: درس خصوصي بالمنزل / أكاديمية / مكتبة...',
            icon: Icons.location_on_outlined,
          ),
        ],

        if (_type == GroupType.online) ...[
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: (isDark ? AppColors.darkPrimary : AppColors.primary).withValues(alpha: isDark ? 0.12 : 0.08),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: (isDark ? AppColors.darkPrimary : AppColors.primary).withValues(alpha: 0.2),
              ),
            ),
            child: Row(
              children: [
                Icon(
                  Icons.videocam_rounded,
                  color: isDark ? AppColors.darkPrimary : AppColors.primary,
                  size: 20,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'مجموعة أونلاين - يمكنك مشاركة رابط الحصة عبر جروب الواتساب',
                    style: GoogleFonts.alexandria(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: isDark ? AppColors.darkText : AppColors.primary,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],

        const SizedBox(height: 20),

        // ── Section Divider: Schedule & Payment ──
        _sectionDivider('المواعيد والمالية', isDark),
        const SizedBox(height: 12),

        // 4. Payment Mode & Pricing
        _section('نظام الدفع والمصروفات *'),
        _buildPaymentModeSelector(isDark),
        const SizedBox(height: 12),

        if (_paymentMode == 'monthly') ...[
          _buildTextField(
            controller: _priceController,
            label: 'السعر الشهري للطالب (جنيه) *',
            hint: 'مثال: 180',
            icon: Icons.payments_outlined,
            keyboardType: TextInputType.number,
            validator: (v) => _paymentMode == 'monthly' ? AppValidators.positiveNumber(v) : null,
            onChanged: (_) => setState(() {}),
          ),
        ] else ...[
          _buildTextField(
            controller: _sessionPriceController,
            label: 'سعر الحصة الواحدة للطالب (جنيه) *',
            hint: 'مثال: 25',
            icon: Icons.payments_outlined,
            keyboardType: TextInputType.number,
            validator: (v) => _paymentMode == 'per_session' ? AppValidators.positiveNumber(v) : null,
            onChanged: (_) => setState(() {}),
          ),
        ],

        const SizedBox(height: 20),

        // 5. Days & Times List
        _section('الأيام والمواعيد'),
        _buildSmartSchedulePresets(isDark),
        ..._buildDaysList(isDark),
        const SizedBox(height: 8),

        OutlinedButton.icon(
          onPressed: _addDay,
          icon: const Icon(Icons.add_rounded),
          label: Text('إضافة موعد آخر', style: GoogleFonts.alexandria(fontWeight: FontWeight.bold)),
          style: OutlinedButton.styleFrom(
            foregroundColor: Theme.of(context).primaryColor,
            side: BorderSide(color: Theme.of(context).primaryColor),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
        ),

        const SizedBox(height: 20),

        // 6. WhatsApp Group Link (رابط جروب الواتساب)
        _section('جروب الواتساب للمجموعة (اختياري)'),
        TextFormField(
          controller: _whatsappLinkController,
          textDirection: TextDirection.ltr,
          keyboardType: TextInputType.url,
          style: GoogleFonts.alexandria(fontSize: 14, fontWeight: FontWeight.w600),
          decoration: InputDecoration(
            labelText: 'رابط الانضمام لجروب الواتساب',
            hintText: 'https://chat.whatsapp.com/XXXXX',
            prefixIcon: Icon(
              Icons.chat_bubble_outline_rounded,
              color: isDark ? AppColors.darkPrimary : AppColors.primary,
            ),
          ),
        ),

        const SizedBox(height: 20),

        // ── Group Notes & Instructions ──
        _section('ملاحظات وتعليمات المجموعة (اختياري)'),
        _buildTextField(
          controller: _notesController,
          label: 'ملاحظات خاصة بالمجموعة',
          hint: 'مثال: مجموعة متفوقين - امتحان كل أسبوعين - القاعة 2 بالسنتر...',
          icon: Icons.sticky_note_2_outlined,
          maxLines: 2,
        ),

        if (isEditing) ...[
          const SizedBox(height: 20),
          _section('حالة المجموعة'),
          _buildStatusSelector(isDark),
        ],

        const SizedBox(height: 16),
      ],
    );
  }

  Widget _buildCompactForm(bool isDark, List<String> mySubjects, double perSessionPrice) {
    return ListView(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      children: [
        // 1. بطاقة الهوية الأكاديمية (الاسم + المادة + المرحلة)
        _cardContainer(
          isDark: isDark,
          title: 'البيانات الأساسية للمجموعة',
          children: [
            _buildTextField(
              controller: _nameController,
              label: 'اسم المجموعة *',
              hint: 'مثال: ثانوية عامة - سنتر النور',
              icon: Icons.drive_file_rename_outline,
              validator: (v) => AppValidators.required(v, 'اسم المجموعة'),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Text(
                  'المادة الدراسية: ',
                  style: GoogleFonts.alexandria(fontWeight: FontWeight.bold, fontSize: 13, color: isDark ? AppColors.darkText : AppColors.primary),
                ),
                if (_subjectError)
                  Text(' (يرجى التحديد)', style: GoogleFonts.alexandria(color: AppColors.red, fontSize: 11, fontWeight: FontWeight.bold)),
              ],
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                ...mySubjects.map((s) {
                  final isSelected = _selectedSubject == s;
                  return ChoiceChip(
                    label: Text(s, style: GoogleFonts.alexandria(fontSize: 12, fontWeight: isSelected ? FontWeight.bold : FontWeight.normal)),
                    selected: isSelected,
                    selectedColor: isDark ? AppColors.darkPrimary : AppColors.primary,
                    backgroundColor: isDark ? AppColors.darkSurface : AppColors.chipTeal,
                    labelStyle: TextStyle(
                      color: isSelected
                          ? Theme.of(context).colorScheme.onPrimary
                          : (isDark ? AppColors.darkText : AppColors.chipTealText),
                    ),
                    onSelected: (selected) {
                      setState(() {
                        _selectedSubject = selected ? s : null;
                        if (selected) _subjectError = false;
                      });
                    },
                  );
                }),
                ActionChip(
                  avatar: Icon(Icons.add_rounded, size: 14, color: isDark ? AppColors.darkPrimary : AppColors.primary),
                  label: Text('مادة جديدة', style: GoogleFonts.alexandria(fontSize: 12, fontWeight: FontWeight.bold, color: isDark ? AppColors.darkPrimary : AppColors.primary)),
                  onPressed: _addNewSubjectDialog,
                ),
              ],
            ),
          ],
        ),

        const SizedBox(height: 12),

        // 2. بطاقة المكان والنوع
        _cardContainer(
          isDark: isDark,
          title: 'نوع المجموعة والمكان',
          children: [
            _buildTypeSelector(isDark, isCompactCard: true),
            if (_type == GroupType.other) ...[
              const SizedBox(height: 10),
              _buildTextField(
                controller: _customLocationController,
                label: 'حدد المكان',
                hint: 'مثال: درس خصوصي بالمنزل...',
                icon: Icons.location_on_outlined,
              ),
            ],
            if (_type == GroupType.online) ...[
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: (isDark ? AppColors.darkPrimary : AppColors.primary).withValues(alpha: isDark ? 0.12 : 0.08),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: (isDark ? AppColors.darkPrimary : AppColors.primary).withValues(alpha: 0.2),
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.videocam_rounded,
                      color: isDark ? AppColors.darkPrimary : AppColors.primary,
                      size: 18,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'مجموعة أونلاين - مشاركة رابط الحصة عبر الواتساب',
                        style: GoogleFonts.alexandria(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: isDark ? AppColors.darkText : AppColors.primary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),

        const SizedBox(height: 12),

        // 3. بطاقة المصروفات ونظام الدفع
        _cardContainer(
          isDark: isDark,
          title: 'نظام الدفع والمصروفات',
          children: [
            _buildPaymentModeSelector(isDark, isCompactCard: true),
            const SizedBox(height: 12),
            if (_paymentMode == 'monthly')
              _buildTextField(
                controller: _priceController,
                label: 'السعر الشهري للطالب (جنيه) *',
                hint: 'مثال: 180',
                icon: Icons.payments_outlined,
                keyboardType: TextInputType.number,
                validator: (v) => _paymentMode == 'monthly' ? AppValidators.positiveNumber(v) : null,
                onChanged: (_) => setState(() {}),
              )
            else
              _buildTextField(
                controller: _sessionPriceController,
                label: 'سعر الحصة الواحدة للطالب (جنيه) *',
                hint: 'مثال: 25',
                icon: Icons.payments_outlined,
                keyboardType: TextInputType.number,
                validator: (v) => _paymentMode == 'per_session' ? AppValidators.positiveNumber(v) : null,
                onChanged: (_) => setState(() {}),
              ),
          ],
        ),

        const SizedBox(height: 12),

        // 4. بطاقة المواعيد والجدول
        _cardContainer(
          isDark: isDark,
          title: 'الأيام والمواعيد',
          children: [
            _buildSmartSchedulePresets(isDark),
            ..._buildDaysList(isDark),
            const SizedBox(height: 6),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: _addDay,
                icon: const Icon(Icons.add_rounded, size: 18),
                label: Text('إضافة موعد آخر', style: GoogleFonts.alexandria(fontWeight: FontWeight.bold, fontSize: 13)),
                style: OutlinedButton.styleFrom(
                  foregroundColor: Theme.of(context).primaryColor,
                  side: BorderSide(color: Theme.of(context).primaryColor),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  padding: const EdgeInsets.symmetric(vertical: 8),
                ),
              ),
            ),
          ],
        ),

        const SizedBox(height: 12),

        // 5. روابط وملاحظات
        _cardContainer(
          isDark: isDark,
          title: 'الواتساب والملاحظات',
          children: [
            TextFormField(
              controller: _whatsappLinkController,
              textDirection: TextDirection.ltr,
              keyboardType: TextInputType.url,
              style: GoogleFonts.alexandria(fontSize: 13, fontWeight: FontWeight.w600),
              decoration: InputDecoration(
                labelText: 'رابط جروب الواتساب (اختياري)',
                hintText: 'https://chat.whatsapp.com/...',
                prefixIcon: Icon(
                  Icons.chat_bubble_outline_rounded,
                  color: isDark ? AppColors.darkPrimary : AppColors.primary,
                ),
              ),
            ),
            const SizedBox(height: 10),
            _buildTextField(
              controller: _notesController,
              label: 'ملاحظات خاصة بالمجموعة (اختياري)',
              hint: 'مثال: مجموعة متفوقين - القاعة 2 بالسنتر...',
              icon: Icons.sticky_note_2_outlined,
              maxLines: 2,
            ),
            if (isEditing) ...[
              const SizedBox(height: 12),
              _buildStatusSelector(isDark),
            ],
          ],
        ),

        const SizedBox(height: 16),
      ],
    );
  }

  Widget _cardContainer({
    required bool isDark,
    required String title,
    required List<Widget> children,
  }) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isDark ? AppColors.darkBorder : AppColors.border,
          width: 1,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.2 : 0.03),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            title,
            style: GoogleFonts.changa(
              fontSize: 13.5,
              fontWeight: FontWeight.bold,
              color: isDark ? AppColors.darkText : AppColors.primary,
            ),
          ),
          const SizedBox(height: 10),
          ...children,
        ],
      ),
    );
  }

  Widget _buildStickyBottomActionBar(bool isDark) {
    return Container(
      decoration: BoxDecoration(
        color: Theme.of(context).scaffoldBackgroundColor,
        border: Border(
          top: BorderSide(
            color: isDark ? AppColors.darkBorder : AppColors.border.withValues(alpha: 0.6),
            width: 1,
          ),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.2 : 0.04),
            blurRadius: 8,
            offset: const Offset(0, -2),
          ),
        ],
      ),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: SafeArea(
        top: false,
        child: Row(
          children: [
            Expanded(
              flex: 1,
              child: AppButton(
                label: 'إلغاء',
                outlined: true,
                onPressed: () => Navigator.pop(context),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              flex: 2,
              child: AppButton(
                label: isEditing ? 'حفظ التعديلات' : 'إضافة المجموعة',
                loading: _saving,
                onPressed: _save,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _sectionDivider(String title, bool isDark) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkSurface : AppColors.primary.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isDark ? AppColors.darkBorder : AppColors.primary.withValues(alpha: 0.2),
        ),
      ),
      child: Text(
        title,
        style: GoogleFonts.changa(
          fontSize: 14,
          fontWeight: FontWeight.bold,
          color: isDark ? AppColors.darkText : AppColors.primary,
        ),
      ),
    );
  }

  Widget _buildPaymentModeSelector(bool isDark, {bool isCompactCard = false}) {
    final primaryColor = isDark ? AppColors.darkPrimary : AppColors.primary;
    final isMonthly = _paymentMode == 'monthly';
    final icon = isMonthly ? Icons.calendar_month_rounded : Icons.payments_outlined;
    final title = isMonthly ? 'اشتراك شهري' : 'دفع بالحصة';
    final subtitle = isMonthly ? 'مبلغ ثابت مقدماً بداية كل شهر' : 'محاسبة الطالب عن كل حصة يحضرها';
    final color = isMonthly ? primaryColor : (isDark ? AppColors.darkOrange : const Color(0xFFB45309));

    return InkWell(
      onTap: () => _showPaymentModeBottomSheet(isDark),
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: isCompactCard
            ? const EdgeInsets.symmetric(horizontal: 4, vertical: 8)
            : const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: isCompactCard ? Colors.transparent : Theme.of(context).cardColor,
          borderRadius: BorderRadius.circular(16),
          border: isCompactCard
              ? null
              : Border.all(
                  color: isDark ? AppColors.darkBorder : AppColors.border,
                  width: 1,
                ),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(9),
              decoration: BoxDecoration(
                color: color.withValues(alpha: isDark ? 0.14 : 0.09),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, size: 22, color: color),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: GoogleFonts.changa(
                      fontSize: 14.5,
                      fontWeight: FontWeight.bold,
                      color: isDark ? AppColors.darkText : AppColors.ink,
                    ),
                  ),
                  Text(
                    subtitle,
                    style: GoogleFonts.alexandria(
                      fontSize: 11.5,
                      color: isDark ? AppColors.darkMuted : AppColors.muted,
                    ),
                  ),
                ],
              ),
            ),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'تغيير',
                  style: GoogleFonts.alexandria(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: primaryColor,
                  ),
                ),
                const SizedBox(width: 2),
                Icon(Icons.keyboard_arrow_down_rounded, size: 18, color: primaryColor),
              ],
            ),
          ],
        ),
      ),
    );
  }

  void _showPaymentModeBottomSheet(bool isDark) {
    final primaryColor = isDark ? AppColors.darkPrimary : AppColors.primary;

    showModalBottomSheet(
      context: context,
      backgroundColor: Theme.of(context).cardColor,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetCtx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: (isDark ? AppColors.darkBorder : AppColors.border).withValues(alpha: 0.8),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  'طريقة ونظام الدفع',
                  style: GoogleFonts.changa(fontSize: 17, fontWeight: FontWeight.bold),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 4),
                Text(
                  'اختر كيفية محاسبة الطلاب في هذه المجموعة',
                  style: GoogleFonts.alexandria(
                    fontSize: 12.5,
                    color: isDark ? AppColors.darkMuted : AppColors.muted,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 20),
                _buildBottomSheetOptionTile(
                  title: 'اشتراك شهري',
                  subtitle: 'تحصيل مبلغ ثابت مقدماً بداية كل شهر (مثل: ١٨٠ ج.م/شهر)',
                  icon: Icons.calendar_month_rounded,
                  iconColor: primaryColor,
                  isSelected: _paymentMode == 'monthly',
                  isDark: isDark,
                  onTap: () {
                    setState(() => _paymentMode = 'monthly');
                    Navigator.pop(sheetCtx);
                  },
                ),
                const SizedBox(height: 10),
                _buildBottomSheetOptionTile(
                  title: 'دفع بالحصة',
                  subtitle: 'محاسبة الطالب عن كل حصة يحضرها فعلياً (مثل: ٢٥ ج.م/حصة)',
                  icon: Icons.payments_outlined,
                  iconColor: isDark ? AppColors.darkOrange : const Color(0xFFB45309),
                  isSelected: _paymentMode == 'per_session',
                  isDark: isDark,
                  onTap: () {
                    setState(() => _paymentMode = 'per_session');
                    Navigator.pop(sheetCtx);
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _section(String label) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(
        label,
        style: GoogleFonts.changa(
          fontWeight: FontWeight.bold,
          fontSize: 14,
          color: isDark ? AppColors.darkText : AppColors.primary,
        ),
      ),
    );
  }

  Widget _buildTypeSelector(bool isDark, {bool isCompactCard = false}) {
    final primaryColor = isDark ? AppColors.darkPrimary : AppColors.primary;
    final (IconData icon, String title, String subtitle, Color color) = switch (_type) {
      GroupType.center => (
        Icons.domain_rounded,
        'سنتر تعليمي',
        'قاعة أو سنتر دراسي بحضور الطلاب',
        primaryColor,
      ),
      GroupType.online => (
        Icons.videocam_rounded,
        'أونلاين',
        'حصص افتراضية عن بُعد عبر الإنترنت',
        isDark ? const Color(0xFF60A5FA) : const Color(0xFF2563EB),
      ),
      GroupType.other => (
        Icons.home_work_rounded,
        'مكان آخر / برايفت',
        'درس خصوصي أو مكان مخصص',
        isDark ? AppColors.darkOrange : const Color(0xFFD97706),
      ),
    };

    return InkWell(
      onTap: () => _showLocationBottomSheet(isDark),
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: isCompactCard
            ? const EdgeInsets.symmetric(horizontal: 4, vertical: 8)
            : const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: isCompactCard ? Colors.transparent : Theme.of(context).cardColor,
          borderRadius: BorderRadius.circular(16),
          border: isCompactCard
              ? null
              : Border.all(
                  color: isDark ? AppColors.darkBorder : AppColors.border,
                  width: 1,
                ),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(9),
              decoration: BoxDecoration(
                color: color.withValues(alpha: isDark ? 0.14 : 0.09),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, size: 22, color: color),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: GoogleFonts.changa(
                      fontSize: 14.5,
                      fontWeight: FontWeight.bold,
                      color: isDark ? AppColors.darkText : AppColors.ink,
                    ),
                  ),
                  Text(
                    subtitle,
                    style: GoogleFonts.alexandria(
                      fontSize: 11.5,
                      color: isDark ? AppColors.darkMuted : AppColors.muted,
                    ),
                  ),
                ],
              ),
            ),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'تغيير',
                  style: GoogleFonts.alexandria(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: primaryColor,
                  ),
                ),
                const SizedBox(width: 2),
                Icon(Icons.keyboard_arrow_down_rounded, size: 18, color: primaryColor),
              ],
            ),
          ],
        ),
      ),
    );
  }

  void _showLocationBottomSheet(bool isDark) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Theme.of(context).cardColor,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetCtx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: (isDark ? AppColors.darkBorder : AppColors.border).withValues(alpha: 0.8),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  'مكان ونوع المجموعة',
                  style: GoogleFonts.changa(fontSize: 17, fontWeight: FontWeight.bold),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 4),
                Text(
                  'اختر المكان الذي تقام فيه حصص هذه المجموعة',
                  style: GoogleFonts.alexandria(
                    fontSize: 12.5,
                    color: isDark ? AppColors.darkMuted : AppColors.muted,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 20),
                _buildBottomSheetOptionTile(
                  title: 'سنتر تعليمي',
                  subtitle: 'قاعة أو سنتر دراسي بحضور الطلاب',
                  icon: Icons.domain_rounded,
                  iconColor: isDark ? AppColors.darkPrimary : AppColors.primary,
                  isSelected: _type == GroupType.center,
                  isDark: isDark,
                  onTap: () {
                    setState(() => _type = GroupType.center);
                    Navigator.pop(sheetCtx);
                  },
                ),
                const SizedBox(height: 10),
                _buildBottomSheetOptionTile(
                  title: 'أونلاين',
                  subtitle: 'حصص افتراضية عبر Zoom أو Teams أو Meet',
                  icon: Icons.videocam_rounded,
                  iconColor: isDark ? const Color(0xFF60A5FA) : const Color(0xFF2563EB),
                  isSelected: _type == GroupType.online,
                  isDark: isDark,
                  onTap: () {
                    setState(() => _type = GroupType.online);
                    Navigator.pop(sheetCtx);
                  },
                ),
                const SizedBox(height: 10),
                _buildBottomSheetOptionTile(
                  title: 'مكان آخر / برايفت',
                  subtitle: 'درس خصوصي بالمنزل، أكاديمية، أو مقر مخصص',
                  icon: Icons.home_work_rounded,
                  iconColor: isDark ? AppColors.darkOrange : const Color(0xFFD97706),
                  isSelected: _type == GroupType.other,
                  isDark: isDark,
                  onTap: () {
                    setState(() => _type = GroupType.other);
                    Navigator.pop(sheetCtx);
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildBottomSheetOptionTile({
    required String title,
    required String subtitle,
    required IconData icon,
    required Color iconColor,
    required bool isSelected,
    required bool isDark,
    required VoidCallback onTap,
  }) {
    final primaryColor = isDark ? AppColors.darkPrimary : AppColors.primary;
    final cardBorder = isDark ? AppColors.darkBorder : AppColors.border;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: isSelected
              ? primaryColor.withValues(alpha: isDark ? 0.12 : 0.06)
              : (isDark ? AppColors.darkSurface : Theme.of(context).scaffoldBackgroundColor),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isSelected ? primaryColor : cardBorder,
            width: isSelected ? 1.5 : 1.0,
          ),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: iconColor.withValues(alpha: isDark ? 0.14 : 0.09),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, color: iconColor, size: 22),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: GoogleFonts.changa(
                      fontSize: 14.5,
                      fontWeight: FontWeight.bold,
                      color: isSelected
                          ? (isDark ? Colors.white : AppColors.primary)
                          : (isDark ? AppColors.darkText : AppColors.ink),
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: GoogleFonts.alexandria(
                      fontSize: 12,
                      color: isDark ? AppColors.darkMuted : AppColors.muted,
                    ),
                  ),
                ],
              ),
            ),
            if (isSelected)
              Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: primaryColor,
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.check, size: 14, color: Colors.white),
              )
            else
              Icon(
                Icons.radio_button_unchecked,
                size: 20,
                color: cardBorder,
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatusSelector(bool isDark) {
    return Row(
      children: GroupStatus.values.map((s) {
        final selected = _status == s;
        final isAct = s == GroupStatus.active;
        final color = isAct
            ? (isDark ? AppColors.darkPrimary : AppColors.green)
            : (isDark ? AppColors.darkMuted : AppColors.muted);
        return Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: InkWell(
              onTap: () => setState(() => _status = s),
              borderRadius: BorderRadius.circular(14),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                padding: const EdgeInsets.symmetric(vertical: 12),
                decoration: BoxDecoration(
                  color: selected
                      ? color
                      : (Theme.of(context).cardColor),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: selected
                        ? color
                        : (isDark ? AppColors.darkBorder : AppColors.border),
                    width: selected ? 2 : 1,
                  ),
                ),
                child: Center(
                  child: Text(
                    s.label,
                    style: GoogleFonts.changa(
                      fontWeight: FontWeight.bold,
                      color: selected
                          ? Colors.white
                          : (isDark ? AppColors.darkMuted : AppColors.muted),
                      fontSize: 13,
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      }).toList(),
    );
  }

  String _getSmartPairedDay(String primaryDay) {
    switch (primaryDay) {
      case 'السبت':
        return 'الثلاثاء';
      case 'الأحد':
        return 'الأربعاء';
      case 'الاثنين':
        return 'الخميس';
      case 'الثلاثاء':
        return 'السبت';
      case 'الأربعاء':
        return 'الأحد';
      case 'الخميس':
        return 'الاثنين';
      case 'الجمعة':
        return 'الثلاثاء';
      default:
        return 'الثلاثاء';
    }
  }

  String _getSmartThirdDay(String firstDay, String secondDay) {
    if ((firstDay == 'السبت' && secondDay == 'الثلاثاء') || (firstDay == 'الثلاثاء' && secondDay == 'السبت')) {
      return 'الخميس';
    }
    if ((firstDay == 'السبت' && secondDay == 'الاثنين') || (firstDay == 'الاثنين' && secondDay == 'السبت')) {
      return 'الأربعاء';
    }
    if ((firstDay == 'الأحد' && secondDay == 'الأربعاء') || (firstDay == 'الأربعاء' && secondDay == 'الأحد')) {
      return 'الجمعة';
    }
    if ((firstDay == 'الأحد' && secondDay == 'الثلاثاء') || (firstDay == 'الثلاثاء' && secondDay == 'الأحد')) {
      return 'الخميس';
    }
    return 'السبت';
  }

  void _onDayChanged(int index, String newDay) {
    if (index == 0) {
      final oldDay = _days[0].day;
      _days[0] = GroupDay(day: newDay, time: _days[0].time, durationMinutes: _days[0].durationMinutes);

      // If Day 2 exists and was paired with oldDay, automatically adjust it to the smart pair of newDay
      if (_days.length >= 2) {
        final expectedOldSecond = _getSmartPairedDay(oldDay);
        if (_days[1].day == expectedOldSecond) {
          _days[1] = GroupDay(day: _getSmartPairedDay(newDay), time: _days[1].time, durationMinutes: _days[1].durationMinutes);
        }
      }
    } else {
      _days[index] = GroupDay(day: newDay, time: _days[index].time, durationMinutes: _days[index].durationMinutes);
    }
    setState(() {});
  }

  void _applySchedulePreset(List<String> daysList) {
    final baseTime = _days.isNotEmpty ? _days[0].time : '17:00';
    final baseDuration = _days.isNotEmpty ? _days[0].durationMinutes : 60;
    setState(() {
      _days = daysList.map((d) => GroupDay(day: d, time: baseTime, durationMinutes: baseDuration)).toList();
    });
    AppToast.showSuccess(
      context,
      'تم تطبيق جدول (${daysList.join(' + ')}) بتوقيت ${ArabicNumbers.formatTime12(baseTime)}',
      belowAppBar: true,
    );
  }

  Widget _buildSmartSchedulePresets(bool isDark) {
    final presets = [
      {'label': 'السبت والثلاثاء', 'days': ['السبت', 'الثلاثاء']},
      {'label': 'الأحد والأربعاء', 'days': ['الأحد', 'الأربعاء']},
      {'label': 'الاثنين والخميس', 'days': ['الاثنين', 'الخميس']},
      {'label': 'سبت + اثنين + أربعاء', 'days': ['السبت', 'الاثنين', 'الأربعاء']},
      {'label': 'أحد + ثلاثاء + خميس', 'days': ['الأحد', 'الثلاثاء', 'الخميس']},
      {'label': 'حصة واحدة (السبت)', 'days': ['السبت']},
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(Icons.schedule_rounded, size: 16, color: isDark ? AppColors.darkMuted : AppColors.muted),
            const SizedBox(width: 6),
            Text(
              'مواعيد شائعة:',
              style: GoogleFonts.alexandria(
                fontSize: 12,
                fontWeight: FontWeight.bold,
                color: isDark ? AppColors.darkMuted : AppColors.muted,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: presets.map((p) {
              final daysList = p['days'] as List<String>;
              final isCurrent = _days.length == daysList.length &&
                  _days.asMap().entries.every((e) => e.value.day == daysList[e.key]);

              return Padding(
                padding: const EdgeInsetsDirectional.only(end: 8),
                child: ActionChip(
                  label: Text(p['label'] as String),
                  backgroundColor: isCurrent
                      ? (isDark ? AppColors.darkPrimary : AppColors.primary)
                      : (isDark ? AppColors.darkSurface : Theme.of(context).cardColor),
                  labelStyle: GoogleFonts.alexandria(
                    fontSize: 11.5,
                    fontWeight: isCurrent ? FontWeight.bold : FontWeight.w600,
                    color: isCurrent
                        ? Colors.white
                        : (isDark ? AppColors.darkText : AppColors.ink),
                  ),
                  side: BorderSide(
                    color: isCurrent
                        ? (isDark ? AppColors.darkPrimary : AppColors.primary)
                        : (isDark ? AppColors.darkBorder : AppColors.border),
                  ),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  onPressed: () => _applySchedulePreset(daysList),
                ),
              );
            }).toList(),
          ),
        ),
        const SizedBox(height: 12),
      ],
    );
  }

  bool _hasIntraGroupConflict(int index) {
    if (index >= _days.length) return false;
    final target = _days[index];
    for (int j = 0; j < _days.length; j++) {
      if (j == index) continue;
      final other = _days[j];
      if (target.day == other.day) {
        if (target.time == other.time || target.overlapsWith(other)) {
          return true;
        }
      }
    }
    return false;
  }

  List<String> _findConflictsForDay(GroupDay day) {
    final groupsP = context.read<GroupsProvider>();
    final currentGroupId = widget.group?.id;
    final conflicts = <String>[];

    for (final other in groupsP.groups) {
      if (other.id == currentGroupId || other.status != GroupStatus.active) continue;
      for (final otherDay in other.days) {
        if (day.overlapsWith(otherDay)) {
          conflicts.add('${other.name} (${otherDay.day} ${ArabicNumbers.formatTime12(otherDay.time)})');
        }
      }
    }
    return conflicts;
  }

  List<Widget> _buildDaysList(bool isDark) {
    final primaryColor = isDark ? AppColors.darkPrimary : AppColors.primary;
    final amberColor = isDark ? AppColors.darkOrange : AppColors.orange;

    return _days.asMap().entries.map((entry) {
      final i = entry.key;
      final day = entry.value;
      final externalConflicts = _findConflictsForDay(day);
      final hasInternalConflict = _hasIntraGroupConflict(i);
      final hasAnyConflict = externalConflicts.isNotEmpty || hasInternalConflict;

      final cardBorderColor = hasAnyConflict
          ? amberColor.withValues(alpha: 0.6)
          : (isDark ? AppColors.darkBorder : AppColors.border);

      return Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Theme.of(context).cardColor,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: cardBorderColor,
            width: hasAnyConflict ? 1.5 : 1,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Row 1: Expanded Day dropdown + borderless delete button
            Row(
              children: [
                Expanded(
                  child: DropdownButtonFormField<String>(
                    initialValue: day.day,
                    isExpanded: true,
                    decoration: InputDecoration(
                      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      prefixIcon: Icon(Icons.calendar_today_outlined, size: 17, color: primaryColor),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: BorderSide(color: isDark ? AppColors.darkBorder : AppColors.border),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: BorderSide(color: isDark ? AppColors.darkBorder : AppColors.border),
                      ),
                    ),
                    items: AppStrings.arabicDays
                        .map((d) => DropdownMenuItem(
                              value: d,
                              child: Text(
                                d,
                                style: GoogleFonts.alexandria(fontSize: 13, fontWeight: FontWeight.bold),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ))
                        .toList(),
                    onChanged: (v) {
                      if (v != null) {
                        _onDayChanged(i, v);
                      }
                    },
                  ),
                ),
                if (_days.length > 1) ...[
                  const SizedBox(width: 8),
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    splashRadius: 20,
                    tooltip: 'حذف الموعد',
                    icon: Icon(
                      Icons.close_rounded,
                      color: isDark ? AppColors.darkRed : AppColors.red.withValues(alpha: 0.8),
                      size: 20,
                    ),
                    onPressed: () => setState(() => _days.removeAt(i)),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 10),
            // Row 2: Equal-width Time picker (50%) & Duration picker (50%)
            Row(
              children: [
                Expanded(
                  child: InkWell(
                    onTap: () => _pickTime(i, day.time),
                    borderRadius: BorderRadius.circular(10),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 11),
                      decoration: BoxDecoration(
                        color: isDark ? AppColors.darkCard : const Color(0xFFF7F9FA),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: isDark ? AppColors.darkBorder : AppColors.border),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.access_time_rounded, size: 16, color: primaryColor),
                          const SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              ArabicNumbers.formatTime12(day.time),
                              style: GoogleFonts.alexandria(fontWeight: FontWeight.bold, fontSize: 12.5),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: DropdownButtonFormField<int>(
                    initialValue: [30, 45, 60, 75, 90, 120, 150, 180].contains(day.durationMinutes) ? day.durationMinutes : 60,
                    isExpanded: true,
                    decoration: InputDecoration(
                      contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
                      prefixIcon: Icon(Icons.hourglass_bottom_rounded, size: 16, color: primaryColor),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: BorderSide(color: isDark ? AppColors.darkBorder : AppColors.border),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: BorderSide(color: isDark ? AppColors.darkBorder : AppColors.border),
                      ),
                    ),
                    items: const [
                      DropdownMenuItem(value: 30, child: Text('٣٠ دقيقة', style: TextStyle(fontSize: 12), overflow: TextOverflow.ellipsis)),
                      DropdownMenuItem(value: 45, child: Text('٤٥ دقيقة', style: TextStyle(fontSize: 12), overflow: TextOverflow.ellipsis)),
                      DropdownMenuItem(value: 60, child: Text('ساعة واحدة', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold), overflow: TextOverflow.ellipsis)),
                      DropdownMenuItem(value: 75, child: Text('ساعة وربع', style: TextStyle(fontSize: 12), overflow: TextOverflow.ellipsis)),
                      DropdownMenuItem(value: 90, child: Text('ساعة ونصف', style: TextStyle(fontSize: 12), overflow: TextOverflow.ellipsis)),
                      DropdownMenuItem(value: 120, child: Text('ساعتان', style: TextStyle(fontSize: 12), overflow: TextOverflow.ellipsis)),
                      DropdownMenuItem(value: 150, child: Text('ساعتان ونصف', style: TextStyle(fontSize: 12), overflow: TextOverflow.ellipsis)),
                      DropdownMenuItem(value: 180, child: Text('٣ ساعات', style: TextStyle(fontSize: 12), overflow: TextOverflow.ellipsis)),
                    ],
                    onChanged: (dur) {
                      if (dur != null) {
                        setState(() => _days[i] = GroupDay(day: day.day, time: day.time, durationMinutes: dur));
                      }
                    },
                  ),
                ),
              ],
            ),
            // Borderless soft-tinted inline conflict notices (no double borders)
            if (hasInternalConflict) ...[
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                decoration: BoxDecoration(
                  color: amberColor.withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  children: [
                    Icon(Icons.warning_amber_rounded, size: 16, color: amberColor),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'تحذير: موعد مكرر أو متداخل في نفس اليوم (${day.day}) بنفس التوقيت!',
                        style: GoogleFonts.alexandria(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: isDark ? const Color(0xFFFDE68A) : const Color(0xFF92400E),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            if (externalConflicts.isNotEmpty) ...[
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                decoration: BoxDecoration(
                  color: amberColor.withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  children: [
                    Icon(Icons.warning_amber_rounded, size: 16, color: amberColor),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'يوجد تعارض في الموعد مع مجموعات أخرى: ${externalConflicts.join('، ')}',
                        style: GoogleFonts.alexandria(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: isDark ? const Color(0xFFFDE68A) : const Color(0xFF92400E),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      );
    }).toList();
  }

  Widget _buildTextField({
    required TextEditingController controller,
    required String label,
    required String hint,
    required IconData icon,
    TextInputType keyboardType = TextInputType.text,
    int maxLines = 1,
    String? Function(String?)? validator,
    void Function(String)? onChanged,
  }) {
    return TextFormField(
      controller: controller,
      keyboardType: keyboardType,
      maxLines: maxLines,
      inputFormatters: keyboardType == TextInputType.number || keyboardType == TextInputType.phone
          ? [FilteringTextInputFormatter.allow(RegExp(r'[0-9.]'))]
          : null,
      textDirection: TextDirection.rtl,
      style: GoogleFonts.alexandria(fontSize: 14, fontWeight: FontWeight.w600),
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        prefixIcon: Icon(icon, color: AppColors.primary),
      ),
      validator: validator,
      onChanged: onChanged,
    );
  }

  Future<void> _pickTime(int index, String currentTime) async {
    final parts = currentTime.split(':');
    final h = int.tryParse(parts[0]) ?? 17;
    final m = int.tryParse(parts[1]) ?? 0;
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: h, minute: m),
      builder: (ctx, child) => MediaQuery(
        data: MediaQuery.of(ctx).copyWith(alwaysUse24HourFormat: false),
        child: Directionality(textDirection: TextDirection.rtl, child: child!),
      ),
    );
    if (picked != null) {
      final newTime = '${picked.hour.toString().padLeft(2, '0')}:${picked.minute.toString().padLeft(2, '0')}';
      setState(() {
        _days[index] = GroupDay(
          day: _days[index].day,
          time: newTime,
          durationMinutes: _days[index].durationMinutes,
        );
      });
    }
  }

  void _addDay() {
    setState(() {
      if (_days.isEmpty) {
        _days.add(const GroupDay(day: AppStrings.saturday, time: '17:00', durationMinutes: 60));
      } else if (_days.length == 1) {
        final first = _days[0];
        final paired = _getSmartPairedDay(first.day);
        _days.add(GroupDay(day: paired, time: first.time, durationMinutes: first.durationMinutes));
      } else if (_days.length == 2) {
        final third = _getSmartThirdDay(_days[0].day, _days[1].day);
        _days.add(GroupDay(day: third, time: _days[0].time, durationMinutes: _days[0].durationMinutes));
      } else {
        _days.add(GroupDay(day: AppStrings.saturday, time: _days[0].time, durationMinutes: _days[0].durationMinutes));
      }
    });
  }

  Future<void> _save() async {
    // 1. Mandatory subject check
    if (_selectedSubject == null || _selectedSubject!.trim().isEmpty) {
      setState(() => _subjectError = true);
      AppToast.showWarning(
        context,
        'يرجى اختيار المادة الدراسية للمجموعة',
        belowAppBar: true,
      );
      return;
    }

    if (!_formKey.currentState!.validate()) return;
    if (_days.isEmpty) {
      AppToast.showWarning(
        context,
        'أضف موعد واحد على الأقل',
        belowAppBar: true,
      );
      return;
    }

    // 2. Check for intra-group duplicate / same day & time conflicts
    final intraConflicts = <String>[];
    for (int i = 0; i < _days.length; i++) {
      for (int j = i + 1; j < _days.length; j++) {
        if (_days[i].day == _days[j].day) {
          if (_days[i].time == _days[j].time || _days[i].overlapsWith(_days[j])) {
            intraConflicts.add('${_days[i].day} (تكرار نفس الموعد: ${ArabicNumbers.formatTime12(_days[i].time)})');
          }
        }
      }
    }

    if (intraConflicts.isNotEmpty) {
      final proceed = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: Row(
            children: [
              const Icon(Icons.warning_amber_rounded, color: Color(0xFFD97706), size: 24),
              const SizedBox(width: 8),
              Text(
                'تحذير: تكرار موعد في نفس اليوم',
                style: GoogleFonts.changa(fontWeight: FontWeight.bold, fontSize: 16, color: const Color(0xFFD97706)),
              ),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'تم رصد مواعيد متكررة بنفس التوقيت لنفس المجموعة:',
                style: GoogleFonts.alexandria(fontSize: 13),
              ),
              const SizedBox(height: 8),
              ...intraConflicts.map((c) => Padding(
                padding: const EdgeInsets.symmetric(vertical: 2),
                child: Row(
                  children: [
                    const Icon(Icons.circle, size: 6, color: Color(0xFFD97706)),
                    const SizedBox(width: 6),
                    Expanded(child: Text(c, style: GoogleFonts.alexandria(fontSize: 12, fontWeight: FontWeight.bold))),
                  ],
                ),
              )),
              const SizedBox(height: 12),
              Text(
                'يرجى التأكد من المواعيد، هل ترغب في المتابعة والحفظ؟',
                style: GoogleFonts.alexandria(fontSize: 12.5, color: Theme.of(ctx).colorScheme.onSurfaceVariant),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text('تعديل المواعيد', style: GoogleFonts.alexandria(fontWeight: FontWeight.bold)),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFD97706),
                foregroundColor: Colors.white,
              ),
              onPressed: () => Navigator.pop(ctx, true),
              child: Text('متابعة وحفظ', style: GoogleFonts.alexandria(fontWeight: FontWeight.bold)),
            ),
          ],
        ),
      );

      if (proceed != true) return;
    }

    if (!mounted) return;

    // 3. Check for external group schedule conflicts
    final allConflicts = <String>[];
    for (final d in _days) {
      final conf = _findConflictsForDay(d);
      if (conf.isNotEmpty) {
        allConflicts.addAll(conf);
      }
    }

    if (allConflicts.isNotEmpty) {
      final proceed = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: Text(
            'تحذير تعارض المواعيد',
            style: GoogleFonts.changa(fontWeight: FontWeight.bold, color: AppColors.orange),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'تم رصد تعارض في المواعيد مع المجموعات التالية:',
                style: GoogleFonts.alexandria(fontSize: 13),
              ),
              const SizedBox(height: 8),
              ...allConflicts.map((c) => Padding(
                padding: const EdgeInsets.symmetric(vertical: 2),
                child: Row(
                  children: [
                    const Icon(Icons.circle, size: 6, color: AppColors.orange),
                    const SizedBox(width: 6),
                    Expanded(child: Text(c, style: GoogleFonts.alexandria(fontSize: 12, fontWeight: FontWeight.bold))),
                  ],
                ),
              )),
              const SizedBox(height: 12),
              Text(
                'هل أنت متأكد من حفظ المجموعة في نفس التوقيت؟',
                style: GoogleFonts.alexandria(fontSize: 12.5, color: Theme.of(ctx).colorScheme.onSurfaceVariant),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text('تعديل الموعد', style: GoogleFonts.alexandria()),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.orange,
                foregroundColor: Colors.white,
              ),
              onPressed: () => Navigator.pop(ctx, true),
              child: Text('متابعة وحفظ', style: GoogleFonts.alexandria(fontWeight: FontWeight.bold)),
            ),
          ],
        ),
      );

      if (proceed != true) return;
    }

    if (!mounted) return;
    setState(() => _saving = true);
    try {
      final provider = context.read<GroupsProvider>();

      final monthlyPriceVal = double.tryParse(_priceController.text) ?? 0;
      final sessionsCountVal = _estimatedMonthlySessions;

      double sessionPriceVal = 0;
      if (sessionsCountVal > 0 && monthlyPriceVal > 0) {
        sessionPriceVal = monthlyPriceVal / sessionsCountVal;
      }
      if (_paymentMode == 'per_session') {
        sessionPriceVal = double.tryParse(_sessionPriceController.text) ?? sessionPriceVal;
      }

      final settingsP = context.read<SettingsProvider>();
      final finalSubject = (_selectedSubject != null && _selectedSubject!.trim().isNotEmpty)
          ? _selectedSubject!.trim()
          : (settingsP.mySubjects.isNotEmpty ? settingsP.mySubjects.first : 'عام');

      final String finalNotes = _notesController.text.trim();

      final group = GroupModel(
        id: isEditing ? widget.group!.id : _uuid.v4(),
        name: _nameController.text.trim(),
        type: _type,
        subject: finalSubject,
        notes: finalNotes.isEmpty ? null : finalNotes,
        days: _days,
        paymentMode: _paymentMode,
        monthlyPrice: _paymentMode == 'monthly'
            ? monthlyPriceVal
            : (sessionPriceVal * sessionsCountVal),
        sessionPrice: _paymentMode == 'per_session'
            ? (double.tryParse(_sessionPriceController.text) ?? sessionPriceVal)
            : sessionPriceVal,
        whatsappLink: _whatsappLinkController.text.trim(),
        onlinePlatform: _type == GroupType.online ? _onlinePlatform : null,
        onlineMeetingUrl: _type == GroupType.online ? _onlineMeetingUrlController.text.trim() : null,
        status: _status,
        createdAt: isEditing ? widget.group!.createdAt : DateTime.now(),
      );

      if (isEditing) {
        await provider.updateGroup(group);
      } else {
        await provider.addGroup(group);
      }

      if (mounted) {
        AppToast.showSuccess(
          context,
          isEditing ? 'تم تحديث المجموعة' : 'تم إضافة المجموعة',
          belowAppBar: true,
        );
        Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) {
        AppToast.showError(
          context,
          'حدث خطأ أثناء حفظ المجموعة: $e',
          belowAppBar: true,
        );
      }
    } finally {
      if (mounted) {
        setState(() => _saving = false);
      }
    }
  }
}

