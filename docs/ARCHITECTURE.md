# ARCHITECTURE — Tutorly

> اقرأ `AGENTS.md` أولًا. هذا الملف يشرح الطبقات وتدفّق البيانات والقرارات المعمارية كما هي في الكود الحالي.

## 1. نظرة عامة

Tutorly تطبيق Flutter أحادي الحزمة (Android + Web) لإدارة عمل المدرّس. يعتمد على **SQLite محليًا كمصدر حقيقة**، مع خدمات سحابية اختيارية:

| الخدمة | الاستخدام | إلزامية؟ |
|---|---|---|
| SQLite (`sqflite`) | كل البيانات الأساسية | نعم |
| Cloudflare Worker + D1 | اختبارات أونلاين ونشرها | لا |
| Google Sign-In + Drive AppData | نسخ احتياطي سحابي مشفّر (`appDataFolder`) | لا |
| Gemini API | استخراج أسئلة من PDF | لا |
| `local_auth` | بصمة/وجه لقفل التطبيق | لا |

## 2. الطبقات

```
┌────────────────────────────────────────────┐
│ Presentation: Screens / Widgets            │
│  main_shell, features/*/screens            │
└───────────────┬────────────────────────────┘
                │ context.watch / read
┌───────────────▼────────────────────────────┐
│ State: ChangeNotifier Providers            │
│  lib/features/*/*_provider.dart            │
└───────────────┬────────────────────────────┘
                │ method calls
┌───────────────▼────────────────────────────┐
│ Data: Repositories (SQL + mapping)         │
│  lib/data/repositories/*.dart              │
└───────────────┬────────────────────────────┘
                │ DatabaseExecutor
┌───────────────▼────────────────────────────┐
│ Persistence: DatabaseHelper (sqflite)      │
│  DDL, migrations, indexes                  │
└────────────────────────────────────────────┘

Services (cross-cutting): PDF, quiz extractor, widget, background optimization
```

### قواعد ثابتة
- لا SQL في الشاشات؛ جميع الاستعلامات عبر `lib/data/repositories/` (`Screen → Provider → Repository → DatabaseHelper`).
- Provider لا يبني واجهة؛ يوفّر حالة وأوامر.
- Repository لا يعرف `BuildContext`؛ يستقبل النماذج ويعيدها.
- `DatabaseHelper` مسؤول عن المخطط والترحيل والفهارس فقط، وليس منطق الأعمال.

## 3. تسلسل بدء التطبيق (`lib/main.dart`)

1. `WidgetsFlutterBinding.ensureInitialized()`.
2. تهيئة `BackgroundOptimizationService` و`WidgetSyncService` داخل `try/catch`.
3. `initializeDateFormatting('ar')` و`ar_EG`.
4. ضبط `ErrorWidget.builder` بواجهة عربية صديقة.
5. تشغيل `TeacherAssistantApp` من `lib/app.dart`.

## 4. إدارة الحالة (`lib/app.dart`)

- `MultiProvider` يسجّل **11 Repository** كمزوّدات (بالإضافة إلى `AppLockRepository` في `LockProvider`؛ الإجمالي 12 مستودعًا) وخدمات النسخ السحابي (`CloudAuthGateway`, `GoogleDriveBackupService`) ثم **13 Provider** (حسب `lib/app.dart`).
- Providers مشتركة: `SettingsProvider`, `LockProvider`, `ActivityLogProvider`, `CloudBackupProvider` (غير حاجز عند بدء التشغيل).
- Providers ميزات: `GroupsProvider`, `StudentsProvider`, `AttendanceProvider`, `HomeProvider`, `ExamsProvider`, `FinanceProvider`, `NotesProvider`, `ReportsProvider`, `PdfExamsProvider`.
- `Consumer<SettingsProvider>` في الجذر ينتظر `initialized` قبل بناء `MaterialApp`، ثم يختار Splash/Onboarding/MainShell حسب الإعدادات.
- الثيم: فاتح/داكن/مخصص، خطوط Google Fonts، و`Directionality.rtl` على الجذر.

### التنقل
- `MainShell` (`lib/features/shell/main_shell.dart`) يبني 5 شاشات في `IndexedStack`:
  `HomeScreen`, `GroupsScreen`, `StudentsScreen`, `ScheduleScreen`, `ReportsScreen`.
- التاب الخامس يظهر باسم «المزيد» لكنه `ReportsScreen`.
- الانتقال الداخلي عبر `Navigator.push` ومسارات مباشرة؛ لا يوجد `GoRouter`.
- `PopScope` يعيد للتاب الأول ثم يطلب ضغطًا مزدوجًا للخروج.

## 5. طبقة البيانات

- `DatabaseHelper` singleton، `teacher_assistant.db`، الإصدار 5، WAL، `foreign_keys=ON`، `checkpoint()` عند الإيقاف، مع `exportAll`/`importAll` ذريين عبر معاملة SQLite واحدة.
- 14 جدولًا و32 فهرسًا صريحًا. القيود:
  - `attendance UNIQUE(student_id, date)`.
  - `payments UNIQUE(student_id, group_id, month, year)`.
  - `expense_categories UNIQUE(name)`.
- الترحيلات عبر `_runSafeMigrations` تُنفّذ في `onOpen`/`onUpgrade` وتفحص وجود الجداول/الأعمدة قبل التعديل.
- تفاصيل الجداول: `docs/DATABASE_SCHEMA.md`.

## 6. التدفقات الرئيسية

### الحضور
`AttendanceScreen` → `AttendanceProvider` → `AttendanceRepository` → `attendance`.
- حفظ تلقائي مع debounce، وتحديث نقاط الطالب حسب الحالة (حاضر/غائب/معذور/تخطي).
- لمجموعات `per_session`: زر مباشر «تحصيل الحصة» في شريط العنوان و`SessionPickerBottomSheet` و`AppSnackBar` بعد الحفظ يفتح `SessionPaymentScreen`.
- قيد `UNIQUE` يمنع تكرار سجل الطالب في نفس اليوم؛ `_reconcileAttendanceDuplicates` يدمج القديم عند الترقية.

### المالية
`FinanceProvider` → `PaymentRepository` + `ExpenseRepository` → `payments` + `payment_transactions` + `expenses` + `expense_categories`.
- `FinanceCalculator` يحسب المتوقع/المحصّل/المتبقي، و`getPriorArrearsByStudent` يحسب المتأخرات السابقة باستعلام مجمّع واحد (دون N+1) لعرضها في `SubscriptionsScreen`.
- الدفعة قد تنشئ سجل حضور تلقائيًا بتاريخ الحصة (`sessionDate ?? paymentDate`) عند عدم وجود سجل حضور.
- حارس FIN-01 في `recordTransaction` و`bulkRecordTransactions` يحسب الفارق داخل معاملة SQLite ويمنع تكرار الحركات عند حفظ نفس المبلغ.

### الامتحانات
`ExamsProvider` → `ExamRepository` → `exams` + `exam_results`.
- النقاط تُمنح عند حفظ النتائج؛ `EXM-01` مُغلقة (delta + منع تكرار سجل النشاطات)، مع بقاء ملاحظة تفاوت معادلة النقاط مع الثوابت (`EXM-03`).
- `saveResults` لا يحذف النتائج المحذوفة (EXM-02).

### التقارير وPDF
- تقارير PDF في `lib/core/services/finance_pdf_service.dart` و`lib/features/reports/`.
- امتحانات PDF: `PdfExamRepository` + `pdf_exams` (JSON كامل للامتحان).
- استخراج أسئلة PDF عبر Gemini: `lib/features/online_quiz/services/pdf_mcq_extractor_service.dart`.

### الاختبارات الأونلاين
`CloudflareQuizService` → Worker (`cloudflare_worker_quiz.js`) → D1.
- نشر الامتحان غير idempotent (PDF-04)، وCORS مفتوح (SEC-08).
- ربط النتائج بالطلاب يعتمد على `student_id` أولًا ثم الاسم التام الفريد عبر `QuizSubmissionMatcher`.

## 7. التكامل الخارجي

### Cloudflare Worker
- ملف واحد `cloudflare_worker_quiz.js`، قاعدة D1، وواجهة نتائج HTML.
- الأسرار يجب أن تكون في `wrangler secret` وليست في الملف.
- CORS حاليًا `*`؛ يُفضّل تقييد الأصل.

### Gemini
- أُخرجت المفاتيح النصية من `AppConstants` (`SEC-01`)، ويُمرَّر المفتاح الافتراضي وقت البناء عبر `--dart-define=GEMINI_API_KEY=...` أو من `prefGeminiApiKey`، مع خطة تمرير الطلبات عبر وسيط `Cloudflare Worker` عند تفعيل الاشتراكات.
- أسماء النماذج غير مؤكدة (AI-01) ولا يوجد `maxOutputTokens` (AI-02).

### النسخ الاحتياطي المحلي والسحابي المشفّر
- محليًا (Offline-First): `BackupScreen` → `LocalBackupService` → `BackupRepository` → `DatabaseHelper.exportAll/importAll` عبر تشفير `AES-256-GCM` + `PBKDF2-HMAC-SHA256` (`BackupCrypto`).
- سحابيًا (اختياري عبر Google Drive AppData): `BackupScreen` → `CloudBackupProvider` → `GoogleDriveBackupService` (`appDataFolder`, احتفاظ بـ 5 نسخ) + `GoogleAuthService` (`google_sign_in` 7.2.0) دون تخزين كلمة المرور أو قراءة باقي ملفات Drive.

## 8. قرارات معمارية وكيف تُطبَّق

| القرار | التطبيق | ملاحظة |
|---|---|---|
| Offline-First | كل القراءات/الكتابات عبر SQLite فقط | لا توجد مزامنة سحابية في الـ Repositories؛ الرفع السحابي لقطة `.tutorlybak` اختيارية |
| Provider بدل Riverpod/Bloc | `ChangeNotifierProvider` + `context.watch` | بسيط ومناسب لحجم المشروع |
| Repository Pattern | SQL داخل `data/repositories` | ملتزم بالكامل في الشاشات |
| نماذج immutable | `copyWith` و`toMap/fromMap` | لا يوجد freezed/build_runner |
| نسخة DB واحدة | `DatabaseHelper` singleton | يسهّل الترحيل والصيانة |
| ثيم مركزي | `core/theme` + `SettingsProvider` | يدعم الوضع الداكن والخطوط |

## 9. نقاط هشّة يجب معرفتها قبل أي تعديل

1. **EXM-02:** درجات فارغة لا تُحذف في `saveResults`.
2. **SEC-01/SEC-04:** أُخرجت المفاتيح النصية لـ Gemini من المصدر (`--dart-define` / مفتاح المستخدم)، وتوقيع release مضبوط محليًا عبر `android/key.properties`.
