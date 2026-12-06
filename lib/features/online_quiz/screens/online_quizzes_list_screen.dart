import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/arabic_numbers.dart';
import '../../../core/utils/contact_helper.dart';
import '../../../core/widgets/app_toast.dart';
import '../../../core/widgets/shared_widgets.dart';
import '../../settings/settings_provider.dart';
import '../models/quiz_models.dart';
import '../services/cloudflare_quiz_service.dart';
import 'create_online_quiz_screen.dart';
import 'quiz_details_screen.dart';

/// قائمة الكويزات الأونلاين (مسودات + منشورة)
class OnlineQuizzesListScreen extends StatefulWidget {
  final String? initialGroupId;

  const OnlineQuizzesListScreen({super.key, this.initialGroupId});

  @override
  State<OnlineQuizzesListScreen> createState() =>
      _OnlineQuizzesListScreenState();
}

class _OnlineQuizzesListScreenState extends State<OnlineQuizzesListScreen> {
  final CloudflareQuizService _quizService = CloudflareQuizService();
  final TextEditingController _searchCtrl = TextEditingController();

  List<OnlineQuizDraft> _quizzes = [];
  bool _loading = true;
  int _filter = 0; // 0: الكل، 1: منشور، 2: مسودة
  String _search = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final items = await _quizService.loadDrafts();
    if (!mounted) return;
    setState(() {
      _quizzes = items;
      _loading = false;
    });
  }

  List<OnlineQuizDraft> get _filtered {
    final query = _search.trim().toLowerCase();
    return _quizzes.where((q) {
      if (_filter == 1 && !q.isPublished) return false;
      if (_filter == 2 && q.isPublished) return false;
      if (query.isEmpty) return true;
      return q.title.toLowerCase().contains(query) ||
          q.groupName.toLowerCase().contains(query);
    }).toList();
  }

  Future<void> _openCreate({OnlineQuizDraft? draft}) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => CreateOnlineQuizScreen(
          initialGroupId: widget.initialGroupId,
          existingDraft: draft,
        ),
      ),
    );
    _load();
  }

  Future<void> _openDetails(OnlineQuizDraft quiz) async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => QuizDetailsScreen(quiz: quiz)),
    );
    _load();
  }

  void _toast(String message, {bool error = false}) {
    if (!mounted) return;
    if (error) {
      AppToast.showError(context, message, belowAppBar: true);
    } else {
      AppToast.showSuccess(context, message, belowAppBar: true, enableHaptics: false);
    }
  }

  Future<void> _toggleStatus(OnlineQuizDraft quiz) async {
    HapticFeedback.selectionClick();
    final close = !quiz.isClosed;
    final ok = await _quizService.toggleExamStatus(quiz.id, close);
    if (!ok) {
      _toast('تعذر تغيير حالة الكويز، تحقق من الاتصال', error: true);
      return;
    }
    await _quizService.saveDraft(quiz.copyWith(isClosed: close));
    await _load();
    _toast(close ? 'تم إيقاف استقبال الإجابات' : 'تم استئناف استقبال الإجابات');
  }

  void _share(OnlineQuizDraft quiz) {
    final url = quiz.publishedUrl ?? CloudflareQuizService.getExamUrl(quiz.id);
    final settings = context.read<SettingsProvider>();
    final message = ContactHelper.formatTemplate(
      settings.templateOnlineQuiz,
      quizTitle: quiz.title,
      groupName: quiz.groupName,
      duration: ArabicNumbers.convert(quiz.durationMin),
      link: url,
      teacherName: settings.teacherName,
    );
    SharePlus.instance.share(
      ShareParams(
        text: message,
        subject: quiz.title,
      ),
    );
  }

  Future<void> _preview(OnlineQuizDraft quiz) async {
    final url = quiz.publishedUrl ?? CloudflareQuizService.getExamUrl(quiz.id);
    final uri = Uri.parse(url);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } else {
      _toast('تعذر فتح المتصفح', error: true);
    }
  }

  Future<void> _confirmDelete(OnlineQuizDraft quiz) async {
    final deleteRemote = quiz.isPublished;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: Text(
          'حذف الكويز',
          style: GoogleFonts.changa(fontSize: 17, fontWeight: FontWeight.bold),
          textAlign: TextAlign.center,
        ),
        content: Text(
          deleteRemote
              ? 'سيتم حذف "${quiz.title}" من الجهاز ومن السيرفر مع كل الإجابات المسجلة.'
              : 'سيتم حذف مسودة "${quiz.title}" نهائياً.',
          style: GoogleFonts.alexandria(fontSize: 13.5),
          textAlign: TextAlign.center,
        ),
        actionsAlignment: MainAxisAlignment.center,
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text('إلغاء', style: GoogleFonts.alexandria()),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.red,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(
              'حذف',
              style: GoogleFonts.alexandria(fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    if (deleteRemote) {
      await _quizService.deleteExamFromServer(quiz.id);
    }
    await _quizService.deleteDraft(quiz.id);
    await _load();
    _toast('تم حذف الكويز');
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primary = Theme.of(context).colorScheme.primary;

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        title: Text(
          'الكويزات الأونلاين',
          style: GoogleFonts.changa(fontSize: 17, fontWeight: FontWeight.bold),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            tooltip: 'تحديث',
            onPressed: _load,
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _load,
              child: CustomScrollView(
                physics: const AlwaysScrollableScrollPhysics(
                  parent: BouncingScrollPhysics(),
                ),
                slivers: [
                  SliverToBoxAdapter(
                    child: _buildHeader(isDark, primary),
                  ),
                  if (_filtered.isEmpty)
                    SliverFillRemaining(
                      hasScrollBody: false,
                      child: _buildEmpty(isDark, primary),
                    )
                  else
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
                      sliver: SliverList.separated(
                        itemCount: _filtered.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 10),
                        itemBuilder: (context, index) => _buildCard(
                          _filtered[index],
                          isDark,
                          primary,
                        ),
                      ),
                    ),
                ],
              ),
            ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openCreate(),
        backgroundColor: primary,
        foregroundColor: isDark ? AppColors.darkOnPrimary : Colors.white,
        icon: Icon(Icons.add_rounded, color: isDark ? AppColors.darkOnPrimary : Colors.white),
        label: Text(
          'كويز جديد',
          style: GoogleFonts.changa(
            fontSize: 13.5,
            fontWeight: FontWeight.bold,
            color: isDark ? AppColors.darkOnPrimary : Colors.white,
          ),
        ),
      ),
    );
  }

  Widget _buildHeader(bool isDark, Color primary) {
    final published = _quizzes.where((q) => q.isPublished).length;
    final drafts = _quizzes.length - published;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: isDark ? AppColors.darkCard : AppColors.lightCard,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
          ),
        ),
        child: Column(
          children: [
            Container(
              height: 40,
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF133224) : AppColors.lightBg,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
                ),
              ),
              child: TextField(
                controller: _searchCtrl,
                textDirection: TextDirection.rtl,
                style: GoogleFonts.alexandria(
                  fontSize: 13,
                  color: isDark ? AppColors.darkText : AppColors.lightInk,
                ),
                onChanged: (val) => setState(() => _search = val),
                decoration: InputDecoration(
                  hintText: 'بحث بالاسم أو المجموعة...',
                  hintStyle: GoogleFonts.alexandria(
                    fontSize: 12,
                    color: isDark ? AppColors.darkMuted : AppColors.lightMuted,
                  ),
                  prefixIcon: Icon(
                    Icons.search_rounded,
                    size: 19,
                    color: isDark ? AppColors.darkMuted : AppColors.lightMuted,
                  ),
                  suffixIcon: _search.isEmpty
                      ? null
                      : IconButton(
                          icon: const Icon(Icons.close_rounded, size: 17),
                          onPressed: () {
                            _searchCtrl.clear();
                            setState(() => _search = '');
                          },
                        ),
                  border: InputBorder.none,
                  contentPadding: const EdgeInsets.symmetric(vertical: 10),
                ),
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                _filterChip('الكل', _quizzes.length, 0, isDark, primary),
                const SizedBox(width: 8),
                _filterChip('منشور', published, 1, isDark, primary),
                const SizedBox(width: 8),
                _filterChip('مسودة', drafts, 2, isDark, primary),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _filterChip(
    String label,
    int count,
    int index,
    bool isDark,
    Color primary,
  ) {
    final selected = _filter == index;
    return Expanded(
      child: GestureDetector(
        onTap: () => setState(() => _filter = index),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 7, horizontal: 4),
          decoration: BoxDecoration(
            color: selected
                ? primary
                : (isDark ? const Color(0xFF133224) : AppColors.lightBg),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: selected
                  ? primary
                  : (isDark ? AppColors.darkBorder : AppColors.lightBorder),
            ),
          ),
          child: Text(
            '$label (${ArabicNumbers.convert(count)})',
            textAlign: TextAlign.center,
            style: GoogleFonts.alexandria(
              fontSize: 12,
              fontWeight: selected ? FontWeight.bold : FontWeight.w600,
              color: selected
                  ? Colors.white
                  : (isDark ? AppColors.darkMuted : AppColors.lightInk),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildEmpty(bool isDark, Color primary) {
    if (_quizzes.isEmpty) {
      return EmptyState(
        message: 'لا توجد كويزات بعد',
        subtitle: 'أنشئ كويز اختيار من متعدد وانشره برابط وكود QR، وتابع إجابات الطلاب فوراً.',
        icon: Icons.quiz_outlined,
        action: ElevatedButton.icon(
          onPressed: () => _openCreate(),
          icon: const Icon(Icons.add_rounded, size: 18),
          label: Text(
            'إنشاء أول كويز',
            style: GoogleFonts.alexandria(fontWeight: FontWeight.bold),
          ),
          style: ElevatedButton.styleFrom(
            backgroundColor: primary,
            foregroundColor: Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 11),
          ),
        ),
      );
    }
    return EmptyState.search(
      onClear: () {
        _searchCtrl.clear();
        setState(() {
          _search = '';
          _filter = 0;
        });
      },
    );
  }

  Widget _buildCard(OnlineQuizDraft quiz, bool isDark, Color primary) {
    final open = quiz.isPublished && !quiz.isClosed;
    final statusColor = !quiz.isPublished
        ? AppColors.orange
        : (quiz.isClosed ? AppColors.muted : AppColors.green);
    final statusLabel = !quiz.isPublished
        ? 'مسودة'
        : (quiz.isClosed ? 'موقوف' : 'نشط');
    final icon = !quiz.isPublished
        ? Icons.edit_note_rounded
        : (quiz.isClosed ? Icons.pause_circle_outline_rounded : Icons.public_rounded);

    return Material(
      color: isDark ? AppColors.darkCard : AppColors.lightCard,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () =>
            quiz.isPublished ? _openDetails(quiz) : _openCreate(draft: quiz),
        child: Container(
          padding: const EdgeInsets.fromLTRB(12, 12, 4, 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
            ),
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(9),
                decoration: BoxDecoration(
                  color: statusColor.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Icon(icon, size: 20, color: statusColor),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      quiz.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.changa(
                        fontSize: 14.5,
                        fontWeight: FontWeight.bold,
                        color: isDark ? AppColors.darkText : AppColors.lightInk,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '${quiz.groupName} • ${ArabicNumbers.convert(quiz.questions.length)} أسئلة • ${ArabicNumbers.convert(quiz.durationMin)} دقيقة',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.alexandria(
                        fontSize: 11.5,
                        color:
                            isDark ? AppColors.darkMuted : AppColors.lightMuted,
                      ),
                    ),
                    const SizedBox(height: 7),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: statusColor.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        statusLabel,
                        style: GoogleFonts.alexandria(
                          fontSize: 10.5,
                          fontWeight: FontWeight.bold,
                          color: statusColor,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              PopupMenuButton<String>(
                icon: Icon(
                  Icons.more_vert_rounded,
                  size: 20,
                  color: isDark ? AppColors.darkMuted : AppColors.lightMuted,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                onSelected: (value) {
                  switch (value) {
                    case 'open':
                      _openDetails(quiz);
                    case 'edit':
                      _openCreate(draft: quiz);
                    case 'toggle':
                      _toggleStatus(quiz);
                    case 'share':
                      _share(quiz);
                    case 'preview':
                      _preview(quiz);
                    case 'delete':
                      _confirmDelete(quiz);
                  }
                },
                itemBuilder: (_) => quiz.isPublished
                    ? [
                        _menuItem('open', Icons.bar_chart_rounded, 'النتائج'),
                        _menuItem(
                          'toggle',
                          open
                              ? Icons.pause_circle_outline_rounded
                              : Icons.play_circle_outline_rounded,
                          open ? 'إيقاف الاستقبال' : 'استئناف الاستقبال',
                        ),
                        _menuItem('share', Icons.share_rounded, 'مشاركة الرابط'),
                        _menuItem(
                          'preview',
                          Icons.open_in_browser_rounded,
                          'معاينة كطالب',
                        ),
                        _menuItem(
                          'delete',
                          Icons.delete_outline_rounded,
                          'حذف',
                          danger: true,
                        ),
                      ]
                    : [
                        _menuItem('edit', Icons.edit_rounded, 'متابعة التعديل'),
                        _menuItem(
                          'delete',
                          Icons.delete_outline_rounded,
                          'حذف المسودة',
                          danger: true,
                        ),
                      ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  PopupMenuItem<String> _menuItem(
    String value,
    IconData icon,
    String label, {
    bool danger = false,
  }) {
    final color = danger ? AppColors.red : null;
    return PopupMenuItem<String>(
      value: value,
      child: Row(
        children: [
          Icon(icon, size: 18, color: color),
          const SizedBox(width: 8),
          Text(
            label,
            style: GoogleFonts.alexandria(
              fontSize: 13,
              color: color,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
