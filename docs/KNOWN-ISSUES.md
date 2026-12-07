# KNOWN-ISSUES — Tutorly

> لقطة من تدقيق 2026-11-04. **64 ملاحظة مفتوحة + 8 مُغلقة أو مُزالة** (FIN-01 · FIN-02 · GRP-01 · ATT-02 · SET-01 · ونظام الإشعارات NOT-01..04؛ انظر §17).
> المرجع الكامل (وصف/حل/مخاطر/بديل): `App-Audit-Report.md` القسم 5.
> **خطة التنفيذ المرتّبة بالأولوية** (ما يمكن إضافته وما يمكن تعديله، مع معايير قبول لكل بند): `docs/ROADMAP.md` — ونسخة PDF للعرض/الطباعة: `docs/ROADMAP.pdf` (تُولَّد من `docs/pdf_build/`).

## 1. كيف تستخدم هذا الملف

- قبل بدء مهمة: ابحث عن رقم الملاحظة (مثل `FIN-01`) هنا.
- عند إغلاق مشكلة: احذف صفها أو انقلها إلى «مغلقة» مع الـ commit.
- الأولوية: **عالية** = تمنع الاستخدام/تفقد بيانات أو أمان؛ **متوسطة** = خطأ وظيفي محتمل؛ **منخفضة** = تجربة/نظافة كود.
- «محتاج تحقق» = لم نتمكن من تأكيدها بتشغيل فعلي.

## 2. أعلى 10 أولويات

| # | الملاحظة | الأثر | المكان |
|---|---|---|---|
| 1 | ~~**ARCH-07** كل الكتابات تفشل دون تهيئة Firebase~~ ✅ أُزيلت Firebase/CloudSync بالكامل 2026-11-26 | فقدان كل إدخال جديد على جهاز بلا إنترنت/Play Services | أُزيلت `cloud_sync_service.dart` وحزم Firebase نهائيًا |
| 2 | ~~**SEC-04** Release موقّع بمفتاح debug~~ ✅ مُغلقة 2026-12-07 (توقيع `release` عبر `android/key.properties`) | توقيع مستقل للـ Debug والـ Release دون أسرار في المصدر | `android/app/build.gradle.kts` |
| 3 | ~~**SEC-01/02** مفاتيح Gemini في الكود~~ ✅ أُخرجت المفاتيح النصية 2026-12-07 (`--dart-define` / مفتاح المستخدم؛ والوسيط السحابي لاحقًا) | منع تسريب المفاتيح في المصدر وGit | `lib/core/constants/app_constants.dart` |
| 4 | ~~**GRP-01** مسح `grade` عند تعديل المجموعة~~ ✅ مُغلقة 2026-11-16 | أُزيل حقل الصف ولون المجموعة بالكامل بناءً على طلب المعلم | `group_model.dart` · `add_edit_group_screen.dart` |
| 5 | ~~**FIN-01** سداد مكرر عند إعادة الحفظ~~ ✅ مُغلقة 2026-11-13 | أرقام مالية خاطئة | `finance_provider.dart` + `payment_repository.dart` |
| 6 | ~~**FIN-02** تقرير مالي يستعلم عمودًا غير موجود~~ ✅ مُغلقة 2026-11-16 | تقرير فارغ/خطأ مخفي | `attendance_reports_screen.dart:730-738` |
| 7 | ~~**FIN-03** انهيار PDF بلا امتحانات~~ ✅ مُغلقة (تحقق آمن من `exams` مع fallback `'امتحان محذوف'`) | تعطل توليد التقرير | `finance_pdf_service.dart:376-390` |
| 8 | ~~**NOT-01** منطقة زمنية غير IANA~~ ✅ أُزيل نظام الإشعارات بالكامل 2026-11-16 | إشعارات في وقت خاطئ | `notification_service.dart:71-75` |
| 9 | ~~**EXM-01** نقاط مكررة~~ ✅ مُغلقة 2026-11-16 (وبقيت مراجعة معادلة **EXM-03**) | رصيد طلاب غير صحيح | `exam_marks_screen.dart:641-661` |
| 10 | **QZ-01** الخيار الأول صحيح دائمًا | نتائج اختبارات أونلاين خاطئة | `pdf_mcq_extractor_service.dart:235-242` |

## 3. الأمان والخصوصية (9)

| ID | الملاحظة | الأولوية | الثقة |
|---|---|---|---|
| SEC-01 | ~~مفاتيح Gemini API داخل الكود~~ ✅ أُخرجت 2026-12-07 (`String.fromEnvironment`) | — | — |
| SEC-02 | مفتاح المستخدم لا يُحترم (حاليًا يتقدّم في `SettingsProvider`، والباقي نقل الطلب للوسيط الخادم مع الاشتراكات) | متوسطة | متأكد |
| SEC-03 | ~~سياسة الخصوصية تنفي الإرسال السحابي~~ ✅ محدّثة 2026-11-26 | — | — |
| SEC-04 | ~~توقيع Release بمفتاح debug~~ ✅ مُغلقة 2026-12-07 (`key.properties`) | — | — |
| SEC-05 | PIN بـ SHA-256 مرة واحدة | متوسطة | متأكد |
| SEC-06 | ~~تشفير نسخ بلا MAC وKDF بسيط~~ ✅ أُزيل النسخ الاحتياطي 2026-11-26 | — | — |
| SEC-07 | ترحيل Salt قد يقفل المستخدم | عالية | محتاج تحقق |
| SEC-08 | Worker بلا مصادقة | عالية | متأكد |
| SEC-09 | XSS محتمل في صفحة النتائج | عالية | محتاج تحقق |

## 4. البنية والبيانات (7)

| ID | الملاحظة | الأولوية | الثقة |
|---|---|---|---|
| ARCH-01 | ترحيل/فهرسة كل الجداول عند كل فتح | منخفضة | متأكد |
| ARCH-02 | ~~النسخ لا يشمل `pdf_exams`/`announcements`/`news_items`~~ ✅ أُزيل النسخ والمهجور 2026-11-26 | — | — |
| ARCH-03 | ~~الاستعادة تعيد تحميل 3 Providers فقط~~ ✅ أُزيل النسخ الاحتياطي 2026-11-26 | — | — |
| ARCH-04 | ~~الاستعادة تستبدل إعدادات القفل~~ ✅ أُزيل النسخ الاحتياطي 2026-11-26 | — | — |
| ARCH-05 | لا Crash Reporting | عالية | متأكد |
| ARCH-06 | منع تكرار السداد بالذاكرة فقط | منخفضة | ✅ جزئيًا — حارس داخل معاملة SQLite (FIN-01 مغلقة) |
| ARCH-07 | ~~الكتابة تفشل دون Firebase~~ ✅ أُزيلت Firebase/CloudSync 2026-11-26 | — | — |

## 5. الرئيسية والتنقل (7)

HOME-01 Hero tags مكررة (عالية، محتاج تحقق) · HOME-02 بناء التابات مقدمًا (متوسطة) · HOME-03 Pull-to-refresh فوري (منخفضة) · HOME-04 مسح نص الملاحظة (منخفضة) · HOME-05 ساعة كل ثانية (منخفضة) · HOME-06 N+1 (متوسطة) · SHELL-01 القفل يستبدل الشجرة (متوسطة).

## 6. المجموعات (4)

~~GRP-01 مسح grade (عالية)~~ ✅ أُزيل حقل الصف واللون وتوحد المظهر 2026-11-16 · GRP-02 سعر 8 جلسات (عالية) · GRP-03 حذف يظهر كنجاح (عالية) · GRP-04 إلغاء الحصة يؤثر على الإحصاءات (متوسطة).

## 7. الطلاب (5)

STU-01 تحقق الهاتف (منخفضة) · STU-02 خصم الأخ (متوسطة) · ~~STU-03 حذف نهائي مع FK~~ ✅ أُغلقت 2026-11-26 (حذف هرمي آمن داخل transaction للطالب والمجموعة والسلة) · STU-04 اتجاه ترتيب النقاط (منخفضة) · STU-05 مدفوعات بعد النقل (منخفضة).

## 8. الحضور (5)

ATT-01 سباق الحفظ التلقائي (متوسطة) · ~~ATT-02 أربع واجهات غير مستخدمة~~ ✅ مُغلقة 2026-11-18 · ~~ATT-03 ثابت قفل 24 ساعة غير مستخدم~~ ✅ أُزيل الثابت الميت · ATT-04 «معذور/تخطي» غير واضح (متوسطة) · ATT-05 الكونفيتي (منخفضة).

## 9. الامتحانات والشهادات (6)

EXM-01 نقاط عند كل حفظ وسجل نشاط مكرر (عالية) — ✅ **مُغلقة 2026-11-16** (احتساب فارق النقاط delta + منع تكرار سجل النشاطات لنفس الامتحان وتنظيف السجلات التاريخية) · EXM-02 درجات فارغة لا تُحذف (متوسطة) · EXM-03 معادلة النقاط (عالية) · ~~EXM-04 نتائج يتيمة عند الحذف~~ ✅ أُغلقت 2026-11-26 (حذف `exam_results` في `ExamRepository.delete` و`GroupRepository.softDelete` و`TrashRepository.deletePermanently`) · CERT-01 QR بلا رابط تحقق (متوسطة) · CERT-02 تجاوز الصفحة (منخفضة).

## 10. المالية (7)

FIN-01 معاملة مكررة (عالية) — ✅ **مُغلقة 2026-11-13** (انظر §17) · FIN-02 عمود غير موجود (عالية) — ✅ **مُغلقة 2026-11-16** (استعلام INNER JOIN مع payments) · ~~FIN-03 انهيار PDF (عالية)~~ ✅ مُغلقة (تحقق آمن في `finance_pdf_service.dart:376-390`) · FIN-04 «لكل جلسة» بلا توزيع (متوسطة، كبير) · FIN-05 parseAmount (متوسطة) · ~~FIN-06 المتأخرات (متوسطة)~~ ✅ **مُغلقة 2026-12-01** (انظر §17) · FIN-07 منطق مكرر (متوسطة).

## 11. الملاحظات والتقارير والجدول (4)

NOTE-01 فشل حفظ صامت (متوسطة) · NOTE-02 حقول تذكير غير مستخدمة (متوسطة) · RPT-01 تحميل بلا ترقيم (متوسطة) · SCH-01 لا كشف تعارض (منخفضة).

## 12. الإشعارات (4)

✅ **أُزيل نظام الإشعارات بالكامل من التطبيق 2026-11-16** (حذف الحزم والصلاحيات والخدمات لتبسيط التطبيق وأداء أعلى):
NOT-01 منطقة زمنية · NOT-02 hashCode كمعرّف · NOT-03 «نهاية اليوم» غير مسجلة · NOT-04 تنبيهات متأخرة بلا منع تكرار.

## 13. الإعدادات والمصادقة (5)

~~SET-01 شاشة ثيم ميتة (منخفضة)~~ ✅ **أُحييت 2026-11-13** (MOD-31) · SET-02 AppStrings غير مستخدم (منخفضة، كبير) · SET-03 خط النظام مقيّد 1.25 (متوسطة) · ~~SET-04 دمج سحابي بلا سياسة تعارض~~ ✅ أُزيلت السحابة 2026-11-26 · ~~AUTH-01 لا حذف حساب~~ ✅ أُزيل تسجيل الدخول 2026-11-26.

> **تحديث 2026-11-26:** أُزيلت Firebase Auth/Firestore و`CloudSyncService` و`AuthProvider` و`AuthRepository` و`BackupService` و`BackupEncryptionHelper` و`PaymentAuditService` والجداول المهجورة (`profiles`, `auto_backup`, `announcements`, `news_items`, `notifications`, `smart_alert_states`) وعمود `profile_id` بالكامل مع ترقية المخطط إلى DB v3.

## 14. PDF / AI / أونلاين (9)

PDF-01 حفظ في dispose (متوسطة) · PDF-02 لا إصدار للكاش (متوسطة) · PDF-03 fallback خطوط tofu (منخفضة) · PDF-04 نشر غير Idempotent (عالية) · PDF-05 حذف يُبلغ نجاحًا كاذبًا (منخفضة) · QZ-01 الخيار الأول دائمًا صحيح (عالية) · ~~QZ-02 مطابقة أسماء بـ contains~~ ✅ أُغلقت 2026-11-26 (مطابقة بـ `studentId` والاسم التام الفريد) · AI-01 أسماء النماذج (متوسطة) · AI-02 لا maxOutputTokens (متوسطة).

## 15. كود ميت مرشح (تحقق قبل الحذف)

| العنصر | الدليل | الحالة |
|---|---|---|
| `theme_customization_screen.dart` | كان بلا استدعاء في `lib/` | ✅ **أُحييت 2026-11-13** — رُبطت بالإعدادات (نظام الثيم حيّ وواجهته مفقودة) — MOD-31 |
| `attendance/widgets/attendance_*_view.dart` (4) | كان غير مستخدم / متفرع | ✅ **حُذفت 2026-11-18** بناءً على طلب المعلم باعتماد واجهة واحدة فقط (بطاقات المتابعة) وحذف الـ 4 واجهات الأخرى بالكامل وتحديث اختبار الانحدار — MOD-30 |
| `login_screen.dart` | لا استدعاء مباشر؛ تعليق فقط في `splash_screen.dart` | ✅ **حُذفت 2026-11-16** مع توثيق واختبار انحدار (MOD-31) |
| `auth_sync_screen.dart` | كان يُفتح من `login_screen.dart` فقط (سلسلة ميتة) | ✅ **حُذفت 2026-11-16** مع توثيق واختبار انحدار (MOD-31) |
| `settings/teacher_subjects_screen.dart` | كان يُفتح من كارت المعلم، وأُزيل | ✅ **حُذفت 2026-11-16** مع توثيق واختبار انحدار (MOD-31) |
| `reports/screens/exam_preview_screen.dart` · `reports/services/ai_exam_service.dart` | يُستوردان من `exam_service_order_screen.dart` فقط | ✅ **حُذفت 2026-11-16** مع توثيق واختبار انحدار (MOD-31) |
| `teacher_card_screen.dart` | كان يُفتح من شاشة التقارير | ✅ **حُذفت 2026-11-16** بناءً على طلب المعلم بإلغاء ميزة كارت المعلم بالكامل مع توثيق واختبار انحدار |
| `exam_service_order_screen.dart` | لا استدعاء في `lib/` | ✅ **حُذفت 2026-11-16** مع توثيق واختبار انحدار (MOD-31) |
| `previous_themes_backup.dart` · `ai_exam_prompt_builder.dart` · `exam_pdf_renderer.dart` · `generated_exam_model.dart` · `educational_pattern_background.dart` · `specialties_bottom_sheet.dart` | لا استدعاء في `lib/` + حقول ميتة في `SettingsProvider`/`AppConstants` | ✅ **حُذفت ونُظّفت في حزمة تنظيف الملفات (المرحلة 1)** مع تحديث `dead_code_regression_test.dart` |

> لا تحذف أي عنصر قبل grep على: Imports + أسماء نصية/مسارات + `assets` + Android XML + Worker.
>
> **تحديث 2026-11-16 (MOD-31):** تم حذف الملفات الميتة بالكامل (5,893 سطر، بما فيها كارت المعلم والملفات الستة السابقة) بعد التأكد من عدم استخدامها، وتحديث اختبار `test/dead_code_regression_test.dart` ليؤكد حذفها التام وعدم عودة استيرادها، وتحليل الكود بصفر أخطاء.

## 16. حالة الاختبارات والتحليل

- `C:\flutter\bin\flutter.bat test --no-pub --reporter compact` (**2026-12-07 — بعد إخراج مفاتيح Gemini النصية والمرحلة 3**): **288 ناجح / 0 فاشل** عبر 54 ملف اختبار (Exit 0).
- `C:\flutter\bin\flutter.bat analyze --no-pub`: تعلّق لأكثر من 95 ثانية في بيئة التطوير الحالية (لم يكتمل).
- المرجع التاريخي وقت التدقيق (2026-11-04): كان `134 ناجح / 26 فاشل (23 ARCH-07)` و`26 ملاحظة تحليل`.

---

## 17. ملاحظات مُغلقة ✅

| ID | التاريخ | سبب الإغلاق | الدليل |
|---|---|---|---|
| **FIN-01** | 2026-11-13 | **المعاملة المالية المكررة.** كان `setPaymentExact` يكتب حركة جديدة بقيمة المبلغ كاملًا عند `delta == 0` (إعادة الحفظ بنفس المبلغ)، فتتضاعف مبالغ `payment_transactions` بينما `payments` يبقى صحيحًا. أُصلح في مستويين: (1) **الواجهة/Provider** — الحركة = الفرق فقط، ونتيجة صريحة `PaymentSaveResult` للواجهة؛ (2) **قاعدة البيانات** — `recordTransaction` يحسب الفرق من الرصيد المخزَّن **داخل معاملة SQLite** ولا يكتب حركة إلا إذا تغيّر الرصيد (شرط FIN-01 في `.claude/skills/fix-from-report/SKILL.md`: لا اعتماد على منعٍ في الذاكرة فقط). | `lib/features/finance/finance_provider.dart` · `lib/data/repositories/payment_repository.dart` · `lib/features/finance/subscriptions_screen.dart` — الاختبارات: `test/repro_fin01_duplicate_payment_test.dart` (كان يفشل `Actual: <2>` → الآن ناجح) و`test/finance_payment_idempotency_test.dart` (جديد). التفاصيل في `docs/ROADMAP.md` (MOD-05) |
| **ATT-02** (مع MOD-30) | 2026-11-18 | **حسم واجهات الحضور واعتماد واجهة واحدة.** بناءً على طلب المعلم («انا عاوز واجهة واحدة فقط: بطاقات المتابعة بس الباقي احذفه من الكود»)، تم اعتماد واجهة «بطاقات المتابعة اليومية» كواجهة وحيدة مباشرة لشاشة الحضور، وحذف الواجهات الأربع الأخرى كلياً من المشروع (`attendance_matrix_table_view.dart`، `attendance_bulk_view.dart`، `attendance_quick_grid_view.dart`، `attendance_card_swipe_view.dart` — ≈1,711 سطر كود ميت)، وحذف مبدّل أوضاع العرض من `attendance_screen.dart`. | `lib/features/attendance/attendance_screen.dart` — الاختبارات: `test/dead_code_regression_test.dart` (ناجح 8/8). التفاصيل في `docs/ROADMAP.md` (MOD-30). |
| **SET-01** (مع MOD-31) | 2026-11-13 | **شاشة تخصيص المظهر والأيقونات كانت غير قابلة للوصول.** نظام الثيم (`ThemePreset` + `AppIconStyle`) مُطبَّق في التطبيق فعليًا (`app.dart` · `main_shell.dart`) لكن لا توجد واجهة لاختياره. **أُحييت الشاشة ورُبطت بالإعدادات** ⇒不再是 كودًا ميتًا، والمعلم يستطيع تخصيص ألوانه وأيقوناته. | `lib/features/settings/settings_screen.dart` + `lib/features/settings/theme_customization_screen.dart` — التفاصيل في `docs/ROADMAP.md` (MOD-31) |
| **FIN-02** | 2026-11-16 | **استعلام تقرير الحضور عن عمود غير موجود.** كان `attendance_reports_screen.dart` يستعلم عن `group_id` مباشرة في جدول `payment_transactions` وهو غير موجود فيه بل في جدول `payments`. تم تصحيحه عبر استعلام `INNER JOIN` يربط بين الجدولين بسلامة تامة. | `lib/features/reports/screens/attendance_reports_screen.dart` — اختبار: `test/repro_fin02_financial_report_query_test.dart` (نجح بالكامل). |
| **GRP-01** | 2026-11-16 | **إلغاء حقل الصف الدراسي ولون المجموعة بالكامل.** بناءً على طلب المعلم لتبسيط إعداد المجموعات وتوحيد هوية التطبيق البصرية، تم حذف اختيار اللون وحقل الصف الدراسي من نموذج المجموعة وشاشات الإضافة والتعديل والملف التعريفي والتقارير والصفحة الرئيسية مع الحفاظ على توافق قاعدة البيانات. | `lib/data/models/group_model.dart` · `lib/features/groups/add_edit_group_screen.dart` · `lib/features/groups/group_profile_screen.dart` · `lib/features/groups/groups_screen.dart` · `lib/features/home/widgets/home_today_groups_section.dart`. |
| **P0-2/3/4** | 2026-11-26 | **إغلاق أعطال سلامة البيانات (P0):** (أ) استبدال `OR` في `PaymentRepository` بـ `COALESCE(p.group_id, s.group_id)` لمنع ازدواج الصفوف وتضاعف الإحصاءات عند نقل الطالب، وتطبيق حارس FIN-01 ومطابقة `paymentId` داخل `bulkRecordTransactions`. (ب) حذف هرمي آمن داخل `GroupRepository.softDelete` و`StudentRepository.hardDelete` و`TrashRepository.deletePermanently` واستعادة شاملة في `TrashRepository.restore`. (ج) إضافة `studentId` إلى `QuizSubmission` و`QuizSubmissionMatcher` بلا `contains()`. | `lib/data/repositories/payment_repository.dart` · `lib/data/repositories/group_repository.dart` · `lib/data/repositories/trash_repository.dart` · `lib/data/database/database_helper.dart` · `lib/features/online_quiz/models/quiz_models.dart` · `lib/features/online_quiz/screens/quiz_details_screen.dart` |
| **FIN-06 (+ حزمة محاسبة المالية)** | 2026-12-01 | **إصلاح احتساب المتأخرات والمحصل التاريخي والتسوية الزمنية (FIFO):** (1) حفظ `totalCollected` التاريخي شاملًا الطلاب المؤرشفين والمجموعات المتوقفة/المنتهية مع `archivedOrPausedCollected` وإبقاء `totalExpected`/`totalRemaining` للطلاب النشطين فقط؛ (2) فصل وضع «تسجيل دفعة جديدة» التراكمي عن وضع «تعديل إجمالي سداد الشهر» مع دعم الأرقام العربية الهندية (`٠-٩`) واحتساب `totalDue` الفعلي لنظام الحصة؛ (3) تسوية المتأخرات تصاعديًا (FIFO) في معاملة SQLite واحدة عبر `settleStudentArrearsFIFO`؛ (4) عدم حجب الأشهر التي تحوي صف `total_due <= 0 && amount <= 0` واحتساب متأخرات نظام الحصة بدقة. | `lib/features/finance/finance_provider.dart` · `lib/data/repositories/payment_repository.dart` · `lib/features/finance/student_financial_details_screen.dart` — الاختبارات: `test/finance_accounting_integrity_test.dart` |
| **FIN-04 / حزمة ترقية نظام الماليات والحصص (Tasks 1–3)** | 2026-12-01 | **توحيد السجل الشهري + ترقية الدفع بالحصة + طرق الدفع والمتأخرات المجمّعة والتصنيفات (DB v4 → v5):** (1) توحيد منطق `effectiveDue` وشارات السجل الشهري مع الملخص وعدم تصفير `total_due` عند الإلغاء؛ (2) إصلاح تمرير خصم الطالب في `SessionPaymentScreen` (دفع وتراجع)، ترقية DB v4 (`session_date` + فهارس الحصة) لعزل الحركات حسب `(group_id, session_date)`، إضافة الدفع المخصص/الجزئي وحالة `مسدد (غائب)`، والربط المباشر من `AttendanceScreen` واشتقاق الحصص من الجدول (`days.length * 4`)؛ (3) تفعيل اختيار طريقة الدفع (`cash`/`vodafone_cash`/`instapay`/`bank_transfer`) عبر `PaymentMethodSelector` وفلترتها في `PaymentHistoryScreen`، إضافة استعلام مجمّع للمتأخرات السابقة (`getPriorArrearsByStudent`) وشارة قابلة للضغط في `SubscriptionsScreen`، توضيح أزرار `سداد الشهر` لنظام الحصة، وترحيل `custom_expense_categories_v1` إلى جدول SQLite `expense_categories` (DB v5). | `lib/features/finance/` · `lib/data/database/database_helper.dart` · `lib/data/repositories/payment_repository.dart` · `lib/data/repositories/expense_repository.dart` · `lib/features/attendance/` · `lib/features/groups/` — الاختبارات: `test/database_v2_migration_test.dart` · `test/subscriptions_and_session_payment_test.dart` · `test/finance_accounting_integrity_test.dart` · `test/attendance_screen_ui_test.dart` · `test/add_edit_group_screen_test.dart` |
| **حزمة تنظيف المستودع (Phase 1)** | 2026-12-06 | حذف الملفات والأصول غير المستخدمة ومخلفات التطوير في الجذر و`docs/` و`assets/`، حذف 6 ملفات ميتة في `lib/` وتنظيف `SettingsProvider`/`AppConstants` و`MockDataGenerator`، تصدير `PdfExamRepository` في `repositories.dart`، ونقل استعلام SQL من `attendance_reports_screen.dart` إلى `PaymentRepository.getDailyPositivePaidByStudent`. | `lib/data/repositories/repositories.dart` · `lib/data/repositories/payment_repository.dart` · `lib/features/reports/screens/attendance_reports_screen.dart` · `lib/features/settings/settings_provider.dart` · `lib/core/utils/mock_data_generator.dart` — الاختبارات: `test/dead_code_regression_test.dart` · `test/developer_testing_controls_test.dart` |
| **النسخ الاحتياطي المشفّر والاستعادة الشاملة (Phase 2)** | 2026-12-07 | بناء نظام النسخ الاحتياطي المحلي المشفّر (`PBKDF2-HMAC-SHA256` 100k + `AES-256-GCM` مع AAD) بصيغة `.tutorlybak` عبر `BackupCrypto` و`DatabaseHelper.exportAll/importAll` (13 جدول مستخدم بترتيب FK داخل transaction مع حماية `app_lock`) و`BackupRepository` (شاملًا `online_quiz_drafts_v1` وتفضيلات المعلم مع عزل الأسرار) و`LocalBackupService` (Isolate `compute` + حفظ/مشاركة) و`BackupScreen` (معاينة قبل الاستبدال + إعادة تحميل الـ 12 Provider وتصفير الكاش) وإصلاح التفاف `Material`/`Flexible` في `SettingsScreen` و`AppButton`. | `lib/core/utils/backup_crypto.dart` · `lib/data/database/database_helper.dart` · `lib/data/repositories/backup_repository.dart` · `lib/core/services/backup_manager.dart` · `lib/features/settings/backup_screen.dart` · `lib/features/settings/settings_screen.dart` — الاختبارات: `test/encrypted_backup_restore_test.dart` (`276/276`) |
| **النسخ السحابي المشفّر عبر Google Drive AppData (Phase 3)** | 2026-12-07 | إضافة المصادقة الاختيارية بحساب Google (`google_sign_in` 7.2.0 بنطاق `drive.appdata` فقط) عبر `GoogleAuthService` و`GoogleDriveBackupService` (`appDataFolder`، رفع multipart لملف `.tutorlybak` مشفّر محليًا مع احتفاظ بـ 5 نسخ وتجديد رمز 401 تلقائيًا) و`CloudBackupProvider` وربطها داخل `BackupScreen` و`SettingsScreen` و`ReportsScreen` و`OnboardingScreen` و`HomeScreen` و`PrivacyPolicyScreen`، وإضافة صفحة `docs/privacy-policy.html` وتهيئة عميل Web في `web/index.html`. | `lib/core/services/google_auth_service.dart` · `lib/core/services/google_drive_cloud_service.dart` · `lib/features/settings/cloud_backup_provider.dart` · `lib/features/settings/backup_screen.dart` · `lib/features/settings/settings_screen.dart` · `lib/features/reports/reports_screen.dart` · `lib/features/onboarding/onboarding_screen.dart` · `lib/features/home/home_screen.dart` · `docs/privacy-policy.html` — الاختبارات: `test/cloud_backup_drive_test.dart` (`287/287`) |
| **SEC-01 / تنظيف مفاتيح Gemini من المصدر** | 2026-12-07 | إزالة المفاتيح الثلاثة النصية من `AppConstants` واستبدالها بـ `String.fromEnvironment('GEMINI_API_KEY')` / `GEMINI_API_KEYS` (مع إخفاء أمثلة `docs/ROADMAP.md`/`ROADMAP.pdf` وحظر `secrets.json`/`dart_defines.json` في `.gitignore` وإضافة فحص انحدار في `dead_code_regression_test.dart`). | `lib/core/constants/app_constants.dart` · `.gitignore` · `test/dead_code_regression_test.dart` |

> **ملاحظة:** كان ARCH-06 («منع تكرار السداد بالذاكرة فقط») يتحقق — القفل `_pendingOperations` وحده لا يكفي. صار الآن له حارس على مستوى معاملة قاعدة البيانات في كلٍ من الدفع الفردي والجماعي.
