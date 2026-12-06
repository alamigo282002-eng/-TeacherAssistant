import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';

import '../../core/constants/app_constants.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/arabic_numbers.dart';
import '../../core/utils/validators.dart';
import '../../core/widgets/app_button.dart';
import '../../core/widgets/app_toast.dart';
import '../../core/widgets/confirmation_dialog.dart';
import '../../data/models/group_model.dart';
import '../../data/models/student_model.dart';
import '../groups/groups_provider.dart';
import '../settings/settings_provider.dart';
import 'import_contacts_sheet.dart';
import 'students_provider.dart';

class AddEditStudentScreen extends StatefulWidget {
  final StudentModel? student;
  final String? preselectedGroupId;
  final List<GroupModel>? groups;

  const AddEditStudentScreen({
    super.key,
    this.student,
    this.preselectedGroupId,
    this.groups,
  });

  @override
  State<AddEditStudentScreen> createState() => _AddEditStudentScreenState();
}

class _AddEditStudentScreenState extends State<AddEditStudentScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _parentPhoneCtrl = TextEditingController();
  final _discountAmountCtrl = TextEditingController();
  final _discountReasonCtrl = TextEditingController();
  final _specialNoteCtrl = TextEditingController();
  final _uuid = const Uuid();

  int _level = 5;
  String? _selectedGroupId;
  String _discountType = 'none'; // 'none' | 'fixed' | 'percent' | 'exempt' | 'sibling'
  String? _selectedSiblingId;
  String? _selectedSiblingName;
  bool _saving = false;

  bool get isEditing => widget.student != null;

  @override
  void initState() {
    super.initState();
    if (isEditing) {
      final s = widget.student!;
      _nameCtrl.text = s.name;
      _phoneCtrl.text = s.phone;
      _parentPhoneCtrl.text = s.parentPhone;
      _level = s.level;
      _selectedGroupId = s.groupId;
      _discountType = s.discountType;
      _discountAmountCtrl.text = s.discountAmount > 0
          ? (s.discountAmount % 1 == 0 ? s.discountAmount.toInt().toString() : s.discountAmount.toString())
          : '';
      _discountReasonCtrl.text = s.discountReason;
      _selectedSiblingId = s.siblingId;
      _selectedSiblingName = s.siblingName;
      _specialNoteCtrl.text = s.specialNote;
    } else {
      _selectedGroupId = widget.preselectedGroupId;
    }
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    _parentPhoneCtrl.dispose();
    _discountAmountCtrl.dispose();
    _discountReasonCtrl.dispose();
    _specialNoteCtrl.dispose();
    super.dispose();
  }

  bool _isFormDirty() {
    if (isEditing) {
      final s = widget.student!;
      return _nameCtrl.text.trim() != s.name ||
          _phoneCtrl.text.trim() != s.phone ||
          _parentPhoneCtrl.text.trim() != s.parentPhone ||
          _level != s.level ||
          _selectedGroupId != s.groupId ||
          _discountType != s.discountType ||
          _discountReasonCtrl.text.trim() != s.discountReason ||
          _specialNoteCtrl.text.trim() != s.specialNote;
    }
    return _nameCtrl.text.trim().isNotEmpty ||
        _phoneCtrl.text.trim().isNotEmpty ||
        _parentPhoneCtrl.text.trim().isNotEmpty ||
        _specialNoteCtrl.text.trim().isNotEmpty;
  }

  Future<bool> _handlePopScope() async {
    if (!_isFormDirty() || _saving) return true;
    final confirmed = await ConfirmationDialog.show(
      context,
      title: 'تراجع عن التعديلات؟',
      message: 'لديك بيانات غير محفوظة، هل أنت متأكد من الخروج دون حفظ؟',
      confirmLabel: 'تراجع وخروج',
      danger: true,
    );
    return confirmed ?? false;
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final availableGroups = widget.groups ?? context.watch<GroupsProvider>().groups;
    if (_selectedGroupId == null && availableGroups.isNotEmpty) {
      _selectedGroupId = availableGroups.first.id;
    }

    final currentGroup = availableGroups.where((g) => g.id == _selectedGroupId).firstOrNull;
    final groupPrice = currentGroup?.monthlyPrice ?? 0.0;
    final discountAmount = double.tryParse(_discountAmountCtrl.text) ?? 0.0;

    double calculatedDue = groupPrice;
    if (_discountType == 'exempt') {
      calculatedDue = 0.0;
    } else if (_discountType == 'fixed' || _discountType == 'sibling') {
      calculatedDue = (groupPrice - discountAmount).clamp(0.0, double.infinity);
    } else if (_discountType == 'percent') {
      calculatedDue = (groupPrice * (1.0 - (discountAmount / 100.0))).clamp(0.0, double.infinity);
    }

    final studentFormStyle = context.watch<SettingsProvider>().studentFormStyle;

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
            isEditing ? 'تعديل بيانات الطالب' : 'إضافة طالب جديد',
            style: GoogleFonts.changa(fontSize: 18, fontWeight: FontWeight.bold),
          ),
        ),
        body: Form(
          key: _formKey,
          child: studentFormStyle == 'compact'
              ? _buildCompactStudentForm(isDark, availableGroups, calculatedDue)
              : _buildClassicStudentForm(isDark, availableGroups, calculatedDue),
        ),
      ),
    );
  }

  Widget _buildCompactStudentForm(bool isDark, List<GroupModel> availableGroups, double calculatedDue) {
    return ListView(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      children: [
        // 1. بطاقة البيانات الأساسية والاتصال
        _cardContainer(
          isDark: isDark,
          title: 'بيانات الطالب والاتصال',
          children: [
            _field(_nameCtrl, 'اسم الطالب *', Icons.person_outline_rounded,
                validator: (v) => AppValidators.required(v, 'اسم الطالب')),
            const SizedBox(height: 12),

            // هاتف الطالب (حقل بعرض مريح)
            _field(
              _phoneCtrl,
              'رقم هاتف الطالب',
              Icons.phone_android_rounded,
              keyboardType: TextInputType.phone,
              validator: (v) => AppValidators.phone(v),
              suffixIcon: IconButton(
                icon: const Icon(Icons.contacts_outlined, size: 20),
                tooltip: 'استيراد من جهات الاتصال',
                onPressed: () async {
                  final contact = await ImportContactsSheet.show(context);
                  if (contact != null) {
                    setState(() {
                      if (_nameCtrl.text.isEmpty && (contact['name']?.isNotEmpty == true)) {
                        _nameCtrl.text = contact['name']!;
                      }
                      if (contact['phone']?.isNotEmpty == true) {
                        _phoneCtrl.text = contact['phone']!;
                      }
                    });
                  }
                },
              ),
            ),
            const SizedBox(height: 12),

            // هاتف ولي الأمر (حقل بعرض مريح)
            _field(
              _parentPhoneCtrl,
              'رقم هاتف ولي الأمر',
              Icons.family_restroom_rounded,
              keyboardType: TextInputType.phone,
              validator: (v) => AppValidators.phone(v),
              suffixIcon: IconButton(
                icon: const Icon(Icons.contacts_outlined, size: 20),
                tooltip: 'استيراد من جهات الاتصال',
                onPressed: () async {
                  final contact = await ImportContactsSheet.show(context);
                  if (contact != null && contact['phone']?.isNotEmpty == true) {
                    setState(() => _parentPhoneCtrl.text = contact['phone']!);
                  }
                },
              ),
            ),
            const SizedBox(height: 12),

            // المجموعة
            DropdownButtonFormField<String>(
              initialValue: _selectedGroupId,
              decoration: InputDecoration(
                labelText: 'المجموعة التابع لها *',
                prefixIcon: Icon(Icons.groups_rounded, color: Theme.of(context).primaryColor),
              ),
              items: availableGroups
                  .map((g) => DropdownMenuItem(
                        value: g.id,
                        child: Text(
                          g.subject != null ? '${g.name} (${g.subject!})' : g.name,
                          style: GoogleFonts.alexandria(fontSize: 13, fontWeight: FontWeight.w600),
                        ),
                      ))
                  .toList(),
              onChanged: (v) => setState(() => _selectedGroupId = v),
              validator: (v) => v == null ? 'يرجى اختيار مجموعة' : null,
            ),
          ],
        ),

        const SizedBox(height: 12),

        // 2. بطاقة المستوى والتقييم
        _cardContainer(
          isDark: isDark,
          title: 'التقييم والمستوى',
          children: [
            Row(
              children: [
                Text('مبتدئ', style: GoogleFonts.alexandria(fontSize: 11, color: AppColors.error)),
                Expanded(
                  child: Slider(
                    value: _level.toDouble(),
                    min: 1,
                    max: 10,
                    divisions: 9,
                    activeColor: _levelColor(_level, isDark),
                    label: _levelLabel(_level),
                    onChanged: (v) => setState(() => _level = v.round()),
                  ),
                ),
                Text('ممتاز', style: GoogleFonts.alexandria(fontSize: 11, color: isDark ? AppColors.darkPrimary : AppColors.green)),
              ],
            ),
            Center(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                decoration: BoxDecoration(
                  color: _levelColor(_level, isDark).withValues(alpha: isDark ? 0.22 : 0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  '${_levelLabel(_level)} (${ArabicNumbers.convert(_level)}/١٠)',
                  style: GoogleFonts.changa(
                    color: _levelColor(_level, isDark),
                    fontWeight: FontWeight.bold,
                    fontSize: 12,
                  ),
                ),
              ),
            ),
          ],
        ),

        const SizedBox(height: 12),

        // 3. بطاقة الخصومات والإعفاء
        _cardContainer(
          isDark: isDark,
          title: 'الخصومات والمصروفات',
          children: [
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                _buildDiscountTypeChip('بدون خصم', 'none'),
                _buildDiscountTypeChip('خصم أشقاء', 'sibling'),
                _buildDiscountTypeChip('مبلغ ثابت', 'fixed'),
                _buildDiscountTypeChip('نسبة %', 'percent'),
                _buildDiscountTypeChip('إعفاء كامل', 'exempt'),
              ],
            ),
            if (_discountType != 'none' && _discountType != 'exempt') ...[
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: _field(
                      _discountAmountCtrl,
                      _discountType == 'percent' ? 'نسبة الخصم (%)' : 'مبلغ الخصم (جنيه)',
                      Icons.money_off_rounded,
                      keyboardType: TextInputType.number,
                      onChanged: (_) => setState(() {}),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _field(
                      _discountReasonCtrl,
                      'سبب الخصم (اختياري)',
                      Icons.comment_outlined,
                    ),
                  ),
                ],
              ),
            ],
            if (_discountType != 'none') ...[
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: isDark ? AppColors.darkNavActiveBg : AppColors.chipTeal,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  'المطلوب سداده بعد الخصم: ${calculatedDue.toInt()} جنيه',
                  style: GoogleFonts.alexandria(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: isDark ? AppColors.darkNavActiveIcon : AppColors.primary,
                  ),
                ),
              ),
            ],
          ],
        ),

        const SizedBox(height: 12),

        // ملاحظات خاصة
        _field(
          _specialNoteCtrl,
          'ملاحظات خاصة عن الطالب (اختياري)',
          Icons.sticky_note_2_outlined,
          hint: 'مثال: يفضل الجلوس في الأمام...',
          maxLines: 2,
        ),

        const SizedBox(height: 24),

        // Action Buttons
        Row(
          children: [
            Expanded(
              child: AppButton(
                label: 'إلغاء',
                outlined: true,
                onPressed: () => Navigator.pop(context),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: AppButton(
                label: isEditing ? 'حفظ التعديلات' : 'إضافة الطالب',
                loading: _saving,
                onPressed: _save,
              ),
            ),
          ],
        ),
        const SizedBox(height: 32),
      ],
    );
  }

  Widget _buildClassicStudentForm(bool isDark, List<GroupModel> availableGroups, double calculatedDue) {
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        // Basic Info Card
        _field(_nameCtrl, 'اسم الطالب *', Icons.person_outline_rounded,
            validator: (v) => AppValidators.required(v, 'اسم الطالب')),
        const SizedBox(height: 14),

        _field(_phoneCtrl, 'رقم هاتف الطالب', Icons.phone_android_rounded,
            keyboardType: TextInputType.phone,
            validator: (v) => AppValidators.phone(v),
            suffixIcon: IconButton(
              icon: const Icon(Icons.contacts_outlined),
              tooltip: 'استيراد من جهات الاتصال',
              onPressed: () async {
                final contact = await ImportContactsSheet.show(context);
                if (contact != null) {
                  setState(() {
                    if (_nameCtrl.text.isEmpty && (contact['name']?.isNotEmpty == true)) {
                      _nameCtrl.text = contact['name']!;
                      _nameCtrl.selection = TextSelection.fromPosition(TextPosition(offset: _nameCtrl.text.length));
                    }
                    if (contact['phone']?.isNotEmpty == true) {
                      _phoneCtrl.text = contact['phone']!;
                      _phoneCtrl.selection = TextSelection.fromPosition(TextPosition(offset: _phoneCtrl.text.length));
                    }
                  });
                }
              },
            )),
        const SizedBox(height: 14),

        _field(_parentPhoneCtrl, 'رقم هاتف ولي الأمر', Icons.phone_in_talk_rounded,
            keyboardType: TextInputType.phone,
            validator: (v) => AppValidators.phone(v),
            suffixIcon: IconButton(
              icon: const Icon(Icons.contacts_outlined),
              tooltip: 'استيراد من جهات الاتصال',
              onPressed: () async {
                final contact = await ImportContactsSheet.show(context);
                if (contact != null) {
                  setState(() {
                    if (contact['phone']?.isNotEmpty == true) {
                      _parentPhoneCtrl.text = contact['phone']!;
                      _parentPhoneCtrl.selection = TextSelection.fromPosition(TextPosition(offset: _parentPhoneCtrl.text.length));
                    }
                  });
                }
              },
            )),
        const SizedBox(height: 20),

        // Group Picker with Subject
        _sectionLabel('المجموعة التابع لها *'),
        DropdownButtonFormField<String>(
          initialValue: _selectedGroupId,
          decoration: const InputDecoration(
            prefixIcon: Icon(Icons.groups_rounded, color: AppColors.primary),
          ),
          items: availableGroups
              .map((g) => DropdownMenuItem(
                    value: g.id,
                    child: Text(
                      g.subject != null ? '${g.name} (${g.subject!})' : g.name,
                      style: GoogleFonts.alexandria(fontSize: 14, fontWeight: FontWeight.w600),
                    ),
                  ))
              .toList(),
          onChanged: (v) => setState(() => _selectedGroupId = v),
          validator: (v) => v == null ? 'يرجى اختيار مجموعة' : null,
        ),

        const SizedBox(height: 20),

        // Level Slider
        _sectionLabel('المستوى التقديري'),
        Row(
          children: [
            Text('مبتدئ', style: GoogleFonts.alexandria(fontSize: 12, color: AppColors.error)),
            Expanded(
              child: Slider(
                value: _level.toDouble(),
                min: 1,
                max: 10,
                divisions: 9,
                activeColor: _levelColor(_level, isDark),
                label: _levelLabel(_level),
                onChanged: (v) => setState(() => _level = v.round()),
              ),
            ),
            Text('ممتاز', style: GoogleFonts.alexandria(fontSize: 12, color: isDark ? AppColors.darkPrimary : AppColors.green)),
          ],
        ),
        Center(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            decoration: BoxDecoration(
              color: _levelColor(_level, isDark).withValues(alpha: isDark ? 0.22 : 0.12),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              '${_levelLabel(_level)} (${ArabicNumbers.convert(_level)}/١٠)',
              style: GoogleFonts.changa(
                color: _levelColor(_level, isDark),
                fontWeight: FontWeight.bold,
                fontSize: 13,
              ),
            ),
          ),
        ),

        const SizedBox(height: 24),

        // ملاحظات خاصة
        _field(
          _specialNoteCtrl,
          'ملاحظات خاصة عن الطالب (اختياري)',
          Icons.sticky_note_2_outlined,
          hint: 'مثال: يفضل الجلوس في الأمام...',
          maxLines: 2,
        ),

        const SizedBox(height: 32),

        Row(
          children: [
            Expanded(
              child: AppButton(
                label: 'إلغاء',
                outlined: true,
                onPressed: () => Navigator.pop(context),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: AppButton(
                label: isEditing ? 'حفظ التعديلات' : 'إضافة الطالب',
                loading: _saving,
                onPressed: _save,
              ),
            ),
          ],
        ),
        const SizedBox(height: 32),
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
              color: isDark ? AppColors.darkText : Theme.of(context).primaryColor,
            ),
          ),
          const SizedBox(height: 10),
          ...children,
        ],
      ),
    );
  }



  Widget _buildDiscountTypeChip(String label, String type) {
    final selected = _discountType == type;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return ChoiceChip(
      label: Text(label),
      selected: selected,
      selectedColor: Theme.of(context).primaryColor,
      backgroundColor: isDark ? AppColors.darkSurface : AppColors.chipTeal,
      labelStyle: GoogleFonts.alexandria(
        fontSize: 12,
        fontWeight: FontWeight.bold,
        color: selected ? Colors.white : (isDark ? AppColors.darkText : AppColors.chipTealText),
      ),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      onSelected: (val) {
        if (val) {
          setState(() {
            _discountType = type;
            if (type == 'exempt') {
              _discountAmountCtrl.text = '100';
            }
            if (type == 'sibling' && _discountAmountCtrl.text.isEmpty) {
              _discountAmountCtrl.text = '20';
            }
          });
        }
      },
    );
  }

  Widget _field(
    TextEditingController controller,
    String label,
    IconData icon, {
    String? hint,
    int? maxLines,
    TextInputType keyboardType = TextInputType.text,
    String? Function(String?)? validator,
    void Function(String)? onChanged,
    Widget? suffixIcon,
  }) {
    return TextFormField(
      controller: controller,
      maxLines: maxLines ?? 1,
      keyboardType: keyboardType,
      inputFormatters: keyboardType == TextInputType.number || keyboardType == TextInputType.phone
          ? [FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d*'))]
          : null,
      textDirection: TextDirection.rtl,
      style: GoogleFonts.alexandria(fontSize: 14, fontWeight: FontWeight.w600),
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        prefixIcon: Icon(icon, color: Theme.of(context).primaryColor),
        suffixIcon: suffixIcon,
      ),
      validator: validator,
      onChanged: onChanged,
    );
  }

  Widget _sectionLabel(String label) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(
        label,
        style: GoogleFonts.changa(
          fontWeight: FontWeight.bold,
          fontSize: 13.5,
          color: isDark ? AppColors.darkText : Theme.of(context).primaryColor,
        ),
      ),
    );
  }

  Color _levelColor(int level, [bool isDark = false]) {
    if (level <= 3) return isDark ? AppColors.darkRed : AppColors.error;
    if (level <= 6) return isDark ? AppColors.darkOrange : AppColors.orange;
    return isDark ? AppColors.darkPrimary : AppColors.green;
  }

  String _levelLabel(int level) {
    if (level <= 3) return 'يحتاج دعم';
    if (level <= 6) return 'متوسط';
    if (level <= 8) return 'جيد جداً';
    return 'ممتاز ومتميز';
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    if (_selectedGroupId == null) {
      AppToast.showWarning(
        context,
        'اختر مجموعة أولاً',
        belowAppBar: true,
      );
      return;
    }

    final groups = widget.groups ?? context.read<GroupsProvider>().groups;
    final group = groups.where((g) => g.id == _selectedGroupId).firstOrNull;
    final groupPrice = group?.basePrice ?? group?.monthlyPrice ?? 0.0;
    final discountVal = double.tryParse(_discountAmountCtrl.text.trim()) ?? 0.0;

    if (discountVal < 0) {
      AppToast.showWarning(
        context,
        'قيمة الخصم لا يمكن أن تكون سالبة',
        belowAppBar: true,
      );
      return;
    }

    if ((_discountType == 'fixed' || _discountType == 'sibling') && discountVal > groupPrice && groupPrice > 0) {
      AppToast.showWarning(
        context,
        'قيمة الخصم (${ArabicNumbers.convert(discountVal.toInt())} ج) لا يمكن أن تتجاوز سعر المجموعة (${ArabicNumbers.convert(groupPrice.toInt())} ج)',
        belowAppBar: true,
      );
      return;
    }

    if (_discountType == 'percent' && discountVal > 100) {
      AppToast.showWarning(
        context,
        'نسبة الخصم لا يمكن أن تتجاوز ${ArabicNumbers.convert(100)}٪',
        belowAppBar: true,
      );
      return;
    }

    setState(() => _saving = true);
    final provider = context.read<StudentsProvider>();

    final student = StudentModel(
      id: isEditing ? widget.student!.id : _uuid.v4(),
      name: _nameCtrl.text.trim(),
      phone: _phoneCtrl.text.trim(),
      parentPhone: _parentPhoneCtrl.text.trim(),
      level: _level,
      groupId: _selectedGroupId!,
      points: isEditing ? widget.student!.points : 0,
      discountAmount: double.tryParse(_discountAmountCtrl.text) ?? 0.0,
      discountType: _discountType,
      discountReason: _discountReasonCtrl.text.trim(),
      siblingId: _discountType == 'sibling' ? _selectedSiblingId : null,
      siblingName: _discountType == 'sibling' ? _selectedSiblingName : null,
      specialNote: _specialNoteCtrl.text.trim(),
      status: isEditing ? widget.student!.status : StudentStatus.active,
      createdAt: isEditing ? widget.student!.createdAt : DateTime.now(),
    );

    if (isEditing) {
      await provider.updateStudent(student);
    } else {
      await provider.addStudent(student);
    }

    if (mounted) {
      AppToast.showSuccess(
        context,
        isEditing ? 'تم تحديث بيانات الطالب' : 'تم إضافة الطالب بنجاح',
        belowAppBar: true,
      );
      Navigator.pop(context);
    }
  }
}

