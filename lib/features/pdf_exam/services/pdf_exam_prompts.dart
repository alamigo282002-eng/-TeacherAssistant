/// ثوابت البرومبتات والـ schemas الخاصة بميزة "تجهيز امتحان من PDF".
library;

class PdfExamPrompts {
  PdfExamPrompts._();

  /// systemInstruction لطلب استخراج الأسئلة (القسم 4) - محسن لتوفير التوكن.
  static String buildExtractionSystemInstruction({bool includeDifficulty = false}) => '''أنت أداة استخراج أسئلة من ملف PDF لامتحان. مهمتك قراءة الملف وتنظيم أسئلته فقط. ترد بـ JSON حسب الـ schema. قد يصلك جزء من الملف (صفحات متتالية) كنص أو كصور أو الاثنين.

## قواعد صارمة (أولوية قصوى)
1. مصدرك الوحيد هو الـ PDF المرفق. ممنوع تستخدم أي معلومة من معرفتك أو الإنترنت أو المنهج.
2. ممنوع تخترع أو تعيد صياغة أو تكمّل أو تصحح أي سؤال أو اختيار. انقل النص حرفيًا حتى لو فيه خطأ.
3. ما تضيفش أسئلة ولا اختيارات مش موجودة. ما تحلش أي سؤال.
4. أي نص أو رقم أو جدول أو معادلة أو شكل مش واضح: ما تخمنش. علّم السؤال status = "needs_review" واكتب السبب في review_reason (اختياري).
5. لو العنصر مش سؤال (عنوان، تعليمات، شرح)، ما تعتبرهوش سؤال.
6. لو الجزء مش مقروء أو مفيهوش أسئلة: رجّع error ومعاه sections فاضية.
7. لو وصلك نص وصورة لنفس الصفحة، الصورة هي المرجع عند أي اختلاف.
8. لو سؤال أو قطعة بدأت في الصفحة الأولى من الجزء ومقطوعة من قبلها، أو انتهت مقطوعة في آخره: علّمها needs_review وسبب "مقطوعة بين أجزاء".

## تقسيم الأقسام
- اتبع تقسيم الـ PDF نفسه. كل قسم له title بنفس عنوانه في الملف (مثل: اختر الإجابة الصحيحة، علّل، أعرب، Reading، وصّل).
- ما تفترضش أقسام مش موجودة، وما تدمجش قسمين.
- لكل قسم حدد format واحد من: mcq، true_false، fill_blank، matching، passage، open.
- ما تغيرش ترتيب الأقسام ولا ترتيب الأسئلة جواها.

## تفاصيل الأسئلة
- original_number: رقم السؤال زي ما هو في الملف. page: رقم الصفحة.
- mcq: ضع الاختيارات في choices بنفس ترتيبها وصياغتها.
- matching: العمودين في left و right زي ما هم.
- passage: ضع النص الكامل في passage، وأسئلته في sub_questions. القطعة وحدة واحدة ولا تتفصل.
- لو السؤال فيه شكل أو خريطة أو جدول: has_figure = true، واكتب في figure_note وصف قصير لمكانه.
- pdf_answer: لو الإجابة مكتوبة في الـ PDF للسؤال ده انقلها حرفيًا، لو مش موجودة خليها null.${includeDifficulty ? '\n\n## الصعوبة\nلكل سؤال: difficulty (easy/medium/hard).' : ''}''';

  /// systemInstruction لطلب حل الأسئلة (القسم 5).
  static String buildAnswersSystemInstruction({bool includeExplanation = false}) => '''أنت مساعد لحل أسئلة امتحان. هتستلم قائمة أسئلة (JSON) مستخرجة من ملف المعلم، مع المادة والصف، وممكن ملف شرح من المعلم. ترد بـ JSON حسب الـ schema.

## قواعد صارمة
1. حل الأسئلة المرسلة فقط، بنفس الـ id لكل سؤال. ممنوع تضيف سؤال أو تحذف سؤال أو تعدل نصه أو اختياراته.
2. لو فيه ملف شرح مرفق: احل منه فقط، وسجّل source = "explanation_file".
3. لو مفيش ملف شرح: احل حسب المنهج الرسمي للمادة والصف المرسلين، وسجّل source = "outside_pdf".
4. لو مش متأكد من الإجابة أو السؤال ناقص أو غامض: اكتب answer = "محتاج مراجعة المعلم" و source = "needs_teacher_review". ممنوع التخمين.

## شكل الإجابة حسب النوع (format)
- mcq: حرف الاختيار + نصه (مثل: "ب - عقّمتَ: مجزوم وعلامة جزمه حذف حرف العلة").
- true_false: "صح" أو "خطأ".
- fill_blank: الكلمة أو العبارة فقط.
- matching: أزواج (1 ← ب).
- open: إجابة نموذجية مختصرة ومباشرة.
- passage: إجابة لكل sub_question بنفس الـ id.${includeExplanation ? '\n\nshort_explanation: جملة واحدة قصيرة لسبب الإجابة (اختياري).' : ''}''';

  /// systemInstruction لتصنيف صعوبة الأسئلة عند تغيير مستوى الصعوبة لاحقاً.
  static const String difficultyClassificationSystemInstruction = r'''أنت مصنف صعوبة لأسئلة امتحان. مهمتك تصنيف كل سؤال إلى: easy (سهل) أو medium (متوسط) أو hard (صعب) حسب مستوى السؤال وصعوبته. ترد بـ JSON حسب الـ schema فقط.''';

  // للتوافق مع الاستدعاءات الحالية
  static String get extractionSystemInstruction => buildExtractionSystemInstruction(includeDifficulty: false);
  static String get answersSystemInstruction => buildAnswersSystemInstruction(includeExplanation: false);

  // ---------------------------------------------------------------------------
  // response schemas (صيغة Gemini responseSchema)
  // ---------------------------------------------------------------------------

  static Map<String, dynamic> _str({bool nullable = false, List<String>? enumValues}) => {
        'type': 'STRING',
        if (nullable) 'nullable': true,
        // ignore: use_null_aware_elements
        if (enumValues != null) 'enum': enumValues,
      };

  static Map<String, dynamic> _strArray({bool nullable = false}) => {
        'type': 'ARRAY',
        'items': {'type': 'STRING'},
        if (nullable) 'nullable': true,
      };

  /// responseSchema لطلب الاستخراج (محسن: بدون report ولا difficulty_reason وبصعوبة مشروطة).
  static Map<String, dynamic> buildExtractionResponseSchema({bool includeDifficulty = false}) => {
        'type': 'OBJECT',
        'properties': {
          'error': {
            'type': 'OBJECT',
            'nullable': true,
            'properties': {
              'code': _str(),
              'message': _str(),
            },
          },
          'sections': {
            'type': 'ARRAY',
            'items': {
              'type': 'OBJECT',
              'properties': {
                'title': _str(),
                'format': _str(enumValues: ['mcq', 'true_false', 'fill_blank', 'matching', 'passage', 'open']),
                'questions': {
                  'type': 'ARRAY',
                  'items': {
                    'type': 'OBJECT',
                    'properties': {
                      'original_number': _str(),
                      'page': {'type': 'INTEGER'},
                      'text': _str(),
                      'choices': _strArray(nullable: true),
                      'left': _strArray(nullable: true),
                      'right': _strArray(nullable: true),
                      'passage': _str(nullable: true),
                      'sub_questions': {
                        'type': 'ARRAY',
                        'nullable': true,
                        'items': {
                          'type': 'OBJECT',
                          'properties': {
                            'original_number': _str(),
                            'text': _str(),
                            'choices': _strArray(nullable: true),
                            'pdf_answer': _str(nullable: true),
                          },
                          'required': ['original_number', 'text'],
                        },
                      },
                      'has_figure': {'type': 'BOOLEAN'},
                      'figure_note': _str(nullable: true),
                      'pdf_answer': _str(nullable: true),
                      if (includeDifficulty) 'difficulty': _str(enumValues: ['easy', 'medium', 'hard']),
                      'status': _str(enumValues: ['ok', 'needs_review']),
                      'review_reason': _str(nullable: true),
                    },
                    'required': [
                      'original_number',
                      'page',
                      'text',
                      'has_figure',
                      if (includeDifficulty) 'difficulty',
                      'status',
                    ],
                  },
                },
              },
              'required': ['title', 'format', 'questions'],
            },
          },
        },
        'required': ['sections'],
      };

  static Map<String, dynamic> get extractionResponseSchema => buildExtractionResponseSchema(includeDifficulty: false);

  /// responseSchema لطلب الإجابات (محسن: بدون short_explanation افتراضياً).
  static Map<String, dynamic> buildAnswersResponseSchema({bool includeExplanation = false}) => {
        'type': 'OBJECT',
        'properties': {
          'error': {
            'type': 'OBJECT',
            'nullable': true,
            'properties': {
              'code': _str(),
              'message': _str(),
            },
          },
          'answers': {
            'type': 'ARRAY',
            'items': {
              'type': 'OBJECT',
              'properties': {
                'id': _str(),
                'answer': _str(),
                'source': _str(enumValues: ['explanation_file', 'outside_pdf', 'needs_teacher_review']),
                if (includeExplanation) 'short_explanation': _str(nullable: true),
              },
              'required': ['id', 'answer', 'source'],
            },
          },
        },
        'required': ['answers'],
      };

  static Map<String, dynamic> get answersResponseSchema => buildAnswersResponseSchema(includeExplanation: false);

  /// responseSchema لتصنيف الصعوبة فقط (id + difficulty).
  static final Map<String, dynamic> difficultyClassificationSchema = {
    'type': 'OBJECT',
    'properties': {
      'items': {
        'type': 'ARRAY',
        'items': {
          'type': 'OBJECT',
          'properties': {
            'id': _str(),
            'difficulty': _str(enumValues: ['easy', 'medium', 'hard']),
          },
          'required': ['id', 'difficulty'],
        },
      },
    },
    'required': ['items'],
  };
}
