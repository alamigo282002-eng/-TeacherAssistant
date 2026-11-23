# Tutorly — AGENTS.md

> دليل الوكلاء العاملين على مشروع **Tutorly / مُساعِد المُعلِّم**.
> اقرأ هذا الملف أولًا، ثم الملفات المرتبطة في `docs/`.

## 1. ما هو المشروع؟

تطبيق Flutter (Android + Web) لإدارة عمل المدرّس الخصوصي: مجموعات، طلاب، حضور، امتحانات، مدفوعات، تقارير، ملاحظات، إشعارات، نسخ احتياطي مشفّر.
- اللغة والواجهة: عربية بالكامل، RTL.
- المعمارية: `Provider` + `ChangeNotifier`، وطبقة `Repositories` فوق SQLite عبر `sqflite`.
- قاعدة البيانات: `teacher_assistant.db` — الإصدار **2**، 19 جدولًا، WAL + Foreign Keys.
- السحابة اختيارية: Firebase Auth/Firestore + Cloudflare Worker للاختبارات الأونلاين + Gemini لتوليد امتحانات PDF.
- المبدأ: **Offline-First** — كل العمليات الأساسية يجب أن تعمل دون إنترنت.

Dart SDK: `^3.12.2` | نسخة التطبيق: `1.0.0+1` | التطبيق: `com.tutorly.app`

## 2. أوامر حقيقية

Flutter غير موجود في `PATH` على جهاز التطوير الحالي؛ استخدم المسار الكامل:

```bash
C:/flutter/bin/flutter analyze
C:/flutter/bin/flutter test
C:/flutter/bin/flutter run -d chrome
C:/flutter/bin/flutter run -d <device-id>
C:/flutter/bin/flutter build apk --release
C:/flutter/bin/flutter build appbundle --release
```

- `flutter test` **غير أخضر حاليًا**: 134 ناجح / 26 فاشل (23 منها بسبب ARCH-07). لا تفترض النجاح.
- `flutter analyze` يعطي 26 ملاحظة (6 warnings + 20 info، صفر errors).
- `flutter build appbundle` و`--analyze-size` **لم يُجرّبا** في التدقيق.
- لا يوجد `build_runner` في المشروع؛ لا تشغّل code generation.

## 3. هيكل المجلدات

```
lib/
  main.dart                 تهيئة Firebase (اختيارية) + الإشعارات + WorkManager
  app.dart                  MultiProvider + MaterialApp + الثيم + الحارس
  core/                     constants/ services/ utils/ theme/ widgets/
  data/database/            database_helper.dart: DDL + migrations + export/import
  data/models/              نماذج البيانات (toMap/fromMap/copyWith)
  data/repositories/        14 Repository (المصدر الوحيد لـ SQL)
  features/<feature>/       الشاشات + widgets + <name>_provider.dart
test/                       33 ملف اختبار
android/                    Manifest + التوقيع + الأصول
cloudflare_worker_quiz.js   Worker + D1 للاختبارات الأونلاين
```

## 4. قواعد الكود

1. **اتجاه الاعتماد:** `Screen/Widget → Provider → Repository → DatabaseHelper`. لا تكتب SQL داخل الشاشات.
2. **Offline-First:** لا تجعل أي عملية كتابة محلية تعتمد على Firebase/Supabase/شبكة. المزامنة إضافية وغير حاجزة.
3. **State:** استخدم `context.watch` للبناء و`context.read` للأحداث. لا تنشئ Provider داخل build.
4. **Async:** أغلق الـ controllers والـ timers في `dispose`. لا تستدعِ `setState` بعد `await` دون فحص `mounted`.
5. **الأمان:** ممنوع كتابة مفاتيح API أو أسرار داخل الكود. اقرأها من إعداد المستخدم/خادم وسيط.
6. **RTL:** كل واجهة جديدة تُختبر باتجاه RTL. استخدم `Directionality`/الثيم، ولا تعتمد على `left/right` الثابتة.
7. **الأرقام والتواريخ:** استخدم `intl` مع `ar_EG`؛ خزّن التواريخ ISO-8601 واعرضها منسّقة.
8. **النصوص:** العربية أولًا. لا تضع نصوصًا طويلة داخل الشاشات إن كان هناك مصدر مشترك مناسب.
9. **لا تحذف** ملفًا/مكتبة/أصلًا قبل التحقق من عدم الاستخدام (Imports + assets + Android XML + Worker). إن لم تتأكد اكتب «محتاج تحقق».
10. **الملفات المولّدة** (`*.g.dart`, `*.freezed.dart`, `build/`, `.dart_tool/`) لا تُعدّل يدويًا.

## 5. قاعدة البيانات

- DDL والـ migrations في `lib/data/database/database_helper.dart`.
- كل ترحيل يجب أن يكون آمنًا: افحص وجود الجدول/العمود قبل `ALTER TABLE`.
- أضف فهرسًا لأي عمود جديد يُستخدم في `WHERE`/`JOIN`/`ORDER BY` متكرر.
- أي جدول جديد يجب أن يُضاف إلى `exportAll` و`importAll` وإلا سيُفقد في النسخ الاحتياطي.
- القيود الحالية المهمة: `UNIQUE(student_id, date)` للحضور، و`UNIQUE(student_id, group_id, month, year)` للمدفوعات.
- التفاصيل: `docs/DATABASE_SCHEMA.md`.

## 6. الممنوعات

- ❌ حذف أو تعديل كود مصدري لأغراض التدقيق فقط.
- ❌ مفاتيح/أسرار مكتوبة في المصدر.
- ❌ استدعاء Firebase بشكل إلزامي داخل `Repositories` (المشكلة الحالية ARCH-07).
- ❌ `catch (_) {}` يخفي أخطاء البيانات.
- ❌ `DateTime.now().timeZoneName` لتهيئة `tz` (ليس IANA) — استخدم `flutter_timezone` أو اسمًا صريحًا.
- ❌ تعديل `android/app/build.gradle.kts` للتوقيع بمفتاح debug في الإصدارات النهائية.
- ❌ رفع APK/AAB أو `google-services.json` أو keystore إلى مستودع عام.

## 7. قبل ما تخلص (Definition of Done)

- [ ] `C:/flutter/bin/flutter analyze` بلا أخطاء جديدة (التحذيرات الحالية معروفة).
- [ ] `C:/flutter/bin/flutter test` — لا تكسر اختبارات ناجحة، ووثّق أي فشل قائم.
- [ ] اختبر التغيير على شاشة حقيقية/محاكي (وليس فقط قراءة كود).
- [ ] تحقق من RTL + الوضع الداكن + أحجام الشاشات الصغيرة.
- [ ] أي تغيير في DB له migration + فهرسة + تحديث `docs/DATABASE_SCHEMA.md`.
- [ ] حدّث `docs/KNOWN-ISSUES.md` إن أغلقت مشكلة أو اكتشفت أخرى.
- [ ] لا تترك `print` أو كودًا تجريبيًا أو TODO غير مبرر.

## 8. مراجع سريعة

- `docs/ARCHITECTURE.md` — الطبقات وتدفّق البيانات والقرارات.
- `docs/DATABASE_SCHEMA.md` — الجداول والعلاقات والفهارس.
- `docs/SCREENS.md` — خريطة الشاشات ومساراتها.
- `docs/CONVENTIONS.md` — التسمية والثيم وRTL والأخطاء.
- `docs/KNOWN-ISSUES.md` — المشاكل المعروفة بأولوياتها.
- `docs/ROADMAP.md` — خطة التطوير الشاملة: البنود مرتّبة بالأولوية (إضافات + تعديلات) مع معايير القبول. (`docs/ROADMAP.pdf` نسخة للعرض، تُولَّد عبر `docs/pdf_build/`).
- `App-Audit-Report.md` / `App-Audit-Report.pdf` — التدقيق الكامل (72 ملاحظة).
- UI/architecture map: AI_UI_MAP.md. Update it in the same change whenever a screen, widget, provider, route, tab, or visible Arabic label is added, removed, or renamed.
