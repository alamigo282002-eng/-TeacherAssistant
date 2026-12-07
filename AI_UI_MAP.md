@META
generated=2026-12-07T11:10:00Z|commit=working-tree|dart_files_in_lib=157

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
AppScaleButton|lib/core/widgets/app_scale_button.dart|child!:Widget,onTap:VoidCallback?,onLongPress:VoidCallback?,scaleDown:double=0.97,duration:Duration=const Duration(milliseconds: 100),enableHaptics:bool=true
AppSnackBar|lib/core/widgets/app_toast.dart|static show(BuildContext,{message!:String,action:SnackBarAction?,duration:Duration,bottomMargin:double=16.0})
AppToast|lib/core/widgets/app_toast.dart|static showSuccess/showError/showWarning/showInfo(BuildContext,String,{duration:Duration?,belowAppBar:bool=false,enableHaptics:bool=true})
AppShimmer|lib/core/widgets/app_shimmer.dart|child!:Widget,baseColor:Color?,highlightColor:Color?,duration:Duration=const Duration(milliseconds: 1500)
AppSkeletonCard|lib/core/widgets/app_shimmer.dart|height:double=100.0,width:double=double.infinity,borderRadius:double=16.0
AppSkeletonList|lib/core/widgets/app_shimmer.dart|itemCount:int=5,itemHeight:double=80.0,spacing:double=12.0
BrandPatternBackground|lib/core/widgets/brand_pattern_background.dart|child!:Widget,patternColor:Color?,spacing:double=48.0
ConfettiCelebrationOverlay|lib/core/widgets/confetti_celebration.dart|onFinished:VoidCallback?,duration:Duration=const Duration(milliseconds: 2500)
DotGridSurface|lib/core/widgets/dot_grid_pattern.dart|child!:Widget,color:Color?,border:BoxBorder?,borderRadius:BorderRadiusGeometry?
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
ActivityLogProvider|lib/features/reports/activity_log_provider.dart|state:logs:List<ActivityLogModel>,isLoading:bool|methods:loadLogs()->Future<void>,logAction(String,String,{String? entityId,String? details})->Future<void>,clearLogs()->Future<void>|reg:MultiProvider, lib/app.dart
GroupsProvider|lib/features/groups/groups_provider.dart|state:groups:List<GroupModel>,activeGroups:List<GroupModel>,archivedGroups:List<GroupModel>,groupStudentCounts:Map<String,int>,loading:bool,errorMessage:String?|methods:loadGroups()->Future<void>,addGroup(GroupModel)->Future<void>,updateGroup(GroupModel)->Future<void>,deleteGroup(String)->Future<void>,archiveGroup(String)->Future<void>,restoreGroup(String)->Future<void>|reg:MultiProvider, lib/app.dart
StudentsProvider|lib/features/students/students_provider.dart|state:students:List<StudentModel>,allStudents:List<StudentModel>,archivedCount:int,loading:bool,errorMessage:String?|methods:loadStudents()->Future<void>,addStudent(StudentModel)->Future<void>,updateStudent(StudentModel)->Future<void>,deleteStudent(String)->Future<void>,archiveStudent(String)->Future<void>,unarchiveStudent(String)->Future<void>,archiveBulkStudents(List<String>)->Future<void>,deleteBulkStudents(List<String>)->Future<void>|reg:MultiProvider, lib/app.dart
AttendanceProvider|lib/features/attendance/attendance_provider.dart|state:attendanceRecords:List<AttendanceModel>,loading:bool,errorMessage:String?|methods:loadAttendance(String,DateTime)->Future<void>,markAttendance(String,String,DateTime,AttendanceStatus,{String? note})->Future<void>,bulkMarkAttendance(String,DateTime,AttendanceStatus)->Future<void>|reg:MultiProvider, lib/app.dart
HomeProvider|lib/features/home/home_provider.dart|state:stats:HomeStats?,todaysGroups:List<GroupModel>,groupStudentCounts:Map<String,int>,preparedGroupIds:Set<String>,nextSession:NextSessionInfo?,activeSessions:List<ActiveSessionInfo>,todayNote:String,loading:bool,errorMessage:String?,remainingPrepCount:int|methods:loadData()->Future<void>,saveTodayNote(String)->Future<void>,clearTodayNote()->Future<void>|reg:MultiProvider, lib/app.dart
ExamsProvider|lib/features/exams/exams_provider.dart|state:exams:List<ExamModel>,loading:bool,errorMessage:String?|methods:loadExams()->Future<void>,addExam(ExamModel)->Future<void>,updateExam(ExamModel)->Future<void>,deleteExam(String)->Future<void>,saveMarks(String,Map<String,double>)->Future<void>|reg:MultiProvider, lib/app.dart
FinanceProvider|lib/features/finance/finance_provider.dart|state:transactions:List<PaymentTransactionModel>,expenses:List<ExpenseModel>,activeCollected:double,archivedOrPausedCollected:double,totalExpected:double,totalCollected:double,totalRemaining:double,loading:bool,errorMessage:String?|methods:loadPayments()->Future<void>,loadForMonth(int,int)->Future<void>,setPaymentExact(...)->Future<PaymentSaveResult>,settleStudentArrearsFIFO(...)->Future<List<PaymentRecordResult>>,addExpense(ExpenseModel)->Future<void>,deleteExpense(String)->Future<void>|reg:MultiProvider, lib/app.dart
NotesProvider|lib/features/notes/notes_provider.dart|state:notes:List<NoteModel>,generalNotes:List<NoteModel>,pinnedNotes:List<NoteModel>,loading:bool,errorMessage:String?|methods:loadNotes()->Future<void>,addNote(NoteModel)->Future<void>,updateNote(NoteModel)->Future<void>,deleteNote(String)->Future<void>,togglePin(String)->Future<void>|reg:MultiProvider, lib/app.dart
ReportsProvider|lib/features/reports/reports_provider.dart|state:loading:bool,errorMessage:String?|methods:getGroupMonthlyAttendanceReport(String,int,int)->Future<Map<String,dynamic>>,getStudentAttendanceReport(String,DateTime,DateTime)->Future<Map<String,dynamic>>,getExamPerformanceReport(String)->Future<Map<String,dynamic>>,resetAllPoints()->Future<bool>|reg:MultiProvider, lib/app.dart
PdfExamsProvider|lib/features/pdf_exam/pdf_exams_provider.dart|state:exams:List<PdfExamModel>,loading:bool,errorMessage:String?|methods:load()->Future<void>,add(PdfExamModel)->Future<void>,update(PdfExamModel)->Future<void>,delete(String)->Future<void>|reg:MultiProvider, lib/app.dart
CloudBackupProvider|lib/features/settings/cloud_backup_provider.dart|state:account:GoogleAccountSession?,cloudFiles:List<CloudBackupFile>,lastCloudBackupAt:DateTime?,initialized:bool,cloudPromptDismissed:bool,isSignedIn:bool,loadingAccount:bool,loadingFiles:bool,busyUpload:bool,busyRestore:bool,activeRestoreFileId:String?,deletingFileId:String?,isBusy:bool,errorMessage:String?|methods:initialize()->Future<void>,signIn()->Future<bool>,refreshBackups({bool promptIfNecessary,bool silent})->Future<void>,uploadBackup({required String password,int kdfIterations})->Future<CloudBackupUploadResult?>,downloadBackupBytes(String)->Future<Uint8List?>,deleteBackup(String)->Future<bool>,signOut()->Future<void>,disconnectAccount()->Future<void>,dismissCloudPrompt()->Future<void>,clearError()->void|reg:MultiProvider, lib/app.dart

@ROUTES
nav|imperative Navigator.push (no route table)

@SCREENS
## lib/features/attendance/
[AttendanceScreen] lib/features/attendance/attendance_screen.dart
  P: AttendanceProvider, GroupsProvider
  W: Scaffold
    appBar: AppBar("الحضور والغياب" + "{_selectedGroupName}" + [cond:currentGroup.isPerSession] TextButton.icon("تحصيل الحصة"))
    body: Column > _buildTopHeaderArea(_buildDateSelectorBar(ArabicNumbers.convert(date) + [cond:isToday] 6px dot + "اليوم" + chevron) + [cond:!provider.loading && provider.entries.isNotEmpty] (_buildSearchField + _buildFilterTabsRow("الكل (n)" / "حاضر (n)" / "غائب (n)")) + [cond:_isScrolled] hairlineBottomDivider) + Expanded > [cond:provider.loading] AppSkeletonList + [cond:provider.errorMessage != null] AppErrorState + [cond:provider.entries.isEmpty] ("لا يوجد طلاب مسجلين في هذه المجموعة") + _buildViewContent(SectionHeader("قائمة المتابعة (n)" + _buildMarkAllPresentButton("تحضير الكل")) + ListView<DailyStudentFollowupCard>)
    fab: [cond:showSaveFab] FloatingActionButton.extended("حفظ الحضور  |  {present} حاضر / {absent} غائب")
  A: DateSelectorBar|tap -> sheet:SessionPickerBottomSheet
  A: "تحصيل الحصة"|tap -> push:SessionPaymentScreen(group, date) [cond:currentGroup.isPerSession]
  A: "تحضير الكل"|tap -> act:AttendanceProvider.markAllPresent()
  A: SessionPickerBottomSheet("تحصيل الحصة")|tap -> push:SessionPaymentScreen [cond:group.isPerSession]
  A: SessionPickerBottomSheet("واتساب الغائبين")|tap -> sheet:AbsenteesBottomSheet
  A: SessionPickerBottomSheet("تصدير تقرير الحصة (PDF)")|tap -> push:PdfViewerScreen
  A: "حفظ الحضور"|tap -> act:AttendanceProvider.save() -> [cond:currentGroup.isPerSession] AppSnackBar("تحصيل الحصة") -> push:SessionPaymentScreen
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
    appBar: AppBar("خيارات المطور والتجريب")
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
    body: RefreshIndicator > CustomScrollView > MonthNavigatorBar + TotalExpensesBanner(soft error tint + grouped currency + pluralized count) + SearchField + CategoryFilterChips("الكل" [text-only], categories, "إضافة تصنيف") + [cond:filteredExpenses.isEmpty] EmptyState("لا توجد مصروفات مسجلة") / SliverList<ExpenseCard(grouped amount + category badge + Eastern Arabic date + "تعديل"/"حذف" menu)>
    fab: FloatingActionButton.extended("تسجيل مصروف")
  A: "تسجيل مصروف"|tap -> sheet:ExpensesScreen#inline_1
  A: "إضافة تصنيف"|tap -> dialog:ExpensesScreen#inline_2
  E: EmptyState("لا توجد مصروفات مسجلة")[cond:filteredExpenses.isEmpty]
[FinanceScreen] lib/features/finance/finance_screen.dart
  P: FinanceProvider
  W: Scaffold
    appBar: AppBar("المالية الرئيسية" + HistoryIconButton + PdfExportIconButton)
    body: RefreshIndicator > CustomScrollView > _buildMonthNavigator + _buildNetProfitHeroCard(cardColor/cardBorder + "صافي أرباح الشهر" + emoji-free "فائض مالي"/"عجز مالي" + grouped net amount + 4 interactive metrics: "المتوقع"/"المقبوضات"/"المصروفات"/"المتبقي") + HubCards("التحصيل والاشتراكات" + "إدارة المصروفات" "{amount} مصروفات")
    fab: FloatingActionButton.extended("سداد سريع") -> sheet:_QuickPaySearchSheet(emoji-free, Icons.payments_outlined, grouped currency, per_session "سداد الشهر ({amount})" / "متبقي الشهر")
  A: "سجل المعاملات واليومية"|tap -> push:PaymentHistoryScreen
  A: "التحصيل والاشتراكات"|tap -> push:SubscriptionsScreen
  A: "إدارة المصروفات"|tap -> push:ExpensesScreen
  A: MetricItem|tap -> dialog:_showMetricDetailDialog
  A: "تصدير التقرير المالي الشامل"|tap -> push:PdfViewerScreen
  E: -
[PaymentHistoryScreen] lib/features/finance/payment_history_screen.dart
  P: -
  W: Scaffold
    appBar: AppBar("سجل المدفوعات والمعاملات" + RefreshIconButton)
    body: Column > SearchBar + FilterChips(DateFilters + "المجموعة: الكل" [text-only] + MethodChips("كل الطرق", "نقداً", "فودافون كاش", "إنستاباي", "تحويل بنكي")) + SummaryBanner(primary soft tint + grouped total/avg + pluralized operations count) + Expanded > [cond:_transactions.isEmpty] EmptyState / ListView<TransactionCard(Arabic 12h date/time + converted note + left amount + side-by-side Icons.chevron_left_rounded)>
  A: "تاريخ مخصص"|tap -> sys:showDateRangePicker(locale:ar)
  A: TransactionCard|tap -> push:StudentFinancialDetailsScreen
  E: EmptyState("لا توجد معاملات مالية مسجلة بعد" / "لم يتم العثور على معاملات مطابقة للفلتر")[cond:_transactions.isEmpty]
[SessionPaymentScreen] lib/features/finance/session_payment_screen.dart
  P: FinanceProvider
  W: Scaffold
    appBar: AppBar("تحصيل الحصة (دفع بالحصة)" / subtitle: "{group} · {arabicDate}" [appBarFg], BackButton)
    body: Column > (InfoStrip(Icons.payments_outlined + sessionRate + discounted expectedToday) + QuickStats(soft emerald/red tags) + Expanded > ListView<StudentSessionCard(calm attendance badges + [cond:exempt] "معفى" / [cond:paid && absent] "مسدد (غائب)" + undo / [cond:paid] "تم السداد" | "دفع جزئي · {amount}" + edit + undo / "دفع مخصص / جزئي" edit + "سداد الحصة" solid primary CTA; long-press -> custom/partial dialog)>)
  A: "الحضور والغياب"|tap -> push:AttendanceScreen
  A: "دفع مخصص / جزئي" / "تعديل مبلغ الحصة" / Card LongPress|tap -> dialog:SessionPaymentScreen#inline_1
  E: -
[StudentFinancialDetailsScreen] lib/features/finance/student_financial_details_screen.dart
  P: FinanceProvider
  W: Scaffold
    appBar: AppBar("كشف الحساب والمالية" + ShareIconButton + RefreshIconButton)
    body: Column > BalanceSummaryCard(cardColor/cardBorder + soft status pill "معفى"/"لا توجد مستحقات"/"رصيد مقدم {amount}"/"مسدد بالكامل"/"متبقي {amount}" + calm grouped stat tiles) + QuickActionBar("تسجيل دفعة", "سداد المتبقي") + SegmentedTabBar("السجل الشهري", "سجل المعاملات", zero underline) + Expanded > TabBarView(MonthlyCard("معفى"/"لا توجد حصص"/"لا توجد مستحقات"/"مدفوع بدون حصص"/"رصيد مقدم"/"مدفوع بالكامل"/"دفع جزئي"/"غير مدفوع" + "المدفوع: X / Y") + edit_note("تعديل إجمالي سداد الشهر") / TransactionCard(Arabic 12h timestamp + calm neutral/error avatar + grouped currency))
  A: "تسجيل دفعة"|tap -> dialog:StudentFinancialDetailsScreen#inline_1 ("تسجيل دفعة للطالب" / "تسجيل دفعة جديدة" + monthly paid/remaining summary + additive payment)
  A: "تعديل إجمالي سداد الشهر"|tap -> dialog:StudentFinancialDetailsScreen#inline_1_edit ("تعديل إجمالي سداد الشهر" / "إجمالي المدفوع لهذا الشهر")
  A: "سداد المتبقي"|tap -> dialog:StudentFinancialDetailsScreen#inline_2 (FIFO chronological arrears settlement)
  E: EmptyState("لا توجد سجلات شهرية مسجلة بعد" / "لا توجد حركات دفع مسجلة حتى الآن")
[SubscriptionsScreen] lib/features/finance/subscriptions_screen.dart
  P: FinanceProvider
  W: Scaffold
    appBar: AppBar("التحصيل واشتراكات الطلاب" / "ماليات: {groupName}")
    body: CustomScrollView > MonthNavigatorBar + SearchField + GroupFilterChips + StatusFilterTabs("الكل" [text-only], "غير مسدد", "مسدد", "خصومات وإعفاءات") + SliverList<GroupPaymentCard(Arabic pluralization + grouped collected/remaining + [cond:expanded && isPerSession] PerSessionInfoCard(calm tonal card + "نظام الدفع: بالحصة (يومي)" + "تحصيل حصة اليوم" solid primary CTA + "تاريخ آخر" -> localized showDatePicker) + ListView<StudentPaymentTile(name + inline session count + full-width 2-line due/paid summary + [cond:per_session && remaining>0] "متبقي الشهر" + [cond:priorArrears>0] WarmAmberPill("متأخرات سابقة: {amount}") -> push:StudentFinancialDetailsScreen + "إعفاء"/"لا توجد حصص"/"رصيد مقدم"/"مسدد"/"سداد {amount}" | "سداد الشهر ({amount})")>)>
  A: <dyn:expr>|tap -> dialog:SubscriptionsScreen#inline_1
  A: "متأخرات سابقة: {amount}"|tap -> push:StudentFinancialDetailsScreen
  A: "تاريخ آخر"|tap -> sys:showDatePicker(locale:ar)
  A: "تحصيل حصة اليوم"|tap -> push:SessionPaymentScreen
  A: "تصدير تقرير PDF"|tap -> push:PdfViewerScreen
  E: EmptyState(Icons.payments_outlined + "لا توجد بيانات اشتراكات لهذا الشهر")[cond:subscriptions.isEmpty]
## lib/features/groups/
[AddEditGroupScreen] lib/features/groups/add_edit_group_screen.dart
  P: SettingsProvider, GroupsProvider
  W: Scaffold
    appBar: AppBar(isEditing ? "تعديل المجموعة" : "إضافة مجموعة جديدة")
    body: Form > [cond:groupFormStyle == 'compact'] _buildCompactForm / _buildClassicForm (GroupName + SubjectSelection(FilterChip) + TypeSelector(domain/videocam/homework + borderless "تغيير") + PaymentModeSelector(calendar/timelapse, monthly/per_session price with Icons.payments_outlined) + ScheduleSection("مواعيد شائعة:" presets + 2-row session layout: Day dropdown 100% width, Time 50% + Duration 50%, single subtle border with borderless soft-tinted conflict warning) + WhatsAppLink + Notes)
    bottomNavigationBar: _buildStickyBottomActionBar(hairlineTopDivider + Row > AppButton("إلغاء", flex:1, outlined) + AppButton("حفظ التعديلات"/"إضافة المجموعة", flex:2))
  A: TimePickerButton|tap -> sys:showTimePicker
  A: "إضافة موعد آخر"|tap -> act:_addDay()
  A: "مادة جديدة"|tap -> dialog:_addNewSubjectDialog
  A: "حفظ التعديلات" / "إضافة المجموعة"|tap -> act:GroupsProvider.addGroup() / updateGroup()
  A: "إلغاء"|tap -> pop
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
    appBar: AppBar(_group.name [centerTitle:false, maxLines:1, ellipsis] + PDF IconButton("تقرير المجموعة") + Edit IconButton("تعديل المجموعة") + PopupMenuButton("إلغاء حصة ومراسلة الطلاب", "إيقاف مؤقت"/"تنشيط المجموعة", "حذف المجموعة"))
    body: RefreshIndicator > SingleChildScrollView > Column > HeroOverviewCard + SmartGroupHealthCard + PrimaryAttendanceCTA("تسجيل الحضور والغياب", colorScheme.primary, onPrimary_ink, zero_heavy_shadow, rtl_left_arrow) + TonalQuickActionsRow("الماليات", "الاختبارات", "واتساب") + StudentsSection(CalmStudentCard[exempt:"معفى"+"بدون رسوم شهرية" | per_session zero-sessions:"لا توجد حصص مسجلة"+tappable "لا توجد حصص" | advance:"مدفوع X · بدون حصص مستحقة"+tappable "رصيد مقدم" | paid:"مدفوع X ج.م"+tappable "تم الدفع ✓" | unpaid:"المطلوب: X ج.م"+primary "سداد X ج.م", overflow_safe_1.25x])
  A: "تسجيل الحضور والغياب"|tap -> push:AttendanceScreen
  A: "تقرير المجموعة"|tap -> sheet:ExportOptionsSheet
  A: "تعديل المجموعة"|tap -> push:AddEditGroupScreen
  A: "إلغاء حصة ومراسلة الطلاب"|tap -> sheet:CancelSessionSheet
  A: "الماليات"|tap -> push:SubscriptionsScreen
  A: "الاختبارات"|tap -> push:ExamsScreen
  A: "واتساب"|tap -> dialog:WhatsAppQrDialog / AddWhatsAppLinkDialog
  A: "إضافة طالب"|tap -> push:AddEditStudentScreen
  A: "تم الدفع ✓" / "سداد X ج.م"|tap -> sheet:PaymentOptionsSheet
  A: "ملف الطالب"|tap -> push:StudentDetailScreen
  E: EmptyState("لا يوجد طلاب مسجلين في هذه المجموعة")[cond:students.isEmpty]
[GroupsScreen] lib/features/groups/groups_screen.dart
  P: GroupsProvider
  W: PopScope(exit _isSelectionMode on Back) > Scaffold
    appBar: AppBar("إدارة المجموعات" + [cond:totalGroupsCount > 0] Subtitle(Arabic plural: "{n} مجموعة/مجموعات/مجموعتان · {n} طالب/طلاب/طالبان/بدون طلاب") + [cond:!_isSelectionMode && totalGroupsCount > 0] UnboxedSortButton + UnboxedMultiSelectButton + [cond:_isSelectionMode] "اختر المجموعات" / "تم تحديد {count} مجموعة" + SelectAllButton + [cond:_isSelectionMode] PauseButton(disabled:0) + DeleteButton(disabled:0) + CloseButton)
    body: Column > [cond:!_isSelectionMode && totalGroupsCount > 0] StickySearchHeader(SearchBar + FilterButton, scaffoldBg + [cond:isScrolled] hairlineBottomDivider) + [cond:provider.errorMessage != null] AppErrorState + [cond:totalGroupsCount == 0] EmptyState("لسه معندكش مجموعات") + [cond:totalGroupsCount > 0 && combinedGroups.isEmpty] EmptyState("مفيش نتائج مطابقة") + ListView<ActiveGroupCards(compact 3-line hierarchy: name + borderless 6px dot status indicator ("النهاردة {time}" / "متوقفة"), metadata row, schedule & students row, hairline divider, context-aware "تحضير" button + lightweight borderless WhatsApp/Finance tonal icons) + [cond:pausedGroups.isNotEmpty] CollapsibleSection("المجموعات المتوقفة ({count})", collapsed:default)>
    fab: FloatingActionButton("مجموعة جديدة")[cond:!_isSelectionMode && totalGroupsCount > 0]
  A: "إنشاء أول مجموعة"|tap -> push:AddEditGroupScreen
  A: "مجموعة جديدة"|tap -> push:AddEditGroupScreen
  A: "بروفايل المجموعة"|tap -> push:GroupProfileScreen
  A: "تصفية نوع المجموعات"|tap -> sheet:FilterBottomSheet
  A: "تحضير"|tap -> push:AttendanceScreen
  A: "جروب واتساب"|tap -> call:GroupWhatsAppHelper.openOrAddWhatsAppGroup
  A: "ماليات المجموعة"|tap -> push:SubscriptionsScreen
  A: "إعادة تفعيل"|tap -> act:GroupsProvider.restoreGroup()
  A: "إلغاء حصة"|tap -> sheet:CancelSessionSheet
  A: "تحديد الكل"|tap -> act:_toggleSelectAll()
  A: "حسب التاريخ" / "حسب الاسم" / "حسب عدد الطلاب"|tap -> act:setState(_sortBy)
  E: AppErrorState(<dyn:expr>)[cond:provider.errorMessage != null] | EmptyState("لسه معندكش مجموعات")[cond:totalGroupsCount == 0] | EmptyState("مفيش نتائج مطابقة")[cond:combinedGroups.isEmpty]
## lib/features/home/
[HomeScreen] lib/features/home/home_screen.dart
  P: HomeProvider, SettingsProvider, CloudBackupProvider
  W: Scaffold > RefreshIndicator(loadData) > SingleChildScrollView > HomeHeaderSection(HomeLiveClockWidget + HomeStatsRow[clear zero ٠]) + QuickNoteStrip("اكتب ملاحظة للنهاردة..." + LTR-directed RTL chevron) + [cond:provider.todaysGroups.isEmpty] EmptyState("يومك فاضي النهاردة") + HomeActiveSessionsSection(pre-attendance "تسجيل الحضور" / post-attendance "تم التحضير ✓" or "تم التحضير · X غائبين", "مراسلة الغائبين (X)", "تعديل الحضور") + HomeTodayGroupsSection(chronological sort, concise fit-checked metadata, "فاضل X للحضور" / "كل الحصص اتحضرت ✓" badge, LTR-directed RTL chevron) + [cond:cloud != null && cloud.initialized && !cloud.isSignedIn && !cloud.cloudPromptDismissed && hasData] CloudReminderCard("احمِ بياناتك بنسخة سحابية مجانية" + "تسجيل الدخول وربط Drive")
  A: "اكتب ملاحظة للنهاردة..."|tap -> sheet:HomeQuickNoteSheet
  A: "كل الطلاب"|tap -> tab:StudentsScreen
  A: "الغياب النهاردة"|tap -> sheet:AbsenteesBottomSheet
  A: "تسجيل الحضور" / "تعديل الحضور"|tap -> push:AttendanceScreen
  A: "مراسلة الغائبين (X)"|tap -> sheet:AbsenteesBottomSheet(groupId)
  A: "الماليات"|tap -> push:SubscriptionsScreen
  A: "امتحان"|tap -> push:AddEditExamScreen
  A: "إضافة طالب"|tap -> push:AddEditStudentScreen
  A: "رابط واتساب"|tap -> call:GroupWhatsAppHelper.openOrAddWhatsAppGroup
  A: "إلغاء الحصة"|tap -> push:CancelSessionScreen
  A: "عرض جدول الأسبوع"|tap -> tab:ScheduleScreen
  A: "تسجيل الدخول وربط Drive"|tap -> push:BackupScreen
  A: "إخفاء التنبيه"|tap -> act:CloudBackupProvider.dismissCloudPrompt()
  A: <dyn:expr>|tap -> push:GroupProfileScreen
  A: <dyn:expr>|refresh -> act:HomeProvider.loadData()
  E: AppErrorState(<dyn:expr>,retry->HomeProvider.loadData())[cond:provider.errorMessage != null] | EmptyState("يومك فاضي النهاردة")[cond:provider.todaysGroups.isEmpty]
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
  A: "بدء استخدام التطبيق"|tap -> replace:MainShell
  E: -
[OnboardingScreen] lib/features/onboarding/onboarding_screen.dart
  P: SettingsProvider, LockProvider, CloudBackupProvider
  W: Scaffold > OnboardingPatternBackground > Step1("أهلاً بك في Tutorly" + CloudCard("تسجيل الدخول بحساب Google (اختياري)")) + Step2..Step4 + Step5("تفعيل قفل التطبيق" + CloudCard("النسخ السحابي بحساب Google (اختياري)")) + Step6..Step7
  A: "تسجيل الدخول"|tap -> act:CloudBackupProvider.signIn()
  A: "استعادة نسخة سابقة"|tap -> push:BackupScreen -> [cond:settings.onboardingDone] replace:MainShell
  A: "تسجيل الدخول بحساب Google"|tap -> act:CloudBackupProvider.signIn()
  A: "التالي" / "بدء استخدام التطبيق"|tap -> step/replace:MainShell
  E: -
## lib/features/online_quiz/
[CreateOnlineQuizScreen] lib/features/online_quiz/screens/create_online_quiz_screen.dart
  P: GroupsProvider, SettingsProvider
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
    appBar: AppBar(BackButton(white) + "تقارير الحضور والغياب" + FilterIconButton)
    body: ColoredBox(headerGradientEnd) > Column > _buildCalendarHeader(tappable ArabicMonthYear EasternArabic + "اليوم" + tonal 36x36 CalendarButton) + Expanded > ColoredBox(headerGradientEnd) > ClipRRect(radius:28) > Material > SectionHeader(Icons.bar_chart_rounded + "حصص {day} ({dayNum} {month})") + [cond:sessions.isEmpty] EmptyState / ListView<StreamlinedGroupReportCard(groupName + 12h ArabicTime + semantic status badge + labeled counts + chevron_left_rounded)>
  A: card|tap -> push:GroupSessionReportDetailScreen
  A: CalendarButton|MonthHeader|tap -> sys:showDatePicker(locale:ar)
  A: FilterIconButton|tap -> sheet:"تصفية تقارير المجموعات"
  E: EmptyState("لا توجد حصص مسجلة أو مجدولة يوم {dayName}")[cond:sessions.isEmpty]
[GroupSessionReportDetailScreen] lib/features/reports/screens/attendance_reports_screen.dart
  P: -
  W: Scaffold
    appBar: AppBar(BackButton + "تقرير حضور: {group.name}" + ArabicEasternDate subtitle)
    body: CustomScrollView > StatsSummaryCard(19sp bold "حاضر" + "غائب" + "الواجب" + "سدد اليوم"/"سدد الشهر") + SearchField + FilterChips(primary tonal selected + EasternArabic counts) + SliverList<_buildStudentInspectionCard(emoji-free semantic attendance pill + ScoreTile + HomeworkTile + calm PaymentStrip + optional Note)>
  A: FilterChip|tap -> setState(_filter)
  E: Center("لا يوجد طلاب مطابقين للبحث أو الفلتر")[cond:filteredStudents.isEmpty]
[ReportsScreen] lib/features/reports/reports_screen.dart
  P: ReportsProvider, CloudBackupProvider
  W: Scaffold
    appBar: -
    body: SafeArea > ListView(padding: 16,14,16,100) > _buildHeader("التقارير والخدمات" + "كل أدواتك وتقاريرك في مكان واحد") + 4x _SectionGroup<_SectionTile>
  A: "الماليات والاشتراكات"|tap -> push:FinanceScreen
  A: "تقارير الحضور والغياب"|tap -> push:AttendanceReportsScreen
  A: "سجل الاختبارات والتقييم"|tap -> push:ExamsScreen
  A: "كويز أونلاين للطلاب"|tap -> push:OnlineQuizzesListScreen
  A: "تجهيز امتحان من PDF"|tap -> push:PdfExamsListScreen
  A: "دفتر الملاحظات"|tap -> push:NotesScreen
  A: "لوحة الشرف والمتفوقين"|tap -> push:_openReport:Leaderboard
  A: "شهادات التقدير"|tap -> push:CertificatesScreen
  A: "تسجيل الدخول والنسخ السحابي" / "النسخ السحابي ({email})"|tap -> push:BackupScreen
  A: "سجل النشاطات والعمليات"|tap -> push:ActivityLogsScreen
  A: "الإعدادات العامة"|tap -> push:SettingsScreen
  A: "تصفير نقاط جميع الطلاب"|tap -> dialog:ReportsScreen#inline_1
  A: "ملف الطالب"|tap -> push:StudentDetailScreen
  A: "إصدار شهادة تقدير"|tap -> push:CertificateEditorScreen
  E: -
## lib/features/schedule/
[ScheduleScreen] lib/features/schedule/schedule_screen.dart
  P: GroupsProvider, SettingsProvider
  W: Scaffold
    appBar: -
    body: Column > ColoredBox(headerGradientEnd) > _buildCalendarHeader (44x44 Month/Week toggle with warm cream/emerald palette, outward RTL chevrons, smooth swipe gestures, Eastern Arabic month/year, non-neon day pills) + _buildAppointmentsSurface (seamless headerGradientEnd corner wrapper, warm cardBorder drag handle, Row 1 Expanded title "المواعيد والحصص" + combined subtitle "{ArabicDate} · {sessionsCount}" & 40x40 tune filter button, Row 2 calm pending attendance line "فاضل حصة واحدة / حصتين / X حصص / X حصة للتحضير", compact borderless active filter strip, concise conflict banner "تعارض في المواعيد: (X و Y) الساعة T") + RefreshIndicator > [cond:sessions.isEmpty] EmptyState("مفيش حصص في اليوم ده") | ListView<_buildScheduleItemCard(clean cardBorder surface, 7px earthy-red conflict dot next to time, inline status indicators, height:42 outlined "إضافة طلاب"[studentCount==0] / "تسجيل الحضور"/"تعديل الحضور" + ghost "إلغاء")>
  A: "تسجيل الحضور"|"تعديل الحضور"|tap -> push:AttendanceScreen
  A: "إضافة طلاب"[cond:studentCount==0]|tap -> push:AddEditStudentScreen
  A: card|tap -> push:GroupProfileScreen
  A: "إلغاء"|tap -> sheet:CancelSessionSheet
  A: "إضافة مجموعة"|tap -> push:AddEditGroupScreen
  A: "عرض كل المجموعات"|tap -> act:setState(_selectedGroupId=null)
  A: "اليوم"|tap -> act:_selectToday()
  A: tune_filter|tap -> sheet:ScheduleScreen#inline_1
  E: EmptyState("مفيش حصص في اليوم ده", action->"إضافة مجموعة")[cond:daySessions.isEmpty && _selectedGroupId == null] | EmptyState("مفيش حصص للمجموعة دي في اليوم ده", action->"عرض كل المجموعات")[cond:daySessions.isEmpty && _selectedGroupId != null]
  E: AppErrorState(<dyn:expr>, retry->GroupsProvider.loadGroups())[cond:groupsP.error != null] | EmptyState.groups(action->"إنشاء أول مجموعة")[cond:groupsP.groups.isEmpty]
## lib/features/settings/
[FontSettingsScreen] lib/features/settings/font_settings_screen.dart
  P: SettingsProvider
  W: Scaffold
    appBar: AppBar("حجم وتنسيق الخط")
    body: ListView > (<dyn:expr>) + (<dyn:expr>) + (<dyn:expr>) + ("الخط العريض")
  A: <dyn:expr>|tap -> dialog:ConfirmationDialog
  E: -
[BackupScreen] lib/features/settings/backup_screen.dart
  P: SettingsProvider, CloudBackupProvider, LockProvider, GroupsProvider, StudentsProvider, AttendanceProvider, ExamsProvider, HomeProvider, FinanceProvider, NotesProvider, ReportsProvider, ActivityLogProvider, PdfExamsProvider
  W: Scaffold
    appBar: AppBar("النسخ الاحتياطي والاستعادة")
    body: ListView > ("حماية البيانات محلياً بالكامل") + ("إنشاء نسخة احتياطية مشفّرة") + AppButton("حفظ النسخة على الجهاز") + AppButton("مشاركة النسخة الاحتياطية") + [cond:cloud != null] ("النسخ السحابي المشفّر (Google Drive)" + [cond:account == null] AppButton("ربط حساب Google Drive") + [cond:account != null] (AccountCard + AppButton("رفع نسخة مشفّرة إلى Google Drive") + "النسخ المحفوظة في Google Drive" + CloudFileRows("استعادة", "حذف"))) + ("استعادة نسخة احتياطية") + AppButton("اختيار ملف للاستعادة")
  A: "حفظ النسخة على الجهاز"|tap -> call:LocalBackupService.exportAndSaveToDevice
  A: "مشاركة النسخة الاحتياطية"|tap -> call:LocalBackupService.exportAndShare
  A: "ربط حساب Google Drive"|tap -> act:CloudBackupProvider.signIn()
  A: "رفع نسخة مشفّرة إلى Google Drive"|tap -> [cond:passwordFormEmpty] dialog:_CloudUploadPasswordDialog -> act:CloudBackupProvider.uploadBackup()
  A: "استعادة" (سحابي)|tap -> act:CloudBackupProvider.downloadBackupBytes() -> dialog:_RestorePasswordDialog -> dialog:PreviewRestoreDialog -> call:LocalBackupService.restoreFromEncryptedBytes
  A: "حذف" (سحابي)|tap -> dialog:ConfirmationDialog -> act:CloudBackupProvider.deleteBackup()
  A: "تسجيل الخروج" / "إلغاء ربط الصلاحية"|select -> act:CloudBackupProvider.signOut() / disconnectAccount()
  A: "اختيار ملف للاستعادة"|tap -> dialog:_RestorePasswordDialog -> dialog:PreviewRestoreDialog -> call:LocalBackupService.restoreFromEncryptedBytes
  E: -
[PrivacyPolicyScreen] lib/features/settings/privacy_policy_screen.dart
  P: -
  W: Scaffold
    appBar: AppBar("سياسة الخصوصية")
    body: SingleChildScrollView > (<dyn:expr>) + (<dyn:expr>) + ("تخزين البيانات وأمانها")
  A: -
  E: -
[SettingsScreen] lib/features/settings/settings_screen.dart
  P: SettingsProvider, LockProvider, CloudBackupProvider
  W: Scaffold
    appBar: AppBar("الإعدادات")
    body: ListView > [cond:cloud != null] ("الحساب والنسخ السحابي" + "تسجيل الدخول بحساب Google") + (<dyn:expr>) + (<dyn:expr>) + ("الأمان وقفل التطبيق") + (<dyn:expr>) + ("النسخ الاحتياطي والاستعادة") + ("قوالب رسائل الواتساب") + ("سلة المحذوفات")
  A: "تسجيل الدخول بحساب Google" / "{displayName}"|tap -> push:BackupScreen
  A: "تخصيص المظهر والأيقونات"|tap -> push:ThemeCustomizationScreen
  A: "حجم وتنسيق الخط"|tap -> push:FontSettingsScreen
  A: "النسخ الاحتياطي والاستعادة"|tap -> push:BackupScreen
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
  P: StudentsProvider, GroupsProvider, SettingsProvider, NotesProvider
  W: Scaffold
    appBar: AppBar("ملف الطالب", actions: EditIconButton("تعديل البيانات"), ReportIconButton("تقرير الطالب"), PopupMenuButton("نقل لمجموعة أخرى" / "إصدار شهادة تقدير" / "أرشفة الطالب"))
    body: Column > HeroCard(cardColor/cardBorder + Name + "{groupName}  |  {subject}" + PointsBadge + LevelChip + TonalIconButtons(Call, WhatsApp, Certificate)) + SegmentedTabBar("الحضور", "الاختبارات", "البيانات", "الملاحظات", dividerColor:transparent) + Expanded > TabBarView(AttendanceTab(3-col summary card + semantic evaluation pills), ExamsTab(clean scores without .0 + Arabic dates), InfoTab(contacts + study info + single "الماليات والاشتراك" card with "كشف الحساب الكامل"), NotesTab(Arabic 12h timestamps + FAB))
  A: "تعديل البيانات"|tap -> push:AddEditStudentScreen
  A: "تقرير الطالب"|tap -> push:PdfViewerScreen
  A: "نقل لمجموعة أخرى"|tap -> dlg:AlertDialog
  A: "إصدار شهادة تقدير"|tap -> push:CertificateEditorScreen
  A: "أرشفة الطالب"|tap -> dlg:ConfirmationDialog
  A: "كشف الحساب الكامل"|tap -> push:StudentFinancialDetailsScreen
  A: "إضافة ملاحظة"|tap -> push:AddNoteScreen
  E: AppErrorState("تعذر العثور على بيانات هذا الطالب أو تم نقله لسلة المهملات")[cond:detail == null] | "مفيش سجلات حضور للطالب لسه"[cond:attendance.isEmpty] | "لا توجد نتائج اختبارات مسجلة"[cond:examHistory.isEmpty] | "لا توجد ملاحظات مسجلة لهذا الطالب"[cond:notes.isEmpty]
[StudentsScreen] lib/features/students/students_screen.dart
  P: StudentsProvider, GroupsProvider
  W: PopScope(exit _isSelectionMode on Back) > Scaffold
    appBar: [cond:_isSelectionMode] AppBar("اختر الطلاب" / "تم تحديد {ArabicNumbers.convert(_selectedStudentIds.length)} طالب", actions: selectAll, bulkArchive, bulkDelete)
    body: Column > Header("سجل الطلاب" + [cond:totalActive > 0] "{totalActive} طالب · {groupsCount} مجموعة", actions: [cond:totalActive > 0] UnboxedSortButton + UnboxedMultiSelectButton + [cond:archivedCount > 0] UnboxedArchiveButton) + [cond:!_isSelectionMode && totalActive > 0] SearchBar(single_outlined_textfield) + FilterButton + [cond:provider.errorMessage != null] AppErrorState + [cond:totalActive == 0] EmptyState("لسه مفيش طلاب متسجلين") + [cond:provider.students.isEmpty] EmptyState("مفيش نتائج مطابقة للبحث") + ListView<GroupedStudentItem>
    fab: [cond:!_isSelectionMode && totalActive > 0] FloatingActionButton("إضافة طالب جديد")
  A: "إضافة طالب جديد"|tap -> push:AddEditStudentScreen
  A: "صف الطالب"|tap -> push:StudentDetailScreen
  A: "مراسلة واتساب"|tap -> call:ContactHelper.showContactOptions
  A: "كشف الحساب والمالية"|tap -> push:StudentFinancialDetailsScreen
  A: "أرشيف الطلاب"|tap -> sheet:StudentsScreen#inline_archive
  A: "تصفية الطلاب حسب المجموعة"|tap -> sheet:StudentsScreen#inline_1
  E: AppErrorState(<dyn:expr>)[cond:provider.errorMessage != null] | EmptyState("لسه مفيش طلاب متسجلين")[cond:totalActive == 0] | EmptyState("مفيش نتائج مطابقة للبحث")[cond:provider.students.isEmpty]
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
  U: AttendanceScreen, HomeStatsRow, HomeActiveSessionsSection
  P: SettingsProvider
  W: ConstrainedBox(maxHeight: 0.76) > Container > Column(min) > DragHandle + Header("غياب النهاردة (X)" / "غياب النهاردة" / "غائبون: {widget.groupName}") + [cond:_loading] CircularProgressIndicator + [cond:_absentees.isEmpty] EmptyState + Flexible(ListView.separated<AbsentStudentRow[tonal Call 38x38, tonal "واتساب" / "تم الإرسال ✓"]>)
  A: "واتساب"|tap -> act:_sentStudentIds.add & launch WhatsApp
  A: "اتصال"|tap -> call:ContactHelper.makeCall
  E: EmptyState("لسه متسجلش حضور النهاردة")[cond:!hasRecordedAttendanceToday && _absentees.isEmpty] | EmptyState("مفيش غياب النهاردة")[cond:hasRecordedAttendanceToday && _absentees.isEmpty]
[AddWhatsAppLinkDialog] lib/features/groups/widgets/add_whatsapp_link_dialog.dart
  U: GroupsScreen, GroupProfileScreen, HomeActiveSessionsSection, HomeTodayGroupsSection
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
  W: Container > Column > Header("تحديد الحصة وإعداداتها" + "{groupName} · {ArabicDate}" + CloseButton) + Row(MonthDropdown + TonalButton("اليوم")) + HorizontalSessionsList(SessionCards with calm "مسجلة" indicator) + ToolsCard("أدوات وإعدادات الحصة" > [cond:group.isPerSession] RowAction("تحصيل الحصة") + RowAction("واتساب الغائبين" + EasternCountBadge/"لا يوجد غائبون") + RowAction("تصدير تقرير الحصة (PDF)") + RowAction("إلغاء الحصة"))
  A: "اليوم"|tap -> setState(currentDate=today)
  A: "تحصيل الحصة"|tap -> call:onOpenSessionPayment [cond:group.isPerSession]
  A: "واتساب الغائبين"|tap -> call:onOpenAbsenteesSheet (disabled when absentCount==0)
  A: "تصدير تقرير الحصة (PDF)"|tap -> call:onExportPdf
  A: "إلغاء الحصة"|tap -> sheet:CancelSessionSheet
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
  W: AlertDialog > Title(SoftAmberCircle(Icons.event_note_rounded) + "النهاردة مش ميعاد حصة") + Content("مواعيد المجموعة: {daysJoinedDot12hArabic}" + "تحب تضيف حصة إضافية النهاردة؟") + Column(FullWidth ElevatedButton("إضافة حصة النهاردة") + OutlinedButton("الذهاب لآخر حصة مجدولة"))
  A: "إضافة حصة النهاردة"|tap -> pop
  A: "الذهاب لآخر حصة مجدولة"|tap -> pop + call:_goToNearestScheduledDay
  E: -
[DailyStudentFollowupCard#inline_1] lib/features/attendance/widgets/daily_student_followup_card.dart
  U: DailyStudentFollowupCard
  P: -
  W: Container(softRedBorder when absent) > Column > Header(OrderBadge(ArabicNumbers) + Name + PointsPill(dimmed 0.45 when absent) + TonalIconButton("ملاحظة الحصة", 36x36) + TonalIconButton("إرسال تقرير واتساب", 36x36)) + [cond:isAbsent] AbsentRow(ToggleTile + borderless "غائب — معفى من التقييم") / [cond:!isAbsent] 4SemanticTiles("الحضور", "الواجب", "التسميع", "التفاعل")
  A: WhatsAppButton|tap -> call:ContactHelper.openWhatsApp
  E: -
[DailyStudentFollowupCard#inline_2] lib/features/attendance/widgets/daily_student_followup_card.dart
  U: DailyStudentFollowupCard
  P: -
  W: _StudentNoteDialog(AlertDialog radius:20 theme.cardColor) > Title(PrimaryCircle(Icons.edit_note_rounded) + "ملاحظة لحصة اليوم — {studentName}") + TextField(RTL cardBorder hint:"اكتب ملاحظة خاصة بالطالب في هذه الحصة...") + Row(Expanded ElevatedButton("حفظ الملاحظة") + Expanded OutlinedButton("إلغاء"))
  A: "حفظ الملاحظة"|tap -> call:onSetNote + pop
  A: "إلغاء"|tap -> pop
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
  W: Container(BottomSheet) > ("تسجيل مصروف" / "تعديل المصروف") + TextField("بند المصروف") + TextField("المبلغ (ج.م)", Icons.payments_outlined) + DatePresets("النهاردة", "أمس", "يوم آخر") + CategoryChips + PrimaryButton("حفظ المصروف" / "حفظ التعديلات") + [cond:amount > availableCash] AlertDialog("الرصيد المتوفر غير كافٍ", full-width stacked "متابعة الصرف بالدين" / "تعديل المبلغ")
  A: "يوم آخر"|tap -> sys:showDatePicker(locale:ar)
  A: "إضافة تصنيف"|tap -> dialog:ExpensesScreen#inline_2
  A: "حفظ المصروف"|tap -> act:FinanceProvider.addExpense()
  E: -
[ExpensesScreen#inline_2] lib/features/finance/expenses_screen.dart
  U: ExpensesScreen
  P: -
  W: AlertDialog("إضافة تصنيف جديد") > TextField("اسم التصنيف...") + Row > Expanded("إضافة التصنيف") + Expanded("إلغاء")
  A: "إضافة التصنيف"|tap -> act:_saveCustomCategory() -> pop
  E: -
[FinanceScreen#inline_1] lib/features/finance/finance_screen.dart
  U: FinanceScreen
  P: FinanceProvider
  W: Container(BottomSheet _QuickPaySearchSheet) > Header(Icons.payments_outlined + "سداد سريع لاشتراك طالب") + SearchField + ListView<StudentTile(emoji-free "معفى"/"لا توجد حصص"/"رصيد مقدم"/"مسدد"/"سداد {amount}" | "سداد الشهر ({amount})" + [cond:per_session] "متبقي الشهر" + grouped currency)>
  A: StudentTile|tap -> dialog:_openQuickPayDialog("تأكيد السداد" + PaymentMethodSelector)
  E: EmptyState("لا يوجد طلاب مطابقين للبحث")
[FinanceScreen#inline_2] lib/features/finance/finance_screen.dart
  U: FinanceScreen
  P: -
  W: AlertDialog > Column > (<dyn:expr>) + DateRangePicker + AppButton("عرض التقرير")
  A: "عرض التقرير"|tap -> pop
  E: -
[SessionPaymentScreen#inline_1] lib/features/finance/session_payment_screen.dart
  U: SessionPaymentScreen
  P: FinanceProvider
  W: AlertDialog("تعديل مبلغ الحصة" / "دفع مخصص / جزئي للحصة") > TextFormField("المبلغ المدفوع لهذه الحصة") + TextButton("إلغاء") + FilledButton("حفظ المبلغ")
  A: "حفظ المبلغ"|tap -> act:_recordSessionPaymentAmount()
  E: -
[StudentFinancialDetailsScreen#inline_1] lib/features/finance/student_financial_details_screen.dart
  U: StudentFinancialDetailsScreen
  P: FinanceProvider
  W: AlertDialog("تسجيل دفعة للطالب") > SingleChildScrollView > Column > (StudentName + WarmMonthSelector(outward RTL chevrons) + TextField("المبلغ المدفوع (ج.م)", Icons.payments_outlined) + PaymentMethodSelector("نقداً"/"فودافون كاش"/"إنستاباي"/"تحويل بنكي") + DateContainer("تاريخ الدفع: {arabicDate}") + NoteField) + Row > Expanded("حفظ وتأكيد الدفعة") + Expanded("إلغاء")
  A: "تاريخ الدفع"|tap -> sys:showDatePicker(locale:ar)
  A: "حفظ وتأكيد الدفعة"|tap -> act:FinanceProvider.setPaymentExact(paymentMethod)
  E: -
[StudentFinancialDetailsScreen#inline_2] lib/features/finance/student_financial_details_screen.dart
  U: StudentFinancialDetailsScreen
  P: FinanceProvider
  W: AlertDialog("تسوية كامل الرصيد") > Text("هل تريد تسجيل سداد كامل الرصيد المتبقي بقيمة {amount}...") + TextButton("إلغاء") + ElevatedButton("تأكيد السداد")
  A: "تأكيد السداد"|tap -> act:FinanceProvider.setPaymentExact(_remaining)
  E: -
[SubscriptionsScreen#inline_1] lib/features/finance/subscriptions_screen.dart
  U: SubscriptionsScreen
  P: FinanceProvider
  W: AlertDialog("تحديد سداد اشتراك الطالب" | "سداد رصيد الشهر للطالب") > Column > (StudentHeader("إعفاء" / grouped discount) + GroupedDueAndPaid + DateRow + TextField("المبلغ المراد سداده (ج.م)") + QuickPresets("كامل"|"كامل الشهر", "النصف") + PaymentMethodSelector) + TextButton("إلغاء السداد") + ElevatedButton("تأكيد السداد")
  A: "تأكيد السداد"|tap -> act:FinanceProvider.setPaymentExact(paymentMethod)
  A: "إلغاء السداد"|tap -> act:FinanceProvider.setPaymentExact(0)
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
  W: Container > Column > Header("تصفية نوع المجموعات") + [cond:_selectedFilter != 'الكل'] TextButton("إعادة تعيين") + ListView<FilterOption(Icon + Label + [cond:count > 0] Badge(Count) + [cond:isSelected] CheckIcon)>
  A: "إعادة تعيين"|tap -> act:setState(_selectedFilter='الكل') -> pop
  A: "{label}"|tap -> act:setState(_selectedFilter=label) -> pop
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
[HomeQuickNoteSheet] lib/features/home/widgets/home_quick_note_sheet.dart
  U: HomeScreen
  P: HomeProvider
  W: Container > Column > DragHandle + Header("ملاحظة النهاردة" + "بتتحفظ في الدفتر بتاريخ اليوم" + TextButton("الدفتر")) + TextField(cardAlt, 1.5px cardBorder) + Row > TextButton("مسح") + AppButton("حفظ الملاحظة")
  A: "حفظ الملاحظة"|tap -> act:HomeProvider.saveTodayNote()
  A: "مسح"|tap -> act:HomeProvider.saveTodayNote('')
  A: "الدفتر"|tap -> push:NotesScreen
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
  P: GroupsProvider
  W: ConstrainedBox(maxHeight:0.72) > Padding > Column > DragHandle(cardBorder) + Header(Icon(Icons.tune_rounded) + "تصفية جدول المجموعات" + CloseButton) + TonalListTile("كل المجموعات") + Divider(cardBorder) + ListView.separated(borderless group tiles with soft primary selection tint & Divider separators)
  A: "كل المجموعات"|tap -> act:setState(_selectedGroupId=null) & pop
  A: <group_tile>|tap -> act:setState(_selectedGroupId=g.id) & pop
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
  P: StudentsProvider, GroupsProvider
  W: Container > Column > Header("تصفية الطلاب حسب المجموعة") + ListView<_buildGroupFilterOption>
  A: "عرض الكل"|tap -> act:StudentsProvider.setGroupFilter(null)
  A: "تحديد المجموعة"|tap -> act:StudentsProvider.setGroupFilter(id)
  E: -
[StudentsScreen#inline_archive] lib/features/students/students_screen.dart
  U: StudentsScreen
  P: StudentsProvider, GroupsProvider
  W: Container > ConstrainedBox > Column > Header("أرشيف الطلاب") + [cond:empty] ("الأرشيف فاضي") + ListView<ListTile>
  A: "استرجاع"|tap -> act:StudentsProvider.unarchiveStudent(id)
  E: EmptyState("الأرشيف فاضي")[cond:list.isEmpty]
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
HomeQuickNoteSheet|lib/features/home/widgets/home_quick_note_sheet.dart|used_in:HomeScreen
HomeStatsRow|lib/features/home/widgets/home_stats_row.dart|used_in:HomeHeaderSection
HomeTodayGroupsSection|lib/features/home/widgets/home_today_groups_section.dart|used_in:HomeScreen
MainShell|lib/features/shell/main_shell.dart|used_in:TeacherAssistantApp,SplashScreen,LockScreen,OnboardingScreen,AppSetupScreen
OnboardingPatternBackground|lib/features/onboarding/widgets/onboarding_pattern_background.dart|used_in:OnboardingScreen
PaymentMethodSelector|lib/features/finance/widgets/payment_method_selector.dart|used_in:SubscriptionsScreen,StudentFinancialDetailsScreen,FinanceScreen,PaymentHistoryScreen
PxErrorCard|lib/features/pdf_exam/pdf_exam_ui.dart|used_in:PdfExamWizardScreen,PdfExamsListScreen
TeacherAssistantApp|lib/app.dart|used_in:main()
