import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_animations.dart';
import '../../core/widgets/app_scale_button.dart';
import '../../data/models/group_model.dart';
import '../../data/models/student_model.dart';
import '../groups/groups_provider.dart';
import '../settings/settings_provider.dart';
import '../students/students_provider.dart';
import 'certificate_editor_screen.dart';
import 'certificate_model.dart';

class CertificatesScreen extends StatefulWidget {
  const CertificatesScreen({super.key});

  @override
  State<CertificatesScreen> createState() => _CertificatesScreenState();
}

class _CertificatesScreenState extends State<CertificatesScreen> {
  String? _selectedGroupId;
  String _searchQuery = '';
  final TextEditingController _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<StudentsProvider>().loadStudents();
      context.read<GroupsProvider>().loadGroups();
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final studentsP = context.watch<StudentsProvider>();
    final groupsP = context.watch<GroupsProvider>();
    final settingsP = context.watch<SettingsProvider>();

    final students = studentsP.allStudents;
    final groups = groupsP.groups;

    final filteredStudents = students.where((s) {
      final matchesGroup = _selectedGroupId == null || s.groupId == _selectedGroupId;
      final matchesQuery = _searchQuery.isEmpty || s.name.toLowerCase().contains(_searchQuery.toLowerCase());
      return matchesGroup && matchesQuery;
    }).toList();

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        title: Text(
          'شهادات التقدير والتفوق',
          style: GoogleFonts.changa(fontSize: 18, fontWeight: FontWeight.bold),
        ),
      ),
      body: studentsP.loading
          ? const Center(child: CircularProgressIndicator(color: AppColors.primary))
          : SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // 1. Custom Creation Quick Button
                  AppScaleButton(
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const CertificateEditorScreen(),
                        ),
                      );
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                      decoration: BoxDecoration(
                        color: isDark ? AppColors.darkCard : Theme.of(context).primaryColor,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: isDark ? AppColors.darkBorder : Theme.of(context).primaryColor.withValues(alpha: 0.2),
                          width: 1.2,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: (isDark ? Colors.black : Theme.of(context).primaryColor).withValues(alpha: isDark ? 0.25 : 0.15),
                            blurRadius: 10,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: (isDark ? AppColors.darkPrimary : Colors.white).withValues(alpha: 0.15),
                              shape: BoxShape.circle,
                            ),
                            child: Icon(
                              Icons.palette_rounded,
                              color: isDark ? AppColors.darkPrimary : Colors.white,
                              size: 24,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'صمم شهادة مخصصة فورية',
                                  style: GoogleFonts.changa(
                                    fontSize: 15,
                                    fontWeight: FontWeight.bold,
                                    color: isDark ? AppColors.darkText : Colors.white,
                                  ),
                                ),
                                Text(
                                  'تخصيص الاسم، المادة، الآيات، والقالب',
                                  style: GoogleFonts.alexandria(
                                    fontSize: 12,
                                    color: isDark ? AppColors.darkMuted : Colors.white70,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Icon(
                            Icons.arrow_forward_ios_rounded,
                            color: isDark ? AppColors.darkPrimary : Colors.white,
                            size: 16,
                          ),
                        ],
                      ),
                    ),
                  ),

                  const SizedBox(height: 18),

                  // 2. Egyptian Certificate Designs Showcase (4 Professional Styles)
                  _buildDesignsShowcase(context, isDark),

                  const SizedBox(height: 22),

                  // 3. Quick Student Selection Header & Search
                  Text(
                    'إصدار شهادة سريعة لطالب:',
                    style: GoogleFonts.changa(fontSize: 15, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 10),

                  // Filter Row (Search + Group Dropdown)
                  Row(
                    children: [
                      // Search field
                      Expanded(
                        child: Container(
                          height: 44,
                          decoration: BoxDecoration(
                            color: Theme.of(context).cardColor,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: isDark ? AppColors.darkBorder : AppColors.border),
                          ),
                          child: TextField(
                            controller: _searchController,
                            onChanged: (val) => setState(() => _searchQuery = val),
                            style: GoogleFonts.alexandria(fontSize: 13),
                            decoration: InputDecoration(
                              hintText: 'ابحث عن طالب...',
                              hintStyle: GoogleFonts.alexandria(color: isDark ? AppColors.darkMuted : AppColors.muted, fontSize: 13),
                              prefixIcon: Icon(Icons.search_rounded, size: 18, color: isDark ? AppColors.darkMuted : AppColors.muted),
                              suffixIcon: _searchQuery.isNotEmpty
                                  ? IconButton(
                                      icon: AnimatedStateIcon(
                                        icon: Icons.close_rounded,
                                        size: 18,
                                        color: isDark ? AppColors.darkMuted : AppColors.muted,
                                      ),
                                      onPressed: () {
                                        _searchController.clear();
                                        setState(() => _searchQuery = '');
                                      },
                                    )
                                  : null,
                              border: InputBorder.none,
                              contentPadding: const EdgeInsets.symmetric(vertical: 11),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),

                      // Group Dropdown
                      Container(
                        height: 44,
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        decoration: BoxDecoration(
                          color: Theme.of(context).cardColor,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: isDark ? AppColors.darkBorder : AppColors.border),
                        ),
                        child: DropdownButtonHideUnderline(
                          child: DropdownButton<String?>(
                            value: _selectedGroupId,
                            hint: Text('كل المجموعات', style: GoogleFonts.alexandria(fontSize: 12)),
                            items: [
                              DropdownMenuItem<String?>(
                                value: null,
                                child: Text('كل المجموعات', style: GoogleFonts.alexandria(fontSize: 12)),
                              ),
                              ...groups.map((g) => DropdownMenuItem<String?>(
                                    value: g.id,
                                    child: Text(g.name, style: GoogleFonts.alexandria(fontSize: 12)),
                                  )),
                            ],
                            onChanged: (val) => setState(() => _selectedGroupId = val),
                          ),
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 14),

                  // 3. Students List
                  if (filteredStudents.isEmpty)
                    Center(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 24),
                        child: Column(
                          children: [
                            Icon(Icons.person_off_outlined, size: 40, color: isDark ? AppColors.darkMuted : AppColors.muted),
                            const SizedBox(height: 8),
                            Text('لا يوجد طلاب مطابقين للبحث', style: GoogleFonts.alexandria(color: isDark ? AppColors.darkMuted : AppColors.muted)),
                          ],
                        ),
                      ),
                    )
                  else
                    ListView.separated(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: filteredStudents.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 8),
                      itemBuilder: (context, idx) {
                        final student = filteredStudents[idx];
                        final group = groups.where((g) => g.id == student.groupId).firstOrNull;
                        final card = _buildStudentCertificateCard(
                          student: student,
                          group: group,
                          teacherName: settingsP.teacherName,
                          isDark: isDark,
                        );
                        return idx < 10 ? card.animateEntrance(index: idx) : card;
                      },
                    ),
                ],
              ),
            ),
    );
  }

  Widget _buildStudentCertificateCard({
    required StudentModel student,
    GroupModel? group,
    required String teacherName,
    required bool isDark,
  }) {
    final groupName = group?.name ?? 'عامة';
    final hasSubject = group?.subject != null && group!.subject!.isNotEmpty;

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: isDark ? AppColors.darkBorder : AppColors.border),
      ),
      child: Row(
        children: [
          // Avatar
          Hero(
            tag: 'student_avatar_${student.id}',
            flightShuttleBuilder: AppHeroHelper.flightShuttleBuilder,
            child: Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: AppColors.chipTeal,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Center(
                child: Text(
                  student.name.isNotEmpty ? student.name[0] : 'ط',
                  style: GoogleFonts.changa(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: AppColors.primary,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 12),

          // Name and Group
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  student.name,
                  style: GoogleFonts.changa(fontSize: 14, fontWeight: FontWeight.bold),
                ),
                Text(
                  'مجموعة: $groupName${hasSubject ? " (${group.subject})" : ""}',
                  style: GoogleFonts.alexandria(fontSize: 11.5, color: isDark ? AppColors.darkMuted : AppColors.muted),
                ),
              ],
            ),
          ),

          // Dedicated Certificate Button
          AppScaleButton(
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => CertificateEditorScreen(
                    initialStudent: student,
                    initialGroup: group,
                  ),
                ),
              );
            },
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: isDark
                    ? const Color(0xFF2E1A04)
                    : const Color(0xFFFEF3C7),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: const Color(0xFFD4AF37).withValues(alpha: 0.6),
                  width: 1.1,
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.workspace_premium_rounded, size: 18, color: Color(0xFFD97706)),
                  const SizedBox(width: 6),
                  Text(
                    'تصميم الشهادة',
                    style: GoogleFonts.changa(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: isDark ? const Color(0xFFFBBF24) : const Color(0xFF92660A),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDesignsShowcase(BuildContext context, bool isDark) {
    final styles = [
      {
        'style': CertificateDesignStyle.school,
        'title': 'المدارس والأزهر',
        'subtitle': 'ختم النسر والإطار الرسمي',
        'icon': Icons.account_balance_rounded,
        'color': const Color(0xFF047857),
      },
      {
        'style': CertificateDesignStyle.tutorCenter,
        'title': 'السنتر والأستاذ',
        'subtitle': 'لوحة شرف وباركود تحقق',
        'icon': Icons.emoji_events_rounded,
        'color': const Color(0xFFD97706),
      },
      {
        'style': CertificateDesignStyle.printShop,
        'title': 'المطابع والمكتبات',
        'subtitle': 'كلاسيك الفجالة المذهب',
        'icon': Icons.workspace_premium_rounded,
        'color': const Color(0xFFB45309),
      },
      {
        'style': CertificateDesignStyle.royalLuxury,
        'title': 'التفوق الملكي الفاخر',
        'subtitle': 'الزمرد وعلامة مائية',
        'icon': Icons.diamond_rounded,
        'color': const Color(0xFF1E3A8A),
      },
      {
        'style': CertificateDesignStyle.classicGold,
        'title': 'الذهبي الكلاسيك',
        'subtitle': 'إطار عربي مذهب وخلفية كريمية',
        'icon': Icons.auto_awesome_rounded,
        'color': const Color(0xFFC49A2A),
      },
      {
        'style': CertificateDesignStyle.whiteGold,
        'title': 'الأبيض والذهبي',
        'subtitle': 'شريط كحلي/ذهبي مع ختم',
        'icon': Icons.military_tech_rounded,
        'color': const Color(0xFF1A2744),
      },
      {
        'style': CertificateDesignStyle.navyWave,
        'title': 'النيفي بلو',
        'subtitle': 'أمواج ذهبية وكحلية وميدالية',
        'icon': Icons.waves_rounded,
        'color': const Color(0xFF1B2B6B),
      },
      {
        'style': CertificateDesignStyle.floralTeal,
        'title': 'الزيتي الورود',
        'subtitle': 'إطار ورود ذهبية وشريط أخضر',
        'icon': Icons.local_florist_rounded,
        'color': const Color(0xFF2D7D72),
      },
      {
        'style': CertificateDesignStyle.officialBlue,
        'title': 'الأزرق الرسمي',
        'subtitle': 'إطار هندسي فضي رأسي',
        'icon': Icons.verified_rounded,
        'color': const Color(0xFF3A5080),
      },
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'نماذج وتصاميم الشهادات المعتمدة:',
              style: GoogleFonts.changa(fontSize: 14, fontWeight: FontWeight.bold),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(
                color: const Color(0xFFD97706).withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                '9 قوالب احترافية',
                style: GoogleFonts.alexandria(fontSize: 10.5, fontWeight: FontWeight.bold, color: const Color(0xFFD97706)),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        SizedBox(
          height: 94,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: styles.length,
            separatorBuilder: (_, _) => const SizedBox(width: 10),
            itemBuilder: (ctx, i) {
              final item = styles[i];
              final style = item['style'] as CertificateDesignStyle;
              final color = item['color'] as Color;

              return AppScaleButton(
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => CertificateEditorScreen(initialDesign: style),
                    ),
                  );
                },
                child: Container(
                  width: 160,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: isDark ? AppColors.darkCard : Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: isDark ? AppColors.darkBorder : const Color(0xFFE2E8F0),
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: color.withValues(alpha: isDark ? 0.15 : 0.08),
                        blurRadius: 8,
                        offset: const Offset(0, 3),
                      ),
                    ],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(6),
                            decoration: BoxDecoration(
                              color: color.withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Icon(item['icon'] as IconData, color: color, size: 16),
                          ),
                          const Spacer(),
                          const Icon(Icons.arrow_forward_ios_rounded, size: 12, color: Colors.grey),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        item['title'] as String,
                        style: GoogleFonts.alexandria(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: isDark ? Colors.white : AppColors.ink,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      Text(
                        item['subtitle'] as String,
                        style: GoogleFonts.alexandria(
                          fontSize: 9.5,
                          color: isDark ? AppColors.darkMuted : const Color(0xFF64748B),
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

