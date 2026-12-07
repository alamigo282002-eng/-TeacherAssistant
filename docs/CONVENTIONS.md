# CONVENTIONS — Tutorly

> قواعد عملية مستقاة من الكود الحالي. الهدف: أي تعديل جديد يشبه الكود الموجود ولا يخالفه.
> اقرأ `AGENTS.md` أولًا.

## 1. التسمية والملفات

| العنصر | القاعدة | مثال |
|---|---|---|
| ملفات Dart | `snake_case` | `add_edit_group_screen.dart` |
| الشاشات | `<Feature>Screen` في `features/<feature>/` | `GroupsScreen` |
| Provider | `<Feature>Provider extends ChangeNotifier` | `FinanceProvider` |
| Repository | `<Entity>Repository` في `data/repositories/` | `PaymentRepository` |
| النماذج | `<Entity>Model` / `<Entity>Result` | `StudentModel` |
| جداول/أعمدة SQL | `snake_case` جمع للجداول | `payment_transactions.payment_id` |
| ثوابت الجداول | `AppConstants.tableX` | `AppConstants.tableStudents` |
| مفاتيح الإعدادات | `pref...` | `prefGeminiApiKey` |
| الأنواع/الحالات | نصوص ثابتة بالعربية كما في DB | «نشط»، «حاضر»، «لم يدفع» |

- لا اختصارات غامضة في أسماء عامة؛ الاختصار مقبول داخل الميزة (`grp`, `stu` في متغيرات محلية فقط).
- الملفات المولّدة (`*.g.dart`, `*.freezed.dart`) لا تُعدّل يدويًا.

## 2. الطبقات والاعتماديات

```
Screen/Widget  →  Provider  →  Repository  →  DatabaseHelper
```

1. **ممنوع SQL في الشاشات.** الاستثناء الوحيد القائم: `attendance_reports_screen.dart` (دين تقني معروف).
2. Provider لا يستورد `material.dart` لأجل الواجهة، ولا يعرف `BuildContext`.
3. Repository لا يستخدم `BuildContext`، ويعيد نماذج لا `Map` (إلا للتقارير التجميعية).
4. `DatabaseHelper` للمخطط/الترحيل/الفهارس فقط.
5. الاعتماد يُحقن من `lib/app.dart` — لا `new Repository()` داخل شاشة.

## 3. إدارة الحالة

- `context.watch<T>()` داخل `build`، و`context.read<T>()` داخل الأحداث.
- لا تنشئ Provider/Controller داخل `build`.
- `ChangeNotifier` يجب أن يستدعي `notifyListeners()` بعد تغيير حالة مرئية فقط.
- `await` ثم `setState` ⇐ افحص `mounted` دائمًا.
- العمليات الطويلة تعرض حالة `loading` و`error` صريحة، ولا تفترض النجاح.
- `IndexedStack` يعني أن كل التابات حيّة: لا تعتمد على `initState` وحده لتحديث البيانات عند العودة.

## 4. الثيم والألوان

- المصدر: `lib/core/theme/app_theme.dart` (`AppColors`, `AppTheme`).
- الوضع الفاتح: خلفية بيج `#F3EBD6`، كروت `#FAF6EA`، أساسي أخضر `#1A422F`.
- الوضع الداكن: خلفية `#0A1410`، كروت `#151F1B`، أساسي زمردي `#10B981`.
- لا تكتب ألوانًا hex داخل الشاشات؛ استخدم `AppColors` أو `context.customColors` / `Theme.of(context)`.
- الحالات: أحمر `lightRed/darkRed`، برتقالي `lightOrange/darkOrange`، أخضر `secondary`.
- الوضع المخصص: `SettingsProvider` + `ThemePreset` + `customColors` — أي لون جديد يجب أن يمر من هناك.
- الأيقونات: `AppIcons.get(AppIconKey.x, style: ..., overrides: ...)` — لا تستورد حزمة أيقونات مباشرة في شاشة.

## 5. الخطوط والنصوص

- الخط الافتراضي `tajawal` (Google Fonts)، والعناوين قد تستخدم `Changa` عبر `SettingsProvider`.
- النصوص العربية أولًا؛ الأرقام تُعرض عبر `intl` بـ `ar_EG` (`date_helper.dart`, `arabic_numbers.dart`).
- `AppStrings` موجود لكنه شبه غير مستخدم (SET-02). عند إضافة نص متكرر ضعه في مصدر مشترك بدل نسخه.
- لا تخلط عربي/إنجليزي في نفس الجملة دون مسافة واضحة؛ الكود التقني يبقى LTR داخل `code`.
- النصوص الطويلة تُلتف (`softWrap`) ولا تُقصّ في أزرار أو كروت.

## 6. RTL والتصميم المتجاوب

1. التطبيق RTL افتراضيًا؛ لا تستخدم `left/right` الثابتة، استخدم `start/end`.
2. `Directionality` و`TextDirection.rtl` مضبوطان من الجذر — لا تعيد ضبطهما إلا لعنصر LTR (مسار ملف/تاريخ ISO).
3. اختبر على عرض ≤ 360dp: الكروت، صفوف المالية، والجداول.
4. المسافات الشائعة: حشو أفقي 16، فواصل 8/12/14، زوايا 12–24.
5. لا تعتمد على `MediaQuery.size` وحدها؛ استخدم `LayoutBuilder` عند الحاجة.
6. الأيقونات والصور تحتاج `semanticLabel` عند غياب نص بديل.

## 7. الأرقام والتواريخ والمال

- خزّن التواريخ ISO-8601 (`toIso8601String()`)، واعرضها منسّقة.
- `attendance.date`: يُقارن بـ `LIKE 'YYYY-MM-DD%'` — لا تغيّر صيغة التخزين دون ترحيل.
- `notifications` و`pdf_exams` تستخدم epoch (ms/ثوانٍ) — لا تخلطها مع ISO.
- المال: احسب بـ `double` عبر `FinanceCalculator`، ولا تكرر معادلات الاستحقاق (FIN-07).
- `parseAmount` يفهم الفاصلة العشرية فقط؛ لا تعتمد عليه لأرقام بها فواصل ألفية (FIN-05).
- لا تستخدم `DateTime.now()` داخل حسابات اختبارية؛ مرّر التاريخ كوسيط.

## 8. الأخطاء والتسجيل

- استخدم `AppLogger.i/w/e` بدل `print`.
- لا `catch (_) {}` صامت في مسار كتابة بيانات؛ ارفع الخطأ أو أبلغ المستخدم.
- رسائل المستخدم عربية وقابلة للفعل: «تعذر الحفظ، حاول مرة أخرى» — وليست stack trace.
- العمليات الحرجة (حفظ/حذف/استعادة) تُظهر نجاحًا **بعد** تأكيد النتيجة من البيانات، لا بعد استدعاء الدالة فقط (GRP-03, NOTE-01).
- التخزين الحساس: لا تكتب PIN/مفتاح API نصًا صريحًا؛ استخدم `security_helper.dart`.

## 9. قاعدة البيانات

- كل كتابة عبر Repository، وكل عملية متعددة الخطوات داخل `transaction`.
- الترحيلات آمنة فقط (`_addColumnIfNotExists`) + فهرس للعمود الجديد.
- القيود الحالية: `attendance UNIQUE(student_id,date)`, `payments UNIQUE(student_id,group_id,month,year)`.
- التفاصيل: `docs/DATABASE_SCHEMA.md`.

## 10. الاختبارات

- 54 ملف اختبار في `test/`؛ اختبارات Repository/Provider تستخدم `DatabaseHelper.setMockDatabase` أو `sqflite_common_ffi` حيث يناسب.
- التطبيق يعمل بوضع Offline-First دون Firebase؛ أي خدمة سحابية إضافية يجب أن تكون اختيارية وغير حاجزة.
- أي إصلاح منطقي مالي/حضور/امتحانات يحتاج اختبارًا يعيد إنتاج الخطأ أولًا.
- شغّل `C:\flutter\bin\flutter.bat test` قبل الإنهاء ووثّق أي فشل قائم.

## 11. Git والتغييرات

- رسائل commit بالإنجليزية، وصفية، بصيغة الأمر: `Fix duplicate payment transaction on resave`.
- لا تخلط إصلاحًا وظيفيًا مع إعادة تنسيق واسعة في نفس الـ commit.
- لا ترفع keystore أو `google-services.json` أو نسخ DB.
- راجع `docs/KNOWN-ISSUES.md` قبل العمل على خطأ معروف لتجنب تكرار الحلول.

## 12. معايير الأصالة ومنع التشويه البصري (Native Polish & Anti-AI-Slop Rules)

تُطبّق هذه المعايير الصارمة إلزاميًا على جميع الشاشات والكروت والمكونات (راجع تفصيلاً: `DESIGN_SYSTEM.md`):

1. **No Bordered Colored Pills (منع كبسولات البادج المؤطرة والفاقعة):**
   لا تُغلّف حالات العناصر أو النصوص في كبسولات فاقعة (Neon/Mint) بحدود ملونة تشبه قوالب الـ AI. استخدم مؤشرات نقطية هادئة في السطر (`6px` primary/semantic dot + نص بخط `12sp` وسمك متوسط) أو خلفيات لونية هادئة جدًا بدون حدود (`<= 10%` opacity).

2. **No Pill Overload (منع تراكم الرقائق والصناديق):**
   اجمع البيانات الوصفية الثانوية (المادة، النوع، السعر، المكان) في سطر نصي انسيابي واحد مفصول بنقاط هادئة (`·`)، بدل تحويل كل كلمة لصندوق أو رقاقة مستقلة.

3. **Unboxed Header Actions (أيقونات رأس الشاشة بدون صناديق):**
   أزرار الإجراءات الثانوية في أعلى الشاشات (ترتيب، تحديد متعدد، أرشيف، فلتر) تكون أزرار أيقونات خفيفة بدون حدود (`40x40px` touch target) وبأيقونة هادئة على سطح الـ Scaffold مباشرة دون صناديق بيضاء أو حدود مؤطرة.

4. **Clean Scroll Separation (فصل التمرير وحماية الحواف من القص):**
   الهيدر الثابت/شريط البحث فوق القوائم يجب أن يحتوي حشوًا سفليًا مصمتًا (`10–12px`) بلون الـ Scaffold وفاصلًا شعريًا ناعمًا `1px` (`alpha ~0.5`) يظهر **فقط أثناء التمرير (`offset > 2`)**، مع إعطاء القائمة حشوًا علويًا (`top: 6–8px`) لتنزلق البطاقات بسلاسة خلف الهيدر.

5. **Context-Aware Card Actions (أزرار فوتر ذكية وسياقية):**
   تجنّب وضع أزرار رمادية ثقيلة ومكررة على كل كارت. الأزرار الثانوية (واتساب، مالية) تكون خفيفة وبدون حدود ثقيلة. أزرار الإجراء الأساسي (مثل «تحضير») تتمتع بتمييز سياقي: تعبئة زمردية أساسية (`alpha ~0.10`) للحصص المستحقة اليوم، تعبئة محايدة خفيفة لغير جلسات اليوم، ومظهر شبحي خافت (`opacity ~0.55`) للمجموعات الفارغة بدون طلاب.

6. **Strict Arabic Typography & Numerals (الأرقام واللغة العربية السليمة):**
   استخدم الأرقام المشرقية حصريًا (٠١٢٣٤٥٦٧٨٩) عبر `ArabicNumbers.convert` و `ArabicNumbers.formatTime12`. التزم بالصياغة النحوية الدقيقة للمفرد والمثنى والجمع (`مجموعة واحدة` / `مجموعتان` / `٣ مجموعات` / `١١ مجموعة` و `بدون طلاب` / `طالب واحد` / `طالبان` / `٣ طلاب` / `١١ طالب`).
