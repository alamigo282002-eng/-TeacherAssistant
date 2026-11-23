@META
generated=2026-11-23T05:50:00Z|commit=0fad4b3|flutter=3.44.9|dart_files_in_lib=162

@THEME
light_hex|bg=#FFF3EBD6|card=#FFFAF6EA|cardAlt=#FFFFFFFF|ink=#FF02110C|muted=#9902110C|primary=#FF1A422F|border=#FFE2D9C0|red=#FFC84B31|orange=#FFD97706|secondary=#FF2F6B4D|secondaryContainer=#1F1A422F|navActiveBg=#1F1A422F|navActiveIcon=#FF1A422F|src=lib/core/theme/app_theme.dart
dark_hex|bg=#FF0A1410|card=#FF14211B|cardAlt=#FF1B2B23|text=#FFF1F7F4|muted=#FFA1B4AB|primary=#FF10B981|onPrimary=#FF02120B|accent=#FF10B981|border=#FF24382E|red=#FFF87171|orange=#FFFBBF24|secondary=#FF10B981|secondaryContainer=#FF16281F|navActiveBg=#FF1B3328|navActiveIcon=#FF10B981|src=lib/core/theme/app_theme.dart
presets|default:#FF1A422F|src=lib/core/theme/theme_preset.dart
icon_styles|AppIconStyle:outlined,filled|keys=26|resolver=AppIcons.get|src=lib/core/theme/app_icon_style.dart
fonts|Alexandria|body/labels/custom/default|weights=w400,w600,w700|src=lib/core/theme/app_theme.dart
fonts|Changa|headlines/titles|weights=w700|src=lib/core/theme/app_theme.dart
radii|card=16.0|dialog=20.0|bottom_sheet=24.0|button=14.0|input=14.0|chip=12.0|checkbox=4.0|src=lib/core/theme/app_theme.dart
spacing|screen_horizontal=16.0|card_padding=16.0|section_gap=14.0|item_gap=10.0|chip_gap=8.0|src=lib/core/theme/app_theme.dart
ext|CustomThemeColors|activeNavBg:Color|activeNavIcon:Color|inactiveNavIcon:Color|cardBorder:Color|chipBg:Color|chipText:Color|badgeError:Color|timelineColor:Color|headerGradient:LinearGradient|src=lib/core/theme/app_theme.dart

@SHARED_WIDGETS
AnimatedCounterText|lib/core/widgets/animated_counter_text.dart|count!:int,style:TextStyle?,duration:Duration=const Duration(milliseconds: 600),curve:Curve=Curves.easeOutCubic
AnimatedCounter|lib/core/widgets/shared_widgets.dart|count!:int,style:TextStyle?,duration:Duration=const Duration(milliseconds: 600),curve:Curve=Curves.easeOutCubic
AnimatedStateIcon|lib/core/widgets/app_animations.dart|stateIndex!:int,icons!:List<IconData>,colors!:List<Color>,size:double=20.0,duration:Duration=const Duration(milliseconds: 300)
AnimatedThemeToggleIcon|lib/core/widgets/app_animations.dart|isDark!:bool,size:double=22.0,onTap:VoidCallback?
AppButton|lib/core/widgets/app_button.dart|text!:String,onPressed:VoidCallback?,icon:IconData?,type:AppButtonType=AppButtonType.primary,isFullWidth:bool=true,isLoading:bool=false,padding:EdgeInsetsGeometry?
AppEntranceAnimation|lib/core/widgets/app_animations.dart|child!:Widget,delayIndex:int=0,duration:Duration=const Duration(milliseconds: 400),slideOffset:double=20.0
AppErrorState|lib/core/widgets/shared_widgets.dart|message!:String,subtitle:String?,onRetry:VoidCallback?
AppInteractiveBounce|lib/core/widgets/app_animations.dart|child!:Widget,onTap:VoidCallback?,scaleFactor:double=0.96
AppScaleButton|lib/core/widgets/app_scale_button.dart|child!:Widget,onTap:VoidCallback?,onLongPress:VoidCallback?,scaleDown:double=0.97,duration:Duration=const Duration(milliseconds: 100)
AppShimmer|lib/core/widgets/app_shimmer.dart|child!:Widget,baseColor:Color?,highlightColor:Color?,duration:Duration=const Duration(milliseconds: 1500)
AppSkeletonCard|lib/core/widgets/app_shimmer.dart|height:double=100.0,width:double=double.infinity,borderRadius:double=16.0
AppSkeletonList|lib/core/widgets/app_shimmer.dart|itemCount:int=5,itemHeight:double=80.0,spacing:double=12.0
BrandPatternBackground|lib/core/widgets/brand_pattern_background.dart|child!:Widget,patternColor:Color?,spacing:double=48.0
ConfettiCelebrationOverlay|lib/core/widgets/confetti_celebration.dart|onFinished:VoidCallback?,duration:Duration=const Duration(milliseconds: 2500)
DotGridSurface|lib/core/widgets/dot_grid_pattern.dart|child!:Widget,color:Color?,border:BoxBorder?,borderRadius:BorderRadiusGeometry?
EducationalPatternBackground|lib/core/widgets/educational_pattern_background.dart|child!:Widget,color:Color?
EmptyState|lib/core/widgets/shared_widgets.dart|message!:String,subtitle:String?,icon:IconData=Icons.inbox_outlined,actionLabel:String?,onAction:VoidCallback?
GroupStatusBadge|lib/core/widgets/shared_widgets.dart|status!:GroupStatus
LocationBadge|lib/core/widgets/shared_widgets.dart|type!:GroupType
StatCard|lib/core/widgets/shared_widgets.dart|label!:String,value!:String,icon!:IconData,color!:Color,onTap:VoidCallback?
StudentAvatar|lib/core/widgets/shared_widgets.dart|name!:String,radius:double=20.0,backgroundColor:Color?,textColor:Color?

@FORMATTERS_UTILS
ArabicNumbers.convert|lib/core/utils/arabic_numbers.dart|(dynamic)->String|convert western to eastern digits
ArabicNumbers.formatCurrency|lib/core/utils/arabic_numbers.dart|(double)->String|formats Egyptian pounds with currency symbol
ArabicNumbers.formatPercent|lib/core/utils/arabic_numbers.dart|(double)->String|formats percentage in Arabic
ArabicNumbers.formatStudentsCount|lib/core/utils/arabic_numbers.dart|(int)->String|pluralized student count in Arabic
ArabicNumbers.formatTime12|lib/core/utils/arabic_numbers.dart|(dynamic)->String|12-hour format with Arabic am/pm
AppDateUtils.formatArabicDate|lib/core/utils/date_helper.dart|(DateTime)->String|formats full date in Arabic
AppDateUtils.formatArabicShortDate|lib/core/utils/date_helper.dart|(DateTime)->String|formats short date DD/MM/YYYY
AppDateUtils.arabicMonthName|lib/core/utils/date_helper.dart|(int)->String|month name in Arabic
AppDateUtils.arabicDayName|lib/core/utils/date_helper.dart|(DateTime)->String|day of week in Arabic
AppDateUtils.todayArabicDayName|lib/core/utils/date_helper.dart|()->String|today day name in Arabic
AppDateUtils.formatTimeArabic|lib/core/utils/date_helper.dart|(DateTime)->String|formats DateTime in Arabic
AppDateUtils.toDbDate|lib/core/utils/date_helper.dart|(DateTime)->String|formats date for database YYYY-MM-DD
AppDateUtils.fromDbDate|lib/core/utils/date_helper.dart|(String)->DateTime|parses YYYY-MM-DD from database
AppDateUtils.weekdayFromArabicName|lib/core/utils/date_helper.dart|(String)->int|converts Arabic day name to weekday
AppDateUtils.isSessionCurrentlyRunning|lib/core/utils/date_helper.dart|(int,String,{int durationMinutes})->bool|checks if session is running now
AppDateUtils.elapsedSessionMinutes|lib/core/utils/date_helper.dart|(int,String,{int durationMinutes})->int|calculates elapsed minutes of session
FinanceCalculator.parseAmount|lib/core/utils/finance_calculator.dart|(String?)->double?|safely parses monetary input to double
FinanceCalculator.calculateRemaining|lib/core/utils/finance_calculator.dart|(double,double)->double|calculates remaining unpaid amount
FinanceCalculator.calculateCollectionRate|lib/core/utils/finance_calculator.dart|(double,double)->double|calculates collection percentage
ContactHelper.formatTemplate|lib/core/utils/contact_helper.dart|(String,{...})->String|formats WhatsApp message template
ContactHelper.openWhatsApp|lib/core/utils/contact_helper.dart|(String,{String text})->Future<void>|launches WhatsApp chat with message
ContactHelper.makeCall|lib/core/utils/contact_helper.dart|(String)->Future<void>|initiates phone dialer call
AppValidators.required|lib/core/utils/validators.dart|(String?,[String?])->String?|validates non-empty field
AppValidators.phone|lib/core/utils/validators.dart|(String?)->String?|validates Egyptian mobile phone number
AppValidators.positiveNumber|lib/core/utils/validators.dart|(String?,[String?])->String?|validates positive numeric value
AppLogger.d|lib/core/utils/app_logger.dart|(String,{String? tag})->void|debug level logging
AppLogger.i|lib/core/utils/app_logger.dart|(String,{String? tag})->void|info level logging
AppLogger.w|lib/core/utils/app_logger.dart|(String,{Object? error,String? tag})->void|warning level logging
AppLogger.e|lib/core/utils/app_logger.dart|(String,{Object? error,StackTrace? stackTrace,String? tag})->void|error level logging
GroupTypeExt.label|lib/core/constants/app_constants.dart|()->String|extension on GroupType returning Arabic label
GroupStatusExt.label|lib/core/constants/app_constants.dart|()->String|extension on GroupStatus returning Arabic label
StudentStatusExt.label|lib/core/constants/app_constants.dart|()->String|extension on StudentStatus returning Arabic label
AttendanceStatusExt.label|lib/core/constants/app_constants.dart|()->String|extension on AttendanceStatus returning Arabic label
PaymentTypeExt.label|lib/core/constants/app_constants.dart|()->String|extension on PaymentType returning Arabic label

@SHELL_NAV
0|"الرئيسية"|HomeScreen|lib/features/home/home_screen.dart|AppIconKey.navHome
1|"المجموعات"|GroupsScreen|lib/features/groups/groups_screen.dart|AppIconKey.navGroups
2|"الطلاب"|StudentsScreen|lib/features/students/students_screen.dart|AppIconKey.navStudents
3|"الجدول"|ScheduleScreen|lib/features/schedule/schedule_screen.dart|AppIconKey.navSchedule
4|"المزيد"|ReportsScreen|lib/features/reports/reports_screen.dart|AppIconKey.navMore
shell|_TutorlyBottomBar|dock container, height=68.0, 5 tabs, AnimatedContainer+AnimatedSwitcher
shell|PopScope|[cond:!didPop] -> if (_currentIndex != 0) _switchTab(0) else 2-second double back press to exit
shell|WidgetsBindingObserver|[cond:lockP.isLockEnabled && state == AppLifecycleState.resumed && lockP.isLocked] -> push:LockScreen

@PROVIDERS
SettingsProvider|lib/features/settings/settings_provider.dart|state:teacherName:String,subject:String,governorate:String,appThemeModeEnum:AppThemeMode,themePreset:String,iconStyleEnum:AppIconStyle,fontFamily:String,boldFont:bool,fontScale:double,customPrimaryColor:Color?,customSecondaryColor:Color?,customAccentColor:Color?,showSessionQuotaBadge:bool,isBiometricEnabled:bool,templateAbsence:String,templateReminder:String,templateFeeReminder:String,templateExamGrade:String,templateExamNotice:String|methods:init()->Future<void>,updateTeacherName(String)->Future<void>,setThemeMode(AppThemeMode)->Future<void>,setThemePreset(String)->Future<void>,setIconStyle(AppIconStyle)->Future<void>,setFontFamily(String)->Future<void>,setBoldFont(bool)->Future<void>,setFontScale(double)->Future<void>,setCustomColors({Color? primary,Color? secondary,Color? accent})->Future<void>,resetCustomTheme()->Future<void>|reg:MultiProvider, lib/app.dart
LockProvider|lib/features/auth/lock_provider.dart|state:isLockEnabled:bool,isLocked:bool,lockType:LockType,failedAttempts:int,lockoutUntil:DateTime?|methods:loadSettings()->Future<void>,unlockWithBiometrics()->Future<bool>,unlockWithPin(String)->bool,setLockEnabled(bool)->Future<void>,setPin(String)->Future<void>,onAppBackgrounded()->void,onAppResumed()->void|reg:MultiProvider, lib/app.dart
AuthProvider|lib/features/auth/auth_provider.dart|state:user:dynamic,isAuthenticated:bool,isLoading:bool,error:String?|methods:signInWithEmail(String,String)->Future<bool>,signInWithGoogle()->Future<bool>,signOut()->Future<void>|reg:MultiProvider, lib/app.dart
ActivityLogProvider|lib/features/reports/activity_log_provider.dart|state:logs:List<ActivityLogModel>,isLoading:bool|methods:loadLogs()->Future<void>,logAction(String,String,{String? entityId,String? details})->Future<void>,clearLogs()->Future<void>|reg:MultiProvider, lib/app.dart
GroupsProvider|lib/features/groups/groups_provider.dart|state:groups:List<GroupModel>,activeGroups:List<GroupModel>,archivedGroups:List<GroupModel>,groupStudentCounts:Map<String,int>,loading:bool,errorMessage:String?|methods:loadGroups()->Future<void>,addGroup(GroupModel)->Future<void>,updateGroup(GroupModel)->Future<void>,deleteGroup(String)->Future<void>,archiveGroup(String)->Future<void>,restoreGroup(String)->Future<void>|reg:MultiProvider, lib/app.dart
StudentsProvider|lib/features/students/students_provider.dart|state:students:List<StudentModel>,activeStudents:List<StudentModel>,loading:bool,errorMessage:String?|methods:loadStudents()->Future<void>,addStudent(StudentModel)->Future<void>,updateStudent(StudentModel)->Future<void>,deleteStudent(String)->Future<void>,restoreStudent(String)->Future<void>|reg:MultiProvider, lib/app.dart
AttendanceProvider|lib/features/attendance/attendance_provider.dart|state:attendanceRecords:List<AttendanceModel>,loading:bool,errorMessage:String?|methods:loadAttendance(String,DateTime)->Future<void>,markAttendance(String,String,DateTime,AttendanceStatus,{String? note})->Future<void>,bulkMarkAttendance(String,DateTime,AttendanceStatus)->Future<void>|reg:MultiProvider, lib/app.dart
HomeProvider|lib/features/home/home_provider.dart|state:stats:HomeStats?,todaysGroups:List<GroupModel>,groupStudentCounts:Map<String,int>,preparedGroupIds:Set<String>,nextSession:NextSessionInfo?,activeSessions:List<ActiveSessionInfo>,todayNote:String,loading:bool,errorMessage:String?,remainingPrepCount:int|methods:loadData()->Future<void>,saveTodayNote(String)->Future<void>,clearTodayNote()->Future<void>|reg:MultiProvider, lib/app.dart
ExamsProvider|lib/features/exams/exams_provider.dart|state:exams:List<ExamModel>,loading:bool,errorMessage:String?|methods:loadExams()->Future<void>,addExam(ExamModel)->Future<void>,updateExam(ExamModel)->Future<void>,deleteExam(String)->Future<void>,saveMarks(String,Map<String,double>)->Future<void>|reg:MultiProvider, lib/app.dart
FinanceProvider|lib/features/finance/finance_provider.dart|state:transactions:List<PaymentTransactionModel>,expenses:List<ExpenseModel>,loading:bool,errorMessage:String?|methods:loadData()->Future<void>,addTransaction(PaymentTransactionModel)->Future<void>,deleteTransaction(String)->Future<void>,addExpense(ExpenseModel)->Future<void>,deleteExpense(String)->Future<void>|reg:MultiProvider, lib/app.dart
NotesProvider|lib/features/notes/notes_provider.dart|state:notes:List<NoteModel>,generalNotes:List<NoteModel>,pinnedNotes:List<NoteModel>,loading:bool,errorMessage:String?|methods:loadNotes()->Future<void>,addNote(NoteModel)->Future<void>,updateNote(NoteModel)->Future<void>,deleteNote(String)->Future<void>,togglePin(String)->Future<void>|reg:MultiProvider, lib/app.dart
ReportsProvider|lib/features/reports/reports_provider.dart|state:loading:bool,errorMessage:String?|methods:getGroupMonthlyAttendanceReport(String,int,int)->Future<Map<String,dynamic>>,getStudentAttendanceReport(String,DateTime,DateTime)->Future<Map<String,dynamic>>,getExamPerformanceReport(String)->Future<Map<String,dynamic>>,resetAllPoints()->Future<bool>|reg:MultiProvider, lib/app.dart
PdfExamsProvider|lib/features/pdf_exam/pdf_exams_provider.dart|state:exams:List<PdfExamModel>,loading:bool,errorMessage:String?|methods:load()->Future<void>,add(PdfExamModel)->Future<void>,update(PdfExamModel)->Future<void>,delete(String)->Future<void>|reg:MultiProvider, lib/app.dart
CloudSyncService|lib/core/services/cloud_sync_service.dart|state:syncStatus:SyncStatus,isSyncing:bool,lastSyncTime:DateTime?|methods:syncAll()->Future<bool>,uploadBackup()->Future<bool>,downloadBackup()->Future<bool>|reg:MultiProvider, lib/app.dart

@ROUTES
nav|imperative Navigator.push (no route table)

@SCREENS
## lib/features/attendance/
[AttendanceScreen] lib/features/attendance/attendance_screen.dart
  P: AttendanceProvider, GroupsProvider
  W: Scaffold
    appBar: AppBar("الحضور والغياب" + "{_selectedGroupName}")
    body: Column > _buildTopControlsHeader > [cond:!provider.loading && provider.entries.isNotEmpty] _buildInteractiveStatsAndSearchBar + Expanded > [cond:provider.loading] AppSkeletonList + [cond:provider.errorMessage != null] AppErrorState + [cond:provider.entries.isEmpty] ("لا يوجد طلاب مسجلين في هذه المجموعة") + ListView<DailyStudentFollowupCard>
    fab: [cond:showSaveFab] FloatingActionButton.extended("اعتماد ومزامنة الحصة · {provider.presentCount} حاضر / {provider.absentCount} غايب")
  A: <dyn:expr>|tap -> sheet:SessionPickerBottomSheet
  A: "الطلاب الغائبين"|tap -> sheet:AbsenteesBottomSheet
  A: "تصدير PDF"|tap -> push:PdfViewerScreen
  A: "اعتماد ومزامنة الحصة"|tap -> act:AttendanceProvider.save()
  A: "إعادة المحاولة"|tap -> act:AttendanceProvider.loadForGroup()
  E: AppErrorState("تعذر جلب بيانات الحضور للمجموعة، يرجى المحاولة مرة أخرى",retry->AttendanceProvider.loadForGroup())[cond:provider.errorMessage != null] | EmptyState("لا يوجد طلاب مسجلين في هذه المجموعة")[cond:provider.entries.isEmpty]
## lib/features/auth/
[LockScreen] lib/features/auth/lock_screen.dart
  P: LockProvider, SettingsProvider
  W: Scaffold > SafeArea > Column > ("أدخل رمز PIN") + ("لحماية بيانات الطلاب والحصص وسجلاتك") + PIN Dots Indicator + Numeric Keypad + [cond:lockP.useBiometric] ("التحقق من بصمة الإصبع أو الوجه لفتح تطبيق Tutorly") + TextButton("نسيت رمز PIN؟")
  A: "نسيت رمز PIN؟"|tap -> sheet:LockScreen#inline_1
  A: "بصمة الإصبع"|tap -> act:LockProvider.unlockWithBiometrics()
  A: "تأكيد وتعيين الرمز الجديد"|tap -> replace:MainShell
  E: -
## lib/features/certificates/
[CertificateEditorScreen] lib/features/certificates/certificate_editor_screen.dart
  P: SettingsProvider, StudentsProvider, GroupsProvider
  W: Scaffold
    appBar: AppBar("استوديو تصميم الشهادات الاحترافية")
    body: Column > SingleChildScrollView > CertificateVisualRenderer + (<dyn:expr>) + (<dyn:expr>) + (<dyn:expr>) + (<dyn:expr>)
  A: <dyn:expr>|tap -> push:PdfViewerScreen
  A: <dyn:expr>|tap -> call:Printing.layoutPdf
  A: <dyn:expr>|tap -> sheet:CertificateEditorScreen#inline_1
  E: -
[CertificatesScreen] lib/features/certificates/certificates_screen.dart
  P: StudentsProvider, GroupsProvider, SettingsProvider
  W: Scaffold
    appBar: AppBar("شهادات التقدير والتفوق")
    body: Column > (<dyn:expr>) + (<dyn:expr>) + [cond:recentCertificates.isEmpty] EmptyState(<dyn:expr>) + ListView<CertificateCard>
  A: <dyn:expr>|tap -> push:CertificateEditorScreen
  E: EmptyState(<dyn:expr>)[cond:recentCertificates.isEmpty]
## lib/features/developer/
[DeveloperOptionsScreen] lib/features/developer/developer_options_screen.dart
  P: StudentsProvider, GroupsProvider, FinanceProvider, NotesProvider, HomeProvider, SettingsProvider
  W: Scaffold
    appBar: AppBar("توليد طلاب تجريبيين (Generate Fake Students)")
    body: ListView > (<dyn:expr>) + (<dyn:expr>) + (<dyn:expr>)
  A: <dyn:expr>|tap -> sheet:DeveloperOptionsScreen#inline_1
  A: <dyn:expr>|tap -> dialog:ConfirmationDialog
  E: -
## lib/features/exams/
[AddEditExamScreen] lib/features/exams/add_edit_exam_screen.dart
  P: GroupsProvider, ExamsProvider, ReportsProvider
  W: Scaffold
    appBar: AppBar("إضافة اختبار جديد")
    body: Form > SingleChildScrollView > (<dyn:expr>) + ("المجموعة المستهدفة") + ("الدرجة العظمى") + ("تاريخ الاختبار")
  A: "تاريخ الاختبار"|tap -> sys:showDatePicker
  A: "حفظ الاختبار"|tap -> act:ExamsProvider.addExam()
  E: -
[ExamMarksScreen] lib/features/exams/exam_marks_screen.dart
  P: SettingsProvider
  W: Scaffold
    appBar: AppBar("رصد درجات: {widget.exam.name}")
    body: Column > (<dyn:expr>) + Expanded > ListView<StudentMarkRow>
  A: <dyn:expr>|tap -> act:ExamsProvider.saveMarks()
  A: <dyn:expr>|tap -> push:CertificateEditorScreen
  A: <dyn:expr>|tap -> push:PdfViewerScreen
  E: -
[ExamsScreen] lib/features/exams/exams_screen.dart
  P: GroupsProvider, StudentsProvider, ExamsProvider
  W: Scaffold
    appBar: AppBar("الاختبارات والتقييمات")
    body: Column > [cond:provider.errorMessage != null] AppErrorState + [cond:provider.exams.isEmpty] EmptyState(<dyn:expr>) + ListView<ExamCard>
    fab: FloatingActionButton("إضافة اختبار جديد")
  A: "إضافة اختبار جديد"|tap -> push:AddEditExamScreen
  A: "رصد الدرجات"|tap -> push:ExamMarksScreen
  A: <dyn:expr>|tap -> push:OnlineQuizzesListScreen
  A: <dyn:expr>|tap -> push:PdfExamsListScreen
  A: "تاريخ الاختبار"|tap -> sys:showDatePicker
  E: AppErrorState(<dyn:expr>)[cond:provider.errorMessage != null] | EmptyState(<dyn:expr>)[cond:provider.exams.isEmpty]
## lib/features/finance/
[ExpensesScreen] lib/features/finance/expenses_screen.dart
  P: FinanceProvider
  W: Scaffold
    appBar: AppBar("إدارة المصروفات")
    body: Column > ("إجمالي المصروفات") + [cond:provider.expenses.isEmpty] EmptyState("لا توجد مصروفات مسجلة") + ListView<ExpenseCard>
    fab: FloatingActionButton("إضافة مصروف جديد")
  A: "إضافة مصروف جديد"|tap -> dialog:ExpensesScreen#inline_1
  A: "تاريخ المصروف"|tap -> sys:showDatePicker
  E: EmptyState("لا توجد مصروفات مسجلة")[cond:provider.expenses.isEmpty]
[FinanceScreen] lib/features/finance/finance_screen.dart
  P: FinanceProvider
  W: Scaffold
    appBar: AppBar("المالية الرئيسية")
    body: SingleChildScrollView > (<dyn:expr>) + (<dyn:expr>) + (<dyn:expr>) + ("التقارير المالية")
  A: "سجل المدفوعات والمعاملات"|tap -> push:PaymentHistoryScreen
  A: "سداد مجمع"|tap -> push:SubscriptionsScreen
  A: "إدارة المصروفات"|tap -> push:ExpensesScreen
  A: <dyn:expr>|tap -> push:PdfViewerScreen
  E: -
[PaymentHistoryScreen] lib/features/finance/payment_history_screen.dart
  P: -
  W: Scaffold
    appBar: AppBar("سجل المدفوعات والمعاملات")
    body: Column > [cond:transactions.isEmpty] EmptyState(<dyn:expr>) + ListView<PaymentHistoryTile>
  A: "كشف الحساب والمالية"|tap -> push:StudentFinancialDetailsScreen
  E: EmptyState(<dyn:expr>)[cond:transactions.isEmpty]
[SessionPaymentScreen] lib/features/finance/session_payment_screen.dart
  P: FinanceProvider
  W: Scaffold
    appBar: AppBar("تحصيل الحصة")
    body: Column > (<dyn:expr>) + Expanded > ListView<StudentPaymentRow>
  A: "الحضور والغياب"|tap -> push:AttendanceScreen
  E: -
[StudentFinancialDetailsScreen] lib/features/finance/student_financial_details_screen.dart
  P: FinanceProvider
  W: Scaffold
    appBar: AppBar("كشف الحساب والمالية")
    body: Column > (<dyn:expr>) + Expanded > ListView<FinancialTransactionCard>
  A: <dyn:expr>|tap -> dialog:StudentFinancialDetailsScreen#inline_1
  A: <dyn:expr>|tap -> sys:showDatePicker
  E: EmptyState(<dyn:expr>)[cond:transactions.isEmpty]
[SubscriptionsScreen] lib/features/finance/subscriptions_screen.dart
  P: FinanceProvider
  W: Scaffold
    appBar: AppBar("سداد مجمع")
    body: Column > (<dyn:expr>) + Expanded > ListView<SubscriptionCard>
  A: <dyn:expr>|tap -> dialog:SubscriptionsScreen#inline_1
  A: <dyn:expr>|tap -> sys:showDatePicker
  A: "تحصيل الحصة"|tap -> push:SessionPaymentScreen
  A: "تصدير تقرير PDF"|tap -> push:PdfViewerScreen
  E: EmptyState(<dyn:expr>)[cond:subscriptions.isEmpty]
## lib/features/groups/
[AddEditGroupScreen] lib/features/groups/add_edit_group_screen.dart
  P: SettingsProvider, GroupsProvider
  W: Scaffold
    appBar: AppBar("إضافة مادة جديدة")
    body: Form > SingleChildScrollView > ("اسم المجموعة") + (<dyn:expr>) + (<dyn:expr>) + (<dyn:expr>)
  A: <dyn:expr>|tap -> sys:showTimePicker
  A: "حفظ المجموعة"|tap -> act:GroupsProvider.addGroup()
  E: -
[CancelSessionScreen] lib/features/groups/cancel_session_screen.dart
  P: SettingsProvider
  W: Scaffold
    appBar: AppBar(<dyn:expr>)
    body: SingleChildScrollView > ("تاريخ الحصة الملغاة") + ("سبب الإلغاء") + (<dyn:expr>) + (<dyn:expr>)
  A: "تاريخ الحصة الملغاة"|tap -> sys:showDatePicker
  A: <dyn:expr>|tap -> sys:showTimePicker
  E: -
[GroupProfileScreen] lib/features/groups/group_profile_screen.dart
  P: FinanceProvider, GroupsProvider, SettingsProvider
  W: Scaffold
    appBar: AppBar("بروفايل المجموعة")
    body: Column > (<dyn:expr>) + (<dyn:expr>) + Expanded > ListView<StudentInGroupTile>
  A: "الحضور والغياب"|tap -> push:AttendanceScreen
  A: "سداد مجمع"|tap -> push:SubscriptionsScreen
  A: "الاختبارات والتقييمات"|tap -> push:ExamsScreen
  A: "إضافة طالب جديد"|tap -> push:AddEditStudentScreen
  A: "ملف الطالب"|tap -> push:StudentDetailScreen
  A: "إلغاء حصة"|tap -> sheet:CancelSessionSheet
  A: <dyn:expr>|tap -> dialog:WhatsAppQrDialog
  E: EmptyState("لا يوجد طلاب مسجلين في هذه المجموعة")[cond:students.isEmpty]
[GroupsScreen] lib/features/groups/groups_screen.dart
  P: GroupsProvider
  W: Scaffold
    appBar: AppBar("المجموعات" + "تم تحديد {ArabicNumbers.convert(_selectedGroupIds.length)} مجموعة")
    body: Column > SearchBar + FilterChips + [cond:provider.errorMessage != null] AppErrorState + [cond:provider.groups.isEmpty] EmptyState("لا توجد مجموعات دراسية حالياً") + ListView<GroupCard>
    fab: FloatingActionButton("إضافة مجموعة جديدة")
  A: "إضافة مجموعة جديدة"|tap -> push:AddEditGroupScreen
  A: "بروفايل المجموعة"|tap -> push:GroupProfileScreen
  A: "الحضور والغياب"|tap -> push:AttendanceScreen
  A: "إلغاء حصة"|tap -> sheet:CancelSessionSheet
  E: AppErrorState(<dyn:expr>)[cond:provider.errorMessage != null] | EmptyState("لا توجد مجموعات دراسية حالياً")[cond:provider.groups.isEmpty]
## lib/features/home/
[HomeScreen] lib/features/home/home_screen.dart
  P: HomeProvider
  W: Scaffold > RefreshIndicator > SingleChildScrollView > HomeHeaderSection(HomeLiveClockWidget + HomeStatsRow(HomeQuickNoteWidget)) + HomeActiveSessionsSection + HomeTodayGroupsSection
  A: "غائبون اليوم"|tap -> sheet:AbsenteesBottomSheet
  A: <dyn:expr>|tap -> push:AttendanceScreen
  A: <dyn:expr>|refresh -> act:HomeProvider.loadData()
  E: AppErrorState(<dyn:expr>,retry->HomeProvider.loadData())[cond:provider.errorMessage != null]
## lib/features/notes/
[AddNoteScreen] lib/features/notes/add_note_screen.dart
  P: StudentsProvider, GroupsProvider, NotesProvider
  W: Scaffold
    appBar: AppBar("تثبيت الملاحظة في الأعلى")
    body: Form > SingleChildScrollView > (<dyn:expr>) + (<dyn:expr>) + (<dyn:expr>) + (<dyn:expr>)
  A: "حفظ الملاحظة"|tap -> act:NotesProvider.addNote()
  E: -
[NotesScreen] lib/features/notes/notes_screen.dart
  P: NotesProvider, StudentsProvider, GroupsProvider
  W: Scaffold
    appBar: AppBar("دفتر الملاحظات")
    body: Column > [cond:provider.errorMessage != null] AppErrorState + [cond:provider.notes.isEmpty] EmptyState("لا توجد ملاحظات مسجلة") + ListView<NoteCard>
    fab: FloatingActionButton(<dyn:expr>)
  A: <dyn:expr>|tap -> push:AddNoteScreen
  E: AppErrorState(<dyn:expr>)[cond:provider.errorMessage != null] | EmptyState("لا توجد ملاحظات مسجلة")[cond:provider.notes.isEmpty]
## lib/features/onboarding/
[AppSetupScreen] lib/features/onboarding/app_setup_screen.dart
  P: SettingsProvider
  W: Scaffold > OnboardingPatternBackground > SafeArea > SingleChildScrollView > ("إعداد التطبيق") + (<dyn:expr>) + (<dyn:expr>) + (<dyn:expr>) + AppButton("بدء استخدام التطبيق")
  A: <dyn:expr>|tap -> sheet:SpecialtiesBottomSheet
  A: "بدء استخدام التطبيق"|tap -> replace:MainShell
  E: -
[OnboardingScreen] lib/features/onboarding/onboarding_screen.dart
  P: SettingsProvider, LockProvider, AuthProvider
  W: Scaffold > OnboardingPatternBackground > PageView > (<dyn:expr>) + (<dyn:expr>) + (<dyn:expr>) + ("تفعيل قفل التطبيق")
  A: "تخطي"|tap -> replace:AppSetupScreen
  A: "ابدأ الآن"|tap -> replace:AppSetupScreen
  E: -
## lib/features/online_quiz/
[CreateOnlineQuizScreen] lib/features/online_quiz/screens/create_online_quiz_screen.dart
  P: GroupsProvider, SettingsProvider, AuthProvider
  W: Scaffold
    appBar: AppBar("خلط الأسئلة والخيارات")
    body: Form > SingleChildScrollView > (<dyn:expr>) + ("المجموعة المستهدفة") + (<dyn:expr>) + (<dyn:expr>)
  A: <dyn:expr>|tap -> dialog:CreateOnlineQuizScreen#inline_1
  A: <dyn:expr>|tap -> push:QuizDetailsScreen
  E: -
[OnlineQuizzesListScreen] lib/features/online_quiz/screens/online_quizzes_list_screen.dart
  P: SettingsProvider
  W: Scaffold
    appBar: AppBar("حذف الكويز")
    body: Column > [cond:quizzes.isEmpty] EmptyState(<dyn:expr>) + ListView<QuizSummaryCard>
    fab: FloatingActionButton(<dyn:expr>)
  A: <dyn:expr>|tap -> push:CreateOnlineQuizScreen
  A: <dyn:expr>|tap -> push:QuizDetailsScreen
  E: EmptyState(<dyn:expr>)[cond:quizzes.isEmpty]
[QuizDetailsScreen] lib/features/online_quiz/screens/quiz_details_screen.dart
  P: SettingsProvider, ExamsProvider
  W: Scaffold
    appBar: AppBar(<dyn:expr>)
    body: Column > (<dyn:expr>) + (<dyn:expr>) + Expanded > ListView<SubmissionCard>
  A: <dyn:expr>|tap -> call:Share.share
  A: <dyn:expr>|tap -> sheet:QuizDetailsScreen#inline_1
  E: AppErrorState(<dyn:expr>)[cond:errorMessage != null]
## lib/features/pdf_exam/
[PdfExamEditorScreen] lib/features/pdf_exam/pdf_exam_editor_screen.dart
  P: PdfExamsProvider, SettingsProvider
  W: Scaffold
    appBar: AppBar("تعديل درجة السؤال")
    body: Column > (<dyn:expr>) + Expanded > ListView<ExamQuestionItem>
  A: <dyn:expr>|tap -> push:PdfViewerScreen
  E: -
[PdfExamWizardScreen] lib/features/pdf_exam/pdf_exam_wizard_screen.dart
  P: SettingsProvider, PdfExamsProvider
  W: Scaffold
    appBar: AppBar("تجهيز ورقة إجابة")
    body: Stepper > (<dyn:expr>) + (<dyn:expr>) + (<dyn:expr>) + [cond:hasError] PxErrorCard
  A: <dyn:expr>|tap -> push:PdfExamEditorScreen
  A: <dyn:expr>|tap -> sheet:PdfExamWizardScreen#inline_1
  E: PxErrorCard(<dyn:expr>)[cond:hasError]
[PdfExamsListScreen] lib/features/pdf_exam/pdf_exams_list_screen.dart
  P: PdfExamsProvider, SettingsProvider
  W: Scaffold
    appBar: AppBar(<dyn:expr>)
    body: Column > [cond:exams.isEmpty] EmptyState(<dyn:expr>) + ListView<PdfExamCard>
    fab: FloatingActionButton(<dyn:expr>)
  A: <dyn:expr>|tap -> push:PdfExamWizardScreen
  A: <dyn:expr>|tap -> push:PdfExamEditorScreen
  E: EmptyState(<dyn:expr>)[cond:exams.isEmpty]
## lib/features/reports/
[ActivityLogsScreen] lib/features/reports/activity_logs_screen.dart
  P: ActivityLogProvider
  W: Scaffold
    appBar: AppBar("سجل العمليات والنشاطات")
    body: Column > [cond:provider.logs.isEmpty] EmptyState(<dyn:expr>) + ListView<ActivityLogItem>
  A: "مسح سجل النشاطات"|tap -> dialog:ActivityLogsScreen#inline_1
  E: EmptyState(<dyn:expr>)[cond:provider.logs.isEmpty]
[AttendanceReportsScreen] lib/features/reports/screens/attendance_reports_screen.dart
  P: -
  W: Scaffold
    appBar: AppBar("تقارير الحضور والغياب")
    body: Column > (<dyn:expr>) + [cond:sessions.isEmpty] EmptyState(<dyn:expr>) + ListView<SessionReportTile>
  A: "تفاصيل تقرير الحصة"|tap -> push:GroupSessionReportDetailScreen
  A: <dyn:expr>|tap -> sys:showDatePicker
  A: "تصدير تقرير PDF"|tap -> push:PdfViewerScreen
  E: EmptyState(<dyn:expr>)[cond:sessions.isEmpty]
[GroupSessionReportDetailScreen] lib/features/reports/screens/attendance_reports_screen.dart
  P: -
  W: Scaffold
    appBar: AppBar("تفاصيل تقرير الحصة")
    body: Column > (<dyn:expr>) + Expanded > ListView<AttendanceStudentDetailRow>
  A: "تصدير PDF"|tap -> push:PdfViewerScreen
  E: -
[ReportsScreen] lib/features/reports/reports_screen.dart
  P: ReportsProvider, StudentsProvider
  W: Scaffold
    appBar: AppBar("تصفير نقاط جميع الطلاب")
    body: SingleChildScrollView > (<dyn:expr>) + (<dyn:expr>) + (<dyn:expr>) + ("سجل العمليات والنشاطات")
  A: "تقارير الحضور والغياب"|tap -> push:AttendanceReportsScreen
  A: "سجل العمليات والنشاطات"|tap -> push:ActivityLogsScreen
  A: "ملف الطالب"|tap -> push:StudentDetailScreen
  A: "شهادات التقدير"|tap -> push:CertificateEditorScreen
  A: "تصفير نقاط جميع الطلاب"|tap -> dialog:ReportsScreen#inline_1
  E: AppErrorState(<dyn:expr>)[cond:hasError]
## lib/features/schedule/
[ScheduleScreen] lib/features/schedule/schedule_screen.dart
  P: GroupsProvider, SettingsProvider
  W: Scaffold
    appBar: AppBar("كل المجموعات (All Calendar)")
    body: Column > (<dyn:expr>) + [cond:sessions.isEmpty] EmptyState(<dyn:expr>) + ListView<ScheduleSessionCard>
  A: <dyn:expr>|tap -> push:AttendanceScreen
  A: "بروفايل المجموعة"|tap -> push:GroupProfileScreen
  A: "إلغاء حصة"|tap -> sheet:CancelSessionSheet
  A: "إضافة مجموعة جديدة"|tap -> push:AddEditGroupScreen
  E: EmptyState(<dyn:expr>)[cond:sessions.isEmpty]
## lib/features/settings/
[FontSettingsScreen] lib/features/settings/font_settings_screen.dart
  P: SettingsProvider
  W: Scaffold
    appBar: AppBar("حجم وتنسيق الخط")
    body: ListView > (<dyn:expr>) + (<dyn:expr>) + (<dyn:expr>) + ("الخط العريض")
  A: <dyn:expr>|tap -> dialog:ConfirmationDialog
  E: -
[PrivacyPolicyScreen] lib/features/settings/privacy_policy_screen.dart
  P: -
  W: Scaffold
    appBar: AppBar("سياسة الخصوصية")
    body: SingleChildScrollView > (<dyn:expr>) + (<dyn:expr>) + ("النسخ الاحتياطي المشفر")
  A: -
  E: -
[SettingsScreen] lib/features/settings/settings_screen.dart
  P: SettingsProvider, LockProvider
  W: Scaffold
    appBar: AppBar("الإعدادات")
    body: ListView > (<dyn:expr>) + (<dyn:expr>) + ("الأمان وقفل التطبيق") + (<dyn:expr>) + ("قوالب رسائل الواتساب") + ("سلة المحذوفات")
  A: "تخصيص المظهر والأيقونات"|tap -> push:ThemeCustomizationScreen
  A: "حجم وتنسيق الخط"|tap -> push:FontSettingsScreen
  A: "قوالب رسائل الواتساب"|tap -> push:WhatsAppTemplatesScreen
  A: "سلة المحذوفات"|tap -> push:TrashScreen
  A: "سياسة الخصوصية"|tap -> push:PrivacyPolicyScreen
  A: <dyn:expr>|tap -> push:DeveloperOptionsScreen
  A: <dyn:expr>|tap -> sheet:SettingsScreen#inline_1
  A: <dyn:expr>|tap -> dialog:SettingsScreen#inline_2
  A: <dyn:expr>|tap -> dialog:SettingsScreen#inline_3
  A: <dyn:expr>|tap -> dialog:SettingsScreen#inline_4
  A: <dyn:expr>|tap -> dialog:SettingsScreen#inline_5
  E: -
[ThemeCustomizationScreen] lib/features/settings/theme_customization_screen.dart
  P: SettingsProvider
  W: Scaffold
    appBar: AppBar("تخصيص المظهر والأيقونات")
    body: ListView > (<dyn:expr>) + (<dyn:expr>) + (<dyn:expr>) + ("نمط الأيقونات")
  A: <dyn:expr>|tap -> sheet:ThemeCustomizationScreen#inline_1
  A: <dyn:expr>|tap -> dialog:ConfirmationDialog
  E: -
[TrashScreen] lib/features/settings/trash_screen.dart
  P: -
  W: Scaffold
    appBar: AppBar("{_typeLabel(itm.entityType)} · متبقي {itm.daysRemaining} يوماً")
    body: Column > [cond:items.isEmpty] EmptyState(<dyn:expr>) + ListView<TrashItemCard>
  A: <dyn:expr>|tap -> dialog:TrashScreen#inline_1
  E: EmptyState(<dyn:expr>)[cond:items.isEmpty]
[WhatsAppTemplatesScreen] lib/features/settings/whatsapp_templates_screen.dart
  P: SettingsProvider
  W: Scaffold
    appBar: AppBar("قوالب رسائل الواتساب")
    body: ListView > (<dyn:expr>) + (<dyn:expr>) + (<dyn:expr>) + (<dyn:expr>) + (<dyn:expr>)
  A: <dyn:expr>|tap -> act:SettingsProvider.saveTemplates()
  E: -
## lib/features/splash/
[SplashScreen] lib/features/splash/splash_screen.dart
  P: LockProvider, SettingsProvider
  W: Scaffold > Center > Column > AppLogo + CircularProgressIndicator
  A: <dyn:expr>|call -> replace:MainShell | replace:LockScreen | replace:OnboardingScreen
  E: -
## lib/features/students/
[AddEditStudentScreen] lib/features/students/add_edit_student_screen.dart
  P: GroupsProvider, SettingsProvider, StudentsProvider
  W: Scaffold
    appBar: AppBar("إضافة طالب جديد")
    body: Form > SingleChildScrollView > (<dyn:expr>) + ("رقم هاتف الطالب") + ("رقم هاتف ولي الأمر") + (<dyn:expr>)
  A: "استيراد من جهات الاتصال"|tap -> sys:contact picker
  A: <dyn:expr>|tap -> act:StudentsProvider.addStudent()
  E: -
[StudentDetailScreen] lib/features/students/student_detail_screen.dart
  P: StudentsProvider, SettingsProvider, GroupsProvider, NotesProvider
  W: Scaffold
    appBar: AppBar("ملف الطالب")
    body: Column > (<dyn:expr>) + TabBar("سجل الحضور", <dyn:expr>, <dyn:expr>, <dyn:expr>) + Expanded > TabBarView
  A: "تعديل بيانات الطالب"|tap -> push:AddEditStudentScreen
  A: "كشف الحساب والمالية"|tap -> push:StudentFinancialDetailsScreen
  A: "شهادات التقدير"|tap -> push:CertificateEditorScreen
  A: <dyn:expr>|tap -> push:PdfViewerScreen
  A: <dyn:expr>|tap -> push:AddNoteScreen
  E: AppErrorState(<dyn:expr>)[cond:errorMessage != null]
[StudentsScreen] lib/features/students/students_screen.dart
  P: StudentsProvider, GroupsProvider
  W: Scaffold
    appBar: AppBar("الطلاب" + "تم تحديد {ArabicNumbers.convert(_selectedStudentIds.length)} طالب")
    body: Column > SearchBar + FilterChips + [cond:provider.errorMessage != null] AppErrorState + [cond:provider.students.isEmpty] EmptyState(<dyn:expr>) + ListView<StudentCard>
    fab: FloatingActionButton("إضافة طالب جديد")
  A: "إضافة طالب جديد"|tap -> push:AddEditStudentScreen
  A: "ملف الطالب"|tap -> push:StudentDetailScreen
  A: "كشف الحساب والمالية"|tap -> push:StudentFinancialDetailsScreen
  A: <dyn:expr>|tap -> sheet:StudentsScreen#inline_1
  A: <dyn:expr>|tap -> sheet:StudentsScreen#inline_2
  E: AppErrorState(<dyn:expr>)[cond:provider.errorMessage != null] | EmptyState(<dyn:expr>)[cond:provider.students.isEmpty]
## lib/core/widgets/
[PdfViewerScreen] lib/core/widgets/pdf_viewer_screen.dart
  P: -
  W: Scaffold
    appBar: AppBar("{widget.title}")
    body: PdfPreview
  A: "مشاركة الملف"|tap -> call:Printing.sharePdf
  A: <dyn:expr>|tap -> call:Printing.layoutPdf
  E: -

@SHEETS_DIALOGS
[AbsenteesBottomSheet] lib/features/home/widgets/absentees_bottom_sheet.dart
  U: AttendanceScreen, HomeStatsRow
  P: SettingsProvider
  W: Container > Column > Header("غائبون اليوم" + "غائبون: {widget.groupName}") + [cond:_loading] CircularProgressIndicator + [cond:_absentees.isEmpty] ("لا يوجد غائبون اليوم!") + ListView<AbsentStudentRow>
  A: "إرسال واتساب"|tap -> call:ContactHelper.launchWhatsApp
  E: EmptyState("لا يوجد غائبون اليوم!")[cond:_absentees.isEmpty]
[AddWhatsAppLinkDialog] lib/features/groups/widgets/add_whatsapp_link_dialog.dart
  U: GroupProfileScreen, HomeActiveSessionsSection, HomeTodayGroupsSection
  P: -
  W: AlertDialog > Column > (<dyn:expr>) + TextField(<dyn:expr>) + AppButton("حفظ الرابط")
  A: "حفظ الرابط"|tap -> call:onUpdated
  E: -
[CancelSessionSheet] lib/features/groups/widgets/cancel_session_sheet.dart
  U: SessionPickerBottomSheet, GroupProfileScreen, GroupsScreen, ScheduleScreen
  P: SettingsProvider
  W: Container > Column > (<dyn:expr>) + ("تاريخ الحصة الملغاة") + ("سبب الإلغاء") + (<dyn:expr>) + AppButton(<dyn:expr>)
  A: <dyn:expr>|tap -> pop
  E: -
[ConfirmationDialog] lib/core/widgets/confirmation_dialog.dart
  U: AttendanceReportsScreen, AddEditExamScreen, ExamsScreen, AddEditGroupScreen, GroupProfileScreen, GroupsScreen, AddNoteScreen, NotesScreen, QuizDetailsScreen, PdfExamsListScreen, FontSettingsScreen, ThemeCustomizationScreen, AddEditStudentScreen, StudentDetailScreen, StudentsScreen, DeveloperOptionsScreen
  P: -
  W: AlertDialog > Column > Icon + Title("{title}") + Content("{message}") + Row > AppButton("{confirmLabel}") + AppButton("{cancelLabel}")
  A: "{confirmLabel}"|tap -> pop:true
  A: "{cancelLabel}"|tap -> pop:false
  E: -
[SessionPickerBottomSheet] lib/features/attendance/widgets/session_picker_bottom_sheet.dart
  U: AttendanceScreen
  P: -
  W: Container > Column > Header(<dyn:expr>) + (<dyn:expr>) + Row > AppButton(<dyn:expr>) + AppButton(<dyn:expr>) + AppButton(<dyn:expr>) + AppButton("الطلاب الغائبين") + AppButton("إلغاء حصة")
  A: <dyn:expr>|tap -> call:onMarkAllPresent
  A: <dyn:expr>|tap -> call:onMarkAllHomework
  A: <dyn:expr>|tap -> call:onExportPdf
  A: "الطلاب الغائبين"|tap -> call:onOpenAbsenteesSheet
  A: "إلغاء حصة"|tap -> sheet:CancelSessionSheet
  E: -
[SpecialtiesBottomSheet] lib/features/onboarding/widgets/specialties_bottom_sheet.dart
  U: AppSetupScreen, OnboardingScreen
  P: -
  W: Container > Column > Header(<dyn:expr>) + ListView<SpecialtyTile>
  A: "اختيار المادة"|tap -> pop:specialty
  E: -
[WhatsAppQrDialog] lib/features/groups/widgets/whatsapp_qr_dialog.dart
  U: GroupProfileScreen, AddWhatsAppLinkDialog
  P: -
  W: AlertDialog > Column > Header(<dyn:expr>) + QrImageView + Row > AppButton("مشاركة الرابط") + AppButton("إغلاق")
  A: "مشاركة الرابط"|tap -> call:Share.share
  A: "إغلاق"|tap -> pop
  E: -
[ContactHelper#inline_1] lib/core/utils/contact_helper.dart
  U: ContactHelper
  P: SettingsProvider
  W: Container > Column > (<dyn:expr>) + ListView<TemplateItem>
  A: <dyn:expr>|tap -> pop:template
  E: -
[ContactHelper#inline_2] lib/core/utils/contact_helper.dart
  U: ContactHelper
  P: -
  W: AlertDialog > Column > (<dyn:expr>) + (<dyn:expr>) + Row > AppButton("اتصال") + AppButton("إلغاء")
  A: "اتصال"|tap -> call:launchUrl
  E: -
[ContactHelper#inline_3] lib/core/utils/contact_helper.dart
  U: ContactHelper
  P: -
  W: AlertDialog > Column > (<dyn:expr>) + Text + AppButton("حسناً")
  A: "حسناً"|tap -> pop
  E: -
[ContactHelper#inline_4] lib/core/utils/contact_helper.dart
  U: ContactHelper
  P: -
  W: Container > Column > (<dyn:expr>) + TextField("نص الرسالة") + AppButton("إرسال عبر واتساب")
  A: "إرسال عبر واتساب"|tap -> call:launchUrl
  E: -
[AttendanceScreen#inline_1] lib/features/attendance/attendance_screen.dart
  U: AttendanceScreen
  P: -
  W: AlertDialog > Column > Row(Icon + "تنبيه موعد الحصة") + ("اليوم هو ({todayName}) وهو ليس من المواعيد المجدولة لهذه المجموعة.") + TextButton(<dyn:expr>)
  A: <dyn:expr>|tap -> pop
  E: -
[DailyStudentFollowupCard#inline_1] lib/features/attendance/widgets/daily_student_followup_card.dart
  U: DailyStudentFollowupCard
  P: -
  W: Container > Column > (<dyn:expr>) + (<dyn:expr>) + (<dyn:expr>)
  A: <dyn:expr>|tap -> call:ContactHelper.launchWhatsApp
  E: -
[DailyStudentFollowupCard#inline_2] lib/features/attendance/widgets/daily_student_followup_card.dart
  U: DailyStudentFollowupCard
  P: -
  W: AlertDialog > Column > (<dyn:expr>) + TextField(<dyn:expr>) + AppButton("حفظ الملاحظة")
  A: "حفظ الملاحظة"|tap -> pop:note
  E: -
[DailyStudentFollowupCard#inline_3] lib/features/attendance/widgets/daily_student_followup_card.dart
  U: DailyStudentFollowupCard
  P: -
  W: AlertDialog > Column > (<dyn:expr>) + TextField("الدرجة") + AppButton("حفظ")
  A: "حفظ"|tap -> pop:score
  E: -
[LockScreen#inline_1] lib/features/auth/lock_screen.dart
  U: LockScreen
  P: LockProvider, SettingsProvider
  W: Container > Column > Row(Icon + "استعادة وإعادة تعيين رمز PIN") + [cond:hasSecQ] ("سؤال الأمان المُسجل:") + [cond:!hasSecQ] ("تأكيد الهوية عبر رقم الهاتف المُسجل:") + TextField + ElevatedButton("تأكيد وتعيين الرمز الجديد")
  A: "تأكيد وتعيين الرمز الجديد"|tap -> act:LockProvider.updatePin()
  E: -
[CertificateEditorScreen#inline_1] lib/features/certificates/certificate_editor_screen.dart
  U: CertificateEditorScreen
  P: -
  W: Container > Column > (<dyn:expr>) + GridView<TemplateChoice>
  A: <dyn:expr>|tap -> pop:template
  E: -
[DeveloperOptionsScreen#inline_1] lib/features/developer/developer_options_screen.dart
  U: DeveloperOptionsScreen
  P: -
  W: Container > Column > (<dyn:expr>) + DropdownButton + Expanded > SingleChildScrollView > DataTable
  A: <dyn:expr>|tap -> pop
  E: -
[ExamsScreen#inline_1] lib/features/exams/exams_screen.dart
  U: ExamsScreen
  P: -
  W: Container > Column > (<dyn:expr>) + FilterChips + AppButton(<dyn:expr>)
  A: <dyn:expr>|tap -> pop
  E: -
[ExpensesScreen#inline_1] lib/features/finance/expenses_screen.dart
  U: ExpensesScreen
  P: FinanceProvider
  W: AlertDialog > Form > Column > ("إضافة مصروف جديد") + TextField("بند المصروف") + TextField(<dyn:expr>) + AppButton(<dyn:expr>)
  A: <dyn:expr>|tap -> act:FinanceProvider.addExpense()
  E: -
[ExpensesScreen#inline_2] lib/features/finance/expenses_screen.dart
  U: ExpensesScreen
  P: -
  W: Container > Column > (<dyn:expr>) + DateRangePicker
  A: <dyn:expr>|tap -> pop
  E: -
[FinanceScreen#inline_1] lib/features/finance/finance_screen.dart
  U: FinanceScreen
  P: -
  W: Container > Column > (<dyn:expr>) + (<dyn:expr>) + ("إضافة مصروف") + (<dyn:expr>)
  A: <dyn:expr>|tap -> push:PaymentHistoryScreen
  E: -
[FinanceScreen#inline_2] lib/features/finance/finance_screen.dart
  U: FinanceScreen
  P: -
  W: AlertDialog > Column > (<dyn:expr>) + DateRangePicker + AppButton("عرض التقرير")
  A: "عرض التقرير"|tap -> pop
  E: -
[StudentFinancialDetailsScreen#inline_1] lib/features/finance/student_financial_details_screen.dart
  U: StudentFinancialDetailsScreen
  P: FinanceProvider
  W: AlertDialog > Form > Column > (<dyn:expr>) + TextField("المبلغ المدفوع") + AppButton("تأكيد السداد")
  A: "تأكيد السداد"|tap -> act:FinanceProvider.addTransaction()
  E: -
[StudentFinancialDetailsScreen#inline_2] lib/features/finance/student_financial_details_screen.dart
  U: StudentFinancialDetailsScreen
  P: FinanceProvider
  W: AlertDialog > Column > (<dyn:expr>) + TextField("قيمة الخصم") + AppButton(<dyn:expr>)
  A: <dyn:expr>|tap -> act:FinanceProvider.addTransaction()
  E: -
[SubscriptionsScreen#inline_1] lib/features/finance/subscriptions_screen.dart
  U: SubscriptionsScreen
  P: FinanceProvider
  W: AlertDialog > Column > (<dyn:expr>) + TextField("المبلغ") + AppButton(<dyn:expr>)
  A: <dyn:expr>|tap -> act:FinanceProvider.addTransaction()
  E: -
[AddEditGroupScreen#inline_1] lib/features/groups/add_edit_group_screen.dart
  U: AddEditGroupScreen
  P: -
  W: AlertDialog > Column > (<dyn:expr>) + (<dyn:expr>) + Row > AppButton("تجاهل وخروج") + AppButton("متابعة التعديل")
  A: "تجاهل وخروج"|tap -> pop:true
  E: -
[AddEditGroupScreen#inline_2] lib/features/groups/add_edit_group_screen.dart
  U: AddEditGroupScreen
  P: -
  W: Container > Column > (<dyn:expr>) + DropdownButton("اليوم") + TimePickerRow + AppButton(<dyn:expr>)
  A: <dyn:expr>|tap -> pop:dayTime
  E: -
[AddEditGroupScreen#inline_3] lib/features/groups/add_edit_group_screen.dart
  U: AddEditGroupScreen
  P: -
  W: Container > Column > (<dyn:expr>) + ListView<GradeChoice>
  A: <dyn:expr>|tap -> pop:grade
  E: -
[GroupsScreen#inline_1] lib/features/groups/groups_screen.dart
  U: GroupsScreen
  P: -
  W: Container > Column > (<dyn:expr>) + RadioListTile + AppButton("تطبيق")
  A: "تطبيق"|tap -> pop
  E: -
[GroupProfileScreen#inline_1] lib/features/groups/group_profile_screen.dart
  U: GroupProfileScreen
  P: -
  W: Container > Column > (<dyn:expr>) + (<dyn:expr>) + ("نقل الطلاب لمجموعة أخرى") + (<dyn:expr>)
  A: <dyn:expr>|tap -> act:GroupsProvider.archiveGroup()
  E: -
[GroupProfileScreen#inline_2] lib/features/groups/group_profile_screen.dart
  U: GroupProfileScreen
  P: GroupsProvider
  W: AlertDialog > Column > (<dyn:expr>) + TextField(<dyn:expr>) + AppButton(<dyn:expr>)
  A: <dyn:expr>|tap -> act:GroupsProvider.updateGroup()
  E: -
[GroupProfileScreen#inline_3] lib/features/groups/group_profile_screen.dart
  U: GroupProfileScreen
  P: GroupsProvider, StudentsProvider
  W: Container > Column > (<dyn:expr>) + DropdownButton("المجموعة الجديدة") + AppButton("تأكيد النقل")
  A: "تأكيد النقل"|tap -> act:StudentsProvider.updateStudent()
  E: -
[GroupProfileScreen#inline_4] lib/features/groups/group_profile_screen.dart
  U: GroupProfileScreen
  P: -
  W: Container > Column > (<dyn:expr>) + DateRangePicker + AppButton("تطبيق")
  A: "تطبيق"|tap -> pop
  E: -
[HomeStatsRow#inline_1] lib/features/home/widgets/home_stats_row.dart
  U: HomeStatsRow
  P: HomeProvider
  W: Container > Column > Header(<dyn:expr>) + TextField(<dyn:expr>) + Row > AppButton("حفظ الملاحظة") + AppButton(<dyn:expr>)
  A: "حفظ الملاحظة"|tap -> act:HomeProvider.saveTodayNote()
  A: <dyn:expr>|tap -> act:HomeProvider.clearTodayNote()
  E: -
[NotesScreen#inline_1] lib/features/notes/notes_screen.dart
  U: NotesScreen
  P: -
  W: Container > Column > ("تصفية الملاحظات") + FilterChips + AppButton("تطبيق")
  A: "تطبيق"|tap -> pop
  E: -
[OnboardingScreen#inline_1] lib/features/onboarding/onboarding_screen.dart
  U: OnboardingScreen
  P: -
  W: AlertDialog > Column > (<dyn:expr>) + Text + AppButton(<dyn:expr>)
  A: <dyn:expr>|tap -> pop:true
  E: -
[CreateOnlineQuizScreen#inline_1] lib/features/online_quiz/screens/create_online_quiz_screen.dart
  U: CreateOnlineQuizScreen
  P: -
  W: AlertDialog > Column > Icon(Check) + (<dyn:expr>) + SelectableText("{quizUrl}") + Row > AppButton("مشاركة الرابط") + AppButton(<dyn:expr>)
  A: "مشاركة الرابط"|tap -> call:Share.share
  A: <dyn:expr>|tap -> push:QuizDetailsScreen
  E: -
[QuizDetailsScreen#inline_1] lib/features/online_quiz/screens/quiz_details_screen.dart
  U: QuizDetailsScreen
  P: -
  W: Container > Column > (<dyn:expr>) + ListView<AnswerDetailTile>
  A: "إغلاق"|tap -> pop
  E: -
[PdfExamWizardScreen#inline_1] lib/features/pdf_exam/pdf_exam_wizard_screen.dart
  U: PdfExamWizardScreen
  P: -
  W: Container > Column > (<dyn:expr>) + DropdownButton("مستوى الصعوبة") + DropdownButton("عدد الأسئلة") + AppButton(<dyn:expr>)
  A: <dyn:expr>|tap -> pop:options
  E: -
[ActivityLogsScreen#inline_1] lib/features/reports/activity_logs_screen.dart
  U: ActivityLogsScreen
  P: ActivityLogProvider
  W: AlertDialog > Column > ("مسح سجل النشاطات") + (<dyn:expr>) + Row > AppButton(<dyn:expr>) + AppButton("إلغاء")
  A: <dyn:expr>|tap -> act:ActivityLogProvider.clearLogs()
  E: -
[ReportsScreen#inline_1] lib/features/reports/reports_screen.dart
  U: ReportsScreen
  P: ReportsProvider
  W: AlertDialog > Column > ("تصفير نقاط جميع الطلاب") + (<dyn:expr>) + Row > AppButton(<dyn:expr>) + AppButton("إلغاء")
  A: <dyn:expr>|tap -> act:ReportsProvider.resetAllPoints()
  E: -
[AttendanceReportsScreen#inline_1] lib/features/reports/screens/attendance_reports_screen.dart
  U: AttendanceReportsScreen
  P: -
  W: Container > Column > (<dyn:expr>) + MonthYearPicker + AppButton("عرض التقرير")
  A: "عرض التقرير"|tap -> pop:monthYear
  E: -
[ScheduleScreen#inline_1] lib/features/schedule/schedule_screen.dart
  U: ScheduleScreen
  P: -
  W: Container > Column > (<dyn:expr>) + (<dyn:expr>) + ("بروفايل المجموعة") + ("إلغاء هذه الحصة")
  A: <dyn:expr>|tap -> push:AttendanceScreen
  A: "بروفايل المجموعة"|tap -> push:GroupProfileScreen
  A: "إلغاء هذه الحصة"|tap -> sheet:CancelSessionSheet
  E: -
[SettingsScreen#inline_1] lib/features/settings/settings_screen.dart
  U: SettingsScreen
  P: SettingsProvider
  W: Container > Column > (<dyn:expr>) + ListView<SpecialtyTile>
  A: <dyn:expr>|tap -> act:SettingsProvider.updateTeacherSubject()
  E: -
[SettingsScreen#inline_2] lib/features/settings/settings_screen.dart
  U: SettingsScreen
  P: -
  W: AlertDialog > Column > (<dyn:expr>) + (<dyn:expr>) + Row > AppButton(<dyn:expr>) + AppButton("إلغاء")
  A: <dyn:expr>|tap -> pop:confirmed
  E: -
[SettingsScreen#inline_3] lib/features/settings/settings_screen.dart
  U: SettingsScreen
  P: -
  W: AlertDialog > Column > (<dyn:expr>) + (<dyn:expr>) + Row > AppButton(<dyn:expr>) + AppButton("إلغاء")
  A: <dyn:expr>|tap -> pop:confirmed
  E: -
[SettingsScreen#inline_4] lib/features/settings/settings_screen.dart
  U: SettingsScreen
  P: SettingsProvider
  W: AlertDialog > Column > (<dyn:expr>) + TextField(<dyn:expr>) + AppButton(<dyn:expr>)
  A: <dyn:expr>|tap -> act:SettingsProvider.updateTeacherName()
  E: -
[SettingsScreen#inline_5] lib/features/settings/settings_screen.dart
  U: SettingsScreen
  P: -
  W: AlertDialog > Column > (<dyn:expr>) + (<dyn:expr>) + AppButton("إغلاق")
  A: "إغلاق"|tap -> pop
  E: -
[ThemeCustomizationScreen#inline_1] lib/features/settings/theme_customization_screen.dart
  U: ThemeCustomizationScreen
  P: SettingsProvider
  W: Container > Column > (<dyn:expr>) + ColorPickerWidget + AppButton(<dyn:expr>)
  A: <dyn:expr>|tap -> act:SettingsProvider.setCustomColors()
  E: -
[TrashScreen#inline_1] lib/features/settings/trash_screen.dart
  U: TrashScreen
  P: -
  W: AlertDialog > Column > (<dyn:expr>) + (<dyn:expr>) + Row > AppButton("حذف نهائي") + AppButton("إلغاء")
  A: "حذف نهائي"|tap -> pop:true
  E: -
[StudentsScreen#inline_1] lib/features/students/students_screen.dart
  U: StudentsScreen
  P: -
  W: Container > Column > (<dyn:expr>) + FilterChips + AppButton("تطبيق")
  A: "تطبيق"|tap -> pop
  E: -
[StudentsScreen#inline_2] lib/features/students/students_screen.dart
  U: StudentsScreen
  P: StudentsProvider
  W: Container > Column > (<dyn:expr>) + (<dyn:expr>) + ("كشف الحساب والمالية") + ("مراسلة واتساب") + ("حذف الطالب")
  A: <dyn:expr>|tap -> push:StudentDetailScreen
  A: "كشف الحساب والمالية"|tap -> push:StudentFinancialDetailsScreen
  A: "حذف الطالب"|tap -> act:StudentsProvider.deleteStudent()
  E: -
sys|showDatePicker|AddEditExamScreen|selects exam date
sys|showDatePicker|ExamsScreen|selects exam date filter
sys|showDatePicker|ExpensesScreen|selects expense date
sys|showDatePicker|StudentFinancialDetailsScreen|selects payment/invoice date
sys|showDatePicker|SubscriptionsScreen|selects subscription start/end date
sys|showDatePicker|CancelSessionScreen|selects cancellation date
sys|showDatePicker|CancelSessionSheet|selects session date to cancel
sys|showDatePicker|AttendanceReportsScreen|selects report start/end date
sys|showTimePicker|AddEditGroupScreen|selects group session start/end time
sys|showTimePicker|CancelSessionScreen|selects compensation session time
sys|showTimePicker|CancelSessionSheet|selects compensation session time
sys|contact picker|AddEditStudentScreen|picks name and phone from device contacts via MethodChannel

@WIDGET_INDEX
CertificateVisualRenderer|lib/features/certificates/widgets/certificate_visual_renderer.dart|used_in:CertificateEditorScreen
DailyStudentFollowupCard|lib/features/attendance/widgets/daily_student_followup_card.dart|used_in:AttendanceScreen
HomeActiveSessionsSection|lib/features/home/widgets/home_active_sessions_section.dart|used_in:HomeScreen
HomeHeaderSection|lib/features/home/widgets/home_header_section.dart|used_in:HomeScreen
HomeLiveClockWidget|lib/features/home/widgets/home_live_clock.dart|used_in:HomeHeaderSection
HomeQuickNoteWidget|lib/features/home/widgets/home_stats_row.dart|used_in:HomeStatsRow
HomeStatsRow|lib/features/home/widgets/home_stats_row.dart|used_in:HomeHeaderSection
HomeTodayGroupsSection|lib/features/home/widgets/home_today_groups_section.dart|used_in:HomeScreen
MainShell|lib/features/shell/main_shell.dart|used_in:TeacherAssistantApp,SplashScreen,LockScreen,OnboardingScreen,AppSetupScreen
OnboardingPatternBackground|lib/features/onboarding/widgets/onboarding_pattern_background.dart|used_in:OnboardingScreen
PxErrorCard|lib/features/pdf_exam/pdf_exam_ui.dart|used_in:PdfExamWizardScreen,PdfExamsListScreen
TeacherAssistantApp|lib/app.dart|used_in:main()
