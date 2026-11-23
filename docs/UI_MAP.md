> DEPRECATED: stale and partly wrong. Use AI_UI_MAP.md.

# خريطة واجهات ومُعمارية تطبيق Tutorly (UI & Architecture Map)

---

## 1. الثيم والألوان والمكونات المشتركة (Theme, Colors & Shared UI Components)

### 1.1 ملفات الثيم ونظام الألوان والخطوط
* **نظام الألوان والثيم الرئيسي:** [`lib/core/theme/app_theme.dart`](file:///f:/New%20folder%20(2)/new/tutorly/lib/core/theme/app_theme.dart)
  * **الألوان الثابتة (`AppColors`):**
    * *Light Palette:* خلفية رئيسية `#F3EBD6`، كروت وحاويات `#FAF6EA`، لون أساسي داكن `#1A422F` (Forest Green)، لون تمييز/خطر `#C84B31` (Terracotta)، رمادي سطحي `#8A8778`.
    * *Dark Palette:* خلفية رئيسية `#0A1410`، كروت وحاويات `#14211B`، لون أساسي زمردي `#10B981` (Emerald)، لون تمييز/خطر `#F87171` (Crimson).
  * **امتداد الثيم المخصص (`CustomThemeColors` - `ThemeExtension`):**
    * يُدير ألوان عناصر التنقل غير المحددة، الحواف والحدود (`borderColor`, `dividerColor`)، تدرجات الهيدر (`headerGradientTop`, `headerGradientBottom`)، وألوان الرقائق التفاعلية (`chipBackground`, `chipActiveBackground`).
* **قوالب الثيم المعدة مسبقًا:** [`lib/core/theme/theme_preset.dart`](file:///f:/New%20folder%20(2)/new/tutorly/lib/core/theme/theme_preset.dart)
  * يتضمن 4 قوالب: `emerald` (الأخضر الكلاسيكي - الافتراضي)، `sapphire` (الأزرق النيلي)، `amethyst` (البنفسجي)، `ruby` (العقيق/الياقوت).
* **أنماط الأيقونات:** [`lib/core/theme/app_icon_style.dart`](file:///f:/New%20folder%20(2)/new/tutorly/lib/core/theme/app_icon_style.dart)
  * يدعم 4 أنماط أيقونات قابلة للتغيير من الإعدادات: `solarOutline`, `solarBold`, `lucide`, `hugeicons`.
* **الخطوط والطباعة (Typography):**
  * الخط الافتراضي لعناوين الواجهة والهيدر: **Changa** (`GoogleFonts.changa`) عبر دالة `AppTheme.getHeadlineTextStyle`.
  * الخط الافتراضي للنصوص وعناصر التحكم: **Alexandria** (`GoogleFonts.alexandria`) عبر دالة `AppTheme.getCustomTextStyle`.
  * خطوط إضافية مدعومة عبر الإعدادات: `Cairo`, `Almarai`, `Amiri`, `Tajawal` (مُدارة في [`lib/features/settings/settings_provider.dart`](file:///f:/New%20folder%20(2)/new/tutorly/lib/features/settings/settings_provider.dart)).
* **أبعاد المسافات والأشكال (Spacing & Radii):**
  * زوايا الكروت والقوائم: `BorderRadius.circular(16.0)` مع حواف بسمك `1.0`.
  * زوايا القوائم المنبثقة السفلية (Bottom Sheets): `BorderRadius.vertical(top: Radius.circular(24.0))`.
  * زوايا النوافذ الحوارية (Dialogs): `BorderRadius.circular(20.0)`.
  * حواف الحقول والأزرار: `BorderRadius.circular(12.0)`.
  * الهوامش الأفقية القياسية للشاشات: `16.0` بكسل.

---

### 1.2 العناصر المشتركة (Shared / Reusable Widgets)
| العنصر المشترك | مسار الملف | اسم الفئة (Class) | الوظيفة وملاحظات الاستخدام |
| :--- | :--- | :--- | :--- |
| **شريط التنقل السفلي** | [`lib/features/shell/main_shell.dart`](file:///f:/New%20folder%20(2)/new/tutorly/lib/features/shell/main_shell.dart) | `_TutorlyBottomBar` | شريط تنقل مخصص بنمط Dock عائم يدعم 5 وجهات رئيسية مع مؤشرات متوهجة وأيقونات ديناميكية |
| **شاشة الحالات الفارغة** | [`lib/core/widgets/empty_state.dart`](file:///f:/New%20folder%20(2)/new/tutorly/lib/core/widgets/empty_state.dart) | `EmptyState` | عرض أيقونة دائرية مفرغة، عنوان رئيسي، وصف توضيحي، وزر إجراء اختياري (`actionButton`) |
| **حالة الخطأ وإعادة المحاولة** | [`lib/core/widgets/empty_state.dart`](file:///f:/New%20folder%20(2)/new/tutorly/lib/core/widgets/empty_state.dart) | `AppErrorState` | عرض رسائل تعذر تحميل البيانات مع زر «إعادة المحاولة» |
| **كارت الإحصائيات الموحد** | [`lib/core/widgets/stat_card.dart`](file:///f:/New%20folder%20(2)/new/tutorly/lib/core/widgets/stat_card.dart) | `StatCard` | كارت إحصائي يعرض قيمة عددية، تصنيف، أيقونة برمز لوني، ونسبة تغيير مئوية اختيارية |
| **العداد المتحرك** | [`lib/core/widgets/animated_counter.dart`](file:///f:/New%20folder%20(2)/new/tutorly/lib/core/widgets/animated_counter.dart) | `AnimatedCounter` | تحريك تصاعدي للأرقام والمبالغ مع تحويل آلي للأرقام المشرقية |
| **الزر الأساسي المشترك** | [`lib/core/widgets/app_button.dart`](file:///f:/New%20folder%20(2)/new/tutorly/lib/core/widgets/app_button.dart) | `AppButton` | يدعم 3 أنماط (`primary`, `secondary`, `outline`) مع مؤشر تحميل مدمج وحالات التعطيل |
| **زر التفاعل الحركي** | [`lib/core/widgets/app_scale_button.dart`](file:///f:/New%20folder%20(2)/new/tutorly/lib/core/widgets/app_scale_button.dart) | `AppScaleButton` | يلتف حول الأزرار والكروت لإضافة تأثير الضغط الفيزيائي `ScaleTransition` |
| **شريط التنبيهات (Toasts)** | [`lib/core/widgets/app_toast.dart`](file:///f:/New%20folder%20(2)/new/tutorly/lib/core/widgets/app_toast.dart) | `AppToast` | نوافذ توست منبثقة سريعة تدعم النجاح، الخطأ، والتحذير بألوان الهوية البصرية |
| **حوار التأكيد المشترك** | [`lib/core/widgets/confirmation_dialog.dart`](file:///f:/New%20folder%20(2)/new/tutorly/lib/core/widgets/confirmation_dialog.dart) | `ConfirmationDialog` | صندوق حوار تأكيد الحذف أو إلغاء العمليات بزرين (تأكيد / إلغاء) |
| **شاشة عارض الـ PDF** | [`lib/core/widgets/pdf_viewer_screen.dart`](file:///f:/New%20folder%20(2)/new/tutorly/lib/core/widgets/pdf_viewer_screen.dart) | `PdfViewerScreen` | عارض وثائق PDF تفاعلي مع شريط أدوات للطباعة، المشاركة، والتكبير |
| **شريط التحميل الهيكلي** | [`lib/core/widgets/skeleton_loader.dart`](file:///f:/New%20folder%20(2)/new/tutorly/lib/core/widgets/skeleton_loader.dart) | `AppSkeletonList` | هيكل عظمي متذبذب (Shimmer Effect) أثناء جلب البيانات في كافة الشاشات |
| **أفاتار الطالب الدائري** | [`lib/core/widgets/student_avatar.dart`](file:///f:/New%20folder%20(2)/new/tutorly/lib/core/widgets/student_avatar.dart) | `StudentAvatar` | عرض صورة الطالب أو الحرفين الأوليين من الاسم مع تحديد لوني حسب الجنس |
| **بادج مكان الحصة** | [`lib/core/widgets/location_badge.dart`](file:///f:/New%20folder%20(2)/new/tutorly/lib/core/widgets/location_badge.dart) | `LocationBadge` | وسم حالة ومكان الحصة (سنتر، أونلاين، خاص) بلون وخلفية متباينة |
| **بادج حالة المجموعة** | [`lib/core/widgets/group_status_badge.dart`](file:///f:/New%20folder%20(2)/new/tutorly/lib/core/widgets/group_status_badge.dart) | `GroupStatusBadge` | وسم يعكس حالة المجموعة (نشطة، متوقفة، مكتملة) |
| **خلفيات الهوية البصرية** | [`lib/core/widgets/dot_grid_surface.dart`](file:///f:/New%20folder%20(2)/new/tutorly/lib/core/widgets/dot_grid_surface.dart) | `DotGridSurface`, `BrandPatternBackground` | أسطح ذات مصفوفة نقاط وتدرجات هندسية لخلفيات الهيدر والشاشات الترحيبية |

---

## 2. النصوص والتنسيق (Formatting & Strings)

### 2.1 توطين وسلاسل النصوص العربية (Arabic Strings)
* **النصوص المركزية:**
  * [`lib/core/constants/app_strings.dart`](file:///f:/New%20folder%20(2)/new/tutorly/lib/core/constants/app_strings.dart) — فئة `AppStrings` تحوي ثوابت مركزية لأسماء التبويبات الرئيسية، رسائل المصادقة البيومترية، وإشعارات النسخ الاحتياطي ومسارات التقارير.
  * [`lib/core/constants/app_constants.dart`](file:///f:/New%20folder%20(2)/new/tutorly/lib/core/constants/app_constants.dart) — فئة `AppConstants` تحوي ثوابت الحالات (`active`, `archived`)، أسماء الجداول، قوالب رسائل الواتساب الافتراضية، ومفاتيح `SharedPreferences`.
* **النصوص الحالية في الواجهات:**
  * الغالبية العظمى من العناوين الفرعية، التلميحات (Hints)، وعناوين أشرطة التطبيق مكتوبة كـ **نصوص عربية مباشرة (Hardcoded Inline Strings)** داخل كل Widget، مما يستلزم الرجوع لكل شاشة على حدة لتعديل صياغاتها.

### 2.2 دوال التنسيق والأرقام والعملة والتواريخ
* **الأرقام والعملة:**
  * **الملف:** [`lib/core/utils/arabic_numbers.dart`](file:///f:/New%20folder%20(2)/new/tutorly/lib/core/utils/arabic_numbers.dart)
  * `ArabicNumbers.convert(dynamic value)`: تحويل الأرقام الإنجليزية (0-9) إلى أرقام عربية مشرقية (٠-٩).
  * `ArabicNumbers.formatCurrency(double amount)`: تنسيق المبالغ المالية بإضافة الرمز `ج.م` وتحويل خانات الأرقام للعربية.
  * `ArabicNumbers.formatPercent(double percent)`: تنسيق النسب المئوية مع إضافة علامة `%` بالعربية.
  * `ArabicNumbers.formatStudentsCount(int count)`: صياغة التمييز اللغوي لعدد الطلاب (طالب / طلاب).
  * `ArabicNumbers.formatTime12(TimeOfDay time)`: تحويل التوقيت لنظام 12 ساعة مع إضافة لاحقة `ص` أو `م`.
* **العمليات الحسابية المالية:**
  * **الملف:** [`lib/core/utils/finance_calculator.dart`](file:///f:/New%20folder%20(2)/new/tutorly/lib/core/utils/finance_calculator.dart)
  * `FinanceCalculator.calculateCollectionRate(...)`: حساب نسبة التحصيل المالي المئوية.
  * `FinanceCalculator.parseAmount(dynamic val)`: معالجة وتنقية المدخلات المالية الرقمية.
* **التواريخ والأوقات:**
  * **الملف:** [`lib/core/utils/date_helper.dart`](file:///f:/New%20folder%20(2)/new/tutorly/lib/core/utils/date_helper.dart)
  * `AppDateUtils.formatArabicDate(DateTime date)`: تنسيق التاريخ الهجري/الميلادي بصيغة اليوم والشهر بالعربية (مثل: «١٥ أكتوبر ٢٠٢٦»).
  * `AppDateUtils.formatArabicShortDate(DateTime date)`: تنسيق رقمي قصير للتاريخ (`DD/MM/YYYY`).
  * `AppDateUtils.arabicMonthName(int month)`: مصفوفة أسماء الشهور العربية الاثني عشر.
  * `AppDateUtils.toDbDate(DateTime date)`: تحويل التاريخ لصيغة ISO-8601 القياسية لتخزينه في SQLite (`YYYY-MM-DD`).

---

## 3. خريطة الشاشات التفصيلية (Screen-by-Screen UI Map)

### 3.1 شاشات الدخول والتهيئة والحماية (Entry, Onboarding & Security)

#### 1. شاشة البداية (Splash Screen)
* **العنوان المعروض:** لا يوجد (شاشة تحميل وهوية)
* **المسار والفئة:** [`lib/features/splash/splash_screen.dart`](file:///f:/New%20folder%20(2)/new/tutorly/lib/features/splash/splash_screen.dart) — `SplashScreen`
* **المسار التوجيهي (Route):** البداية الافتراضية للتطبيق (`/`)
* **التشريح البصري:**
  * *الهيدر والسطح:* شاشة كاملة مزودة بـ `BrandPatternBackground` وشعار التطبيق المتحرك.
  * *الأقسام والودجات:* اسم التطبيق «مساعد المعلم - Tutorly» وعبارة «رفيقك الذكي لإدارة التدريس»، يتبعه مؤشر تحميل دائري مخصص.

#### 2. شاشات التعريف والتهيئة (Onboarding Screen)
* **العنوان المعروض:** «ابدأ الآن» / سلايدات الترحيب
* **المسار والفئة:** [`lib/features/onboarding/onboarding_screen.dart`](file:///f:/New%20folder%20(2)/new/tutorly/lib/features/onboarding/onboarding_screen.dart) — `OnboardingScreen`
* **المسار التوجيهي (Route):** يُفتح عند أول تشغيل
* **التشريح البصري:**
  * *الهيدر:* زر علوي يسار «تخطي».
  * *الأقسام والودجات:* عارض شرائح `PageView.builder` مزود بـ `_PageIndicator`، رسومات توضيحية لخصائص التطبيق (إدارة الطلاب، الحضور، الحسابات، الامتحانات).
  * *الأزرار التفاعلية:* زر متابعة / إنهاء «ابدأ الآن» (`AppButton`).

#### 3. إعداد بيانات المعلم والمادة (App Setup Screen)
* **العنوان المعروض:** «إعداد التطبيق»
* **المسار والفئة:** [`lib/features/onboarding/app_setup_screen.dart`](file:///f:/New%20folder%20(2)/new/tutorly/lib/features/onboarding/app_setup_screen.dart) — `AppSetupScreen`
* **المسار التوجيهي (Route):** يلي الـ Onboarding
* **التشريح البصري:**
  * *الهيدر:* عنوان ترحيبي عريض «مرحباً بك في Tutorly» مع وصف لضبط بيانات التدريس.
  * *الحقول والمدخلات:* حقل إدخال اسم المعلم، القائمة المنسدلة لاختيار التخصص / المادة الدراسية، وحقل المحافظة/المدينة.
  * *الأزرار التفاعلية:* زر رئيسي عريض «حفظ والبدء» (`AppButton`).

#### 4. شاشة القفل والأمان البيومتري (Lock Screen)
* **العنوان المعروض:** «تطبيق Tutorly مقفل»
* **المسار والفئة:** [`lib/features/auth/lock_screen.dart`](file:///f:/New%20folder%20(2)/new/tutorly/lib/features/auth/lock_screen.dart) — `LockScreen`
* **المسار التوجيهي (Route):** يُستدعى بواسطة حارس المصادقة في `app.dart` عند تفعيل القفل
* **التشريح البصري:**
  * *الهيدر والأيقونة:* أيقونة قفل دائرية مع نصوص إرشادية «يرجى تأكيد الهوية للمتابعة».
  * *الأزرار التفاعلية:* زر تفاعلي «إلغاء القفل بالبصمة» (`AppScaleButton`) مع دعم زر رمز المرور البديل.

---

### 3.2 تبويبات شريط التنقل الرئيسي (Main Shell & Core 5 Tabs)

#### 5. الحاوية العامة لشريط التنقل (Main Shell)
* **المسار والفئة:** [`lib/features/shell/main_shell.dart`](file:///f:/New%20folder%20(2)/new/tutorly/lib/features/shell/main_shell.dart) — `MainShell`
* **الهيكل:** يتحكم في التنقل الفهرسي (`IndexedStack`) بين الشاشات الـ 5 مع شريط سفلي `_TutorlyBottomBar`.
* **التبويبات:** الرئيسية (0)، المجموعات (1)، الطلاب (2)، الجدول (3)، التقارير (4).

---

#### 6. التبويب 0: الشاشة الرئيسية (Home Screen)
* **العنوان المعروض:** اسم المعلم والمادة، عنوان القسم: «اليوم»، «مجموعات اليوم»
* **المسار والفئة:** [`lib/features/home/home_screen.dart`](file:///f:/New%20folder%20(2)/new/tutorly/lib/features/home/home_screen.dart) — `HomeScreen`
* **المسار التوجيهي (Route):** Tab 0
* **التشريح البصري:**
  * *الهيدر:* [`HomeHeaderSection`](file:///f:/New%20folder%20(2)/new/tutorly/lib/features/home/widgets/home_header_section.dart) — تحية مخصصة، التاريخ العربي، شارات تنبيه للنسخ الاحتياطي والحصص النشطة، وأيقونة الانتقال لشاشة الإعدادات.
  * *كروت الإحصائيات:* [`HomeStatsRow`](file:///f:/New%20folder%20(2)/new/tutorly/lib/features/home/widgets/home_stats_row.dart) — 3 كروت إحصائية (`StatCard`): إجمالي المجموعات، إجمالي الطلاب، ونسبة حضور اليوم.
  * *الجلسات النشطة:* [`HomeActiveSessionsSection`](file:///f:/New%20folder%20(2)/new/tutorly/lib/features/home/widgets/home_active_sessions_section.dart) — بطاقات عريضة للحصص الجارية الآن مع عداد وقت وزر تسجيل الحضور المباشر.
  * *مجموعات اليوم:* [`HomeTodayGroupsSection`](file:///f:/New%20folder%20(2)/new/tutorly/lib/features/home/widgets/home_today_groups_section.dart) — قائمة بالحلقات والمجموعات المجدولة لليوم.
  * *القوائم السفلية التفاعلية:* [`AbsenteesBottomSheet`](file:///f:/New%20folder%20(2)/new/tutorly/lib/features/home/widgets/absentees_bottom_sheet.dart) — نافذة منبثقة للطلاب الغائبين اليوم مع زر إرسال واتساب لولي الأمر.
  * *الأزرار التفاعلية:* زر منبثق لمتابعة الغائبين، وأزرار «بدء الحصة» داخل كروت المجموعات.
  * *الحالة الفارغة:* نص: «لا توجد حصص مجدولة اليوم» مع أيقونة تقويم مفرغة.

---

#### 7. التبويب 1: شاشة المجموعات (Groups Screen)
* **العنوان المعروض:** «المجموعات»
* **المسار والفئة:** [`lib/features/groups/groups_screen.dart`](file:///f:/New%20folder%20(2)/new/tutorly/lib/features/groups/groups_screen.dart) — `GroupsScreen`
* **المسار التوجيهي (Route):** Tab 1
* **التشريح البصري:**
  * *الهيدر والبحث:* حقل بحث نصوص المجموعات، وأيقونة فلترة حسب المرحلة الدراسية أو حالة النشاط.
  * *الأقسام والقوائم:* رقائق تصفية سريعة (الكل، نشطة، مؤرشفة)، قائمة بطاقات المجموعات وتتضمن: اسم المجموعة، المرحلة، عدد الطلاب، موعد الحصة القادمة، وشارة مكان الانعقاد (`LocationBadge`).
  * *الأزرار وFAB:* زر عائم «إضافة مجموعة» (`Icons.add`).
  * *الحالة الفارغة:* `EmptyState` — النص: «لا توجد مجموعات حالياً»، الوصف: «اضغط على زر الإضافة لإنشاء أول مجموعة دراسية»، الأيقونة: `Icons.group_outlined`.

---

#### 8. التبويب 2: شاشة الطلاب (Students Screen)
* **العنوان المعروض:** «الطلاب»
* **المسار والفئة:** [`lib/features/students/students_screen.dart`](file:///f:/New%20folder%20(2)/new/tutorly/lib/features/students/students_screen.dart) — `StudentsScreen`
* **المسار التوجيهي (Route):** Tab 2
* **التشريح البصري:**
  * *الهيدر والبحث:* حقل بحث متقدم (الاسم، هاتف ولي الأمر)، قائمة اختيار متعدد لتصفية الطلاب حسب المجموعة، وزر استيراد جهات الاتصال.
  * *الأقسام والقوائم:* شريط إحصائي مختصر لعدد الطلاب المحددين/الإجمالي، قائمة `ListView` لبطاقات الطلاب تحتوي على: `StudentAvatar`، اسم الطالب، المجموعة، وحالة سداد الرسوم.
  * *الأزرار وFAB:* زر عائم «إضافة طالب» (`Icons.person_add_alt_1`)، وقائمة سفلية منبثقة لاستيراد جهات الاتصال [`ImportContactsSheet`](file:///f:/New%20folder%20(2)/new/tutorly/lib/features/students/widgets/import_contacts_sheet.dart).
  * *الحالة الفارغة:* `EmptyState` — النص: «لم يتم إضافة طلاب بعد»، الأيقونة: `Icons.school_outlined`.

---

#### 9. التبويب 3: شاشة جدول الحصص (Schedule Screen)
* **العنوان المعروض:** «جدول الحصص الأسبوعي»
* **المسار والفئة:** [`lib/features/schedule/schedule_screen.dart`](file:///f:/New%20folder%20(2)/new/tutorly/lib/features/schedule/schedule_screen.dart) — `ScheduleScreen`
* **المسار التوجيهي (Route):** Tab 3
* **التشريح البصري:**
  * *الهيدر:* شريط اختيار أيام الأسبوع الأفقي (`_DaySelectorBar`) مع شارة لليوم الحالي.
  * *الأقسام والودجات:* خط زمني (Timeline) للحصص حسب التوقيت، يحتوي كارت كل حصة على: التوقيت من-إلى، اسم المجموعة، المرحلة، شارة نوع القاعة (`LocationBadge`)، وزر إجراء الحصة.
  * *الحالة الفارغة:* `EmptyState` — النص: «لا توجد حصص في هذا اليوم»، الأيقونة: `Icons.calendar_today_outlined`.

---

#### 10. التبويب 4: شاشة مركز التقارير (Reports Screen)
* **العنوان المعروض:** «التقارير والإحصائيات»
* **المسار والفئة:** [`lib/features/reports/reports_screen.dart`](file:///f:/New%20folder%20(2)/new/tutorly/lib/features/reports/reports_screen.dart) — `ReportsScreen`
* **المسار التوجيهي (Route):** Tab 4
* **التشريح البصري:**
  * *الهيدر:* ملخص الأداء العام، محدد النطاق الزمني (الشهر الحالي / مخصص).
  * *أقسام التقارير الفرعية (Grid Cards):*
    1. تقارير الحضور والغياب (الانتقال لـ `AttendanceReportsScreen`).
    2. التقارير المالية والتحصيل (الانتقال لـ `FinanceScreen`).
    3. تقارير درجات الامتحانات والتقييمات.
    4. سجل النشاطات والعمليات (`ActivityLogsScreen`).
  * *الأزرار التفاعلية:* زر تصدير شامل للتقارير بصيغة PDF وExcel.

---

### 3.3 الشاشات التفصيلية للعمليات الميدانية (Groups, Students & Attendance Sub-Screens)

#### 11. إضافة وتعديل مجموعة (Add / Edit Group Screen)
* **العنوان المعروض:** «إضافة مجموعة جديدة» أو «تعديل المجموعة»
* **المسار والفئة:** [`lib/features/groups/add_edit_group_screen.dart`](file:///f:/New%20folder%20(2)/new/tutorly/lib/features/groups/add_edit_group_screen.dart) — `AddEditGroupScreen`
* **المسار التوجيهي (Route):** دفع عبر النافذة (Navigator Push)
* **التشريح البصري:**
  * *الهيدر:* AppBar قياسي يحوي سهم الرجوع وزر الإلغاء.
  * *الحقول والمدخلات:* اسم المجموعة، المرحلة التعليمية (دروب داون)، نوع ومكان الانعقاد (سنتر / خاص / أونلاين)، تحديد أيام ومواعيد الحصص الأسبوعية، وقيمة الاشتراك الشهري/الحصة.
  * *الأزرار التفاعلية:* زر سفلي عريض «حفظ المجموعة» (`AppButton`).

#### 12. الملف التعريفي للمجموعة (Group Profile Screen)
* **العنوان المعروض:** اسم المجموعة المحددة
* **المسار والفئة:** [`lib/features/groups/group_profile_screen.dart`](file:///f:/New%20folder%20(2)/new/tutorly/lib/features/groups/group_profile_screen.dart) — `GroupProfileScreen`
* **التشريح البصري:**
  * *الهيدر:* كارت تعريفي يحتوي على تفاصيل المرحلة، مكان الحصة، شارة الحالة، وأزرار تعديل البيانات ومشاركة رمز الـ QR عبر الواتساب.
  * *التبويبات الداخلية (`TabBar`):*
    1. «الطلاب»: قائمة الطلاب المسجلين بالمجموعة.
    2. «الحصص»: سجل الحصص المنعقدة والملغاة.
    3. «الامتحانات»: قائمة امتحانات هذه المجموعة.
  * *الأزرار التفاعلية:* زر بدء حصة جديدة، زر إضافة طلاب للمجموعة، وزر إلغاء/تأجيل حصة.

#### 13. شاشة إلغاء أو تأجيل حصة (Cancel Session Screen)
* **العنوان المعروض:** «إلغاء أو تأجيل الحصة»
* **المسار والفئة:** [`lib/features/groups/cancel_session_screen.dart`](file:///f:/New%20folder%20(2)/new/tutorly/lib/features/groups/cancel_session_screen.dart) — `CancelSessionScreen`
* **التشريح البصري:**
  * *الهيدر:* تنبيه تحذيري باللون البرتقالي عن تأثير الإلغاء على التقارير وحساب الاشتراكات.
  * *الخيارات والمدخلات:* تحديد موعد الحصة، سبب الإلغاء (مرض، إجازة رسمية، ظروف طارئة)، ومحدد الموعد البديل في حال التأجيل.
  * *الأزرار:* زر تأكيد الإلغاء مع خيار إرسال رسالة واتساب جماعية للطلاب وأولياء الأمور.

#### 14. إضافة وتعديل طالب (Add / Edit Student Screen)
* **العنوان المعروض:** «إضافة طالب جديد» أو «تعديل بيانات الطالب»
* **المسار والفئة:** [`lib/features/students/add_edit_student_screen.dart`](file:///f:/New%20folder%20(2)/new/tutorly/lib/features/students/add_edit_student_screen.dart) — `AddEditStudentScreen`
* **التشريح البصري:**
  * *الهيدر:* صورة الطالب مع أيقونة الكاميرا لاختيار صورة، حقول البيانات الأساسية.
  * *الحقول والمدخلات:* اسم الطالب الكامل، رقم هاتف الطالب، رقم هاتف ولي الأمر، صلة القرابة، المجموعة التابع لها، قيمة الخصم/المنحة إن وجدت، وحقل الملاحظات الطبية أو السلوكية.
  * *الأزرار التفاعلية:* زر سفلي عريض «حفظ البيانات» (`AppButton`).

#### 15. الملف الشخصي للطالب (Student Detail Screen)
* **العنوان المعروض:** اسم الطالب الكامل
* **المسار والفئة:** [`lib/features/students/student_detail_screen.dart`](file:///f:/New%20folder%20(2)/new/tutorly/lib/features/students/student_detail_screen.dart) — `StudentDetailScreen`
* **التشريح البصري:**
  * *الهيدر:* `StudentAvatar` كبير، اسم الطالب، هاتف الاتصال المباشر، أزرار سريعة للاتصال الهاتفي وإرسال رسالة واتساب لولي الأمر.
  * *التبويبات الداخلية:*
    1. «الحضور والغياب»: تقويم شهري ونسب الحضور والغياب مع الأعذار.
    2. «الدرجات والتقييمات»: درجات الامتحانات الشهرية ورسم بياني لمستوى الأداء.
    3. «الاشتراكات والمدفوعات»: سجل السداد والدفعات المتأخرة (يرتبط بـ `StudentFinancialDetailsScreen`).
    4. «الملاحظات»: ملاحظات المعلم التراكمية.
  * *الأزرار:* زر تعديل البيانات، وزر استخراج تقرير أداء PDF للطالب.

#### 16. شاشة تسجيل الحضور السريع (Attendance Screen)
* **العنوان المعروض:** «تسجيل الحضور»
* **المسار والفئة:** [`lib/features/attendance/attendance_screen.dart`](file:///f:/New%20folder%20(2)/new/tutorly/lib/features/attendance/attendance_screen.dart) — `AttendanceScreen`
* **التشريح البصري:**
  * *الهيدر:* محدد تاريخ الحصة، اسم المجموعة المختارة، وشريط تبديل سريع لفرز الحضور (حاضر / غائب / معتذر).
  * *شريط الإحصاء اللحظي:* عداد الطلاب الإجمالي، عدد الحضور، عدد الغياب مع نسب مئوية فورية.
  * *قائمة الحضور:* بطاقات الطلاب مزودة بـ 3 أزرار تبديل تفاعلية (أخضر للحضور، أحمر للغياب، برتقالي للتأخير/العذر) وودجت متابعة الطالب اليومية [`DailyStudentFollowupCard`](file:///f:/New%20folder%20(2)/new/tutorly/lib/features/attendance/widgets/daily_student_followup_card.dart).
  * *الأزرار التفاعلية:* زر «حفظ الحضور»، وزر «إرسال تقرير الغياب لواتساب».
  * *الحالة الفارغة:* النص: «لا يوجد طلاب مسجلون في هذه المجموعة».

---

### 3.4 المنظومة المالية والاشتراكات (Finance & Subscriptions)

#### 17. الشاشة المالية العامة (Finance Screen)
* **العنوان المعروض:** «الإدارة المالية»
* **المسار والفئة:** [`lib/features/finance/finance_screen.dart`](file:///f:/New%20folder%20(2)/new/tutorly/lib/features/finance/finance_screen.dart) — `FinanceScreen`
* **التشريح البصري:**
  * *الهيدر وملخص المحفظة:* كارت إجمالي الدخل الشهري، إجمالي المصروفات، وصافي الأرباح منسقة بـ `ArabicNumbers.formatCurrency`.
  * *أقسام العمليات السريعة:*
    * شريط الانتقال إلى: «الاشتراكات والتحصيل»، «المصروفات العامة»، «سجل المعاملات».
  * *الحالة الفارغة:* النص: «لا توجد معاملات مسجلة لهذا الشهر».

#### 18. شاشة الاشتراكات والتحصيل (Subscriptions Screen)
* **العنوان المعروض:** «تحصيل الاشتراكات»
* **المسار والفئة:** [`lib/features/finance/subscriptions_screen.dart`](file:///f:/New%20folder%20(2)/new/tutorly/lib/features/finance/subscriptions_screen.dart) — `SubscriptionsScreen`
* **التشريح البصري:**
  * *الهيدر:* محدد الشهر والسنة، فلتر المجموعات، ونسبة مئوية للتحصيل المحقق مقابل المتوقع.
  * *قائمة الطلاب:* شارات توضح حالة الدفع (مدفوع بالكامل، دفع جزئي، لم يدفع).
  * *الأزرار التفاعلية:* زر تسجيل دفعة سريعة لكل طالب.

#### 19. شاشة المصروفات العامة (Expenses Screen)
* **العنوان المعروض:** «المصروفات»
* **المسار والفئة:** [`lib/features/finance/expenses_screen.dart`](file:///f:/New%20folder%20(2)/new/tutorly/lib/features/finance/expenses_screen.dart) — `ExpensesScreen`
* **التشريح البصري:**
  * *الهيدر:* إجمالي المصروفات للشهر، وتوزيع تصنيفات الصرف (إيجار مقرات، مطبوعات، مستلزمات، أخرى).
  * *القوائم:* بطاقات المصروفات وتاريخها وملاحظاتها.
  * *الأزرار وFAB:* زر عائم «إضافة مصروف» ينبثق عنه نافذة حوارية لتسجيل البند والقيمة.

#### 20. شاشة تاريخ المدفوعات والمعاملات (Payment History Screen)
* **العنوان المعروض:** «سجل المدفوعات»
* **المسار والفئة:** [`lib/features/finance/payment_history_screen.dart`](file:///f:/New%20folder%20(2)/new/tutorly/lib/features/finance/payment_history_screen.dart) — `PaymentHistoryScreen`
* **التشريح البصري:** قائمة زمنية مفصلة بكل إيصال دفع تم تحصيله مع إمكانية طباعة أو مشاركة إيصال السداد.

#### 21. تحصيل رسوم الحصة الفردية (Session Payment Screen)
* **العنوان المعروض:** «تحصيل الحصة»
* **المسار والفئة:** [`lib/features/finance/session_payment_screen.dart`](file:///f:/New%20folder%20(2)/new/tutorly/lib/features/finance/session_payment_screen.dart) — `SessionPaymentScreen`
* **التشريح البصري:** مخصص للمجموعات التي تعمل بنظام الدفع لكل حصة، ويتضمن اختيار الطلاب الحاضرين وتأكيد استلام المبلغ فورياً.

#### 22. التفاصيل المالية للطالب (Student Financial Details Screen)
* **العنوان المعروض:** «الحساب المالي للطالب»
* **المسار والفئة:** [`lib/features/finance/student_financial_details_screen.dart`](file:///f:/New%20folder%20(2)/new/tutorly/lib/features/finance/student_financial_details_screen.dart) — `StudentFinancialDetailsScreen`
* **التشريح البصري:** كشف حساب فردي يعرض المبالغ المستحقة، المبالغ المسددة، وتاريخ كل دفعة مع تفاصيل الخصومات المطبقة.

---

### 3.5 الامتحانات والشهادات والملاحظات (Exams, Certificates & Notes)

#### 23. شاشة الامتحانات الورقية (Exams Screen)
* **العنوان المعروض:** «الامتحانات»
* **المسار والفئة:** [`lib/features/exams/exams_screen.dart`](file:///f:/New%20folder%20(2)/new/tutorly/lib/features/exams/exams_screen.dart) — `ExamsScreen`
* **التشريح البصري:**
  * *الهيدر:* تبويب فرز (الامتحانات القادمة / السابقة) وشريط بحث.
  * *القوائم:* كروت الامتحانات توضح: اسم الامتحان، المجموعة، التاريخ، الدرجة النهائية، ومتوسط الدرجات المحققة.
  * *الأزرار وFAB:* زر عائم «إنشاء امتحان جديد».
  * *الحالة الفارغة:* `EmptyState` — النص: «لا توجد امتحانات مسجلة»، الأيقونة: `Icons.assignment_outlined`.

#### 24. إضافة وتعديل امتحان (Add / Edit Exam Screen)
* **العنوان المعروض:** «امتحان جديد» أو «تعديل امتحان»
* **المسار والفئة:** [`lib/features/exams/add_edit_exam_screen.dart`](file:///f:/New%20folder%20(2)/new/tutorly/lib/features/exams/add_edit_exam_screen.dart) — `AddEditExamScreen`
* **التشريح البصري:** حقول إدخال اسم الامتحان، المجموعة المستهدفة، تاريخ الانعقاد، الدرجة الكلية، ودرجة النجاح.

#### 25. رصد درجات الطلاب (Exam Marks Screen)
* **العنوان المعروض:** «رصد الدرجات»
* **المسار والفئة:** [`lib/features/exams/exam_marks_screen.dart`](file:///f:/New%20folder%20(2)/new/tutorly/lib/features/exams/exam_marks_screen.dart) — `ExamMarksScreen`
* **التشريح البصري:**
  * *الهيدر:* ملخص الدرجة العظمى والصغرى ونسبة الطلاب الناجحين.
  * *القائمة والمدخلات:* قائمة بأسماء الطلاب مع حقول إدخال عددية لرصد درجة كل طالب مع وسم فوري لحالة الطالب (راسب / ممتاز).
  * *الأزرار:* زر «حفظ الدرجات» وزر «إرسال الشهادات/النتائج عبر واتساب».

#### 26. شاشة شهادات التقدير (Certificates Screen)
* **العنوان المعروض:** «شهادات التقدير»
* **المسار والفئة:** [`lib/features/certificates/certificates_screen.dart`](file:///f:/New%20folder%20(2)/new/tutorly/lib/features/certificates/certificates_screen.dart) — `CertificatesScreen`
* **التشريح البصري:**
  * *الهيدر:* معرض قوالب الشهادات المتاحة.
  * *القوائم:* سجل بالشهادات التي تم إصدارها سابقاً مع إمكانية إعادة التصدير والطباعة.
  * *الأزرار وFAB:* زر عائم «إصدار شهادة جديدة».

#### 27. محرر وتصميم الشهادة (Certificate Editor Screen)
* **العنوان المعروض:** «محرر الشهادة»
* **المسار والفئة:** [`lib/features/certificates/certificate_editor_screen.dart`](file:///f:/New%20folder%20(2)/new/tutorly/lib/features/certificates/certificate_editor_screen.dart) — `CertificateEditorScreen`
* **التشريح البصري:** معاينة حية لشكل الشهادة، اختيار الخط والإطار واللوجو، حقول نص التقدير واسم الطالب، وزر التصدير كملف PDF.

#### 28. شاشة المفكرة والملاحظات (Notes Screen)
* **العنوان المعروض:** «الملاحظات والمهام»
* **المسار والفئة:** [`lib/features/notes/notes_screen.dart`](file:///f:/New%20folder%20(2)/new/tutorly/lib/features/notes/notes_screen.dart) — `NotesScreen`
* **التشريح البصري:**
  * *الهيدر:* شريط تصفية حسب الألوان أو الملاحظات المثبتة.
  * *القائمة:* شبكة ثنائية للكروت الملونة للملاحظات.
  * *الأزرار وFAB:* زر عائم «ملاحظة جديدة».
  * *الحالة الفارغة:* `EmptyState` — النص: «دفتر الملاحظات فارغ»، الأيقونة: `Icons.note_alt_outlined`.

#### 29. إضافة ملاحظة جديدة (Add Note Screen)
* **العنوان المعروض:** «ملاحظة جديدة» أو «تعديل الملاحظة»
* **المسار والفئة:** [`lib/features/notes/add_note_screen.dart`](file:///f:/New%20folder%20(2)/new/tutorly/lib/features/notes/add_note_screen.dart) — `AddNoteScreen`
* **التشريح البصري:** حقل عنوان الملاحظة، مساحة النص العريضة، منتقي لون الكارت، وزر تثبيت الملاحظة في الأعلى.

---

### 3.6 توليد امتحانات الـ PDF والاختبارات الأونلاين (PDF Exams & Online Quizzes)

#### 30. مستودع امتحانات الـ PDF (Pdf Exams List Screen)
* **العنوان المعروض:** «بنك امتحانات PDF»
* **المسار والفئة:** [`lib/features/pdf_exam/pdf_exams_list_screen.dart`](file:///f:/New%20folder%20(2)/new/tutorly/lib/features/pdf_exam/pdf_exams_list_screen.dart) — `PdfExamsListScreen`
* **التشريح البصري:**
  * *الهيدر:* تصفية حسب المادة والمرحلة، والامتحانات المولدة بالذكاء الاصطناعي Gemini.
  * *القوائم:* كروت الامتحانات المصدرة مع زر معاينة PDF وزر الطباعة.
  * *الأزرار وFAB:* زر عائم «إنشاء امتحان جديد» (يفتح معالج الـ Wizard).

#### 31. معالج توليد الامتحان بالذكاء الاصطناعي (Pdf Exam Wizard Screen)
* **العنوان المعروض:** «معالج إنشاء الامتحان»
* **المسار والفئة:** [`lib/features/pdf_exam/pdf_exam_wizard_screen.dart`](file:///f:/New%20folder%20(2)/new/tutorly/lib/features/pdf_exam/pdf_exam_wizard_screen.dart) — `PdfExamWizardScreen`
* **التشريح البصري:** خطوات متتالية تشمل: إدخال الموضوع والمقرر، اختيار مستوى الصعوبة، تحديد عدد أسئلة الاختيار من متعدد والمقالية، وتوليد الأسئلة باستخدام Gemini API.

#### 32. محرر تفاصيل وتنسيق امتحان PDF (Pdf Exam Editor Screen)
* **العنوان المعروض:** «تعديل وتنسيق الامتحان»
* **المسار والفئة:** [`lib/features/pdf_exam/pdf_exam_editor_screen.dart`](file:///f:/New%20folder%20(2)/new/tutorly/lib/features/pdf_exam/pdf_exam_editor_screen.dart) — `PdfExamEditorScreen`
* **التشريح البصري:** ترتيب وحذف الأسئلة، إضافة ترويسة المدرسة أو السنتر، وإصدار المستند النهائي.

#### 33. شاشة الاختبارات الإلكترونية (Online Quizzes List Screen)
* **العنوان المعروض:** «الاختبارات الأونلاين»
* **المسار والفئة:** [`lib/features/online_quiz/screens/online_quizzes_list_screen.dart`](file:///f:/New%20folder%20(2)/new/tutorly/lib/features/online_quiz/screens/online_quizzes_list_screen.dart) — `OnlineQuizzesListScreen`
* **التشريح البصري:**
  * *الهيدر:* حالة الاتصال بخادم Cloudflare Worker / D1.
  * *القوائم:* الاختبارات النشطة، عدد الإجابات المسلمة، ورابط الوصول السريع.
  * *الأزرار وFAB:* زر عائم «إنشاء كويز أونلاين».

#### 34. إنشاء اختبار إلكتروني (Create Online Quiz Screen)
* **العنوان المعروض:** «إنشاء اختبار إلكتروني»
* **المسار والفئة:** [`lib/features/online_quiz/screens/create_online_quiz_screen.dart`](file:///f:/New%20folder%20(2)/new/tutorly/lib/features/online_quiz/screens/create_online_quiz_screen.dart) — `CreateOnlineQuizScreen`
* **التشريح البصري:** تحديد عنوان الاختبار، وقت البدء والانتهاء، مدة الاختبار بالدقائق، وبناء الأسئلة والخيارات المتعددة وتحديد الإجابة الصحيحة.

#### 35. تفاصيل ونتائج الاختبار الإلكتروني (Quiz Details Screen)
* **العنوان المعروض:** «نتائج الاختبار الإلكتروني»
* **المسار والفئة:** [`lib/features/online_quiz/screens/quiz_details_screen.dart`](file:///f:/New%20folder%20(2)/new/tutorly/lib/features/online_quiz/screens/quiz_details_screen.dart) — `QuizDetailsScreen`
* **التشريح البصري:** عرض قائمة الطلاب الذين أتموا الاختبار، الدرجات اللحظية، وتوليد رابط / QR Code لمشاركته مع الطلاب.

---

### 3.7 التقارير التفصيلية وسجلات النظام (Detailed Reports & System Logs)

#### 36. تقارير الحضور المتقدمة (Attendance Reports Screen)
* **العنوان المعروض:** «تقارير الحضور والغياب»
* **المسار والفئة:** [`lib/features/reports/screens/attendance_reports_screen.dart`](file:///f:/New%20folder%20(2)/new/tutorly/lib/features/reports/screens/attendance_reports_screen.dart) — `AttendanceReportsScreen`
* **التشريح البصري:** جدول مقارنة الحضور بين المجموعات المختلفة، تحليل الطلاب الأكثر غياباً، وزر استخراج ملف PDF تفصيلي.

#### 37. تفاصيل تقرير حصة المجموعة (Group Session Report Detail Screen)
* **العنوان المعروض:** «تفاصيل الحصة»
* **المسار والفئة:** [`lib/features/reports/screens/attendance_reports_screen.dart`](file:///f:/New%20folder%20(2)/new/tutorly/lib/features/reports/screens/attendance_reports_screen.dart) — `GroupSessionReportDetailScreen`
* **التشريح البصري:** تقرير مغلق لحصة معينة يوضح الطلاب الحاضرين والغائبين والملاحظات المسجلة أثناء الحصة.

#### 38. سجل نشاطات النظام (Activity Logs Screen)
* **العنوان المعروض:** «سجل النشاطات»
* **المسار والفئة:** [`lib/features/reports/activity_logs_screen.dart`](file:///f:/New%20folder%20(2)/new/tutorly/lib/features/reports/activity_logs_screen.dart) — `ActivityLogsScreen`
* **التشريح البصري:** قائمة زمنية تدقيقية (Audit Trail) تسجل العمليات الحساسة (إنشاء، تعديل، حذف، نسخ احتياطي) مع اسم العملية وتوقيتها بالثانية.

---

### 3.8 الإعدادات والسمات وسلة المحذوفات وأدوات المطورين (Settings, Themes & Tools)

#### 39. شاشة الإعدادات العامة (Settings Screen)
* **العنوان المعروض:** «الإعدادات»
* **المسار والفئة:** [`lib/features/settings/settings_screen.dart`](file:///f:/New%20folder%20(2)/new/tutorly/lib/features/settings/settings_screen.dart) — `SettingsScreen`
* **التشريح البصري:**
  * *أقسام الإعدادات المتتالية:*
    1. *الملف الشخصي:* اسم المدرس وتخصصه وزر التعديل.
    2. *المظهر والواجهة:* الوضع الداكن، تخصيص الثيم والألوان (`ThemeCustomizationScreen`)، إعدادات الخطوط (`FontSettingsScreen`).
    3. *الأمان والنسخ الاحتياطي:* تفعيل البصمة/القفل، إنشاء واسترجاع نسخة احتياطية مشفرة.
    4. *الرسائل والواتساب:* قوالب رسائل الواتساب (`WhatsAppTemplatesScreen`).
    5. *النظام والبيانات:* سلة المحذوفات (`TrashScreen`)، سياسة الخصوصية (`PrivacyPolicyScreen`)، وخيارات المطور.

#### 40. إعدادات وتخصيص الخطوط (Font Settings Screen)
* **العنوان المعروض:** «تخصيص الخطوط»
* **المسار والفئة:** [`lib/features/settings/font_settings_screen.dart`](file:///f:/New%20folder%20(2)/new/tutorly/lib/features/settings/font_settings_screen.dart) — `FontSettingsScreen`
* **التشريح البصري:** قائمة لاختيار الخط العربي المفضل (Alexandria, Changa, Cairo, Almarai, Amiri, Tajawal) مع معاينة حية لحجم ونوع الخط.

#### 41. تخصيص نمط الثيم والأيقونات (Theme Customization Screen)
* **العنوان المعروض:** «تخصيص المظهر»
* **المسار والفئة:** [`lib/features/settings/theme_customization_screen.dart`](file:///f:/New%20folder%20(2)/new/tutorly/lib/features/settings/theme_customization_screen.dart) — `ThemeCustomizationScreen`
* **التشريح البصري:** اختيار باليت الألوان (Emerald, Sapphire, Amethyst, Ruby)، ونمط الأيقونات (Solar Outline, Solar Bold, Lucide, Hugeicons).

#### 42. إدارة قوالب رسائل الواتساب (WhatsApp Templates Screen)
* **العنوان المعروض:** «قوالب رسائل الواتساب»
* **المسار والفئة:** [`lib/features/settings/whatsapp_templates_screen.dart`](file:///f:/New%20folder%20(2)/new/tutorly/lib/features/settings/whatsapp_templates_screen.dart) — `WhatsAppTemplatesScreen`
* **التشريح البصري:** محرر لنصوص الرسائل التلقائية (رسالة الغياب، رسالة التذكير بموعد الحصة، رسالة الدرجات الشهرية، وإشعار تحصيل الرسوم) مع دعم المتغيرات مثل `{student_name}`, `{group_name}`.

#### 43. سلة المحذوفات واسترجاع البيانات (Trash Screen)
* **العنوان المعروض:** «سلة المحذوفات»
* **المسار والفئة:** [`lib/features/settings/trash_screen.dart`](file:///f:/New%20folder%20(2)/new/tutorly/lib/features/settings/trash_screen.dart) — `TrashScreen`
* **التشريح البصري:**
  * *القوائم:* العناصر المحذوفة مؤقتاً (طلاب، مجموعات، ملاحظات) بنظام الحذف اللين (Soft Delete).
  * *الأزرار:* زر استعادة العنصر، وزر الحذف النهائي الدائم مع رسالة تأكيد تحذيرية.
  * *الحالة الفارغة:* `EmptyState` — النص: «سلة المحذوفات فارغة»، الأيقونة: `Icons.delete_outline`.

#### 44. شاشة سياسة الخصوصية (Privacy Policy Screen)
* **العنوان المعروض:** «سياسة الخصوصية»
* **المسار والفئة:** [`lib/features/settings/privacy_policy_screen.dart`](file:///f:/New%20folder%20(2)/new/tutorly/lib/features/settings/privacy_policy_screen.dart) — `PrivacyPolicyScreen`
* **التشريح البصري:** عرض بنود الخصوصية والتأكيد على مبدأ حفظ وتشفير البيانات محلياً (Offline-First).

#### 45. خيارات وأدوات المطورين (Developer Options Screen)
* **العنوان المعروض:** «خيارات المطور»
* **المسار والفئة:** [`lib/features/developer/developer_options_screen.dart`](file:///f:/New%20folder%20(2)/new/tutorly/lib/features/developer/developer_options_screen.dart) — `DeveloperOptionsScreen`
* **التشريح البصري:**
  * *الأدوات:* زر توليد بيانات تجريبية وهمية (Mock Data Seed)، زر فحص قاعدة بيانات SQLite، تفريغ الكاش، وتفقد استجابة سحابة Firebase وCloudflare.

#### 46. شاشة عرض وثائق الـ PDF المستقلة (Pdf Viewer Screen)
* **العنوان المعروض:** «عرض المستند»
* **المسار والفئة:** [`lib/core/widgets/pdf_viewer_screen.dart`](file:///f:/New%20folder%20(2)/new/tutorly/lib/core/widgets/pdf_viewer_screen.dart) — `PdfViewerScreen`
* **التشريح البصري:** عارض شاشة كاملة مزود بـ `AppBar` يحوي اسم الملف وزر المشاركة وزر الطباعة المباشرة عبر الطابعات اللاسلكية.
