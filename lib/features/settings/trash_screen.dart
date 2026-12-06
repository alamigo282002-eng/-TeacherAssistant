import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/arabic_numbers.dart';
import '../../core/widgets/app_scale_button.dart';
import '../../core/widgets/app_toast.dart';
import '../../core/widgets/shared_widgets.dart';
import '../../data/models/trash_item_model.dart';
import '../../data/repositories/trash_repository.dart';

class TrashScreen extends StatefulWidget {
  const TrashScreen({super.key});

  @override
  State<TrashScreen> createState() => _TrashScreenState();
}

class _TrashScreenState extends State<TrashScreen> with SingleTickerProviderStateMixin {
  late TabController _tabCtrl;
  final _trashRepo = TrashRepository();

  List<TrashItemModel> _allItems = [];
  final Set<String> _selectedIds = {};
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _tabCtrl = TabController(length: 4, vsync: this);
    _tabCtrl.addListener(() {
      if (mounted) setState(() {});
    });
    _loadData();
  }

  Future<void> _loadData() async {
    setState(() => _loading = true);
    try {
      final items = await _trashRepo.getAll();
      if (mounted) {
        setState(() {
          _allItems = items;
          _selectedIds.clear();
        });
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  void dispose() {
    _tabCtrl.dispose();
    super.dispose();
  }

  List<TrashItemModel> get _currentTabItems {
    switch (_tabCtrl.index) {
      case 1:
        return _allItems.where((i) => i.entityType == 'student').toList();
      case 2:
        return _allItems.where((i) => i.entityType == 'group').toList();
      case 3:
        return _allItems.where((i) => i.entityType == 'note' || i.entityType == 'exam').toList();
      default:
        return _allItems;
    }
  }

  Future<void> _restoreSingle(TrashItemModel item) async {
    final ok = await _trashRepo.restore(item.id);
    if (ok) {
      _loadData();
      if (mounted) {
        AppToast.showSuccess(
          context,
          'تم استرجاع (${item.title}) بنجاح',
          belowAppBar: true,
        );
      }
    } else {
      if (mounted) {
        AppToast.showError(
          context,
          'تعذر استرجاع العنصر، قد تكون البيانات تالفة',
          belowAppBar: true,
        );
      }
    }
  }

  Future<void> _deleteSingle(TrashItemModel item) async {
    final confirm = await _confirmDelete(
      context,
      'هل أنت متأكد من الحذف النهائي لـ (${item.title})؟\nسيتم حذف البيانات نهائياً ولا يمكن التراجع بعد ذلك.',
    );
    if (!confirm) return;

    await _trashRepo.deletePermanently(item.id);
    _loadData();
    if (mounted) {
      AppToast.showInfo(
        context,
        'تم الحذف النهائي بنجاح',
        belowAppBar: true,
      );
    }
  }

  Future<void> _restoreSelected() async {
    if (_selectedIds.isEmpty) return;
    final count = _selectedIds.length;
    final restored = await _trashRepo.restoreBatch(_selectedIds.toList());
    _loadData();
    if (mounted) {
      AppToast.showSuccess(
        context,
        'تم استرجاع ${ArabicNumbers.convert(restored)} من أصل ${ArabicNumbers.convert(count)} عنصر بنجاح',
        belowAppBar: true,
      );
    }
  }

  Future<void> _deleteSelected() async {
    if (_selectedIds.isEmpty) return;
    final confirm = await _confirmDelete(
      context,
      'هل أنت متأكد من الحذف النهائي لـ (${ArabicNumbers.convert(_selectedIds.length)}) عنصر محدد؟\nلا يمكن استرجاع هذه البيانات بعد الحذف!',
    );
    if (!confirm) return;

    await _trashRepo.deleteBatchPermanently(_selectedIds.toList());
    _loadData();
    if (mounted) {
      AppToast.showInfo(
        context,
        'تم الحذف النهائي للعناصر المحددة',
        belowAppBar: true,
      );
    }
  }

  /// فتح نافذة اختيار مخصصة لاسترجاع دفعة واحدة (تحدد بالضبط أي عناصر تريد استرجاعها)
  Future<void> _openSelectiveBatchRestoreDialog() async {
    final items = _currentTabItems;
    if (items.isEmpty) return;

    final selected = Set<String>.from(items.map((e) => e.id));
    final isDark = Theme.of(context).brightness == Brightness.dark;

    await showDialog(
      context: context,
      builder: (dlgCtx) => StatefulBuilder(
        builder: (ctx, setDlgState) {
          final isAllSelected = selected.length == items.length;

          return AlertDialog(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
            title: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: (isDark ? AppColors.darkPrimary : AppColors.primary).withValues(alpha: isDark ? 0.25 : 0.12),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(Icons.checklist_rounded, color: isDark ? AppColors.darkPrimary : AppColors.primary, size: 22),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'استرجاع محدد من السلة',
                    style: GoogleFonts.changa(fontWeight: FontWeight.bold, fontSize: 16),
                  ),
                ),
              ],
            ),
            content: SizedBox(
              width: double.maxFinite,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'حدد العناصر التي ترغب في استرجاعها تحديداً إلى التطبيق:',
                    style: GoogleFonts.alexandria(fontSize: 12.5, color: isDark ? AppColors.darkMuted : AppColors.muted),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'العناصر المحددة: (${ArabicNumbers.convert(selected.length)} / ${ArabicNumbers.convert(items.length)})',
                        style: GoogleFonts.alexandria(fontWeight: FontWeight.bold, fontSize: 12, color: isDark ? AppColors.darkPrimary : AppColors.primary),
                      ),
                      TextButton(
                        onPressed: () {
                          setDlgState(() {
                            if (isAllSelected) {
                              selected.clear();
                            } else {
                              selected.addAll(items.map((e) => e.id));
                            }
                          });
                        },
                        child: Text(
                          isAllSelected ? 'إلغاء تحديد الكل' : 'تحديد الكل',
                          style: GoogleFonts.alexandria(fontSize: 12, fontWeight: FontWeight.bold),
                        ),
                      ),
                    ],
                  ),
                  const Divider(height: 1),
                  Flexible(
                    child: ListView.builder(
                      shrinkWrap: true,
                      itemCount: items.length,
                      itemBuilder: (context, idx) {
                        final itm = items[idx];
                        final isChecked = selected.contains(itm.id);

                        return CheckboxListTile(
                          value: isChecked,
                          activeColor: AppColors.primary,
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                          title: Text(
                            itm.title,
                            style: GoogleFonts.changa(
                              fontSize: 13.5,
                              fontWeight: isChecked ? FontWeight.bold : FontWeight.normal,
                            ),
                          ),
                          subtitle: Text(
                            '${_typeLabel(itm.entityType)} · متبقي ${itm.daysRemaining} يوماً',
                            style: GoogleFonts.alexandria(fontSize: 11, color: isDark ? AppColors.darkMuted : AppColors.muted),
                          ),
                          onChanged: (val) {
                            setDlgState(() {
                              if (val == true) {
                                selected.add(itm.id);
                              } else {
                                selected.remove(itm.id);
                              }
                            });
                          },
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dlgCtx),
                child: Text('إلغاء', style: GoogleFonts.alexandria()),
              ),
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: Theme.of(context).primaryColor,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                onPressed: selected.isEmpty
                    ? null
                    : () async {
                        Navigator.pop(dlgCtx);
                        final restored = await _trashRepo.restoreBatch(selected.toList());
                        _loadData();
                        if (mounted) {
                          AppToast.showSuccess(
                            context,
                            'تم استرجاع ${ArabicNumbers.convert(restored)} عنصر بنجاح',
                            belowAppBar: true,
                          );
                        }
                      },
                icon: const Icon(Icons.restore_rounded, size: 18),
                label: Text(
                  'استرجاع المحدد (${ArabicNumbers.convert(selected.length)})',
                  style: GoogleFonts.alexandria(fontWeight: FontWeight.bold),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _emptyAllTrash() async {
    final confirm = await _confirmDelete(
      context,
      'هل أنت متأكد من تفريغ سلة المهملات بالكامل؟\nسيتم حذف جميع العناصر (${ArabicNumbers.convert(_allItems.length)}) نهائياً ولا يمكن التراجع!',
    );
    if (!confirm) return;

    await _trashRepo.emptyTrash();
    _loadData();
    if (mounted) {
      AppToast.showInfo(
        context,
        'تم تفريغ سلة المهملات نهائياً',
        belowAppBar: true,
      );
    }
  }

  String _typeLabel(String entityType) {
    switch (entityType) {
      case 'student':
        return 'طالب';
      case 'group':
        return 'فصل / مجموعة';
      case 'note':
        return 'ملاحظة';
      case 'exam':
        return 'اختبار';
      default:
        return 'عنصر';
    }
  }

  IconData _typeIcon(String entityType) {
    switch (entityType) {
      case 'student':
        return Icons.person_outline_rounded;
      case 'group':
        return Icons.groups_rounded;
      case 'note':
        return Icons.note_alt_outlined;
      case 'exam':
        return Icons.assignment_outlined;
      default:
        return Icons.delete_outline_rounded;
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final studentsCount = _allItems.where((i) => i.entityType == 'student').length;
    final groupsCount = _allItems.where((i) => i.entityType == 'group').length;
    final notesCount = _allItems.where((i) => i.entityType == 'note' || i.entityType == 'exam').length;

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        title: Text('سلة المهملات', style: GoogleFonts.changa(fontSize: 18, fontWeight: FontWeight.bold)),
        actions: [
          if (_currentTabItems.isNotEmpty)
            IconButton(
              icon: const Icon(Icons.checklist_rounded),
              tooltip: 'استرجاع محدد من القائمة',
              onPressed: _openSelectiveBatchRestoreDialog,
            ),
          if (_allItems.isNotEmpty)
            IconButton(
              icon: const Icon(Icons.delete_sweep_rounded, color: AppColors.red),
              tooltip: 'تفريغ السلة نهائياً',
              onPressed: _emptyAllTrash,
            ),
        ],
        bottom: TabBar(
          controller: _tabCtrl,
          isScrollable: true,
          indicatorColor: isDark ? AppColors.darkPrimary : Colors.white,
          indicatorWeight: 3,
          labelColor: isDark ? AppColors.darkPrimary : Colors.white,
          unselectedLabelColor: isDark ? AppColors.darkMuted : Colors.white.withValues(alpha: 0.72),
          labelStyle: GoogleFonts.changa(fontWeight: FontWeight.bold, fontSize: 13.5),
          unselectedLabelStyle: GoogleFonts.alexandria(fontWeight: FontWeight.w600, fontSize: 13),
          tabs: [
            Tab(text: 'الكل (${ArabicNumbers.convert(_allItems.length)})'),
            Tab(text: 'الطلاب (${ArabicNumbers.convert(studentsCount)})'),
            Tab(text: 'الفصول (${ArabicNumbers.convert(groupsCount)})'),
            Tab(text: 'الملاحظات (${ArabicNumbers.convert(notesCount)})'),
          ],
        ),
      ),
      bottomNavigationBar: _selectedIds.isNotEmpty ? _buildBatchBottomBar(isDark) : null,
      body: _loading
          ? const Center(child: CircularProgressIndicator(color: AppColors.primary))
          : Column(
              children: [
                // شريط معلومات الحفظ المؤقت لمدة 30 يوم
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  color: isDark ? AppColors.darkSurface : const Color(0xFFF1F5F9),
                  child: Row(
                    children: [
                      const Icon(Icons.info_outline_rounded, size: 16, color: AppColors.primary),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'تُحفظ العناصر المحذوفة لمدة 30 يوماً وتُحذف تلقائياً بعدها.',
                          style: GoogleFonts.alexandria(fontSize: 11.5, color: isDark ? AppColors.darkMuted : AppColors.muted),
                        ),
                      ),
                      if (_currentTabItems.isNotEmpty)
                        InkWell(
                          onTap: () {
                            setState(() {
                              if (_selectedIds.length == _currentTabItems.length) {
                                _selectedIds.clear();
                              } else {
                                _selectedIds.addAll(_currentTabItems.map((e) => e.id));
                              }
                            });
                          },
                          child: Text(
                            _selectedIds.length == _currentTabItems.length ? 'إلغاء التحديد' : 'تحديد الكل',
                            style: GoogleFonts.alexandria(fontSize: 11.5, fontWeight: FontWeight.bold, color: isDark ? AppColors.darkPrimary : AppColors.primary),
                          ),
                        ),
                    ],
                  ),
                ),
                Expanded(
                  child: TabBarView(
                    controller: _tabCtrl,
                    children: [
                      _buildItemsList(_allItems, isDark),
                      _buildItemsList(_allItems.where((i) => i.entityType == 'student').toList(), isDark),
                      _buildItemsList(_allItems.where((i) => i.entityType == 'group').toList(), isDark),
                      _buildItemsList(_allItems.where((i) => i.entityType == 'note' || i.entityType == 'exam').toList(), isDark),
                    ],
                  ),
                ),
              ],
            ),
    );
  }

  Widget _buildBatchBottomBar(bool isDark) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkCard : Colors.white,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.1),
            blurRadius: 10,
            offset: const Offset(0, -2),
          ),
        ],
      ),
      child: SafeArea(
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: (isDark ? AppColors.darkPrimary : AppColors.primary).withValues(alpha: isDark ? 0.25 : 0.12),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                'تم تحديد: ${ArabicNumbers.convert(_selectedIds.length)}',
                style: GoogleFonts.alexandria(fontWeight: FontWeight.bold, fontSize: 13, color: isDark ? AppColors.darkPrimary : AppColors.primary),
              ),
            ),
            const Spacer(),
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF10B981),
                foregroundColor: isDark ? AppColors.darkOnPrimary : Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              ),
              onPressed: _restoreSelected,
              icon: const Icon(Icons.restore_rounded, size: 18),
              label: Text('استرجاع المحدد', style: GoogleFonts.alexandria(fontWeight: FontWeight.bold, fontSize: 12.5)),
            ),
            const SizedBox(width: 8),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.red,
                side: const BorderSide(color: AppColors.red),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              ),
              onPressed: _deleteSelected,
              icon: const Icon(Icons.delete_forever_rounded, size: 18),
              label: Text('حذف نهائي', style: GoogleFonts.alexandria(fontWeight: FontWeight.bold, fontSize: 12.5)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildItemsList(List<TrashItemModel> items, bool isDark) {
    if (items.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: EmptyState(
            message: 'سلة المهملات فارغة',
            subtitle: 'أي عنصر تقوم بحذفه سيظهر هنا لمدة 30 يوماً قبل حذفه نهائياً.',
            icon: Icons.delete_outline_rounded,
          ),
        ),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 36),
      itemCount: items.length,
      separatorBuilder: (_, _) => const SizedBox(height: 10),
      itemBuilder: (ctx, i) {
        final item = items[i];
        final isSelected = _selectedIds.contains(item.id);
        final remaining = item.daysRemaining;

        return _buildTrashCard(
          item: item,
          isSelected: isSelected,
          remainingDays: remaining,
          isDark: isDark,
          onToggleSelect: () {
            setState(() {
              if (isSelected) {
                _selectedIds.remove(item.id);
              } else {
                _selectedIds.add(item.id);
              }
            });
          },
          onRestore: () => _restoreSingle(item),
          onDelete: () => _deleteSingle(item),
        );
      },
    );
  }

  Widget _buildTrashCard({
    required TrashItemModel item,
    required bool isSelected,
    required int remainingDays,
    required bool isDark,
    required VoidCallback onToggleSelect,
    required VoidCallback onRestore,
    required VoidCallback onDelete,
  }) {
    final isUrgent = remainingDays <= 5;

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: isSelected
            ? AppColors.primary.withValues(alpha: isDark ? 0.2 : 0.08)
            : Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isSelected
              ? AppColors.primary
              : (isDark ? AppColors.darkBorder : AppColors.border),
          width: isSelected ? 1.8 : 1.0,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.2 : 0.03),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Checkbox(
                value: isSelected,
                activeColor: AppColors.primary,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
                onChanged: (_) => onToggleSelect(),
              ),
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: AppColors.red.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(_typeIcon(item.entityType), color: AppColors.red, size: 20),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.title,
                      style: GoogleFonts.changa(
                        fontWeight: FontWeight.bold,
                        fontSize: 14.5,
                        color: isDark ? AppColors.darkText : AppColors.ink,
                      ),
                    ),
                    if (item.subtitle.isNotEmpty)
                      Text(
                        item.subtitle,
                        style: GoogleFonts.alexandria(
                          fontSize: 11.5,
                          color: isDark ? AppColors.darkMuted : AppColors.muted,
                        ),
                      ),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(
                      color: isDark ? AppColors.darkSurface : const Color(0xFFF1F5F9),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      _typeLabel(item.entityType),
                      style: GoogleFonts.alexandria(
                        fontSize: 10.5,
                        color: isDark ? AppColors.darkMuted : AppColors.muted,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color: (isUrgent ? AppColors.red : Colors.amber.shade800).withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          isUrgent ? Icons.error_outline_rounded : Icons.timer_outlined,
                          size: 11,
                          color: isUrgent ? AppColors.red : Colors.amber.shade800,
                        ),
                        const SizedBox(width: 3),
                        Text(
                          '$remainingDays يوم متبقي',
                          style: GoogleFonts.alexandria(
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                            color: isUrgent ? AppColors.red : Colors.amber.shade800,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 10),
          const Divider(height: 1),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: AppScaleButton(
                  onTap: onRestore,
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 7),
                    decoration: BoxDecoration(
                      color: const Color(0xFF10B981).withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: const Color(0xFF10B981).withValues(alpha: 0.5)),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.restore_rounded, size: 16, color: isDark ? AppColors.darkPrimary : const Color(0xFF059669)),
                        const SizedBox(width: 4),
                        Text(
                          'استرجاع',
                          style: GoogleFonts.changa(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            color: isDark ? AppColors.darkPrimary : const Color(0xFF059669),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: AppScaleButton(
                  onTap: onDelete,
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 7),
                    decoration: BoxDecoration(
                      color: const Color(0xFFEF4444).withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: const Color(0xFFEF4444).withValues(alpha: 0.5)),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.delete_forever_rounded, size: 16, color: Color(0xFFDC2626)),
                        const SizedBox(width: 4),
                        Text(
                          'حذف نهائياً',
                          style: GoogleFonts.changa(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            color: const Color(0xFFDC2626),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Future<bool> _confirmDelete(BuildContext context, String message) async {
    final result = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        backgroundColor: Theme.of(context).cardColor,
        title: Row(
          children: [
            const Icon(Icons.warning_amber_rounded, color: AppColors.red, size: 24),
            const SizedBox(width: 8),
            Text('تأكيد الحذف النهائي', style: GoogleFonts.changa(fontWeight: FontWeight.bold, fontSize: 16)),
          ],
        ),
        content: Text(message, style: GoogleFonts.alexandria(fontSize: 13, height: 1.4)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text('إلغاء', style: GoogleFonts.alexandria()),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.red,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text('حذف نهائياً', style: GoogleFonts.alexandria(fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
    return result ?? false;
  }
}
