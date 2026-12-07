# DATABASE_SCHEMA — Tutorly

> المصدر الوحيد للمخطط هو `lib/data/database/database_helper.dart`. هذا الملف مرجع سريع مطابق للكود الحالي (DB v5).

## 1. معلومات عامة

| البند | القيمة |
|---|---|
| الملف | `teacher_assistant.db` (وعلى Web: نفس الاسم عبر `sqflite_common_ffi_web`) |
| الإصدار | `5` (`AppConstants.dbVersion`) |
| إعدادات الفتح | `foreign_keys=ON`, `journal_mode=WAL`, `synchronous=NORMAL` |
| عدد الجداول | 14 |
| عدد الفهارس الصريحة | 32 (`CREATE [UNIQUE] INDEX`) |
| الترحيلات | `_runSafeMigrations` تعمل في `onOpen` و`onUpgrade` وتفحص الجدول/العمود قبل التعديل، مع `_stripLegacyProfileColumnsFallback` لـ SQLite الأقدم من 3.35 |
| Singleton | `DatabaseHelper()` مع `setMockDatabase()` للاختبارات فقط |

> قاعدة البيانات محلية بالكامل (Offline-First) دون مزامنة سحابية؛ وتدعم التصدير والاستيراد الذري الشامل عبر `DatabaseHelper.exportAll` و`importAll` (13 جدول مستخدم مع استبعاد `app_lock` افتراضيًا) لخدمة النسخ الاحتياطي المشفّر.

## 2. الجداول

### 2.1 `trash` — سلة مهملات موحدة

| العمود | النوع | ملاحظات |
|---|---|---|
| id | TEXT PK | |
| entity_type | TEXT NOT NULL | student / group / note / exam |
| entity_id | TEXT NOT NULL | |
| title, subtitle | TEXT | للعرض |
| data_json | TEXT NOT NULL | نسخة كاملة من الكيان |
| deleted_at | TEXT NOT NULL | حذف تلقائي بعد 30 يومًا |

الفهارس: `idx_trash_deleted (deleted_at DESC)`, `idx_trash_type (entity_type)`.

### 2.2 `groups`

| العمود | النوع | ملاحظات |
|---|---|---|
| id | TEXT PK | |
| name | TEXT NOT NULL | |
| type | TEXT NOT NULL | فردي/مجموعة/أونلاين |
| subject | TEXT NOT NULL | يدعم تعدد المواد |
| days | TEXT NOT NULL | JSON list لأيام الأسبوع |
| monthly_price | REAL NOT NULL | |
| session_price | REAL NOT NULL | |
| payment_mode | TEXT NOT NULL | `monthly` أو `per_session` |
| whatsapp_link | TEXT NOT NULL | |
| online_platform, online_meeting_url | TEXT | |
| status | TEXT NOT NULL | «نشطة» افتراضيًا |
| grade | TEXT NOT NULL | مهجور في الواجهة (GRP-01) |
| color_value | INTEGER | مهجور في الواجهة (GRP-01) |
| notes | TEXT NOT NULL | |
| created_at | TEXT NOT NULL | |

الفهارس: `idx_groups_status (status)`.

### 2.3 `students`

| العمود | النوع | ملاحظات |
|---|---|---|
| id | TEXT PK | |
| name | TEXT NOT NULL | |
| phone, parent_phone | TEXT NOT NULL | |
| level | INTEGER NOT NULL | 5 افتراضيًا |
| group_id | TEXT NOT NULL | FK → `groups.id` |
| notes | TEXT NOT NULL | |
| points | INTEGER NOT NULL | |
| status | TEXT NOT NULL | «نشط» / «مؤرشف» |
| discount_amount | REAL NOT NULL | |
| discount_type | TEXT NOT NULL | none / fixed / percent / sibling |
| discount_reason | TEXT NOT NULL | |
| sibling_id, sibling_name | TEXT | خصم الأخ |
| special_note | TEXT NOT NULL | |
| payment_mode | TEXT NOT NULL | |
| created_at | TEXT NOT NULL | |

الفهارس: `idx_students_group_status (group_id,status)`, `idx_students_status_points (status,points DESC)`, `idx_students_status`, `idx_students_name`.

### 2.4 `attendance` — الحضور والمتابعة

| العمود | النوع | ملاحظات |
|---|---|---|
| id | TEXT PK | |
| student_id | TEXT NOT NULL | FK → `students.id` |
| group_id | TEXT NOT NULL | FK → `groups.id` |
| date | TEXT NOT NULL | ISO-8601 (مقارنات `LIKE 'YYYY-MM-DD%'`) |
| status | TEXT NOT NULL | حاضر / غائب / معذور / تخطي |
| homework_done | INTEGER NOT NULL | 0/1 |
| homework_status | TEXT NOT NULL | none/done/not_done |
| recitation_rating | TEXT NOT NULL | |
| recitation_points | REAL | |
| participation | TEXT NOT NULL | |
| exam_score | REAL | |
| note | TEXT NOT NULL | |

القيود: `UNIQUE(student_id, date)`.
الفهارس: `idx_attendance_student_date_unique`, `idx_attendance_group_date (group_id,date)`, `idx_attendance_student_date (student_id,date DESC)`, `idx_attendance_date`.

> الكتابة تمر عبر `AttendanceRepository.upsert` و`upsertBatch` (بحث عن سجل نفس اليوم ثم UPDATE، وإلا INSERT داخل transaction) — لا تعتمد على `id` وحده.

### 2.5 `exams` و`exam_results`

`exams`: `id PK`, `group_id FK→groups`, `name`, `total_marks REAL`, `date TEXT`.

`exam_results`: `id PK`, `exam_id FK→exams`, `student_id FK→students`, `marks REAL NULL`.

الفهارس: `idx_exams_group_date (group_id,date DESC)`, `idx_exam_results_exam`, `idx_exam_results_student`, `idx_exam_results_exam_student`.

> `marks NULL` = لم تُرصد. `saveResults` لا يحذف الصفوف الغائبة عن القائمة (EXM-02)، و`delete(exam)` لا يعتمد على cascade (EXM-04).

### 2.6 `payments` و`payment_transactions`

`payments` (الاشتراك الشهري/الجلسة):

| العمود | النوع | ملاحظات |
|---|---|---|
| id | TEXT PK | |
| student_id | TEXT NOT NULL | FK → students |
| group_id | TEXT NOT NULL | FK → groups |
| month, year | INTEGER NOT NULL | |
| amount | REAL NOT NULL | المدفوع |
| total_due | REAL NOT NULL | المتوقع |
| type | TEXT NOT NULL | «لم يدفع» / «جزئي» / «مدفوع» |
| date | TEXT NOT NULL | |

القيود: `UNIQUE(student_id, group_id, month, year)`.
الفهارس: `idx_payments_unique_student_group_month_year`, `idx_payments_group_month_year`, `idx_payments_student_month_year`, `idx_payments_month_year`.

`payment_transactions` (سجل كل دفعة):

| العمود | النوع | ملاحظات |
|---|---|---|
| id | TEXT PK | |
| payment_id | TEXT NOT NULL | FK → payments |
| student_id | TEXT NOT NULL | FK → students |
| amount | REAL NOT NULL | |
| date | TEXT NOT NULL | |
| session_date | TEXT NULL | تاريخ الحصة `YYYY-MM-DD` (أضيف في DB v4) |
| payment_method | TEXT NOT NULL | cash/wallet/... |
| note | TEXT NOT NULL | |
| created_at | TEXT NOT NULL | |

الفهارس: `idx_payment_trans_payment`, `idx_payment_trans_student (student_id,date DESC)`, `idx_payment_trans_payment_session (payment_id,session_date)`, `idx_payment_trans_student_session (student_id,session_date)`, `idx_payment_trans_date`.

### 2.7 `notes`

`id PK`, `type`, `target_id`, `content`, `color`, `is_pinned`, `category`, `reminder_enabled`, `reminder_time`, `reminder_timing_type`, `reminder_group_id`, `created_at`, `updated_at`.

الفهارس: `idx_notes_target (type,target_id)`, `idx_notes_pinned_created`.
> حقول `reminder_*` موجودة في المخطط لكنها غير مستخدمة في الواجهة (NOTE-02).

### 2.8 `app_lock` (صف واحد)

`app_lock`: `id INTEGER PK CHECK(id=1)`, `is_locked`, `lock_type`, `pin_hash`, `salt`, `use_biometric`, `security_question`, `security_answer`, `security_answer_hash`, `last_unlocked`.

> `security_answer` نص صريح بجانب `security_answer_hash` (SEC-xx). لا تحفظ PIN خامًا.

### 2.9 `activity_logs`

`id PK`, `action_type`, `title`, `description`, `entity_id`, `entity_type`, `extra_data` (JSON), `created_at`.
الفهارس: `idx_activity_logs_created (created_at DESC)`, `idx_activity_logs_entity (entity_type,entity_id)`.

### 2.10 `expenses`

`id PK`, `title`, `amount REAL`, `category` (other/salary/books/...), `group_id`, `group_name`, `date TEXT`, `notes`, `created_at`.
الفهارس: `idx_expenses_date (date DESC)`, `idx_expenses_category`.

### 2.11 `pdf_exams`

`id PK`, `title`, `subject`, `grade`, `exam_date`, `question_count`, `data TEXT` (JSON الامتحان كاملًا), `created_at INTEGER`, `updated_at INTEGER`.
الفهرس: `idx_pdf_exams_updated (updated_at DESC)`.

### 2.12 `expense_categories` — تصنيفات المصروفات المخصصة (أضيف في DB v5)

`id INTEGER PK AUTOINCREMENT`, `name TEXT UNIQUE NOT NULL`, `created_at TEXT`.
الفهرس: `idx_expense_categories_name UNIQUE (name)`.

> تُرحَّل القيم القديمة من `SharedPreferences` (`custom_expense_categories_v1`) تلقائيًا لمرة واحدة عند أول قراءة عبر `ExpenseRepository.getCustomCategories()`.

## 3. العلاقات

```
groups 1 ──< students (students.group_id)
groups 1 ──< exams (exams.group_id)
groups 1 ──< attendance (attendance.group_id)
students 1 ──< attendance (attendance.student_id)
students 1 ──< exam_results (exam_results.student_id)
exams 1 ──< exam_results (exam_results.exam_id)
students 1 ──< payments (payments.student_id)
groups 1 ──< payments (payments.group_id)
payments 1 ──< payment_transactions (payment_transactions.payment_id)
```

لا توجد `ON DELETE CASCADE`؛ الحذف النهائي يحتاج ترتيبًا يدويًا أو يفشل بقيد FK (STU-03/EXM-04).

## 4. استعلامات حرجة يجب الحفاظ على أدائها

| الاستعلام | المكان | ملاحظة |
|---|---|---|
| حضور مجموعة في يوم | `AttendanceRepository.getByGroupAndDate` | فهرس `(group_id,date)` |
| سجل طالب في يوم | `getByStudentAndDate` | مقارنة `date = ? OR date LIKE 'YYYY-MM-DD%'` |
| ملخص الجلسات | `getAttendanceSessionsSummary` | SQL تجميعي raw |
| غياب الأسبوع | `getAbsenceCountThisWeek` | يقرأ الأسبوع الحالي |
| نتائج امتحان | `ExamRepository.getResultsForExam` | فهرس `exam_id` |
| تاريخ امتحانات طالب | `getStudentExamHistory` | JOIN exams/results |
| دفع طالب لشهر | `PaymentRepository.getByStudentGroupMonth` | يستخدم قيد UNIQUE |
| تسجيل دفعة + معاملة | `recordTransaction` | داخل transaction مع حارس التكرار (FIN-01) |
| معاملات اليوم | `getTodayTransactions` | تاريخ ISO |
| ملخص شهري | `getMonthlySummary` | SUM على payments |
| غير الدافعين | `getUnpaidStudentIds` | NOT IN/LEFT JOIN |
| إحصائيات الرئيسية | `HomeProvider` | N+1 معروف (HOME-06) |

## 5. الترحيلات (v1 → v5)

`_runSafeMigrations` و`_stripLegacyProfileColumnsFallback` تحافظ على توافق القواعد القديمة دون فقدان بيانات:

- `groups`: `session_price`, `whatsapp_link`, `online_platform`, `online_meeting_url`, `subject`, `payment_mode`, `grade`, `color_value`, `notes`.
- `attendance`: `recitation_points`, `homework_status`, `recitation_rating`, `participation`, `exam_score`.
- `students`: حقول الخصم والأخ والملاحظة الخاصة و`payment_mode`.
- `payment_transactions`: إضافة عمود `session_date` (DB v4) وفهارس `(payment_id, session_date)` و`(student_id, session_date)`.
- `expense_categories`: إنشاء جدول التصنيفات المخصصة وفهرس `idx_expense_categories_name` (DB v5)، مع ترحيل تلقائي لمرة واحدة من `SharedPreferences` (`custom_expense_categories_v1`).
- `notes`: إنشاء الجدول إن لم يوجد + ترحيل `student_notes` القديم.
- إنشاء الجداول النشطة إن لم توجد (`activity_logs`, `payment_transactions`, `trash`, `expenses`, `expense_categories`, `pdf_exams`).
- **إزالة الجداول المهجورة في v3:** إسقاط `profiles`, `auto_backup`, `announcements`, `news_items`, `notifications`, `smart_alert_states` وفهارسها، وحذف عمود `profile_id` من `groups`, `students`, `notes`, `trash`.
- `_reconcileAttendanceDuplicates`: دمج سجلات الحضور المكررة قبل فرض القيد الفريد.
- حذف عناصر `trash` الأقدم من 30 يومًا عند كل فتح.

## 6. قواعد تعديل المخطط

1. ارفع `AppConstants.dbVersion` عند أي تغيير غير إضافي.
2. استخدم `ALTER TABLE ADD COLUMN` الآمن فقط (`_addColumnIfNotExists`).
3. أضف فهرسًا لأي عمود جديد في `WHERE`/`JOIN`/`ORDER BY`.
4. اختبر على قاعدة قديمة وعلى قاعدة جديدة (`onCreate` + `onUpgrade`).
5. حدّث هذا الملف + `AGENTS.md` إن لزم.
