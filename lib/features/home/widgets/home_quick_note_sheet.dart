import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_toast.dart';
import '../../notes/notes_screen.dart';
import '../home_provider.dart';

/// شيت الملاحظات السريعة لليوم (Quick Note Modal Bottom Sheet)
/// يتيح كتابة وحفظ أو مسح ملاحظات اليوم مع ربط مباشر بدفتر الملاحظات
class HomeQuickNoteSheet extends StatefulWidget {
  const HomeQuickNoteSheet({super.key});

  /// دالة مساعدة لفتح الشيت المودال
  static Future<void> show(BuildContext context) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => const HomeQuickNoteSheet(),
    );
  }

  @override
  State<HomeQuickNoteSheet> createState() => _HomeQuickNoteSheetState();
}

class _HomeQuickNoteSheetState extends State<HomeQuickNoteSheet> {
  late final TextEditingController _controller;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    final currentNote = context.read<HomeProvider>().todayNote;
    _controller = TextEditingController(text: currentNote);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _handleSave() async {
    final text = _controller.text.trim();
    setState(() => _isSaving = true);
    try {
      await context.read<HomeProvider>().saveTodayNote(text);
      if (mounted) {
        AppToast.showSuccess(
          context,
          text.isEmpty ? 'تم تفريغ الملاحظة' : 'تم حفظ الملاحظة في دفتر الملاحظات بتاريخ اليوم',
          duration: const Duration(milliseconds: 1800),
          belowAppBar: true,
        );
        Navigator.pop(context);
      }
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  Future<void> _handleClear() async {
    setState(() => _isSaving = true);
    try {
      await context.read<HomeProvider>().saveTodayNote('');
      if (mounted) {
        AppToast.showInfo(
          context,
          'تم مسح ملاحظة اليوم',
          duration: const Duration(milliseconds: 1800),
          belowAppBar: true,
        );
        Navigator.pop(context);
      }
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final initialNote = context.read<HomeProvider>().todayNote;
    final hasExistingNote = initialNote.trim().isNotEmpty;
    final viewInsets = MediaQuery.viewInsetsOf(context);
    final primaryColor = isDark ? AppColors.darkPrimary : AppColors.lightPrimary;
    final cardBorderColor = theme.extension<CustomThemeColors>()?.cardBorder ??
        (isDark ? AppColors.darkBorder : AppColors.lightBorder);
    final fieldFillColor = isDark ? AppColors.darkCardAlt : AppColors.lightCardAlt;
    final errorColor = isDark ? AppColors.darkRed : AppColors.lightRed;

    return Container(
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkCard : AppColors.lightCard,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      ),
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 14,
        bottom: viewInsets.bottom + 20,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // 1. شريط السحب العلوي (Drag Handle)
          Center(
            child: Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: cardBorderColor,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          const SizedBox(height: 14),

          // 2. ترويسة الشيت (Header)
          Row(
            children: [
              Container(
                width: 36,
                height: 36,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: isDark ? const Color(0xFF332B15) : const Color(0xFFFEF3C7),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: (isDark ? AppColors.darkOrange : AppColors.lightOrange)
                        .withValues(alpha: 0.45),
                    width: 0.8,
                  ),
                ),
                child: Icon(
                  Icons.sticky_note_2_rounded,
                  color: isDark ? AppColors.darkOrange : AppColors.lightOrange,
                  size: 20,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'ملاحظة النهاردة',
                      style: GoogleFonts.changa(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: isDark ? AppColors.darkText : AppColors.lightInk,
                      ),
                    ),
                    Text(
                      'بتتحفظ في الدفتر بتاريخ اليوم',
                      style: GoogleFonts.alexandria(
                        fontSize: 11,
                        color: isDark ? AppColors.darkMuted : AppColors.lightMuted,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              // زر الانتقال المباشر لدفتر الملاحظات
              TextButton.icon(
                onPressed: () {
                  Navigator.pop(context);
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const NotesScreen()),
                  );
                },
                icon: Icon(
                  Icons.menu_book_rounded,
                  size: 16,
                  color: primaryColor,
                ),
                label: Text(
                  'الدفتر',
                  style: GoogleFonts.alexandria(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: primaryColor,
                  ),
                ),
                style: TextButton.styleFrom(
                  backgroundColor: primaryColor.withValues(alpha: 0.10),
                  foregroundColor: primaryColor,
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  minimumSize: const Size(0, 34),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),
              // زر الإغلاق
              IconButton(
                onPressed: () => Navigator.pop(context),
                icon: const Icon(Icons.close_rounded),
                tooltip: 'إغلاق',
                color: isDark ? AppColors.darkMuted : AppColors.lightMuted,
              ),
            ],
          ),
          const SizedBox(height: 14),

          // 3. حقل التدوين متعدد الأسطر (صندوق واحد نظيف دون تغليف مزدوج)
          TextField(
            controller: _controller,
            maxLines: 7,
            minLines: 4,
            autofocus: true,
            textDirection: TextDirection.rtl,
            style: GoogleFonts.alexandria(
              fontSize: 14,
              height: 1.5,
              color: isDark ? AppColors.darkText : AppColors.lightInk,
            ),
            decoration: InputDecoration(
              hintText: 'اكتب هنا أي ملاحظات أو تجهيزات لحصص النهاردة...',
              hintStyle: GoogleFonts.alexandria(
                fontSize: 13,
                color: isDark ? AppColors.darkMuted : AppColors.lightMuted,
              ),
              filled: true,
              fillColor: fieldFillColor,
              contentPadding: const EdgeInsets.all(14),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide(color: cardBorderColor, width: 1.5),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide(color: cardBorderColor, width: 1.5),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide(color: theme.primaryColor, width: 1.5),
              ),
            ),
          ),
          const SizedBox(height: 16),

          // 4. أزرار الإجراءات (حفظ الملاحظة + مسح الملاحظة إن كانت موجودة)
          Row(
            children: [
              if (hasExistingNote) ...[
                TextButton.icon(
                  onPressed: _isSaving ? null : _handleClear,
                  icon: Icon(
                    Icons.delete_outline_rounded,
                    size: 18,
                    color: errorColor,
                  ),
                  label: Text(
                    'مسح',
                    style: GoogleFonts.alexandria(
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                      color: errorColor,
                    ),
                  ),
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                      side: BorderSide(
                        color: errorColor.withValues(alpha: 0.35),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
              ],
              Expanded(
                child: AppButton(
                  label: 'حفظ الملاحظة',
                  icon: Icons.check_rounded,
                  loading: _isSaving,
                  onPressed: _handleSave,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
