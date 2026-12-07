# SCREENS — Tutorly

> خريطة الشاشات كما هي في الكود. المصدر: `lib/features/**` + مواضع `Navigator.push` الفعلية.
> عند إضافة شاشة: أضف صفًا هنا + اختبار RTL + مسار رجوع واضح.

## 1. نقاط الدخول

| الشاشة | الملف | الشرط |
|---|---|---|
| Splash | `lib/features/splash/splash_screen.dart` | أول تشغيل (من `app.dart`) |
| Onboarding | `lib/features/onboarding/onboarding_screen.dart` | لم يكتمل الإعداد |
| إعداد التطبيق | `lib/features/onboarding/app_setup_screen.dart` | بعد Onboarding أو من الإعدادات |
| قفل التطبيق | `lib/features/auth/lock_screen.dart` | `LockProvider.isLocked` أو عودة التطبيق للمقدمة |
| MainShell | `lib/features/shell/main_shell.dart` | بعد الإعداد/القفل |

## 2. التابات الخمسة (`MainShell`)

`IndexedStack` يبني الخمسة معًا دائمًا.

| # | التاب | الشاشة | Provider |
|---|---|---|---|
| 0 | الرئيسية | `home/home_screen.dart` | `HomeProvider` |
| 1 | المجموعات | `groups/groups_screen.dart` | `GroupsProvider` |
| 2 | الطلاب | `students/students_screen.dart` | `StudentsProvider` |
| 3 | الجدول | `schedule/schedule_screen.dart` | يجمع Groups + Finance |
| 4 | المزيد | `reports/reports_screen.dart` | `ReportsProvider` (الاسم «المزيد» لكن الشاشة تقارير) |

## 3. شاشات الميزات

### 3.1 الطلاب والمجموعات

| الشاشة | الملف | الحالة/البيانات | تنتقل إلى |
|---|---|---|---|
| إضافة/تعديل مجموعة | `groups/add_edit_group_screen.dart` | `GroupsProvider` | — |
| بروفايل المجموعة | `groups/group_profile_screen.dart` | Groups/Students/Attendance/Exams/Payments | AddEditStudent, Attendance, Exams, StudentDetail |
| إلغاء حصة | `groups/cancel_session_screen.dart` | `GroupsProvider` (عبر `CancelSessionScreen.show` من `widgets/cancel_session_sheet.dart`) | — |
| الطلاب | `students/students_screen.dart` | `StudentsProvider` | AddEditStudent, StudentDetail, StudentFinancialDetails |
| إضافة/تعديل طالب | `students/add_edit_student_screen.dart` | `StudentsProvider` + `GroupsProvider` | — |
| تفاصيل الطالب | `students/student_detail_screen.dart` | Students/Attendance/Exams/Finance | AddNote, Attendance, Certificates, AddEditStudent, StudentFinancialDetails |

### 3.2 الحضور والجدول

| الشاشة | الملف | الحالة/البيانات | تنتقل إلى |
|---|---|---|---|
| الحضور | `attendance/attendance_screen.dart` | `AttendanceProvider` | PdfViewer (كشف) |
| الجدول | `schedule/schedule_screen.dart` | Groups + Schedule | Attendance, GroupProfile, AddEditGroup |
| سداد جلسة | `finance/session_payment_screen.dart` | `FinanceProvider` | Attendance |

> `attendance/widgets/` تحتوي حاليًا `daily_student_followup_card.dart` و`session_picker_bottom_sheet.dart` فقط (تم حذف الواجهات البديلة غير المستخدمة).

### 3.3 الامتحانات والشهادات

| الشاشة | الملف | الحالة/البيانات | تنتقل إلى |
|---|---|---|---|
| الامتحانات | `exams/exams_screen.dart` | `ExamsProvider` | AddEditExam, ExamMarks, CreateOnlineQuiz, PdfExamsList |
| إضافة/تعديل امتحان | `exams/add_edit_exam_screen.dart` | `ExamsProvider` | — |
| رصد الدرجات | `exams/exam_marks_screen.dart` | `ExamsProvider` | CertificateEditor |
| الشهادات | `certificates/certificates_screen.dart` | نماذج محلية + Students | CertificateEditor |
| محرر الشهادة | `certificates/certificate_editor_screen.dart` | Students/Exams | PdfViewer |
| امتحانات PDF (قائمة) | `pdf_exam/pdf_exams_list_screen.dart` | `PdfExamsProvider` | Wizard, Editor |
| معالج امتحان PDF | `pdf_exam/pdf_exam_wizard_screen.dart` | `PdfExamsProvider` | Editor |
| محرر امتحان PDF | `pdf_exam/pdf_exam_editor_screen.dart` | `PdfExamsProvider` | — |
| اختبارات أونلاين (قائمة) | `online_quiz/screens/online_quizzes_list_screen.dart` | `CloudflareQuizService` | Create, Details |
| إنشاء اختبار أونلاين | `online_quiz/screens/create_online_quiz_screen.dart` | `CloudflareQuizService` | QuizDetails |
| تفاصيل اختبار | `online_quiz/screens/quiz_details_screen.dart` | `CloudflareQuizService` | — |
| طلب خدمة امتحان | `reports/services/exam_service_order_screen.dart` | — | ExamPreview |
| معاينة امتحان | `reports/screens/exam_preview_screen.dart` | نموذج مولّد | PdfViewer |

> `ExamServiceOrderScreen` لا يوجد لها استدعاء مباشر في `lib/` — **مرشحة لكود ميت، محتاج تحقق**.

### 3.4 المالية

| الشاشة | الملف | الحالة/البيانات | تنتقل إلى |
|---|---|---|---|
| المالية | `finance/finance_screen.dart` | `FinanceProvider` | Subscriptions, Expenses, PaymentHistory, PdfViewer |
| الاشتراكات | `finance/subscriptions_screen.dart` | `FinanceProvider` | SessionPayment, PdfViewer |
| تحصيل الحصة | `finance/session_payment_screen.dart` | `FinanceProvider` | Attendance |
| المصروفات | `finance/expenses_screen.dart` | `FinanceProvider` | — |
| سجل المدفوعات | `finance/payment_history_screen.dart` | `PaymentRepository` | StudentFinancialDetails |
| تفاصيل مالية لطالب | `finance/student_financial_details_screen.dart` | `FinanceProvider` | — |

### 3.5 الملاحظات والتقارير

| الشاشة | الملف | الحالة/البيانات | تنتقل إلى |
|---|---|---|---|
| الملاحظات | `notes/notes_screen.dart` | `NotesProvider` | AddNote |
| إضافة ملاحظة | `notes/add_note_screen.dart` | `NotesProvider` | — |
| التقارير | `reports/reports_screen.dart` | `ReportsProvider` + `CloudBackupProvider` | AttendanceReports, Exams, Finance, Notes, Certificates, Backup, Settings, ActivityLogs |
| تقرير حضور | `reports/screens/attendance_reports_screen.dart` | Repositories مباشرة (`AttendanceRepository`) | GroupSessionReportDetail |
| تفاصيل جلسة | داخل `attendance_reports_screen.dart` (`GroupSessionReportDetailScreen`) | نفس الملف | PdfViewer |
| سجل النشاطات | `reports/activity_logs_screen.dart` | `ActivityLogProvider` | — |

### 3.6 الإعدادات والنظام

| الشاشة | الملف | الحالة/البيانات | تنتقل إلى |
|---|---|---|---|
| الإعدادات | `settings/settings_screen.dart` | `SettingsProvider` + `LockProvider` | Backup, Trash, Fonts, ThemeCustomization, Privacy, WhatsAppTemplates, AppSetup, DeveloperOptions |
| النسخ الاحتياطي | `settings/backup_screen.dart` | `BackupRepository` + `LocalBackupService` + `CloudBackupProvider` | تصدير/مشاركة نسخة `.tutorlybak` مشفّرة محليًا، وربط Google Drive AppData للنسخ السحابي المشفّر واستعادتها ذريًا |
| الخطوط | `settings/font_settings_screen.dart` | `SettingsProvider` | — |
| سياسة الخصوصية | `settings/privacy_policy_screen.dart` | ثابتة | — |
| قوالب واتساب | `settings/whatsapp_templates_screen.dart` | `SettingsProvider` | — |
| سلة المهملات | `settings/trash_screen.dart` | `TrashRepository` | — |
| تخصيص الثيم | `settings/theme_customization_screen.dart` | `SettingsProvider` | مُرتبطة بشاشة الإعدادات (أُحييت في MOD-31) |
| خيارات المطور | `developer/developer_options_screen.dart` | `SettingsProvider` | — |

**ترتيب أقسام شاشة الإعدادات الحالي:**

1. المظهر والخط — وضع الثيم + تخصيص المظهر والأيقونات + إعدادات الخط.
2. التواصل — قوالب رسائل واتساب.
3. الأمان وقفل التطبيق — PIN / البصمة.
4. البيانات — النسخ الاحتياطي والاستعادة + سلة المهملات.
5. النظام ومعلومات التطبيق — أذونات الملفات والبطارية + الإصدار وسجل التحديثات + خيارات المطور (عند تفعيلها).
6. بطاقة «عن التطبيق».

> **ملاحظة:** أُزيل نظام الإشعارات المحلية بالكامل (`notification_settings_screen.dart` و`notifications_center_screen.dart`) وكارت المعلم القديم في 2026-11-16، ثم أُعيد بناء النسخ الاحتياطي المحلي المشفّر (المرحلة 2) وإضافة النسخ السحابي الاختياري عبر Google Drive `appDataFolder` داخل `BackupScreen` (المرحلة 3) بديلًا آمنًا عن شاشات `auth_sync_screen.dart` المحذوفة (انظر `KNOWN-ISSUES.md` §12 و§15).

### 3.7 أدوات مشتركة

| الشاشة | الملف | تُفتح من |
|---|---|---|
| عارض PDF | `lib/core/widgets/pdf_viewer_screen.dart` (`PdfViewerScreen`) | الحضور، المالية، الشهادات، المجموعات، الطلاب، الامتحانات |

## 4. التنقل والرجوع

- لا يوجد `GoRouter`؛ كل التنقل عبر `Navigator.push` و`MaterialPageRoute`.
- `MainShell` يستخدم `PopScope`: الرجوع من تاب ≠ 0 يعيد للرئيسية، ثم ضغطتان خلال ثانيتين للخروج.
- `LockScreen` يستبدل الشجرة بالكامل (`pushAndRemoveUntil`) — راجع SHELL-01.

## 5. قواعد إضافة شاشة جديدة

1. الشاشة في `lib/features/<feature>/`، والحالة في `<feature>_provider.dart` إن كانت تحتاج حالة مشتركة.
2. لا SQL داخل الشاشة؛ استخدم Repository عبر Provider.
3. أضف مسار الرجوع واختبره مع RTL والوضع الداكن.
4. سجّل الشاشة في هذا الملف وفي `docs/ARCHITECTURE.md` إن أضافت تدفقًا جديدًا.
5. إن كانت تحتاج صلاحية/إشعارًا، أضفها إلى `AndroidManifest.xml` واذكر السبب.

## 6. تحديثات وتطويرات الواجهات (UI/UX Refactoring)
- **Home Screen:** ترويسة ذكية نحيفة (Smart Slim Header) تحترم شريط الحالة بالكامل، صف مؤشرات رئيسية متوازن من عمودين بأرقام مهيمنة عريضة (Dominant KPIs)، شريط ملاحظة يومية دائم ومرن أسفل الترويسة ينقل إلى شيت مخصص مستقل (`HomeQuickNoteSheet`)، كارت الحصة الرئيسي بـ 3 إجراءات أساسية فقط (تسجيل الحضور، والماليات، وامتحان) مع نقل الإجراءات الثانوية لقائمة منبثقة (`PopupMenuButton`)، منع تكرار الحصة الأولى في جدول اليوم، وحالة فارغة موحدة (`EmptyState`) مع زر انتقال للجدول عند خلو اليوم من الحصص.
- **Splash Screen:** زيادة مدة العرض إلى 3.5 ثوانٍ، وإزالة شريط التحميل السفلي لتعزيز فخامة الشعار.
- **Onboarding Screen:** تنقيح النصوص وتبسيطها، إزالة سهم التالي (نص صريح فقط)، تحويل وضعي المظهر (داكن/فاتح) لمربعين متجاورين، اختيار حجم الخط عبر سلايدر تفاعلي، تأكيد رمز PIN بحقلين متطابقين، تبسيط مساحات جروب الواتساب، والطلب المتتابع للصلاحيات.
- **Groups & Students:** إزالة حركة الدوران العشوائي للزر العائم (FAB)، وإزالة زر الإيقاف المؤقت المباشر من كروت المجموعات لمنع ازدحام الكارت.
- **Attendance (`AttendanceScreen`, `DailyStudentFollowupCard`, `SessionPickerBottomSheet`):** تبسيط شريط التاريخ أعلى الشاشة بالأرقام العربية الشرقية ومؤشر `"اليوم"` الهادئ مع خط فاصل يظهر عند التمرير، إزالة تغليف فلاتر التبويب ونقل `"تحضير الكل"` لعنوان القائمة، توحيد دلالات الألوان في كارت الطالب وإصلاح تداخل حالة الغياب (`غائب — معفى من التقييم`) بأيقونات موحدة (`TonalIconButton`)، إعادة تصميم شيت `"تحديد الحصة وإعداداتها"` بقائمة أدوات عمودية مجمعة وشارة عدد الغائبين أو حالة التعطيل عند عدم وجود غائبين، إصلاح حوار `"النهاردة مش ميعاد حصة"` بالمواعيد الثنائية 12 ساعة وأزرار بعرض كامل، وتحديث حوار `"ملاحظة لحصة اليوم"` بحدود الثيم الدافئة وأزرار متوازنة، بالإضافة لتحسين موضع وشكل إشعار `AppToast` أسفل الـ AppBar.
- **Schedule (`ScheduleScreen`):** توحيد الانتقال البصري بين أسفل ترويسة التقويم والزوايا الدائرية لسطح المواعيد في الوضعين الفاتح والداكن دون فاصل داكن، تصحيح اتجاه أسهم التنقل RTL لتشير للخارج (`textDirection: TextDirection.ltr`)، استبدال ألوان النيون الأخضر في الترويسة بلوحة كريمية دافئة (`#FAF6EA`) وزمردية متناغمة، إعادة بناء رأس سطح المواعيد بصف أول غير قابل للقص يدمج التاريخ وعدد الحصص بالأرقام الشرقية مع زر تصفية `40x40` وصف ثانٍ هادئ لتنبيه الحصص غير المسجلة، وتنظيف كروت الحصص (إزالة الشريط العمودي، حدود `cardBorder` هادئة، زر `"تسجيل الحضور"` بارتفاع `42px` مع زر `"إلغاء"` ثانوي هادئ، وتنسيق شيت `"تصفية جدول المجموعات"` بفواصل ناعمة دون كروت ثقيلة).
- **Attendance Reports (`AttendanceReportsScreen`, `GroupSessionReportDetailScreen`):** توحيد خلفية الزوايا الدائرية لتطابق نهاية تدرج الترويسة في الفاتح والداكن، تعريب `showDatePicker` بالكامل عبر `flutter_localizations` (`locale: 'ar'`) والأرقام العربية الشرقية و`BackButton` متسق، تلميع شيت `"تصفية تقارير المجموعات"` بمقبض `cardBorder` وفواصل رقيقة دون ألوان نيون، تبسيط كروت تقارير المجموعات (حذف شارة `"تقرير غياب مجموعة"` و`👁️` والصناديق الملوّنة، واعتماد مواعيد 12 ساعة ونسب رصد بألوان دلالية صحيحة)، وفي شاشة تفاصيل التقرير: إصلاح تباين تاريخ الـ AppBar، حذف بانر العرض فقط، تكبير أرقام ملخص الإحصاءات (`19sp`)، تعريب أرقام الفلاتر، وإزالة كل الرموز التعبيرية (`✅`/`⚠️`/`❌`) مع توحيد دلالات ألوان التقييم والواجب والدفع وحالات غير المسجلين.
- **Finance (`FinanceScreen`, `SubscriptionsScreen`, `SessionPaymentScreen`, `ExpensesScreen`, `PaymentHistoryScreen`, `StudentFinancialDetailsScreen`):** إضافة فواصل الآلاف للعملة عبر `ArabicNumbers.formatCurrency` وتوحيد الأرقام والتواريخ العربية الشرقية ومواعيد ١٢ ساعة (`ArabicNumbers.formatTime`)، إصلاح عرض العجز الصافي والبطاقات وحوار المؤشرات في `FinanceScreen` وتنظيف شيت السداد السريع مع تمييز سداد الشهر لمجموعات الحصة (`سداد الشهر` / `متبقي الشهر`)، تفعيل اختيار طريقة الدفع (`نقداً` / `فودافون كاش` / `إنستاباي` / `تحويل بنكي`) عبر `PaymentMethodSelector` في كل نوافذ السداد وفلتر `PaymentHistoryScreen`، إضافة شارة المتأخرات السابقة المجمّعة (`متأخرات سابقة: ...`) القابلة للضغط إلى كشف الحساب في `SubscriptionsScreen`، دعم الخصم والدفع الجزئي/المخصص وعزل حركات كل حصة بـ `(group_id, session_date)` وحالة `مسدد (غائب)` والربط المباشر من `AttendanceScreen` في `SessionPaymentScreen`، ترحيل تصنيفات المصروفات المخصصة من `SharedPreferences` إلى SQLite (`expense_categories`) في `ExpensesScreen`، وضبط اتساق السجل الشهري مع البطاقة العلوية والتسوية التراكمية والزمنية (FIFO) في `StudentFinancialDetailsScreen`.
- **Reports (المزيد):** تنظيف النصوص المكررة (إزالة تكرار شهادات التقدير)، واستبدالها بروابط واضحة ومباشرة مع إبقاء التمرير الرأسي السلس.
