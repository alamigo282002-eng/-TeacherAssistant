import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/arabic_numbers.dart';
import '../../../core/utils/date_helper.dart';
import '../../../data/models/group_model.dart';
import '../../groups/group_profile_screen.dart';
import '../home_provider.dart';

/// ويدجت قسم باقي حصص اليوم للشاشة الرئيسية
/// تعرض باقي حصص اليوم في حاوية مجمعة أنيقة وموحدة دون تكرار الحصة المعروضة في الكارت الرئيسي
class HomeTodayGroupsSection extends StatelessWidget {
  final HomeProvider homeP;
  final bool isDark;
  final bool showSessionQuotaBadge;
  final List<String>? teacherSubjects;
  final VoidCallback onRefreshHome;

  const HomeTodayGroupsSection({
    super.key,
    required this.homeP,
    required this.isDark,
    required this.showSessionQuotaBadge,
    this.teacherSubjects,
    required this.onRefreshHome,
  });

  static const Map<String, String> _arabicToWesternDigits = {
    '٠': '0',
    '١': '1',
    '٢': '2',
    '٣': '3',
    '٤': '4',
    '٥': '5',
    '٦': '6',
    '٧': '7',
    '٨': '8',
    '٩': '9',
  };

  String _normalizeDay(String day) => day.trim().replaceAll('إ', 'ا');

  int _parseStartMinutes(String timeStr) {
    final trimmed = timeStr.trim();
    if (trimmed.isEmpty) return 24 * 60;

    final buffer = StringBuffer();
    for (int i = 0; i < trimmed.length; i++) {
      final ch = trimmed[i];
      buffer.write(_arabicToWesternDigits[ch] ?? ch);
    }
    final normalized = buffer.toString();

    final hasPm = normalized.contains('م') || normalized.toUpperCase().contains('PM');
    final hasAm = normalized.contains('ص') || normalized.toUpperCase().contains('AM');

    final clean = normalized.replaceAll(RegExp(r'[^0-9:]'), '');
    final parts = clean.split(':');
    if (parts.length < 2) return 24 * 60;

    int? h = int.tryParse(parts[0]);
    int? m = int.tryParse(parts[1]);
    if (h == null || m == null) return 24 * 60;

    if (hasPm && h < 12) {
      h += 12;
    } else if (hasAm && h == 12) {
      h = 0;
    }
    return h * 60 + m;
  }

  GroupDay? _todaySessionFor(GroupModel group, String normalizedToday) {
    final matches = group.days
        .where((d) => _normalizeDay(d.day) == normalizedToday)
        .toList();
    if (matches.isEmpty) return null;
    matches.sort(
      (a, b) => _parseStartMinutes(a.time).compareTo(_parseStartMinutes(b.time)),
    );
    return matches.first;
  }

  bool _isDefaultSubjectList(List<String> subjects) {
    if (subjects.length != AppConstants.defaultSubjects.length) return false;
    for (int i = 0; i < subjects.length; i++) {
      if (subjects[i] != AppConstants.defaultSubjects[i]) return false;
    }
    return true;
  }

  bool _shouldShowSubject(List<GroupModel> allTodayGroups) {
    final subjects = teacherSubjects;
    if (subjects != null) {
      if (subjects.length <= 1) return false;
      if (!_isDefaultSubjectList(subjects)) return true;
    }
    final distinctSubjects = allTodayGroups
        .map((g) => (g.subject ?? '').trim())
        .where((s) => s.isNotEmpty && s != 'عام')
        .toSet();
    return distinctSubjects.length > 1;
  }

  String _fitRowMetadata({
    required GroupModel group,
    required int studentCount,
    required bool showSubject,
    required double maxWidth,
    required TextStyle style,
    required TextScaler textScaler,
    required TextDirection textDirection,
  }) {
    final typeLabel = group.type.label;
    final studentsText = studentCount == 0
        ? 'مفيش طلاب لسه'
        : ArabicNumbers.formatStudentsCount(studentCount);
    final concise = '$typeLabel · $studentsText';

    final subject = (group.subject ?? '').trim();
    final hasSubject = showSubject && subject.isNotEmpty && subject != 'عام';
    final withSubject = hasSubject ? '$subject · $concise' : concise;

    if (!maxWidth.isFinite) {
      return withSubject;
    }

    bool fits(String text) {
      final painter = TextPainter(
        text: TextSpan(text: text, style: style),
        maxLines: 1,
        textScaler: textScaler,
        textDirection: textDirection,
      )..layout(maxWidth: maxWidth);
      return !painter.didExceedMaxLines && painter.width <= maxWidth;
    }

    if (hasSubject && fits(withSubject)) {
      return withSubject;
    }
    if (fits(concise)) {
      return concise;
    }
    if (studentCount == 0) {
      final compactEmpty = '$typeLabel · بدون طلاب';
      if (fits(compactEmpty)) {
        return compactEmpty;
      }
    }
    return concise;
  }

  @override
  Widget build(BuildContext context) {
    final groups = homeP.todaysGroups;

    // تحديد هوية الحصة المعروضة بالفعل في بطاقة الـ Hero بالأعلى
    final featuredGroupId = homeP.activeSessions.isNotEmpty
        ? homeP.activeSessions.first.group.id
        : homeP.nextSession?.group.id;

    // 1. إخفاء القسم بالكامل إذا كانت هناك حصة واحدة فقط وهي معروضة بالفعل بالأعلى
    if (groups.length <= 1 && (groups.isEmpty || groups.first.id == featuredGroupId)) {
      return const SizedBox.shrink();
    }

    final normalizedToday = _normalizeDay(AppDateUtils.todayArabicDayName());

    // 2. استبعاد الحصة المعروضة بالأعلى منعاً للتكرار، مع ترتيب باقي الحصص تصاعدياً حسب الموعد
    final remainingGroups = groups.where((g) => g.id != featuredGroupId).toList()
      ..sort((a, b) {
        final aTime = _todaySessionFor(a, normalizedToday)?.time ?? '';
        final bTime = _todaySessionFor(b, normalizedToday)?.time ?? '';
        final cmp = _parseStartMinutes(aTime).compareTo(_parseStartMinutes(bTime));
        if (cmp != 0) return cmp;
        return a.name.compareTo(b.name);
      });

    if (remainingGroups.isEmpty) {
      return const SizedBox.shrink();
    }

    final remainingPrep = homeP.remainingPrepCount;
    final showSubject = _shouldShowSubject(groups);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // ترويسة القسم: "باقي حصص النهاردة" وشارة حالة التحضير بالأرقام العربية الشرقية
        Row(
          children: [
            Text(
              'باقي حصص النهاردة',
              style: GoogleFonts.changa(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: isDark ? AppColors.darkText : AppColors.lightInk,
              ),
            ),
            const SizedBox(width: 8),

            // شارة واحدة فقط ذات مغزى
            if (remainingPrep > 0)
              Flexible(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: isDark ? AppColors.darkOrangeSoft : AppColors.orangeSoft,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.hourglass_top_rounded,
                        size: 13,
                        color: isDark ? AppColors.darkOrange : AppColors.orange,
                      ),
                      const SizedBox(width: 4),
                      Flexible(
                        child: Text(
                          'فاضل ${ArabicNumbers.convert(remainingPrep)} للحضور',
                          style: GoogleFonts.alexandria(
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            color: isDark ? AppColors.darkOrange : const Color(0xFF92400E),
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
              )
            else
              Flexible(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: (isDark ? AppColors.darkPrimary : AppColors.lightPrimary)
                        .withValues(alpha: 0.10),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    'كل الحصص اتحضرت ✓',
                    style: GoogleFonts.alexandria(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: isDark ? AppColors.darkPrimary : AppColors.lightPrimary,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
          ],
        ),

        const SizedBox(height: 10),

        // الحاوية المجمعة الأنيقة الوحيدة لقائمة الحصص
        Container(
          decoration: BoxDecoration(
            color: isDark ? AppColors.darkCard : AppColors.lightCard,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
              width: 1.0,
            ),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              padding: EdgeInsets.zero,
              itemCount: remainingGroups.length,
              separatorBuilder: (_, _) => Divider(
                height: 1,
                thickness: 1,
                color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
              ),
              itemBuilder: (context, index) {
                final group = remainingGroups[index];
                final isPrepared = homeP.preparedGroupIds.contains(group.id);
                final studentCount = homeP.groupStudentCounts[group.id] ?? 0;
                final todayDay = _todaySessionFor(group, normalizedToday);
                final timeStr = todayDay?.time ?? '';

                final metadataStyle = GoogleFonts.alexandria(
                  fontSize: 11.5,
                  color: isDark ? AppColors.darkMuted : AppColors.lightMuted,
                );
                final preparedColor = isDark ? AppColors.darkPrimary : AppColors.lightSecondary;

                return InkWell(
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => GroupProfileScreen(group: group),
                      ),
                    ).then((_) => onRefreshHome());
                  },
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    child: Row(
                      children: [
                        // العمود الأيمن (بداية السطر في RTL): الوقت + شريط لوني عمودي رفيع للمجموعة
                        Text(
                          ArabicNumbers.formatTime12(timeStr),
                          style: GoogleFonts.alexandria(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            color: isDark ? AppColors.darkText : AppColors.lightInk,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          width: 3.5,
                          height: 32,
                          decoration: BoxDecoration(
                            color: group.color,
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                        const SizedBox(width: 12),

                        // العمود الأوسط: سطران كحد أقصى (الاسم + تم التحضير / البيانات المختصرة)
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              // السطر 1: اسم المجموعة بخط بارز + نص/أيقونة "تم التحضير" الخضراء
                              Row(
                                children: [
                                  Flexible(
                                    child: Text(
                                      group.name,
                                      style: GoogleFonts.changa(
                                        fontSize: 14.5,
                                        fontWeight: FontWeight.bold,
                                        color: isDark ? AppColors.darkText : AppColors.lightInk,
                                      ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                  if (isPrepared) ...[
                                    const SizedBox(width: 6),
                                    Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(
                                          Icons.check_circle_rounded,
                                          size: 13,
                                          color: preparedColor,
                                        ),
                                        const SizedBox(width: 3),
                                        Text(
                                          'تم التحضير',
                                          style: GoogleFonts.alexandria(
                                            fontSize: 11,
                                            fontWeight: FontWeight.bold,
                                            color: preparedColor,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ],
                              ),
                              const SizedBox(height: 3),

                              // السطر 2: سطر البيانات الهادئ المختصر المفصول بنقاط وسطية دون قص نصي
                              LayoutBuilder(
                                builder: (context, constraints) {
                                  final metadata = _fitRowMetadata(
                                    group: group,
                                    studentCount: studentCount,
                                    showSubject: showSubject,
                                    maxWidth: constraints.maxWidth,
                                    style: metadataStyle,
                                    textScaler: MediaQuery.textScalerOf(context),
                                    textDirection: Directionality.of(context),
                                  );
                                  return Text(
                                    metadata,
                                    style: metadataStyle,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  );
                                },
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),

                        // العمود الأيسر (نهاية السطر في RTL): سهم التوجيه لليسار
                        Icon(
                          Icons.chevron_left_rounded,
                          textDirection: TextDirection.ltr,
                          size: 20,
                          color: isDark ? AppColors.darkMuted : AppColors.lightMuted,
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      ],
    ).animate().fadeIn(duration: 350.ms, delay: 200.ms).slideY(begin: 0.1, end: 0);
  }
}
