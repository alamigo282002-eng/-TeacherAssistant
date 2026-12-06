@AGENTS.md

# CLAUDE.md — Tutorly

اقرأ `@AGENTS.md` أولًا؛ هو المرجع الملزم للأوامر والقيود. هذا الملف يضيف توجيهًا مختصرًا لـ Claude Code فقط.

## ابدأ من هنا

- الخطة الحالية: `@CURRENT_TASK.md`.
- نظام التصميم ومعايير Anti-AI-Slop: `@DESIGN_SYSTEM.md`.
- المعمارية: `@docs/ARCHITECTURE.md`.
- المخطط والعلاقات: `@docs/DATABASE_SCHEMA.md`.
- الشاشات: `@docs/SCREENS.md`.
- القواعد البصرية/البرمجية: `@docs/CONVENTIONS.md`.
- الأخطاء المفتوحة: `@docs/KNOWN-ISSUES.md`.

## قبل أي تعديل

1. اقرأ الملف المستهدف كاملًا + Repository/Provider المرتبط.
2. تحقق أن الخطأ موجود فعلًا (grep/قراءة)، ولا تعتمد على التقرير وحده.
3. لا تلمس `lib/`, `android/`, `test/`, `pubspec.yaml` إن كانت المهمة تدقيقًا/توثيقًا فقط.

## بعد أي تعديل

```bash
C:\flutter\bin\flutter.bat analyze
C:\flutter\bin\flutter.bat test
```

- وثّق الفشل القائم بدل إخفائه.
- اختبر RTL + الوضع الداكن + شاشة صغيرة.
- لا تُنهِ المهمة بكود نصف مكتمل أو TODO غير مبرر.

## أسلوب العمل

- تعديلات صغيرة مركزة، بدون إعادة تنسيق واسعة.
- لا مكتبات جديدة دون مبرر مكتوب.
- اشرح النتيجة بالعربية، وأبقِ الأوامر/الأسماء البرمجية بالإنجليزية.
- عند الشك في كود ميت: «محتاج تحقق» بدل الحذف.

## مهارات جاهزة

`add-screen` · `db-migration` · `pre-finish-check` · `rtl-and-ui-check` · `fix-from-report` · `release-prep` — في `.claude/skills/`.

UI/architecture map: AI_UI_MAP.md. Update it in the same change whenever a screen, widget, provider, route, tab, or visible Arabic label is added, removed, or renamed.
