import 'dart:math';
import 'package:sqflite/sqflite.dart';
import 'package:uuid/uuid.dart';
import '../../core/constants/app_constants.dart';
import '../../data/database/database_helper.dart';
import '../../data/models/attendance_model.dart';
import '../../data/models/exam_model.dart';
import '../../data/models/group_model.dart';
import '../../data/models/note_model.dart';
import '../../data/models/payment_model.dart';
import '../../data/models/payment_transaction_model.dart';
import '../../data/models/student_model.dart';

/// محرك توليد البيانات التجريبية الضخمة والواقعية لاختبار التطبيق
class MockDataGenerator {
  static final _uuid = const Uuid();
  static final _rnd = Random();

  static const List<String> _maleFirstNames = [
    'أحمد', 'محمد', 'عمر', 'يوسف', 'زياد', 'علي', 'حمزة', 'طارق', 'سيف', 'خالد',
    'إبراهيم', 'حسن', 'مصطفى', 'كريم', 'آسر', 'أنس', 'بلال', 'مالك', 'يحيى', 'مروان',
    'مازن', 'سامر', 'هيثم', 'أيمن', 'وليد', 'إسلام', 'رامي', 'شادي', 'حازم', 'عمار',
    'فارس', 'سليم', 'حاتم', 'صالح', 'أشرف', 'باسم', 'تامر', 'سامح', 'معاذ', 'ياسين'
  ];

  static const List<String> _femaleFirstNames = [
    'سلمى', 'مريم', 'سارة', 'فاطمة', 'خديجة', 'ياسمين', 'ملك', 'جنى', 'هنا', 'فريدة',
    'ريم', 'ليلى', 'حبيبة', 'ندى', 'جودي', 'حنين', 'رضوى', 'آية', 'أسماء', 'شهد',
    'بسملة', 'منة', 'شروق', 'هاجر', 'دعاء', 'إيمان', 'نور', 'دانة', 'تسنيم', 'تقى',
    'روان', 'رودينا', 'ريتاج', 'كنزي', 'ريناد', 'ماهيتاب', 'نوران', 'دنيا', 'ميار', 'رغد'
  ];

  static const List<String> _familyNames = [
    'الشريف', 'الصياد', 'العوضي', 'النجار', 'فاروق', 'بدران', 'القاضي', 'السعيد', 'رضوان',
    'التهامي', 'الألفي', 'عثمان', 'حسنين', 'عبد الله', 'عبد الرحمن', 'الهواري', 'خليل',
    'جاد', 'شحاتة', 'زكي', 'علام', 'درويش', 'غنيم', 'هيكل', 'الديب', 'منصور', 'فؤاد',
    'غانم', 'يونس', 'زهران', 'الباز', 'شومان', 'عفيفي', 'بركات', 'السيد', 'البحيري'
  ];

  static const List<String> _subjects = [
    'رياضيات', 'لغة عربية', 'فيزياء', 'كيمياء', 'لغة إنجليزية', 'أحياء',
    'لغة فرنسية', 'دراسات اجتماعية', 'تاريخ', 'جغرافيا', 'فلسفة ومنطق', 'علوم متكاملة'
  ];

  static const List<String> _stages = [
    'الصف الأول الإعدادي', 'الصف الثاني الإعدادي', 'الصف الثالث الإعدادي',
    'الصف الأول الثانوي', 'الصف الثاني الثانوي', 'الصف الثالث الثانوي'
  ];

  static const List<String> _centerNames = [
    'سنتر الأوائل', 'سنتر النخبة', 'سنتر التفوق', 'سنتر الأمل', 'سنتر الفرسان',
    'سنتر إكسيلانس', 'قاعة المنار', 'سنتر العباقرة', 'سنتر المستقبل', 'سنتر القمة'
  ];

  static const List<String> _arabicDays = [
    'السبت', 'الأحد', 'الإثنين', 'الثلاثاء', 'الأربعاء', 'الخميس', 'الجمعة'
  ];

  static String _randomPhone() {
    final prefixes = ['010', '011', '012', '015'];
    final prefix = prefixes[_rnd.nextInt(prefixes.length)];
    final number = (_rnd.nextInt(90000000) + 10000000).toString();
    return '$prefix$number';
  }

  static String _randomStudentName() {
    final isMale = _rnd.nextBool();
    final first = isMale
        ? _maleFirstNames[_rnd.nextInt(_maleFirstNames.length)]
        : _femaleFirstNames[_rnd.nextInt(_femaleFirstNames.length)];
    final middle = _maleFirstNames[_rnd.nextInt(_maleFirstNames.length)];
    final family = _familyNames[_rnd.nextInt(_familyNames.length)];
    return '$first $middle $family';
  }

  /// 1. توليد مجموعات تجريبية
  static Future<List<GroupModel>> generateMockGroups(int count) async {
    final dbHelper = DatabaseHelper();
    final db = await dbHelper.database;
    final List<GroupModel> createdGroups = [];

    for (int i = 0; i < count; i++) {
      final subject = _subjects[_rnd.nextInt(_subjects.length)];
      final stage = _stages[_rnd.nextInt(_stages.length)];
      final isOnline = _rnd.nextDouble() < 0.25;
      final center = _centerNames[_rnd.nextInt(_centerNames.length)];
      final groupName = '$subject - $stage (${isOnline ? "أونلاين" : center} ${i + 1})';

      // Pick 2 random days
      final day1 = _arabicDays[_rnd.nextInt(_arabicDays.length)];
      var day2 = _arabicDays[_rnd.nextInt(_arabicDays.length)];
      while (day2 == day1) {
        day2 = _arabicDays[_rnd.nextInt(_arabicDays.length)];
      }

      final hours = ['03:00 م', '04:30 م', '06:00 م', '07:30 م', '09:00 ص', '11:00 ص'];
      final time1 = hours[_rnd.nextInt(hours.length)];
      final time2 = hours[_rnd.nextInt(hours.length)];

      final group = GroupModel(
        id: _uuid.v4(),
        name: groupName,
        subject: subject,
        days: [
          GroupDay(day: day1, time: time1),
          GroupDay(day: day2, time: time2),
        ],
        monthlyPrice: (150 + _rnd.nextInt(15) * 10).toDouble(), // 150 - 300 EGP
        sessionPrice: (40 + _rnd.nextInt(6) * 5).toDouble(), // 40 - 70 EGP
        type: isOnline ? GroupType.online : GroupType.center,
        status: GroupStatus.active,
        whatsappLink: isOnline ? 'https://chat.whatsapp.com/mockGroup${_rnd.nextInt(9999)}' : '',
        onlinePlatform: isOnline ? 'Zoom' : null,
        onlineMeetingUrl: isOnline ? 'https://zoom.us/j/mock${_rnd.nextInt(999999)}' : null,
        createdAt: DateTime.now().subtract(Duration(days: _rnd.nextInt(60))),
      );

      await db.insert('groups', group.toMap());
      createdGroups.add(group);
    }

    return createdGroups;
  }

  /// 2. توليد طلاب تجريبيين مع ربطهم بالمجموعات
  static Future<List<StudentModel>> generateMockStudents({
    required int count,
    List<String>? targetGroupIds,
  }) async {
    final dbHelper = DatabaseHelper();
    final db = await dbHelper.database;

    List<String> groupIds = targetGroupIds ?? [];
    if (groupIds.isEmpty) {
      final groups = await db.query('groups');
      groupIds = groups.map((g) => g['id'] as String).toList();
    }

    if (groupIds.isEmpty) {
      // Create at least 2 groups if none exist
      final created = await generateMockGroups(2);
      groupIds = created.map((g) => g.id).toList();
    }

    final List<StudentModel> createdStudents = [];

    for (int i = 0; i < count; i++) {
      final assignedGroupId = groupIds[_rnd.nextInt(groupIds.length)];
      final studentName = _randomStudentName();
      final hasDiscount = _rnd.nextDouble() < 0.15;
      final discountAmount = hasDiscount ? (20 + _rnd.nextInt(4) * 10).toDouble() : 0.0;
      final discountType = hasDiscount ? 'fixed' : 'none';
      final discountReason = hasDiscount ? 'خصم تفوق / أشقاء' : '';

      final student = StudentModel(
        id: _uuid.v4(),
        name: studentName,
        phone: _randomPhone(),
        parentPhone: _randomPhone(),
        level: _rnd.nextInt(5) + 1,
        groupId: assignedGroupId,
        specialNote: _rnd.nextDouble() < 0.2 ? 'يصل متأخراً 10 دقائق بسبب المواصلات' : '',
        points: _rnd.nextInt(45),
        status: StudentStatus.active,
        discountAmount: discountAmount,
        discountType: discountType,
        discountReason: discountReason,
        paymentMode: _rnd.nextDouble() < 0.8 ? 'monthly' : 'per_session',
        createdAt: DateTime.now().subtract(Duration(days: _rnd.nextInt(90))),
      );

      await db.insert('students', student.toMap());
      createdStudents.add(student);
    }

    return createdStudents;
  }

  /// 3. توليد سجلات حضور وغياب وتسميع لعدة أيام سابقة
  static Future<int> generateMockAttendanceHistory({int sessionsCount = 8}) async {
    final dbHelper = DatabaseHelper();
    final db = await dbHelper.database;

    final groups = await db.query('groups');
    if (groups.isEmpty) return 0;

    int totalRecords = 0;
    final now = DateTime.now();

    for (final g in groups) {
      final gId = g['id'] as String;
      final students = await db.query('students', where: 'group_id = ?', whereArgs: [gId]);
      if (students.isEmpty) continue;

      for (int s = 0; s < sessionsCount; s++) {
        final sessionDate = now.subtract(Duration(days: (s * 3) + 1));

        for (final st in students) {
          final sId = st['id'] as String;
          // 85% present, 10% absent, 5% excused
          final roll = _rnd.nextDouble();
          AttendanceStatus status = AttendanceStatus.present;
          if (roll > 0.90) {
            status = AttendanceStatus.absent;
          } else if (roll > 0.85) {
            status = AttendanceStatus.excused;
          }

          final recitation = status == AttendanceStatus.present ? (8 + _rnd.nextInt(3)).toDouble() : null;

          final record = AttendanceModel(
            id: AttendanceModel.generateId(sId, sessionDate),
            studentId: sId,
            groupId: gId,
            date: sessionDate,
            status: status,
            homeworkDone: status == AttendanceStatus.present && _rnd.nextBool(),
            note: status == AttendanceStatus.excused ? 'إذن مسبق' : '',
            recitationPoints: recitation,
          );

          await db.insert(
            'attendance',
            record.toMap(),
            conflictAlgorithm: ConflictAlgorithm.replace,
          );
          totalRecords++;
        }
      }
    }

    return totalRecords;
  }

  /// 4. توليد اختبارات ودرجات واقعية
  static Future<int> generateMockExams({int examsPerGroup = 3}) async {
    final dbHelper = DatabaseHelper();
    final db = await dbHelper.database;

    final groups = await db.query('groups');
    if (groups.isEmpty) return 0;

    int totalExams = 0;
    final examTitles = ['اختبار شهري أول', 'كويز سريع 1', 'امتحان نصف الفصل', 'اختبار شامل', 'تقييم واجبات'];

    for (final g in groups) {
      final gId = g['id'] as String;
      final gSubject = g['subject'] as String? ?? 'مادة';
      final students = await db.query('students', where: 'group_id = ?', whereArgs: [gId]);

      for (int e = 0; e < examsPerGroup; e++) {
        final totalMarks = [20.0, 30.0, 50.0, 100.0][_rnd.nextInt(4)];
        final examId = _uuid.v4();
        final examDate = DateTime.now().subtract(Duration(days: (e * 10) + 2));

        final exam = ExamModel(
          id: examId,
          groupId: gId,
          name: '${examTitles[e % examTitles.length]} - $gSubject',
          totalMarks: totalMarks,
          date: examDate,
        );

        await db.insert('exams', exam.toMap());
        totalExams++;

        // Add scores for each student
        for (final st in students) {
          final sId = st['id'] as String;
          // Score between 60% and 100%
          final percentage = 0.55 + (_rnd.nextDouble() * 0.45);
          final studentScore = (totalMarks * percentage).roundToDouble();

          await db.insert('exam_results', {
            'id': _uuid.v4(),
            'exam_id': examId,
            'student_id': sId,
            'marks': studentScore,
          });
        }
      }
    }

    return totalExams;
  }

  /// 5. توليد مدفوعات تجريبية
  static Future<int> generateMockPayments() async {
    final dbHelper = DatabaseHelper();
    final db = await dbHelper.database;

    final students = await db.query('students');
    if (students.isEmpty) return 0;

    int totalPayments = 0;

    for (final st in students) {
      final sId = st['id'] as String;
      final gId = st['group_id'] as String;

      final isPaid = _rnd.nextDouble() < 0.75;
      if (isPaid) {
        final payment = PaymentModel(
          id: _uuid.v4(),
          studentId: sId,
          groupId: gId,
          amount: 200.0,
          totalDue: 200.0,
          type: PaymentType.full,
          date: DateTime.now().subtract(Duration(days: _rnd.nextInt(20))),
          month: _rnd.nextInt(12) + 1,
          year: DateTime.now().year,
        );

        await db.insert(
          'payments',
          payment.toMap(),
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
        totalPayments++;
      }
    }

    return totalPayments;
  }

  /// 6. توليد ملاحظات تجريبية
  static Future<int> generateMockNotes({int count = 10}) async {
    final dbHelper = DatabaseHelper();
    final db = await dbHelper.database;

    final students = await db.query('students');
    final groups = await db.query('groups');

    final noteContents = [
      'الطالب يحتاج إلى مزيد من التركيز في حل المسائل الحسابية المتقدمة.',
      'تم إبلاغ ولي الأمر بضرورة تسليم كشكول الواجبات في موعد الحصة القادمة.',
      'أداء متميز وتفاعل استثنائي أثناء شرح الدرس اليوم، بارك الله فيه.',
      'تأخر 15 دقيقة بعذر مقبول وتم تعويضه بالجزء النظري في نهاية الحصة.',
      'ملاحظة سلوكية: يرجى التنبيه على عدم استخدام الهاتف أثناء حل التمارين.',
      'تذكير: اختبار الشهر القادم سيكون شاملاً لجميع فصول الوحدة الأولى والثانية.',
      'متابعة مستوى: تحسن ملحوظ في درجات التسميع اليومي مقارنة بالشهر السابق.',
      'استفسار من ولي الأمر بخصوص مواعيد المراجعات النهائية وتم الرد عليه.',
    ];

    final colors = ['#FEF3C7', '#DCFCE7', '#DBEAFE', '#FEE2E2', '#F3E8FF'];
    final categories = ['study', 'behavior', 'parent', 'general'];

    int created = 0;
    for (int i = 0; i < count; i++) {
      final content = noteContents[_rnd.nextInt(noteContents.length)];
      final color = colors[_rnd.nextInt(colors.length)];
      final cat = categories[_rnd.nextInt(categories.length)];

      String? targetId;
      String type = 'general';

      if (students.isNotEmpty && _rnd.nextBool()) {
        type = 'student';
        targetId = students[_rnd.nextInt(students.length)]['id'] as String;
      } else if (groups.isNotEmpty && _rnd.nextBool()) {
        type = 'group';
        targetId = groups[_rnd.nextInt(groups.length)]['id'] as String;
      }

      final note = NoteModel(
        id: _uuid.v4(),
        type: type,
        targetId: targetId,
        content: '$content (رقم تجريبي: ${i + 1})',
        color: color,
        isPinned: _rnd.nextDouble() < 0.25,
        category: cat,
        createdAt: DateTime.now().subtract(Duration(days: _rnd.nextInt(30))),
        updatedAt: DateTime.now(),
      );

      await db.insert('notes', note.toMap());
      created++;
    }

    return created;
  }

  /// 7. توليد سجلات مالية ومعاملات دفع تفصيلية
  static Future<int> generateMockFinancialRecords({int count = 15}) async {
    final dbHelper = DatabaseHelper();
    final db = await dbHelper.database;

    final students = await db.query('students');
    if (students.isEmpty) return 0;

    // التطبيق يدعم الدفع النقدي فقط — بيانات تجريبية بنفس الطريقة
    const methods = ['cash'];
    final now = DateTime.now();
    int transactionsCreated = 0;

    for (int i = 0; i < count; i++) {
      final st = students[_rnd.nextInt(students.length)];
      final sId = st['id'] as String;
      final gId = st['group_id'] as String;
      final amount = [50.0, 100.0, 150.0, 200.0, 250.0][_rnd.nextInt(5)];
      final method = methods[_rnd.nextInt(methods.length)];
      final date = now.subtract(Duration(days: _rnd.nextInt(25)));

      // Query existing payment for this student/group/month/year to maintain referential integrity
      final existing = await db.query(
        'payments',
        where: 'student_id = ? AND group_id = ? AND month = ? AND year = ?',
        whereArgs: [sId, gId, date.month, date.year],
        limit: 1,
      );

      final String paymentId;
      if (existing.isNotEmpty) {
        paymentId = existing.first['id'] as String;
        final currentAmount = (existing.first['amount'] as num?)?.toDouble() ?? 0.0;
        final newAmount = currentAmount + amount;
        await db.update(
          'payments',
          {
            'amount': newAmount,
            'type': newAmount >= 200 ? 'مسدد' : 'جزئي',
            'date': date.toIso8601String(),
          },
          where: 'id = ?',
          whereArgs: [paymentId],
        );
      } else {
        paymentId = _uuid.v4();
        final payment = PaymentModel(
          id: paymentId,
          studentId: sId,
          groupId: gId,
          amount: amount,
          totalDue: 200.0,
          type: amount >= 200 ? PaymentType.full : PaymentType.partial,
          date: date,
          month: date.month,
          year: date.year,
        );
        await db.insert('payments', payment.toMap());
      }

      final trans = PaymentTransactionModel(
        id: _uuid.v4(),
        paymentId: paymentId,
        studentId: sId,
        amount: amount,
        date: date,
        paymentMethod: method,
        note: 'دفعة تجريبية مسجلة نقداً',
        createdAt: date,
      );
      await db.insert(AppConstants.tablePaymentTransactions, trans.toMap());
      transactionsCreated++;
    }

    return transactionsCreated;
  }

  /// 8. سيناريو اختبار الأسماء الطويلة (Long Names Test)
  static Future<Map<String, int>> generateLongNamesScenario({int count = 10}) async {
    final dbHelper = DatabaseHelper();
    final db = await dbHelper.database;

    final longGroupTitles = [
      'مجموعة النخبة المكثفة للفيزياء والكيمياء المتقدمة - مراجعة ليلة الامتحان الشاملة للمتفوقين',
      'فصل الأوائل في الرياضيات البحتة والتطبيقية والتحليل الإحصائي للثانوية العامة المتميزة',
      'دورة اللغة الإنجليزية التأسيسية الشاملة للمهارات اللغوية والمحادثة الأكاديمية المتقدمة',
    ];

    final createdGroups = <GroupModel>[];
    for (final title in longGroupTitles) {
      final g = GroupModel(
        id: _uuid.v4(),
        name: title,
        subject: 'علوم متكاملة وفيزياء متقدمة',
        type: GroupType.center,
        days: const [GroupDay(day: 'السبت', time: '05:30 م'), GroupDay(day: 'الثلاثاء', time: '05:30 م')],
        monthlyPrice: 280,
        sessionPrice: 70,
        status: GroupStatus.active,
        createdAt: DateTime.now(),
      );
      await db.insert('groups', g.toMap());
      createdGroups.add(g);
    }

    final veryLongNames = [
      'عبد الرحمن محمد عبد السلام عبد العزيز الشريف الحسيني الأزهري',
      'فاطمة الزهراء بنت محمد بن عبد الله القرشي الهاشمي الأنصاري',
      'سيف الدين عمر بن الخطاب بن إبراهيم الحفناوي الدمنهوري',
      'نور الهدى مريم بنت خالد بن مصطفى كمال الدين الطرابلسي',
      'زين الدين يوسف عبد القادر الجيلاني البغدادي السكندري',
      'أميرة القلوب جنى بنت علاء الدين أحمد شوقي المنفلوطي',
      'محمد حسام الدين عبد الباقي سرور بن عبد المنعم السنباطي',
      'رقية بنت إسماعيل بن إبراهيم بن عبد العظيم الخضري الشافعي',
    ];

    int studentsAdded = 0;
    for (int i = 0; i < count; i++) {
      final name = veryLongNames[i % veryLongNames.length];
      final targetGroup = createdGroups[i % createdGroups.length];
      final s = StudentModel(
        id: _uuid.v4(),
        name: '$name (${i + 1})',
        phone: _randomPhone(),
        parentPhone: _randomPhone(),
        level: 3,
        groupId: targetGroup.id,
        specialNote: 'طالب متميز مسجل في برنامج المتفوقين الأكاديمي الدولي لاختبار القدرات العامة والتحصيلي',
        createdAt: DateTime.now(),
      );
      await db.insert('students', s.toMap());
      studentsAdded++;
    }

    return {
      'groups': createdGroups.length,
      'students': studentsAdded,
    };
  }

  /// 9. سيناريو اختبار الملاحظات الطويلة (Long Notes Test)
  static Future<int> generateLongNotesScenario({int count = 6}) async {
    final dbHelper = DatabaseHelper();
    final db = await dbHelper.database;

    final longTexts = [
      '''تقرير متابعة أكاديمية شامل للفصل الدراسي الأول:
• الطالب أظهر تفوقاً ملحوظاً في فهم المسائل المعقدة والاستنتاج الرياضي.
• نوصي بالتركيز الإضافي على حل نماذج امتحانات الأعوام السابقة لتقليل زمن الإجابة في ورقة الامتحان.
• تم التنسيق مع ولي الأمر هاتفياً بتاريخ الأمس لمتابعة المذاكرة المنزلية اليومية ومراجعة ملخصات القوانين.
• رابط بنك الأسئلة الموصى به: https://education.gov.eg/exams/physics/sample-questions''',

      '''خطة دعم وتحسين مستوى الطالب للفترة القادمة:
1. حضور ورشة التدريب الإضافية يوم الجمعة في تمام الساعة الرابعة عصراً.
2. حل 50 سؤال اختيار من متعدد وتدقيق الإجابات مع المعلم المساعد في السنتر.
3. التنبيه على تسليم الواجبات الدورية في ملف منظم ومطبوع لتسهيل رصد الدرجات وحساب مكافأة التفوق الشهرية.
شكراً لحرصكم المستمر على التفوق الدراسي ونتمنى له دوام النجاح والتميز دائماً!''',

      '''ملاحظة تنظيمية وإدارية خاصة بالمجموعة ومواعيد الحصص:
نود إحاطة جميع الطلاب وأولياء الأمور الكرام بأن الحصة القادمة ستتضمن اختباراً تجريبياً شاملاً مطابقاً لمواصفات الورقة الامتحانية الرسمية لوزارة التربية والتعليم، وسيبدأ الامتحان في تمام موعده دون تأخير، يرجى إحضار الأدوات الهندسية والآلة الحاسبة والأقلام الجافة المعتمدة.''',
    ];

    int created = 0;
    for (int i = 0; i < count; i++) {
      final text = longTexts[i % longTexts.length];
      final note = NoteModel(
        id: _uuid.v4(),
        type: 'general',
        content: text,
        color: i % 2 == 0 ? '#FEF3C7' : '#DBEAFE',
        isPinned: true,
        category: 'study',
        createdAt: DateTime.now().subtract(Duration(days: i)),
        updatedAt: DateTime.now(),
      );
      await db.insert('notes', note.toMap());
      created++;
    }
    return created;
  }

  /// 10. سيناريو اختبار البيانات الضخمة (Large Dataset Stress Test)
  static Future<Map<String, int>> generateLargeDatasetScenario() async {
    final groups = await generateMockGroups(12);
    final groupIds = groups.map((g) => g.id).toList();

    final students = await generateMockStudents(
      count: 150,
      targetGroupIds: groupIds,
    );

    final attendanceCount = await generateMockAttendanceHistory(sessionsCount: 8);
    final examsCount = await generateMockExams(examsPerGroup: 3);
    final paymentsCount = await generateMockPayments();
    final notesCount = await generateMockNotes(count: 25);
    final transactionsCount = await generateMockFinancialRecords(count: 40);

    return {
      'groups': groups.length,
      'students': students.length,
      'attendance': attendanceCount,
      'exams': examsCount,
      'payments': paymentsCount,
      'notes': notesCount,
      'transactions': transactionsCount,
    };
  }

  /// 11. سيناريوهات متكاملة جاهزة
  static Future<Map<String, int>> generateFullScenario([String type = 'standard']) async {
    int groupsCount = 5;
    int studentsCount = 50;

    if (type == 'megaCenter') {
      groupsCount = 20;
      studentsCount = 350;
    } else if (type == 'school') {
      groupsCount = 12;
      studentsCount = 200;
    } else if (type == 'onlineAcademy') {
      groupsCount = 6;
      studentsCount = 80;
    } else if (type == 'stressTest') {
      groupsCount = 40;
      studentsCount = 800;
    }

    final groups = await generateMockGroups(groupsCount);
    final students = await generateMockStudents(
      count: studentsCount,
      targetGroupIds: groups.map((g) => g.id).toList(),
    );
    final attendanceCount = await generateMockAttendanceHistory(sessionsCount: 4);
    final examsCount = await generateMockExams(examsPerGroup: 2);
    final paymentsCount = await generateMockPayments();
    final notesCount = await generateMockNotes(count: 8);

    return {
      'groups': groups.length,
      'students': students.length,
      'attendance': attendanceCount,
      'exams': examsCount,
      'payments': paymentsCount,
      'notes': notesCount,
    };
  }

  /// 12. استرجاع إحصائيات قاعدة البيانات
  static Future<Map<String, int>> getDatabaseStats() async {
    final dbHelper = DatabaseHelper();
    final db = await dbHelper.database;

    final groupsCount = Sqflite.firstIntValue(await db.rawQuery('SELECT COUNT(*) FROM groups')) ?? 0;
    final studentsCount = Sqflite.firstIntValue(await db.rawQuery('SELECT COUNT(*) FROM students')) ?? 0;
    final attendanceCount = Sqflite.firstIntValue(await db.rawQuery('SELECT COUNT(*) FROM attendance')) ?? 0;
    final examsCount = Sqflite.firstIntValue(await db.rawQuery('SELECT COUNT(*) FROM exams')) ?? 0;
    final examResultsCount = Sqflite.firstIntValue(await db.rawQuery('SELECT COUNT(*) FROM exam_results')) ?? 0;
    final paymentsCount = Sqflite.firstIntValue(await db.rawQuery('SELECT COUNT(*) FROM payments')) ?? 0;
    final notesCount = Sqflite.firstIntValue(await db.rawQuery('SELECT COUNT(*) FROM notes')) ?? 0;
    final transCount = Sqflite.firstIntValue(await db.rawQuery('SELECT COUNT(*) FROM payment_transactions')) ?? 0;
    final expensesCount = Sqflite.firstIntValue(await db.rawQuery('SELECT COUNT(*) FROM expenses')) ?? 0;
    final expenseCategoriesCount = Sqflite.firstIntValue(await db.rawQuery('SELECT COUNT(*) FROM expense_categories')) ?? 0;
    final pdfExamsCount = Sqflite.firstIntValue(await db.rawQuery('SELECT COUNT(*) FROM pdf_exams')) ?? 0;
    final trashCount = Sqflite.firstIntValue(await db.rawQuery('SELECT COUNT(*) FROM trash')) ?? 0;
    final activityLogsCount = Sqflite.firstIntValue(await db.rawQuery('SELECT COUNT(*) FROM activity_logs')) ?? 0;

    return {
      'groups': groupsCount,
      'students': studentsCount,
      'attendance': attendanceCount,
      'exams': examsCount,
      'examResults': examResultsCount,
      'payments': paymentsCount,
      'notes': notesCount,
      'transactions': transCount,
      'expenses': expensesCount,
      'expenseCategories': expenseCategoriesCount,
      'pdfExams': pdfExamsCount,
      'trash': trashCount,
      'activityLogs': activityLogsCount,
    };
  }

  /// 13. تفريغ الجداول بالكامل (مسح بيانات الاختبار) — مع الحفاظ على app_lock
  static Future<void> clearAllData() async {
    final dbHelper = DatabaseHelper();
    final db = await dbHelper.database;

    await db.execute('PRAGMA foreign_keys = OFF');
    try {
      await db.delete('payment_transactions');
      await db.delete('payments');
      await db.delete('exam_results');
      await db.delete('exams');
      await db.delete('attendance');
      await db.delete('notes');
      await db.delete('expenses');
      await db.delete('expense_categories');
      await db.delete('pdf_exams');
      await db.delete('trash');
      await db.delete('activity_logs');
      await db.delete('students');
      await db.delete('groups');
    } finally {
      await db.execute('PRAGMA foreign_keys = ON');
    }
  }
}
