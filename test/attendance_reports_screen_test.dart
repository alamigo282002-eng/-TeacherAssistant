import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:helper/core/constants/app_constants.dart';
import 'package:helper/core/theme/app_theme.dart';
import 'package:helper/core/utils/arabic_numbers.dart';
import 'package:helper/data/database/database_helper.dart';
import 'package:helper/data/models/group_model.dart';
import 'package:helper/features/reports/screens/attendance_reports_screen.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Database db;

  setUpAll(() async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    await initializeDateFormatting('ar', null);
  });

  setUp(() async {
    db = await openDatabase(
      inMemoryDatabasePath,
      version: AppConstants.dbVersion,
      onCreate: (database, version) async {
        await database.execute('''
          CREATE TABLE ${AppConstants.tableGroups} (
            id TEXT PRIMARY KEY,
            name TEXT NOT NULL,
            type TEXT NOT NULL,
            subject TEXT NOT NULL DEFAULT '',
            days TEXT NOT NULL DEFAULT '[]',
            monthly_price REAL NOT NULL DEFAULT 0,
            session_price REAL NOT NULL DEFAULT 0,
            payment_mode TEXT NOT NULL DEFAULT 'monthly',
            whatsapp_link TEXT NOT NULL DEFAULT '',
            online_platform TEXT,
            online_meeting_url TEXT,
            status TEXT NOT NULL DEFAULT 'نشطة',
            profile_id TEXT NOT NULL DEFAULT '',
            grade TEXT DEFAULT '',
            color_value INTEGER,
            notes TEXT DEFAULT '',
            created_at TEXT NOT NULL
          )
        ''');
        await database.execute('''
          CREATE TABLE ${AppConstants.tableStudents} (
            id TEXT PRIMARY KEY,
            name TEXT NOT NULL,
            phone TEXT NOT NULL DEFAULT '',
            parent_phone TEXT NOT NULL DEFAULT '',
            parent_phone2 TEXT,
            level INTEGER NOT NULL DEFAULT 1,
            group_id TEXT NOT NULL,
            points INTEGER NOT NULL DEFAULT 0,
            status TEXT NOT NULL DEFAULT 'نشط',
            discount_amount REAL NOT NULL DEFAULT 0.0,
            discount_type TEXT NOT NULL DEFAULT 'none',
            discount_reason TEXT NOT NULL DEFAULT '',
            sibling_id TEXT,
            sibling_name TEXT,
            special_note TEXT NOT NULL DEFAULT '',
            payment_mode TEXT NOT NULL DEFAULT 'monthly',
            custom_monthly_price REAL,
            custom_session_price REAL,
            notes TEXT,
            profile_id TEXT NOT NULL DEFAULT '',
            created_at TEXT NOT NULL
          )
        ''');
        await database.execute('''
          CREATE TABLE ${AppConstants.tableAttendance} (
            id TEXT PRIMARY KEY,
            student_id TEXT NOT NULL,
            group_id TEXT NOT NULL,
            date TEXT NOT NULL,
            status TEXT NOT NULL DEFAULT 'حاضر',
            homework_done INTEGER NOT NULL DEFAULT 0,
            homework_status TEXT NOT NULL DEFAULT 'none',
            recitation_rating TEXT NOT NULL DEFAULT 'none',
            recitation_points REAL,
            participation TEXT NOT NULL DEFAULT 'none',
            exam_score REAL,
            note TEXT NOT NULL DEFAULT '',
            UNIQUE(student_id, date)
          )
        ''');
        await database.execute('''
          CREATE TABLE ${AppConstants.tablePayments} (
            id TEXT PRIMARY KEY,
            student_id TEXT NOT NULL,
            group_id TEXT NOT NULL,
            month INTEGER NOT NULL,
            year INTEGER NOT NULL,
            amount REAL NOT NULL DEFAULT 0,
            total_due REAL NOT NULL DEFAULT 0,
            type TEXT NOT NULL DEFAULT 'لم يدفع',
            date TEXT NOT NULL
          )
        ''');
        await database.execute('''
          CREATE TABLE ${AppConstants.tablePaymentTransactions} (
            id TEXT PRIMARY KEY,
            payment_id TEXT NOT NULL,
            student_id TEXT NOT NULL,
            amount REAL NOT NULL,
            date TEXT NOT NULL,
            payment_method TEXT NOT NULL DEFAULT 'cash',
            note TEXT NOT NULL DEFAULT '',
            created_at TEXT NOT NULL
          )
        ''');
      },
    );
    DatabaseHelper.setMockDatabase(db);
  });

  tearDown(() async {
    DatabaseHelper.setMockDatabase(null);
    await db.close();
  });

  List<GroupModel> sampleGroups() {
    return [
      GroupModel(
        id: 'g1',
        name: 'مجموعة الفيزياء ١ث',
        type: GroupType.center,
        subject: 'فيزياء',
        days: const [
          GroupDay(day: 'السبت', time: '17:00'),
          GroupDay(day: 'الأحد', time: '17:00'),
          GroupDay(day: 'الاثنين', time: '17:00'),
          GroupDay(day: 'الثلاثاء', time: '17:00'),
          GroupDay(day: 'الأربعاء', time: '17:00'),
          GroupDay(day: 'الخميس', time: '17:00'),
          GroupDay(day: 'الجمعة', time: '17:00'),
        ],
        createdAt: DateTime.now(),
      ),
      GroupModel(
        id: 'g2',
        name: 'مجموعة الكيمياء ٢ث',
        type: GroupType.online,
        subject: 'كيمياء',
        days: const [GroupDay(day: 'الجمعة', time: '19:00')],
        createdAt: DateTime.now(),
      ),
    ];
  }

  Widget buildHarness({required ThemeData theme}) {
    return MaterialApp(
      theme: theme,
      locale: const Locale('ar', 'EG'),
      supportedLocales: const [
        Locale('ar', 'EG'),
        Locale('ar'),
        Locale('en'),
      ],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      builder: (context, child) => Directionality(
        textDirection: TextDirection.rtl,
        child: child!,
      ),
      home: AttendanceReportsScreen(initialGroups: sampleGroups()),
    );
  }

  Future<void> pumpReportsLoaded(WidgetTester tester, Widget widget) async {
    await tester.pumpWidget(widget);
    for (int i = 0; i < 25; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump();
      if (find.byType(CircularProgressIndicator).evaluate().isEmpty) break;
    }
    await tester.pumpAndSettle();
  }

  group('AttendanceReportsScreen Task 1 Polish', () {
    testWidgets('uses seamless corner background matching header bottom in light & dark modes',
        (tester) async {
      for (final isDark in [false, true]) {
        await pumpReportsLoaded(
          tester,
          buildHarness(theme: isDark ? AppTheme.darkTheme() : AppTheme.lightTheme()),
        );

        final expectedBottom = isDark ? const Color(0xFF17251E) : const Color(0xFF24573E);
        final coloredBoxes = tester.widgetList<ColoredBox>(find.byType(ColoredBox));
        expect(
          coloredBoxes.any((b) => b.color == expectedBottom),
          isTrue,
          reason: 'Expected seamless corner wrapper $expectedBottom (isDark=$isDark)',
        );
      }
    });

    testWidgets('renders BackButton, Eastern Arabic month/year, and Arabic Material showDatePicker',
        (tester) async {
      await pumpReportsLoaded(tester, buildHarness(theme: AppTheme.lightTheme()));

      // Consistent BackButton matching AttendanceScreen
      expect(find.byType(BackButton), findsOneWidget);
      final backBtn = tester.widget<BackButton>(find.byType(BackButton));
      expect(backBtn.color, equals(Colors.white));

      // Header month/year strictly uses Eastern Arabic numerals
      final now = DateTime.now();
      final expectedYear = ArabicNumbers.convert(now.year);
      expect(find.textContaining(expectedYear), findsOneWidget);
      expect(find.textContaining(now.year.toString()), findsNothing);

      // Tap compact tonal calendar button -> opens localized Arabic showDatePicker
      await tester.tap(find.byIcon(Icons.calendar_month_rounded));
      await tester.pumpAndSettle();

      expect(find.text('اختر التاريخ'), findsOneWidget);
      expect(find.text('تأكيد'), findsOneWidget);
      expect(find.text('إلغاء'), findsOneWidget);

      // Zero English Material DatePicker defaults
      expect(find.text('Select date'), findsNothing);
      expect(find.text('OK'), findsNothing);
      expect(find.text('Cancel'), findsNothing);

      await tester.tap(find.text('إلغاء'));
      await tester.pumpAndSettle();
      expect(find.text('اختر التاريخ'), findsNothing);
    });

    testWidgets('group filter bottom sheet matches GroupsScreen polish with cardBorder handle and primary check',
        (tester) async {
      await pumpReportsLoaded(tester, buildHarness(theme: AppTheme.lightTheme()));

      await tester.tap(find.byIcon(Icons.tune_rounded));
      await tester.pumpAndSettle();

      expect(find.text('تصفية تقارير المجموعات'), findsOneWidget);
      expect(find.text('جميع المجموعات'), findsOneWidget);
      expect(find.text('مجموعة الفيزياء ١ث'), findsAtLeastNWidgets(1));
      expect(find.text('مجموعة الكيمياء ٢ث'), findsOneWidget);

      // Primary check icon instead of neon Colors.green
      final checkIcon = tester.widget<Icon>(find.byIcon(Icons.check_rounded));
      expect(checkIcon.color, equals(AppColors.lightPrimary));
      expect(checkIcon.color, isNot(equals(Colors.green)));

      // Warm cardBorder drag handle instead of cold grey[400]
      final containers = tester.widgetList<Container>(find.byType(Container));
      expect(
        containers.any((c) {
          final dec = c.decoration as BoxDecoration?;
          return dec?.borderRadius == BorderRadius.circular(2) &&
              dec?.color == AppColors.lightBorder;
        }),
        isTrue,
      );

      // Dividers between rows
      expect(find.byType(Divider), findsAtLeastNWidgets(2));

      // Selecting a group closes sheet and enables filter
      await tester.tap(find.text('مجموعة الكيمياء ٢ث'));
      await tester.pumpAndSettle();

      expect(find.text('تصفية تقارير المجموعات'), findsNothing);
      expect(find.text('عرض الكل'), findsOneWidget);
    });
  });

  group('AttendanceReportsScreen Task 2 Cards, Semantics & Numerals', () {
    testWidgets('renders 12h Eastern Arabic times, semantic percent colors (100% / 33% / unrecorded), clean counts & zero Western digits at 360dp',
        (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final now = DateTime.now();
      final todayIso =
          '${now.year.toString().padLeft(4, '0')}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';

      List<GroupDay> allDays(String time) => [
            GroupDay(day: 'السبت', time: time),
            GroupDay(day: 'الأحد', time: time),
            GroupDay(day: 'الاثنين', time: time),
            GroupDay(day: 'الثلاثاء', time: time),
            GroupDay(day: 'الأربعاء', time: time),
            GroupDay(day: 'الخميس', time: time),
            GroupDay(day: 'الجمعة', time: time),
          ];

      final gFull = GroupModel(
        id: 'g_full',
        name: 'مجموعة ١٠٠٪ كاملة',
        type: GroupType.center,
        subject: 'فيزياء',
        days: allDays('17:00'),
        createdAt: now,
      );
      final gPartial = GroupModel(
        id: 'g_partial',
        name: 'مجموعة جزئية الحضور',
        type: GroupType.center,
        subject: 'رياضيات',
        days: allDays('19:30'),
        createdAt: now,
      );
      final gEmpty = GroupModel(
        id: 'g_empty',
        name: 'مجموعة لم تُسجل بعد',
        type: GroupType.online,
        subject: 'كيمياء',
        days: allDays('21:00'),
        createdAt: now,
      );

      // Seed students & attendance inside in-memory DB
      await tester.runAsync(() async {
        // Group g_full: 2/2 present -> 100%
        for (int i = 1; i <= 2; i++) {
          await db.insert(AppConstants.tableStudents, {
            'id': 's_f_$i',
            'name': 'طالب مكتمل $i',
            'group_id': 'g_full',
            'created_at': now.toIso8601String(),
          });
          await db.insert(AppConstants.tableAttendance, {
            'id': 'a_f_$i',
            'student_id': 's_f_$i',
            'group_id': 'g_full',
            'date': todayIso,
            'status': 'حاضر',
          });
        }

        // Group g_partial: 1/3 present, 2/3 absent -> 33%
        for (int i = 1; i <= 3; i++) {
          await db.insert(AppConstants.tableStudents, {
            'id': 's_p_$i',
            'name': 'طالب جزئي $i',
            'group_id': 'g_partial',
            'created_at': now.toIso8601String(),
          });
          await db.insert(AppConstants.tableAttendance, {
            'id': 'a_p_$i',
            'student_id': 's_p_$i',
            'group_id': 'g_partial',
            'date': todayIso,
            'status': i == 1 ? 'حاضر' : 'غائب',
          });
        }

        // Group g_empty: 3 students, 0 attendance records
        for (int i = 1; i <= 3; i++) {
          await db.insert(AppConstants.tableStudents, {
            'id': 's_e_$i',
            'name': 'طالب غير مسجل $i',
            'group_id': 'g_empty',
            'created_at': now.toIso8601String(),
          });
        }
      });

      await pumpReportsLoaded(
        tester,
        MaterialApp(
          theme: AppTheme.lightTheme(),
          locale: const Locale('ar', 'EG'),
          supportedLocales: const [Locale('ar', 'EG'), Locale('ar'), Locale('en')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          builder: (context, child) => Directionality(
            textDirection: TextDirection.rtl,
            child: child!,
          ),
          home: AttendanceReportsScreen(initialGroups: [gFull, gPartial, gEmpty]),
        ),
      );

      expect(tester.takeException(), isNull);

      // Section header uses calm bar_chart_rounded icon instead of heavy square analytics_rounded
      expect(find.byIcon(Icons.bar_chart_rounded), findsOneWidget);
      expect(find.byIcon(Icons.analytics_rounded), findsNothing);

      // Redundant AI clutter & duplicate navigation cues removed
      expect(find.text('تقرير غياب مجموعة'), findsNothing);
      expect(find.textContaining('عرض التقرير'), findsNothing);
      expect(find.byIcon(Icons.arrow_forward_ios_rounded), findsNothing);

      // 3 cards -> 3 single trailing chevrons pointing left in RTL
      final chevrons = tester.widgetList<Icon>(find.byIcon(Icons.chevron_left_rounded)).toList();
      expect(chevrons.length, equals(3));
      for (final c in chevrons) {
        expect(c.textDirection, equals(TextDirection.ltr));
      }

      // 12-hour Eastern Arabic times (zero 24h Western times)
      expect(find.text('٥:٠٠ م'), findsOneWidget);
      expect(find.text('٧:٣٠ م'), findsOneWidget);
      expect(find.text('٩:٠٠ م'), findsOneWidget);
      expect(find.text('17:00'), findsNothing);
      expect(find.text('19:30'), findsNothing);
      expect(find.text('21:00'), findsNothing);

      // Semantic percentage badges
      final fullBadge = tester.widget<Text>(find.text('تم الرصد ١٠٠٪'));
      expect(fullBadge.style?.color, equals(AppColors.lightPrimary));

      final partialBadge = tester.widget<Text>(find.text('تم الرصد ٣٣٪'));
      expect(partialBadge.style?.color, equals(const Color(0xFF92400E)));
      expect(partialBadge.style?.color, isNot(equals(const Color(0xFF10B981))));

      final emptyBadge = tester.widget<Text>(find.text('لم تسجل بعد'));
      expect(emptyBadge.style?.color, equals(AppColors.lightMuted));

      // Zero Western digits (0-9) anywhere in AttendanceReportsScreen text
      final westernDigits = RegExp(r'[0-9]');
      for (final t in tester.widgetList<Text>(find.byType(Text))) {
        final str = t.data ?? '';
        expect(
          westernDigits.hasMatch(str),
          isFalse,
          reason: 'Unexpected Western digit in Text("$str")',
        );
      }
    });
  });

  group('GroupSessionReportDetailScreen Task 3 Contrast, Semantics & Emoji Cleanup', () {
    testWidgets('renders high-contrast AppBar date, no read-only banner, 19sp stat zeros, Eastern Arabic chips, and emoji-free semantic student cards',
        (tester) async {
      final sessionDate = DateTime(2026, 11, 25);
      final isoDate = '2026-11-25';

      final group = GroupModel(
        id: 'g_detail',
        name: 'مجموعة واحدة',
        type: GroupType.center,
        subject: 'فيزياء',
        paymentMode: 'per_session',
        sessionPrice: 50,
        days: const [GroupDay(day: 'الأربعاء', time: '17:00')],
        createdAt: sessionDate,
      );

      await tester.runAsync(() async {
        // 1. Present student with weak rating ('ضعيف'), partial HW ('partial'), unpaid today
        await db.insert(AppConstants.tableStudents, {
          'id': 'st_present_weak',
          'name': 'علي حسن',
          'group_id': 'g_detail',
          'payment_mode': 'per_session',
          'created_at': sessionDate.toIso8601String(),
        });
        await db.insert(AppConstants.tableAttendance, {
          'id': 'att_1',
          'student_id': 'st_present_weak',
          'group_id': 'g_detail',
          'date': isoDate,
          'status': 'حاضر',
          'homework_status': 'partial',
          'homework_done': 0,
          'recitation_rating': 'ضعيف',
        });

        // 2. Absent student with done HW
        await db.insert(AppConstants.tableStudents, {
          'id': 'st_absent',
          'name': 'سيف طارق',
          'group_id': 'g_detail',
          'payment_mode': 'per_session',
          'created_at': sessionDate.toIso8601String(),
        });
        await db.insert(AppConstants.tableAttendance, {
          'id': 'att_2',
          'student_id': 'st_absent',
          'group_id': 'g_detail',
          'date': isoDate,
          'status': 'غائب',
          'homework_status': 'done',
          'homework_done': 1,
        });

        // 3. Unrecorded student (no attendance row) & unpaid today
        await db.insert(AppConstants.tableStudents, {
          'id': 'st_unrecorded',
          'name': 'نور الدين',
          'group_id': 'g_detail',
          'payment_mode': 'per_session',
          'created_at': sessionDate.toIso8601String(),
        });
      });

      await pumpReportsLoaded(
        tester,
        MaterialApp(
          theme: AppTheme.lightTheme(),
          locale: const Locale('ar', 'EG'),
          supportedLocales: const [Locale('ar', 'EG'), Locale('ar'), Locale('en')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          builder: (context, child) => Directionality(
            textDirection: TextDirection.rtl,
            child: child!,
          ),
          home: GroupSessionReportDetailScreen(
            group: group,
            sessionDate: sessionDate,
          ),
        ),
      );

      // 1. High-contrast white AppBar subtitle & Eastern Arabic full date
      expect(find.text('تقرير حضور: مجموعة واحدة'), findsOneWidget);
      final subtitleFinder = find.text('الأربعاء، ٢٥ نوفمبر ٢٠٢٦');
      expect(subtitleFinder, findsOneWidget);
      final subtitleText = tester.widget<Text>(subtitleFinder);
      expect(subtitleText.style?.color, equals(Colors.white.withValues(alpha: 0.82)));

      // 2. Giant AI read-only banner removed
      expect(find.textContaining('صفحة عرض فقط'), findsNothing);
      expect(find.byIcon(Icons.visibility_rounded), findsNothing);

      // 3. Readable 19sp stat numbers including Eastern Arabic zero ('٠') for 'سدد اليوم'
      expect(find.text('سدد اليوم'), findsOneWidget);
      final zeroStat = tester.widget<Text>(find.text('٠').first);
      expect(zeroStat.style?.fontSize, equals(19.0));
      expect(zeroStat.style?.fontWeight, equals(FontWeight.w700));
      expect(zeroStat.style?.height, equals(1.2));

      // 4. Filter chips use Eastern Arabic numerals
      expect(find.text('الكل (٣)'), findsOneWidget);
      expect(find.text('حاضر (١)'), findsOneWidget);
      expect(find.text('غائب (١)'), findsOneWidget);
      expect(find.text('لم يسلم الواجب'), findsOneWidget);
      expect(find.text('غير مسدد'), findsOneWidget);

      // 5. Emoji-free & semantic student cards
      expect(find.text('حاضر'), findsNWidgets(2)); // summary stat label + present pill
      final presentPill = tester.widgetList<Text>(find.text('حاضر')).last;
      expect(presentPill.style?.color, equals(AppColors.lightPrimary));
      expect(find.text('غائب'), findsNWidgets(2)); // summary stat label + absent pill
      final absentPill = tester.widgetList<Text>(find.text('غائب')).last;
      expect(absentPill.style?.color, equals(const Color(0xFFB43222)));
      final unrecordedPill = tester.widget<Text>(find.text('غير مسجل'));
      expect(unrecordedPill.style?.color, equals(AppColors.lightMuted));

      // Score: no parens & soft red for 'ضعيف' (NOT blue!)
      final weakScoreFinder = find.text('الدرجة: ضعيف');
      expect(weakScoreFinder, findsOneWidget);
      final weakScoreText = tester.widget<Text>(weakScoreFinder);
      expect(weakScoreText.style?.color, equals(const Color(0xFFB43222)));
      expect(find.textContaining('(ضعيف)'), findsNothing);

      // Homework: warm amber for partial & emerald for done
      final partialHwText = tester.widget<Text>(find.text('واجب جزئي'));
      expect(partialHwText.style?.color, equals(const Color(0xFF92400E)));
      final doneHwText = tester.widget<Text>(find.text('الواجب: مكتمل'));
      expect(doneHwText.style?.color, equals(AppColors.lightPrimary));

      // Payment strips: sorted by Arabic name -> سيف (absent: muted), علي (present: soft red), نور (unrecorded: muted)
      final unpaidTexts = tester.widgetList<Text>(find.text('لم يسدد اليوم')).toList();
      expect(unpaidTexts.length, equals(3));
      expect(
        unpaidTexts.where((t) => t.style?.color == const Color(0xFFB43222)).length,
        equals(1),
      );
      expect(
        unpaidTexts.where((t) => t.style?.color == AppColors.lightMuted).length,
        equals(2),
      );
      expect(unpaidTexts[1].style?.color, equals(const Color(0xFFB43222))); // علي حسن (حاضر)
      expect(unpaidTexts[0].style?.color, equals(AppColors.lightMuted)); // سيف طارق (غائب)
      expect(unpaidTexts[2].style?.color, equals(AppColors.lightMuted)); // نور الدين (غير مسجل)

      // Zero emojis & zero Western digits anywhere in visible text
      final emojiOrWestern = RegExp(r'[0-9✅⚠️❌🎓💵👁]');
      for (final t in tester.widgetList<Text>(find.byType(Text))) {
        final str = t.data ?? '';
        expect(
          emojiOrWestern.hasMatch(str),
          isFalse,
          reason: 'Unexpected emoji or Western digit in Text("$str")',
        );
      }

      // Filter chip interaction works cleanly
      await tester.tap(find.text('غائب (١)'));
      await tester.pumpAndSettle();
      expect(find.text('سيف طارق'), findsOneWidget);
      expect(find.text('علي حسن'), findsNothing);
    });
  });
}
