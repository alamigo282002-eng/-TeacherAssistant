import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:provider/provider.dart';
import 'core/theme/app_theme.dart';
import 'data/repositories/activity_log_repository.dart';
import 'data/repositories/attendance_repository.dart';
import 'data/repositories/backup_repository.dart';
import 'data/repositories/exam_repository.dart';
import 'data/repositories/expense_repository.dart';
import 'data/repositories/group_repository.dart';
import 'data/repositories/note_repository.dart';
import 'data/repositories/payment_repository.dart';
import 'data/repositories/student_repository.dart';
import 'data/repositories/trash_repository.dart';
import 'features/attendance/attendance_provider.dart';
import 'features/auth/lock_provider.dart';
import 'features/exams/exams_provider.dart';
import 'features/finance/finance_provider.dart';
import 'features/groups/groups_provider.dart';
import 'features/home/home_provider.dart';
import 'features/notes/notes_provider.dart';
import 'features/reports/activity_log_provider.dart';
import 'features/reports/reports_provider.dart';
import 'features/settings/settings_provider.dart';
import 'features/splash/splash_screen.dart';
import 'features/students/students_provider.dart';

import 'data/database/database_helper.dart';
import 'core/services/background_optimization_service.dart';
import 'core/services/backup_manager.dart';
import 'core/services/google_auth_service.dart';
import 'core/services/google_drive_cloud_service.dart';
import 'data/repositories/pdf_exam_repository.dart';
import 'features/pdf_exam/pdf_exams_provider.dart';
import 'features/settings/cloud_backup_provider.dart';

class TeacherAssistantApp extends StatefulWidget {
  static final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

  const TeacherAssistantApp({super.key});

  @override
  State<TeacherAssistantApp> createState() => _TeacherAssistantAppState();
}

class _TeacherAssistantAppState extends State<TeacherAssistantApp> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused || state == AppLifecycleState.inactive) {
      // حفظ كافة البيانات على القرص فوراً عند انتقال التطبيق للخلفية
      DatabaseHelper().checkpoint();
      BackgroundOptimizationService.updateWidget();
    }
  }

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        // -------------------------------------------------------------
        // 1. DATA LAYER (REPOSITORIES & SERVICES INJECTION)
        // -------------------------------------------------------------
        Provider(create: (_) => TrashRepository()),
        Provider(create: (_) => StudentRepository()),
        Provider(create: (_) => GroupRepository()),
        Provider(create: (_) => NoteRepository()),
        Provider(create: (_) => ExamRepository()),
        Provider(create: (_) => AttendanceRepository()),
        Provider(create: (_) => PaymentRepository()),
        Provider(create: (_) => ExpenseRepository()),
        Provider(create: (_) => ActivityLogRepository()),
        Provider(create: (_) => PdfExamRepository()),
        Provider(create: (_) => BackupRepository()),
        Provider<CloudAuthGateway>(create: (_) => GoogleAuthService()),
        Provider<GoogleDriveBackupService>(
          create: (ctx) => GoogleDriveBackupService(
            auth: ctx.read<CloudAuthGateway>(),
            localBackupService: LocalBackupService(
              repository: ctx.read<BackupRepository>(),
            ),
          ),
        ),

        // -------------------------------------------------------------
        // 2. PRESENTATION / STATE MANAGEMENT LAYER (DEPENDENCY INJECTION)
        // -------------------------------------------------------------
        ChangeNotifierProvider(create: (_) => SettingsProvider()..init()),
        ChangeNotifierProvider(create: (_) => LockProvider()..loadSettings()),
        ChangeNotifierProvider(
          create: (ctx) => ActivityLogProvider(
            repo: ctx.read<ActivityLogRepository>(),
          )..loadLogs(),
        ),
        ChangeNotifierProvider(
          create: (ctx) => GroupsProvider(
            repo: ctx.read<GroupRepository>(),
            studentRepo: ctx.read<StudentRepository>(),
          ),
        ),
        ChangeNotifierProvider(
          create: (ctx) => StudentsProvider(
            repo: ctx.read<StudentRepository>(),
            attendanceRepo: ctx.read<AttendanceRepository>(),
            examRepo: ctx.read<ExamRepository>(),
            noteRepo: ctx.read<NoteRepository>(),
          ),
        ),
        ChangeNotifierProvider(
          create: (ctx) => AttendanceProvider(
            repo: ctx.read<AttendanceRepository>(),
            studentRepo: ctx.read<StudentRepository>(),
          ),
        ),
        ChangeNotifierProvider(
          create: (ctx) => HomeProvider(
            groupRepo: ctx.read<GroupRepository>(),
            studentRepo: ctx.read<StudentRepository>(),
            attendanceRepo: ctx.read<AttendanceRepository>(),
            noteRepo: ctx.read<NoteRepository>(),
          ),
        ),
        ChangeNotifierProvider(
          create: (ctx) => ExamsProvider(
            examRepo: ctx.read<ExamRepository>(),
            studentRepo: ctx.read<StudentRepository>(),
          ),
        ),
        ChangeNotifierProvider(
          create: (ctx) => FinanceProvider(
            paymentRepo: ctx.read<PaymentRepository>(),
            groupRepo: ctx.read<GroupRepository>(),
            studentRepo: ctx.read<StudentRepository>(),
            expenseRepo: ctx.read<ExpenseRepository>(),
          ),
        ),
        ChangeNotifierProvider(
          create: (ctx) => NotesProvider(
            noteRepo: ctx.read<NoteRepository>(),
          ),
        ),
        ChangeNotifierProvider(
          create: (ctx) => ReportsProvider(
            groupRepo: ctx.read<GroupRepository>(),
            studentRepo: ctx.read<StudentRepository>(),
            examRepo: ctx.read<ExamRepository>(),
          ),
        ),
        ChangeNotifierProvider(
          create: (ctx) => PdfExamsProvider(
            repo: ctx.read<PdfExamRepository>(),
          )..load(),
        ),
        ChangeNotifierProvider(
          create: (ctx) => CloudBackupProvider(
            auth: ctx.read<CloudAuthGateway>(),
            drive: ctx.read<GoogleDriveBackupService>(),
          )..initialize(),
        ),
      ],
      child: Consumer<SettingsProvider>(
        builder: (context, settings, _) {
          if (!settings.initialized) {
            return MaterialApp(
              navigatorKey: TeacherAssistantApp.navigatorKey,
              home: const Scaffold(
                body: Center(child: CircularProgressIndicator()),
              ),
              debugShowCheckedModeBanner: false,
            );
          }

          final platformBrightness = WidgetsBinding.instance.platformDispatcher.platformBrightness;
          final activeTheme = AppTheme.getTheme(
            settings.appThemeModeEnum,
            isBold: settings.boldFont,
            fontFamily: settings.fontFamily,
            platformBrightness: platformBrightness,
            customPrimary: settings.customPrimaryColor,
            customSecondary: settings.customSecondaryColor,
            customAccent: settings.customAccentColor,
            preset: settings.themePreset,
          );
          final isDark = activeTheme.brightness == Brightness.dark;

          // Update System Navigation Bar & Status Bar dynamically to match active theme background
          SystemChrome.setSystemUIOverlayStyle(
            SystemUiOverlayStyle(
              statusBarColor: Colors.transparent,
              statusBarIconBrightness: isDark ? Brightness.light : Brightness.dark,
              systemNavigationBarColor: activeTheme.scaffoldBackgroundColor,
              systemNavigationBarIconBrightness: isDark ? Brightness.light : Brightness.dark,
              systemNavigationBarDividerColor: Colors.transparent,
            ),
          );

          return MaterialApp(
            navigatorKey: TeacherAssistantApp.navigatorKey,
            title: 'مُساعِد المُعلِّم',
            debugShowCheckedModeBanner: false,
            theme: activeTheme,
            themeAnimationDuration: const Duration(milliseconds: 320),
            themeAnimationCurve: Curves.easeInOutCubic,
            locale: const Locale('ar', 'EG'),
            supportedLocales: const [
              Locale('ar', 'EG'),
              Locale('ar'),
              Locale('en'),
            ],
            localizationsDelegates: GlobalMaterialLocalizations.delegates,
            builder: (context, child) {
              // Safe font scaling: user preferred multiplier clamped within safe range
              final effectiveScale = (settings.fontScale).clamp(0.8, 1.25);
              return MediaQuery(
                data: MediaQuery.of(context).copyWith(
                  textScaler: TextScaler.linear(effectiveScale),
                ),
                child: Directionality(
                  textDirection: TextDirection.rtl,
                  child: child!,
                ),
              );
            },
            home: const SplashScreen(),
          );
        },
      ),
    );
  }
}
