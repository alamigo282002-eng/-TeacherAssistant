import 'dart:io';
import 'dart:math';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/pdf_generator.dart';
import '../../core/widgets/app_scale_button.dart';
import '../../core/widgets/app_toast.dart';
import '../../core/widgets/pdf_viewer_screen.dart';
import '../../data/models/group_model.dart';
import '../../data/models/student_model.dart';
import '../groups/groups_provider.dart';
import '../settings/settings_provider.dart';
import '../students/students_provider.dart';
import 'certificate_model.dart';
import 'widgets/certificate_visual_renderer.dart';

class CertificateEditorScreen extends StatefulWidget {
  final StudentModel? initialStudent;
  final GroupModel? initialGroup;
  final String? initialReason;
  final String? initialRank;
  final CertificateDesignStyle? initialDesign;

  const CertificateEditorScreen({
    super.key,
    this.initialStudent,
    this.initialGroup,
    this.initialReason,
    this.initialRank,
    this.initialDesign,
  });

  @override
  State<CertificateEditorScreen> createState() => _CertificateEditorScreenState();
}

class _CertificateEditorScreenState extends State<CertificateEditorScreen> {
  List<StudentModel> _students = [];
  List<GroupModel> _groups = [];
  bool _loading = true;

  late TextEditingController _studentNameCtrl;
  late TextEditingController _titleCtrl;
  late TextEditingController _reasonCtrl;
  late TextEditingController _quranCtrl;
  late TextEditingController _rankCtrl;
  late TextEditingController _teacherCtrl;
  late TextEditingController _institutionCtrl;
  late TextEditingController _dateCtrl;

  // Premium & Multi-Design Controllers
  late TextEditingController _serialCtrl;
  late TextEditingController _watermarkCtrl;
  late TextEditingController _principalTitleCtrl;
  late TextEditingController _principalNameCtrl;

  String? _selectedGroupId;
  String _selectedSubject = '';
  String _selectedTheme = 'gold'; // 'gold', 'navy', 'emerald', 'burgundy'

  CertificateDesignStyle _selectedDesign = CertificateDesignStyle.school;
  CertificateOrientation _selectedOrientation = CertificateOrientation.landscape;
  CertificateSealType _selectedSeal = CertificateSealType.goldenMedal;
  bool _showQr = true;
  bool _showWatermark = true;

  final List<Map<String, String>> _quranPresets = [
    {
      'title': 'يرفع الله الذين آمنوا',
      'text': '﴿ يَرْفَعِ اللَّهُ الَّذِينَ آمَنُوا مِنكُمْ وَالَّذِينَ أُوتُوا الْعِلْمَ دَرَجَاتٍ ﴾',
    },
    {
      'title': 'وقل اعملوا',
      'text': '﴿ وَقُلِ اعْمَلُوا فَسَيَرَى اللَّهُ عَمَلَكُمْ وَرَسُولُهُ وَالْمُؤْمِنُونَ ﴾',
    },
    {
      'title': 'إنا لا نضيع أجر من أحسن عملا',
      'text': '﴿ إِنَّا لَا نُضِيعُ أَجْرَ مَنْ أَحْسَنَ عَمَلًا ﴾',
    },
    {
      'title': 'وقل رب زدني علما',
      'text': '﴿ وَقُل رَّبِّ زِدْنِي عِلْمًا ﴾',
    },
    {
      'title': 'حكمة (من جد وجد)',
      'text': '« مَن جَدَّ وَجَدَ، وَمَن زَرَعَ حَصَدَ، وَمَن سَارَ عَلَى الدَّرْبِ وَصَلَ »',
    },
  ];

  final List<String> _reasonPresets = [
    'تقديراً لتفوقه الباهر وحصوله على أعلى الدرجات والالتزام بالأخلاق والواجبات المدرسية.',
    'تقديراً لحصوله على المركز الأول في الاختبار الشهري والتميز العلمي المشرف.',
    'تقديراً لحصوله على الدرجة النهائية 100% في الاختبار والاجتهاد الدائم.',
    'تقديراً لالتزامه التام بالحضور والمواظبة والمشاركة الفعالة والأداء المثالي.',
    'تقديراً لحفظ ومراجعة الأجزاء المقررة بإتقان وسلوك تربوي متميز.',
  ];

  final List<String> _rankPresets = [
    'المركز الأول 🥇',
    'المركز الثاني 🥈',
    'المركز الثالث 🥉',
    'الدرجة النهائية 💯',
    'امتياز مع مرتبة الشرف 🎖️',
    'طالب الشهر المثالي ⭐',
  ];

  @override
  void initState() {
    super.initState();
    final settings = context.read<SettingsProvider>();
    final teacher = settings.teacherName.isNotEmpty && settings.teacherName != 'المعلم'
        ? settings.teacherName
        : 'أحمد علي';

    final now = DateTime.now();
    final dateFormatted = '${now.year}/${now.month.toString().padLeft(2, '0')}/${now.day.toString().padLeft(2, '0')}';
    final randomSuffix = (1000 + Random().nextInt(9000)).toString();

    _studentNameCtrl = TextEditingController(text: widget.initialStudent?.name ?? '');
    _titleCtrl = TextEditingController(text: 'شـهـادة شـكـر وتـقـديـر وتـفـوّق');
    _reasonCtrl = TextEditingController(text: widget.initialReason ?? _reasonPresets.first);
    _quranCtrl = TextEditingController(text: _quranPresets.first['text']);
    _rankCtrl = TextEditingController(text: widget.initialRank ?? 'المركز الأول 🥇');
    _teacherCtrl = TextEditingController(text: teacher);
    _institutionCtrl = TextEditingController(text: 'جمهورية مصر العربية - وزارة التربية والتعليم');
    _dateCtrl = TextEditingController(text: dateFormatted);

    _serialCtrl = TextEditingController(text: 'EGY-2026-$randomSuffix');
    _watermarkCtrl = TextEditingController(text: 'مُعْتَمَد');
    _principalTitleCtrl = TextEditingController(text: 'ناظر / مدير المدرسة');
    _principalNameCtrl = TextEditingController(text: 'يعتمد رسمياً');

    _selectedDesign = widget.initialDesign ?? CertificateDesignStyle.school;
    _selectedGroupId = widget.initialGroup?.id ?? widget.initialStudent?.groupId;
    _selectedSubject = widget.initialGroup?.subject ?? '';

    _loadData();
  }

  void _generateNewSerialNumber() {
    final randomSuffix = (1000 + Random().nextInt(9000)).toString();
    setState(() {
      _serialCtrl.text = 'EGY-2026-$randomSuffix';
    });
  }

  Future<void> _loadData() async {
    final studentsP = context.read<StudentsProvider>();
    final groupsP = context.read<GroupsProvider>();
    await studentsP.loadStudents();
    await groupsP.loadGroups();
    final students = studentsP.allStudents;
    final groups = groupsP.groups;
    if (mounted) {
      setState(() {
        _students = students;
        _groups = groups;
        if (_selectedGroupId != null && _selectedSubject.isEmpty && groups.isNotEmpty) {
          final g = _groups.firstWhere((element) => element.id == _selectedGroupId, orElse: () => groups.first);
          _selectedSubject = g.subject ?? '';
        }
        _loading = false;
      });
    }
  }

  @override
  void dispose() {
    _studentNameCtrl.dispose();
    _titleCtrl.dispose();
    _reasonCtrl.dispose();
    _quranCtrl.dispose();
    _rankCtrl.dispose();
    _teacherCtrl.dispose();
    _institutionCtrl.dispose();
    _dateCtrl.dispose();
    _serialCtrl.dispose();
    _watermarkCtrl.dispose();
    _principalTitleCtrl.dispose();
    _principalNameCtrl.dispose();
    super.dispose();
  }

  CertificateData _buildCertificateData() {
    final group = _groups.where((g) => g.id == _selectedGroupId).firstOrNull;

    return CertificateData(
      studentName: _studentNameCtrl.text.trim().isNotEmpty ? _studentNameCtrl.text.trim() : 'اسم الطالب المتفوق',
      certificateTitle: _titleCtrl.text.trim(),
      groupName: group?.name ?? (widget.initialGroup?.name ?? ''),
      subject: _selectedSubject.isNotEmpty ? _selectedSubject : (group?.subject ?? ''),
      reason: _reasonCtrl.text.trim(),
      quranVerse: _quranCtrl.text.trim(),
      rankOrGrade: _rankCtrl.text.trim(),
      teacherName: _teacherCtrl.text.trim(),
      institutionName: _institutionCtrl.text.trim(),
      dateStr: _dateCtrl.text.trim(),
      themeKey: _selectedTheme,
      designStyle: _selectedDesign,
      orientation: _selectedOrientation,
      sealType: _selectedSeal,
      serialNumber: _serialCtrl.text.trim(),
      showQrCode: _showQr,
      showWatermark: _showWatermark,
      watermarkText: _watermarkCtrl.text.trim(),
      principalTitle: _principalTitleCtrl.text.trim(),
      principalName: _principalNameCtrl.text.trim(),
    );
  }

  final GlobalKey _certificateKey = GlobalKey();

  Future<File?> _captureCertificateFile() async {
    final cert = _buildCertificateData();
    try {
      final boundary = _certificateKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;
      if (boundary == null) throw Exception('عنصر الشهادة غير جاهز');

      final image = await boundary.toImage(pixelRatio: 3.2);
      final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
      if (byteData == null) throw Exception('تعذر ترميز الصورة');
      final pngBytes = byteData.buffer.asUint8List();

      final dir = await getTemporaryDirectory();
      final safeName = cert.studentName.replaceAll(RegExp(r'[^a-zA-Z0-9\u0600-\u06FF]'), '_');
      final file = File('${dir.path}/شهادة_تقدير_${safeName}_${DateTime.now().millisecondsSinceEpoch}.png');
      await file.writeAsBytes(pngBytes);
      return file;
    } catch (e) {
      if (mounted) {
        AppToast.showError(
          context,
          'حدث خطأ أثناء تجهيز الصورة: $e',
          belowAppBar: true,
        );
      }
      return null;
    }
  }

  Future<void> _shareAsHdImage() async {
    final file = await _captureCertificateFile();
    if (file == null) return;
    final cert = _buildCertificateData();

    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(file.path, mimeType: 'image/png')],
        text: 'شهادة تقدير وتفوق معتمدة للطالب المتميز (${cert.studentName})\n'
            'المادة: ${cert.subject.isNotEmpty ? cert.subject : "عام"}\n'
            'التقدير: ${cert.rankOrGrade}\n'
            'رقم القيد والتوثيق: ${cert.serialNumber}\n'
            'مع خالص التمنيات بدوام التفوق والنجاح! \nأستاذ المادة: أ. ${cert.teacherName}',
        subject: 'شهادة تقدير للطالب ${cert.studentName}',
      ),
    );
  }

  Future<void> _exportAsPdf() async {
    final cert = _buildCertificateData();
    try {
      final bytes = await PdfGenerator.generateCertificatePdfBytes(cert);
      final dir = await getTemporaryDirectory();
      final safeName = cert.studentName.replaceAll(RegExp(r'[^a-zA-Z0-9\u0600-\u06FF]'), '_');
      final file = File('${dir.path}/شهادة_تقدير_${safeName}_${DateTime.now().millisecondsSinceEpoch}.pdf');
      await file.writeAsBytes(bytes);

      if (!mounted) return;
      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => PdfViewerScreen(
            file: file,
            title: 'شهادة تقدير - ${cert.studentName}',
          ),
        ),
      );
    } catch (e) {
      if (mounted) {
        AppToast.showError(
          context,
          'حدث خطأ أثناء تصدير الشهادة كـ PDF: $e',
          belowAppBar: true,
        );
      }
    }
  }

  StudentModel? _findCurrentStudent() {
    if (widget.initialStudent != null) return widget.initialStudent;
    final name = _studentNameCtrl.text.trim();
    if (name.isEmpty) return null;
    return _students.where((s) => s.name == name).firstOrNull;
  }

  void _showShareOptionsDialog() {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final student = _findCurrentStudent();
    final cert = _buildCertificateData();

    final hasParent = student != null && student.parentPhone.isNotEmpty;
    final hasStudent = student != null && student.phone.isNotEmpty;

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => SafeArea(
        top: false,
        child: Container(
          padding: const EdgeInsets.all(22),
          decoration: BoxDecoration(
            color: Theme.of(context).cardColor,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
            border: Border.all(color: isDark ? AppColors.darkBorder : AppColors.border),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.grey.shade400,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'مشاركة شهادة التقدير',
                style: GoogleFonts.changa(fontSize: 17, fontWeight: FontWeight.bold),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 6),
              Text(
                'اختر طريقة إرسال الشهادة للطالب (${cert.studentName})',
                style: GoogleFonts.alexandria(fontSize: 12, color: isDark ? AppColors.darkMuted : AppColors.muted),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 20),

              if (hasParent) ...[
                ElevatedButton.icon(
                  onPressed: () {
                    Navigator.pop(ctx);
                    _shareAsHdImage();
                  },
                  icon: const Icon(Icons.family_restroom_rounded, color: Color(0xFF02120B), size: 20),
                  label: Text(
                    'مشاركة مع ولي الأمر (${student.parentPhone})',
                    style: GoogleFonts.alexandria(fontWeight: FontWeight.bold, fontSize: 13),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF25D366),
                    foregroundColor: const Color(0xFF02120B),
                    padding: const EdgeInsets.symmetric(vertical: 13),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                ),
                const SizedBox(height: 10),
              ],

              if (hasStudent) ...[
                ElevatedButton.icon(
                  onPressed: () {
                    Navigator.pop(ctx);
                    _shareAsHdImage();
                  },
                  icon: Icon(Icons.person_rounded,
                      color: Theme.of(context).brightness == Brightness.dark
                          ? AppColors.darkOnPrimary
                          : Colors.white,
                      size: 20),
                  label: Text(
                    'مشاركة مع الطالب (${student.phone})',
                    style: GoogleFonts.alexandria(fontWeight: FontWeight.bold, fontSize: 13),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Theme.of(context).brightness == Brightness.dark
                        ? AppColors.darkPrimary
                        : AppColors.primary,
                    foregroundColor: Theme.of(context).brightness == Brightness.dark
                        ? AppColors.darkOnPrimary
                        : Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 13),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                ),
                const SizedBox(height: 10),
              ],

              OutlinedButton.icon(
                onPressed: () {
                  Navigator.pop(ctx);
                  _shareAsHdImage();
                },
                icon: const Icon(Icons.share_rounded, size: 20),
                label: Text(
                  'مشاركة صورة HD (واتساب / أي تطبيق)',
                  style: GoogleFonts.alexandria(fontWeight: FontWeight.bold, fontSize: 13),
                ),
                style: OutlinedButton.styleFrom(
                  foregroundColor: isDark ? AppColors.darkPrimary : AppColors.primary,
                  side: BorderSide(color: isDark ? AppColors.darkPrimary : AppColors.primary),
                  padding: const EdgeInsets.symmetric(vertical: 13),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                ),
              ),
              const SizedBox(height: 10),

              ElevatedButton.icon(
                onPressed: () {
                  Navigator.pop(ctx);
                  _exportAsPdf();
                },
                icon: const Icon(Icons.picture_as_pdf_rounded, color: Colors.white, size: 20),
                label: Text(
                  'تصدير كملف PDF رسمي عالي الدقة للطباعة',
                  style: GoogleFonts.alexandria(fontWeight: FontWeight.bold, fontSize: 13),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFFD97706),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 13),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _applyOccasionPreset(String presetKey) {
    setState(() {
      switch (presetKey) {
        case 'monthly_exam':
          _titleCtrl.text = 'شـهـادة تـفـوق فـي الاخـتـبـار الـشـهـري';
          _rankCtrl.text = 'المركز الأول 🥇';
          _reasonCtrl.text = 'تقديراً لحصوله على المركز الأول في الاختبار الشهري والتفوق العلمي المشرف والالتزام الدراسي المتميز.';
          _selectedDesign = CertificateDesignStyle.tutorCenter;
          _selectedSeal = CertificateSealType.goldenMedal;
          break;
        case 'star_student':
          _titleCtrl.text = 'شـهـادة نـجـم الـشـهـر الـمـثـالـي';
          _rankCtrl.text = 'طالب الشهر المثالي ⭐';
          _reasonCtrl.text = 'تقديراً للالتزام التام بالمواظبة والحضور والتفاعل الإيجابي والأخلاق الحميدة داخل الفصل والمركز.';
          _selectedDesign = CertificateDesignStyle.tutorCenter;
          _selectedSeal = CertificateSealType.starRibbon;
          break;
        case 'perfect_score':
          _titleCtrl.text = 'شـهـادة الـدرجـة الـنـهـائـيـة 100%';
          _rankCtrl.text = 'الدرجة النهائية 💯';
          _reasonCtrl.text = 'تقديراً لتحقيق الدرجة النهائية الكاملة 100% وإتقان كافة أسئلة المنهج والامتحان باحترافية تامة.';
          _selectedDesign = CertificateDesignStyle.school;
          _selectedSeal = CertificateSealType.eagleStamp;
          break;
        case 'quran':
          _titleCtrl.text = 'شـهـادة حـفـظ وتـرتـيـل الـقـرآن الـكـريـم';
          _rankCtrl.text = 'إتقان بامتياز 🏅';
          _reasonCtrl.text = 'تقديراً لإتمام حفظ ومراجعة الأجزاء المقررة بإتقان مع أحكام التجويد وحسن السلوك والأدب القرآني.';
          _selectedDesign = CertificateDesignStyle.printShop;
          _selectedSeal = CertificateSealType.academicShield;
          _selectedTheme = 'emerald';
          break;
        case 'royal_vip':
          _titleCtrl.text = 'وسـام الـتـفـوق والـريـادة الأكـاديـمـيـة';
          _rankCtrl.text = 'مرتبة الشرف الأولى 👑';
          _reasonCtrl.text = 'تقديراً للإنجاز الأكاديمي الاستثنائي والريادة بين أوائل الصف والاجتهاد المستمر والتميز الفريد.';
          _selectedDesign = CertificateDesignStyle.royalLuxury;
          _selectedSeal = CertificateSealType.goldenMedal;
          _selectedTheme = 'gold';
          break;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        title: Text(
          'استوديو تصميم الشهادات الاحترافية',
          style: GoogleFonts.changa(fontSize: 17, fontWeight: FontWeight.bold),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.share_rounded, color: Colors.white),
            tooltip: 'مشاركة الشهادة',
            onPressed: _showShareOptionsDialog,
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator(color: AppColors.primary))
          : SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // 1. Live Interactive Visual Certificate Card
                  RepaintBoundary(
                    key: _certificateKey,
                    child: CertificateVisualRenderer(
                      cert: _buildCertificateData(),
                      isInteractive: true,
                    ),
                  ),

                  const SizedBox(height: 16),

                  // Actions Row (3 Export Options)
                  Row(
                    children: [
                      Expanded(
                        child: ElevatedButton.icon(
                          onPressed: _shareAsHdImage,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFFD97706),
                            padding: const EdgeInsets.symmetric(vertical: 13),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                          ),
                          icon: const Icon(Icons.image_rounded, color: Colors.white, size: 18),
                          label: Text(
                            'صورة HD',
                            style: GoogleFonts.changa(fontWeight: FontWeight.bold, color: Colors.white, fontSize: 12.5),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: ElevatedButton.icon(
                          onPressed: _exportAsPdf,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF0D9488),
                            padding: const EdgeInsets.symmetric(vertical: 13),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                          ),
                          icon: const Icon(Icons.picture_as_pdf_rounded, color: Colors.white, size: 18),
                          label: Text(
                            'طباعة PDF',
                            style: GoogleFonts.changa(fontWeight: FontWeight.bold, color: Colors.white, fontSize: 12.5),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: ElevatedButton.icon(
                          onPressed: _showShareOptionsDialog,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF25D366),
                            foregroundColor: const Color(0xFF02120B),
                            padding: const EdgeInsets.symmetric(vertical: 13),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                          ),
                          icon: const Icon(Icons.chat_rounded, color: Color(0xFF02120B), size: 18),
                          label: Text(
                            'واتساب',
                            style: GoogleFonts.changa(fontWeight: FontWeight.bold, color: const Color(0xFF02120B), fontSize: 12.5),
                          ),
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 22),

                  // 2. Egyptian Certificate Design Styles (4 Distinct Layouts)
                  _buildDesignStyleSelector(isDark),

                  const SizedBox(height: 16),

                  // 3. Orientation & Occasion Presets
                  _buildOrientationAndPresetsSection(isDark),

                  const SizedBox(height: 16),

                  // 4. Premium Verification & Anti-Fraud Suite
                  _buildPremiumVerificationSection(isDark),

                  const SizedBox(height: 16),

                  // 5. Theme Palette Selector
                  _buildThemeSelector(isDark),

                  const SizedBox(height: 16),

                  // 6. Student Picker / Autocomplete
                  _buildStudentPickerSection(isDark),

                  const SizedBox(height: 14),

                  // 7. Group & Subject Pickers
                  _buildGroupAndSubjectSection(isDark),

                  const SizedBox(height: 14),

                  // 8. Certificate Title & Rank Badge
                  _buildTitleAndRankSection(isDark),

                  const SizedBox(height: 14),

                  // 9. Quranic Verse / Slogan Picker
                  _buildQuranVerseSection(isDark),

                  const SizedBox(height: 14),

                  // 10. Reason / Appreciation Presets & Text
                  _buildReasonSection(isDark),

                  const SizedBox(height: 14),

                  // 11. Signatures & Administration
                  _buildFooterMetaSection(isDark),

                  const SizedBox(height: 40),
                ],
              ),
            ),
    );
  }

  // ---------------------------------------------------------------------------
  // 2. DESIGN STYLES SELECTOR (المدارس، السنتر، المطابع، الملكي)
  // ---------------------------------------------------------------------------
  Widget _buildDesignStyleSelector(bool isDark) {
    final styles = [
      {
        'style': CertificateDesignStyle.school,
        'title': 'المدارس والأزهر',
        'subtitle': 'ختم النسر والإطار الرسمي',
        'icon': Icons.account_balance_rounded,
        'badge': 'رسمي مصري',
      },
      {
        'style': CertificateDesignStyle.tutorCenter,
        'title': 'السنتر والأستاذ',
        'subtitle': 'لوحة شرف وباركود تحقق',
        'icon': Icons.emoji_events_rounded,
        'badge': 'الأكثر طلباً',
      },
      {
        'style': CertificateDesignStyle.printShop,
        'title': 'المطابع والمكتبات',
        'subtitle': 'إطار الجيلوش وشريطة الوسام',
        'icon': Icons.workspace_premium_rounded,
        'badge': 'كلاسيك الفجالة',
      },
      {
        'style': CertificateDesignStyle.royalLuxury,
        'title': 'التفوق الملكي الفاخر',
        'subtitle': 'الزمرد وعلامة مائية فاخرة',
        'icon': Icons.diamond_rounded,
        'badge': 'إصدار فاخر',
      },
      {
        'style': CertificateDesignStyle.classicGold,
        'title': 'الذهبي الكلاسيك',
        'subtitle': 'إطار عربي مذهب وخلفية كريمية',
        'icon': Icons.auto_awesome_rounded,
        'badge': 'كلاسيك ذهبي',
      },
      {
        'style': CertificateDesignStyle.whiteGold,
        'title': 'الأبيض والذهبي',
        'subtitle': 'شريط كحلي/ذهبي مع ختم',
        'icon': Icons.military_tech_rounded,
        'badge': 'أبيض أنيق',
      },
      {
        'style': CertificateDesignStyle.navyWave,
        'title': 'النيفي بلو',
        'subtitle': 'أمواج ذهبية وكحلية وميدالية',
        'icon': Icons.waves_rounded,
        'badge': 'أمواج فاخرة',
      },
      {
        'style': CertificateDesignStyle.floralTeal,
        'title': 'الزيتي الورود',
        'subtitle': 'إطار ورود ذهبية وشريط أخضر',
        'icon': Icons.local_florist_rounded,
        'badge': 'ورود كلاسيك',
      },
      {
        'style': CertificateDesignStyle.officialBlue,
        'title': 'الأزرق الرسمي',
        'subtitle': 'إطار هندسي فضي رأسي',
        'icon': Icons.verified_rounded,
        'badge': 'رسمي أزرق',
      },
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text('اختر نموذج وتصميم الشهادة:', style: GoogleFonts.changa(fontSize: 14, fontWeight: FontWeight.bold)),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(
                color: const Color(0xFFD97706).withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                '9 قوالب',
                style: GoogleFonts.alexandria(fontSize: 10, fontWeight: FontWeight.bold, color: const Color(0xFFD97706)),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            childAspectRatio: 2.1,
            crossAxisSpacing: 8,
            mainAxisSpacing: 8,
          ),
          itemCount: styles.length,
          itemBuilder: (ctx, i) {
            final item = styles[i];
            final style = item['style'] as CertificateDesignStyle;
            final isSelected = _selectedDesign == style;
            final primaryColor = Theme.of(context).primaryColor;

            return AppScaleButton(
              onTap: () => setState(() => _selectedDesign = style),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: isSelected
                      ? (isDark ? primaryColor.withValues(alpha: 0.3) : primaryColor.withValues(alpha: 0.12))
                      : Theme.of(context).cardColor,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: isSelected ? primaryColor : (isDark ? AppColors.darkBorder : AppColors.border),
                    width: isSelected ? 2.2 : 1,
                  ),
                ),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: isSelected ? primaryColor : (isDark ? const Color(0xFF26332C) : const Color(0xFFF1F5F9)),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(
                        item['icon'] as IconData,
                        size: 20,
                        color: isSelected ? Colors.white : (isDark ? AppColors.darkMuted : AppColors.muted),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            item['title'] as String,
                            style: GoogleFonts.alexandria(
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                              color: isSelected ? primaryColor : (isDark ? Colors.white : AppColors.ink),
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
                  ],
                ),
              ),
            );
          },
        ),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // 3. ORIENTATION & OCCASION PRESETS
  // ---------------------------------------------------------------------------
  Widget _buildOrientationAndPresetsSection(bool isDark) {
    final isLandscape = _selectedOrientation == CertificateOrientation.landscape;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: isDark ? AppColors.darkBorder : AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Orientation toggle
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('اتجاه ومقاس الشهادة:', style: GoogleFonts.changa(fontSize: 13.5, fontWeight: FontWeight.bold)),
              Row(
                children: [
                  ChoiceChip(
                    label: Text('أفقي A4', style: GoogleFonts.alexandria(fontSize: 11, fontWeight: FontWeight.bold)),
                    selected: isLandscape,
                    onSelected: (val) {
                      if (val) setState(() => _selectedOrientation = CertificateOrientation.landscape);
                    },
                  ),
                  const SizedBox(width: 6),
                  ChoiceChip(
                    label: Text('رأسي A4', style: GoogleFonts.alexandria(fontSize: 11, fontWeight: FontWeight.bold)),
                    selected: !isLandscape,
                    onSelected: (val) {
                      if (val) setState(() => _selectedOrientation = CertificateOrientation.portrait);
                    },
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Occasions Presets Strip
          Text('نماذج مناسبات سريعة جاهزة بضغطة زر:', style: GoogleFonts.alexandria(fontSize: 11.5, color: isDark ? AppColors.darkMuted : AppColors.muted)),
          const SizedBox(height: 6),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                _buildPresetChip('أوائل الاختبار الشهري 🥇', 'monthly_exam'),
                _buildPresetChip('نجم الشهر والمواظبة ⭐', 'star_student'),
                _buildPresetChip('الدرجة النهائية ١٠٠٪ 💯', 'perfect_score'),
                _buildPresetChip('حفظ القرآن الكريم 📖', 'quran'),
                _buildPresetChip('التفوق الملكي الفاخر 👑', 'royal_vip'),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPresetChip(String label, String key) {
    return Padding(
      padding: const EdgeInsets.only(left: 6),
      child: ActionChip(
        label: Text(label, style: GoogleFonts.alexandria(fontSize: 11, fontWeight: FontWeight.bold)),
        onPressed: () => _applyOccasionPreset(key),
        backgroundColor: Theme.of(context).primaryColor.withValues(alpha: 0.08),
        side: BorderSide(color: Theme.of(context).primaryColor.withValues(alpha: 0.25)),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // 4. PREMIUM VERIFICATION & ANTI-FRAUD SECTION
  // ---------------------------------------------------------------------------
  Widget _buildPremiumVerificationSection(bool isDark) {
    final primaryColor = Theme.of(context).primaryColor;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFD97706).withValues(alpha: 0.4)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Row(
                  children: [
                    const Icon(Icons.verified_rounded, color: Color(0xFFD97706), size: 20),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        'أدوات التوثيق ومكافحة التزوير (ميزات متقدمة)',
                        style: GoogleFonts.changa(fontSize: 13.5, fontWeight: FontWeight.bold),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: const Color(0xFFD97706).withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text('احترافي', style: GoogleFonts.changa(fontSize: 10, fontWeight: FontWeight.bold, color: const Color(0xFFD97706))),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // QR Code Switch
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            value: _showQr,
            title: Text('باركود التحقق الرقمي الذكي', style: GoogleFonts.alexandria(fontSize: 13, fontWeight: FontWeight.bold)),
            subtitle: Text('يتيح مسح الباركود بالكاميرا للتأكد فوراً من صحة بيانات الطالب والدرجة والشهادة', style: GoogleFonts.alexandria(fontSize: 11, color: isDark ? AppColors.darkMuted : AppColors.muted)),
            activeThumbColor: primaryColor,
            onChanged: (val) => setState(() => _showQr = val),
          ),
          const Divider(height: 16),

          // Seal Type Picker
          Text('نوع الختم والوسام المعتمد:', style: GoogleFonts.alexandria(fontSize: 12.5, fontWeight: FontWeight.bold)),
          const SizedBox(height: 6),
          Row(
            children: [
              _buildSealOptionChip('وسام التميز', CertificateSealType.goldenMedal, Icons.workspace_premium_rounded),
              const SizedBox(width: 6),
              _buildSealOptionChip('ختم النسر', CertificateSealType.eagleStamp, Icons.account_balance_rounded),
              const SizedBox(width: 6),
              _buildSealOptionChip('درع المركز', CertificateSealType.academicShield, Icons.verified_user_rounded),
              const SizedBox(width: 6),
              _buildSealOptionChip('نجم الشهر', CertificateSealType.starRibbon, Icons.military_tech_rounded),
            ],
          ),
          const SizedBox(height: 12),

          // Serial Number Row
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _serialCtrl,
                  onChanged: (_) => setState(() {}),
                  decoration: const InputDecoration(
                    labelText: 'رقم القيد والمسلسل الرسمي',
                    prefixIcon: Icon(Icons.qr_code_2_rounded),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              IconButton.filledTonal(
                icon: const Icon(Icons.refresh_rounded),
                tooltip: 'توليد كود رسمي عشوائي جديد',
                onPressed: _generateNewSerialNumber,
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Watermark Row
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _watermarkCtrl,
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(
                    labelText: 'نص العلامة المائية في الخلفية',
                    prefixIcon: const Icon(Icons.blur_on_rounded),
                    suffixIcon: Switch(
                      value: _showWatermark,
                      onChanged: (val) => setState(() => _showWatermark = val),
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

  Widget _buildSealOptionChip(String title, CertificateSealType seal, IconData icon) {
    final isSelected = _selectedSeal == seal;
    final primaryColor = Theme.of(context).primaryColor;

    return Expanded(
      child: InkWell(
        onTap: () => setState(() => _selectedSeal = seal),
        borderRadius: BorderRadius.circular(10),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 7, horizontal: 2),
          decoration: BoxDecoration(
            color: isSelected ? primaryColor.withValues(alpha: 0.15) : Colors.transparent,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: isSelected ? primaryColor : const Color(0xFFCBD5E1),
              width: isSelected ? 1.8 : 1,
            ),
          ),
          child: Column(
            children: [
              Icon(icon, size: 18, color: isSelected ? primaryColor : const Color(0xFF64748B)),
              const SizedBox(height: 2),
              Text(
                title,
                style: GoogleFonts.alexandria(
                  fontSize: 10,
                  fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                  color: isSelected ? primaryColor : const Color(0xFF475569),
                ),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // 5. THEME PALETTE SELECTOR
  // ---------------------------------------------------------------------------
  Widget _buildThemeSelector(bool isDark) {
    final templates = [
      {
        'key': 'gold',
        'title': 'الذهبي الملكي',
        'primary': const Color(0xFF92660A),
      },
      {
        'key': 'emerald',
        'title': 'الزمردي الإسلامي',
        'primary': const Color(0xFF065F46),
      },
      {
        'key': 'navy',
        'title': 'الكحلي الشرفي',
        'primary': const Color(0xFF1E3A8A),
      },
      {
        'key': 'burgundy',
        'title': 'العنابي الفاخر',
        'primary': const Color(0xFF831843),
      },
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('ألوان وزخرفة القالب:', style: GoogleFonts.changa(fontSize: 13.5, fontWeight: FontWeight.bold)),
        const SizedBox(height: 8),
        Row(
          children: templates.map((t) {
            final key = t['key'] as String;
            final isSelected = _selectedTheme == key;
            final primary = t['primary'] as Color;

            return Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 3),
                child: InkWell(
                  onTap: () => setState(() => _selectedTheme = key),
                  borderRadius: BorderRadius.circular(12),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    decoration: BoxDecoration(
                      color: isSelected ? primary : (isDark ? const Color(0xFF1E2420) : const Color(0xFFF1F5F9)),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: isSelected ? primary : (isDark ? AppColors.darkBorder : AppColors.border),
                        width: isSelected ? 2 : 1,
                      ),
                    ),
                    child: Text(
                      t['title'] as String,
                      style: GoogleFonts.alexandria(
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        color: isSelected ? Colors.white : (isDark ? Colors.white70 : AppColors.ink),
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
              ),
            );
          }).toList(),
        ),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // 6. STUDENT PICKER
  // ---------------------------------------------------------------------------
  Widget _buildStudentPickerSection(bool isDark) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: isDark ? AppColors.darkBorder : AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('بيانات الطالب المتفوق', style: GoogleFonts.changa(fontSize: 14, fontWeight: FontWeight.bold)),
              if (_students.isNotEmpty)
                DropdownButton<String>(
                  hint: Text('اختر من الطلاب المسجلين', style: GoogleFonts.alexandria(fontSize: 12, color: isDark ? AppColors.darkPrimary : AppColors.primary)),
                  underline: const SizedBox(),
                  icon: Icon(Icons.arrow_drop_down, color: isDark ? AppColors.darkPrimary : AppColors.primary),
                  items: _students.map((s) {
                    return DropdownMenuItem<String>(
                      value: s.id,
                      child: Text(s.name, style: GoogleFonts.alexandria(fontSize: 13)),
                    );
                  }).toList(),
                  onChanged: (id) {
                    if (id != null) {
                      final s = _students.firstWhere((element) => element.id == id);
                      setState(() {
                        _studentNameCtrl.text = s.name;
                        _selectedGroupId = s.groupId;
                        final g = _groups.where((element) => element.id == s.groupId).firstOrNull;
                        if (g != null && g.subject != null) {
                          _selectedSubject = g.subject!;
                        }
                      });
                    }
                  },
                ),
            ],
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _studentNameCtrl,
            onChanged: (_) => setState(() {}),
            decoration: const InputDecoration(
              labelText: 'اسم الطالب *',
              prefixIcon: Icon(Icons.person_outline_rounded),
            ),
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // 7. GROUP & SUBJECT
  // ---------------------------------------------------------------------------
  Widget _buildGroupAndSubjectSection(bool isDark) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: isDark ? AppColors.darkBorder : AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('المجموعة والمادة التعليمية', style: GoogleFonts.changa(fontSize: 14, fontWeight: FontWeight.bold)),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: DropdownButtonFormField<String>(
                  initialValue: _selectedGroupId,
                  decoration: const InputDecoration(labelText: 'المجموعة'),
                  items: _groups.map((g) {
                    return DropdownMenuItem(value: g.id, child: Text(g.name, style: GoogleFonts.alexandria(fontSize: 13)));
                  }).toList(),
                  onChanged: (val) {
                    setState(() {
                      _selectedGroupId = val;
                      final g = _groups.where((element) => element.id == val).firstOrNull;
                      if (g?.subject != null && g!.subject!.isNotEmpty) {
                        _selectedSubject = g.subject!;
                      }
                    });
                  },
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: TextFormField(
                  initialValue: _selectedSubject,
                  onChanged: (val) => setState(() => _selectedSubject = val),
                  decoration: const InputDecoration(labelText: 'المادة (مثال: الفيزياء)'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // 8. TITLE & RANK
  // ---------------------------------------------------------------------------
  Widget _buildTitleAndRankSection(bool isDark) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: isDark ? AppColors.darkBorder : AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('عنوان الشهادة والتقدير الأكاديمي', style: GoogleFonts.changa(fontSize: 14, fontWeight: FontWeight.bold)),
          const SizedBox(height: 10),
          TextField(
            controller: _titleCtrl,
            onChanged: (_) => setState(() {}),
            decoration: const InputDecoration(
              labelText: 'عنوان الشهادة الرئيسي',
              prefixIcon: Icon(Icons.title_rounded),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _rankCtrl,
            onChanged: (_) => setState(() {}),
            decoration: const InputDecoration(
              labelText: 'التقدير أو المركز الشرفي',
              prefixIcon: Icon(Icons.military_tech_outlined),
            ),
          ),
          const SizedBox(height: 8),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: _rankPresets.map((r) {
                return Padding(
                  padding: const EdgeInsets.only(left: 6),
                  child: ActionChip(
                    label: Text(r, style: GoogleFonts.alexandria(fontSize: 11)),
                    onPressed: () => setState(() => _rankCtrl.text = r),
                  ),
                );
              }).toList(),
            ),
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // 9. QURANIC VERSE / MOTTO
  // ---------------------------------------------------------------------------
  Widget _buildQuranVerseSection(bool isDark) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: isDark ? AppColors.darkBorder : AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('الآية القرآنية أو الشعار التكريمي', style: GoogleFonts.changa(fontSize: 14, fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          TextField(
            controller: _quranCtrl,
            maxLines: 2,
            onChanged: (_) => setState(() {}),
            decoration: const InputDecoration(
              labelText: 'نص الآية القرآنية أو الحكمة التقديرية',
            ),
          ),
          const SizedBox(height: 8),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: _quranPresets.map((q) {
                return Padding(
                  padding: const EdgeInsets.only(left: 6),
                  child: ActionChip(
                    label: Text(q['title']!, style: GoogleFonts.alexandria(fontSize: 11)),
                    onPressed: () => setState(() => _quranCtrl.text = q['text']!),
                  ),
                );
              }).toList(),
            ),
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // 10. REASON
  // ---------------------------------------------------------------------------
  Widget _buildReasonSection(bool isDark) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: isDark ? AppColors.darkBorder : AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('نص وسبب التكريم والتقدير', style: GoogleFonts.changa(fontSize: 14, fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          TextField(
            controller: _reasonCtrl,
            maxLines: 3,
            onChanged: (_) => setState(() {}),
            decoration: const InputDecoration(
              labelText: 'نص التقدير المكتوب في الشهادة',
            ),
          ),
          const SizedBox(height: 8),
          Text('نماذج جاهزة للاختيار السريع:', style: GoogleFonts.alexandria(fontSize: 11, color: isDark ? AppColors.darkMuted : AppColors.muted)),
          const SizedBox(height: 4),
          ..._reasonPresets.map((r) {
            return InkWell(
              onTap: () => setState(() => _reasonCtrl.text = r),
              borderRadius: BorderRadius.circular(8),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 6),
                child: Row(
                  children: [
                    Icon(Icons.arrow_right_rounded, color: isDark ? AppColors.darkPrimary : AppColors.primary, size: 18),
                    Expanded(
                      child: Text(
                        r,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.alexandria(fontSize: 12, color: isDark ? AppColors.darkText : AppColors.primary),
                      ),
                    ),
                  ],
                ),
              ),
            );
          }),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // 11. SIGNATURES & ADMINISTRATION
  // ---------------------------------------------------------------------------
  Widget _buildFooterMetaSection(bool isDark) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: isDark ? AppColors.darkBorder : AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('بيانات التوقيع والاعتماد الرسمي', style: GoogleFonts.changa(fontSize: 14, fontWeight: FontWeight.bold)),
          const SizedBox(height: 10),
          TextField(
            controller: _teacherCtrl,
            onChanged: (_) => setState(() {}),
            decoration: const InputDecoration(
              labelText: 'اسم المعلم / أستاذ المادة',
              prefixIcon: Icon(Icons.badge_outlined),
            ),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _institutionCtrl,
            onChanged: (_) => setState(() {}),
            decoration: const InputDecoration(
              labelText: 'اسم المؤسسة / المدرسة / السنتر',
              prefixIcon: Icon(Icons.account_balance_outlined),
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _principalTitleCtrl,
                  onChanged: (_) => setState(() {}),
                  decoration: const InputDecoration(
                    labelText: 'صفة الإدارة (مثال: ناظر المدرسة)',
                    prefixIcon: Icon(Icons.verified_user_outlined),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: TextField(
                  controller: _principalNameCtrl,
                  onChanged: (_) => setState(() {}),
                  decoration: const InputDecoration(
                    labelText: 'اسم المدير / الاعتماد',
                    prefixIcon: Icon(Icons.how_to_reg_outlined),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _dateCtrl,
            onChanged: (_) => setState(() {}),
            decoration: const InputDecoration(
              labelText: 'تاريخ التحرير',
              prefixIcon: Icon(Icons.calendar_today_outlined),
            ),
          ),
        ],
      ),
    );
  }
}
