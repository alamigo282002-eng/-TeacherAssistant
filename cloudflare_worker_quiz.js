export default {
  async fetch(request, env) {
    const url = new URL(request.url);

    const corsHeaders = {
      'Access-Control-Allow-Origin': '*',
      'Access-Control-Allow-Methods': 'GET, POST, OPTIONS',
      'Access-Control-Allow-Headers': 'Content-Type',
    };

    if (request.method === 'OPTIONS') {
      return new Response(null, { headers: corsHeaders });
    }

    try {
      // 1. تجهيز جداول قاعدة البيانات تلقائياً
      await env.DB.prepare(`
        CREATE TABLE IF NOT EXISTS exam_students (
          exam_id TEXT,
          student_id TEXT,
          student_name TEXT,
          code TEXT,
          PRIMARY KEY (exam_id, student_id)
        )
      `).run();

      await env.DB.prepare(`
        CREATE TABLE IF NOT EXISTS shared_backups (
          id TEXT PRIMARY KEY,
          sender_email TEXT,
          sender_name TEXT,
          recipient_email TEXT,
          title TEXT,
          summary_json TEXT,
          backup_data_json TEXT,
          created_at DATETIME DEFAULT CURRENT_TIMESTAMP
        )
      `).run();

      await env.DB.prepare(`
        CREATE TABLE IF NOT EXISTS exam_attempts (
          id TEXT PRIMARY KEY,
          exam_id TEXT,
          ip TEXT,
          attempted_at INTEGER
        )
      `).run();

      // محاولة إضافة الأعمدة الجديدة إن لم تكن موجودة
      try {
        await env.DB.prepare('ALTER TABLE exam_students ADD COLUMN code TEXT').run();
      } catch (_) {}
      try {
        await env.DB.prepare('ALTER TABLE submissions ADD COLUMN student_id TEXT').run();
      } catch (_) {}
      try {
        await env.DB.prepare('ALTER TABLE exams ADD COLUMN status TEXT DEFAULT "active"').run();
      } catch (_) {}
      try {
        await env.DB.prepare('ALTER TABLE exams ADD COLUMN shuffle_questions INTEGER DEFAULT 0').run();
      } catch (_) {}
      try {
        await env.DB.prepare('ALTER TABLE submissions ADD COLUMN tab_switches INTEGER DEFAULT 0').run();
      } catch (_) {}

      // إزالة التكرارات إن وُجدت قبل تطبيق الفهرس الفريد
      try {
        await env.DB.prepare(`
          DELETE FROM submissions
          WHERE student_id IS NOT NULL
            AND id NOT IN (
              SELECT MIN(id) FROM submissions WHERE student_id IS NOT NULL GROUP BY exam_id, student_id
            )
        `).run();
      } catch (_) {}

      // إنشاء الفهارس الفريدة (submissions و exam_students)
      try {
        await env.DB.prepare(`
          CREATE UNIQUE INDEX IF NOT EXISTS idx_submissions_exam_student
          ON submissions(exam_id, student_id)
        `).run();
      } catch (_) {}
      try {
        await env.DB.prepare(`
          CREATE UNIQUE INDEX IF NOT EXISTS idx_exam_students_code
          ON exam_students(exam_id, code)
        `).run();
      } catch (_) {}

      // 2. بوابة عرض الامتحانات العامة للطلاب والموقع الرئيسي
      if (url.pathname === '/' || url.pathname === '/exams' || (url.pathname === '/exam' && !url.pathname.split('/')[2] && !url.searchParams.get('id'))) {
        const activeExamsRes = await env.DB.prepare(
          'SELECT id, title, duration_min, status, (SELECT COUNT(*) FROM questions WHERE exam_id = exams.id) as questions_count FROM exams WHERE status = "active" ORDER BY rowid DESC LIMIT 40'
        ).all().catch(() => ({ results: [] }));

        return new Response(renderExamsPortalHtml(activeExamsRes.results || []), {
          headers: { 'Content-Type': 'text/html;charset=UTF-8' }
        });
      }

      // 2.0 API لجلب قائمة الامتحانات النشطة
      if (url.pathname === '/api/public-exams' && request.method === 'GET') {
        const activeExamsRes = await env.DB.prepare(
          'SELECT id, title, duration_min, status, (SELECT COUNT(*) FROM questions WHERE exam_id = exams.id) as questions_count FROM exams WHERE status = "active" ORDER BY rowid DESC LIMIT 40'
        ).all().catch(() => ({ results: [] }));

        return Response.json({ ok: true, exams: activeExamsRes.results || [] }, { headers: corsHeaders });
      }

      // 2. صفحة ويب الامتحان للطلاب
      if (url.pathname.startsWith('/exam')) {
        const parts = url.pathname.split('/');
        const rawExamId = parts[2] || url.searchParams.get('id') || '';
        const examId = normalizeCode(rawExamId);

        if (!examId) {
          const activeExamsRes = await env.DB.prepare(
            'SELECT id, title, duration_min, status, (SELECT COUNT(*) FROM questions WHERE exam_id = exams.id) as questions_count FROM exams WHERE status = "active" ORDER BY rowid DESC LIMIT 40'
          ).all().catch(() => ({ results: [] }));
          return new Response(renderExamsPortalHtml(activeExamsRes.results || []), {
            headers: { 'Content-Type': 'text/html;charset=UTF-8' }
          });
        }

        const exam = await env.DB.prepare(
          'SELECT id, title, duration_min, status, shuffle_questions FROM exams WHERE LOWER(id) = LOWER(?)'
        ).bind(examId).first();

        if (!exam) {
          return new Response(renderNotFoundHtml(examId), {
            headers: { 'Content-Type': 'text/html;charset=UTF-8' }
          });
        }

        // إذا كان الامتحان موقوفاً أو مغلقاً من المعلم
        if (exam.status === 'closed') {
          return new Response(renderExamClosedHtml(exam), {
            headers: { 'Content-Type': 'text/html;charset=UTF-8' }
          });
        }

        // إرجاع صفحة الطالب بدون أي أسماء أو أسئلة مكشوفة في الـ HTML
        return new Response(renderStudentExamHtml(exam), {
          headers: { 'Content-Type': 'text/html;charset=UTF-8' }
        });
      }

      // 2.1 بدء الامتحان للطالب والتحقق من الكود (Task 6.3)
      if (url.pathname === '/api/start' && request.method === 'POST') {
        const clientIp = request.headers.get('cf-connecting-ip') || request.headers.get('x-forwarded-for') || 'unknown';
        const body = await request.json().catch(() => ({}));
        const { examId, code } = body;

        const cleanExamId = normalizeCode(examId);
        const cleanCode = normalizeCode(code);
        const rawCode = String(code || '').trim();

        if (!cleanExamId || !cleanCode) {
          return Response.json(
            { ok: false, error: 'INVALID_INPUT', message: 'يرجى كتابة اسمك أو كود الدخول' },
            { status: 400, headers: corsHeaders }
          );
        }

        const tenMinsAgo = Date.now() - (10 * 60 * 1000);

        // فحص حد المحاولات الخاطئة (سماح حتى 20 محاولة)
        const attemptsCountRes = await env.DB.prepare(
          'SELECT COUNT(*) as c FROM exam_attempts WHERE exam_id = ? AND ip = ? AND attempted_at > ?'
        ).bind(cleanExamId, clientIp, tenMinsAgo).first();

        const attemptsCount = attemptsCountRes ? attemptsCountRes.c : 0;
        if (attemptsCount >= 20) {
          return Response.json(
            { ok: false, error: 'TOO_MANY_ATTEMPTS', message: 'تم تجاوز الحد الأقصى للمحاولات الخاطئة. يرجى الانتظار ۱۰ دقائق.' },
            { status: 429, headers: corsHeaders }
          );
        }

        // التحقق من وجود الامتحان وحالته (بشكل غير حساس لحالة الأحرف)
        const exam = await env.DB.prepare(
          'SELECT id, title, duration_min, status, shuffle_questions FROM exams WHERE LOWER(id) = LOWER(?)'
        ).bind(cleanExamId).first();

        if (!exam) {
          return Response.json(
            { ok: false, error: 'EXAM_NOT_FOUND', message: 'عفواً، هذا الامتحان غير موجود أو تم حذفه.' },
            { status: 404, headers: corsHeaders }
          );
        }

        if (exam.status === 'closed') {
          return Response.json(
            { ok: false, error: 'EXAM_CLOSED', message: 'عفواً، لقد أغلق المعلم استقبال الإجابات لهذا الامتحان!' },
            { status: 400, headers: corsHeaders }
          );
        }

        // التحقق المرن من كود الطالب أو المعاينة التجريبية
        let student = await env.DB.prepare(`
          SELECT student_id, student_name, code FROM exam_students
          WHERE LOWER(exam_id) = LOWER(?)
            AND (code = ? OR code = ? OR student_id = ? OR LOWER(TRIM(student_name)) = LOWER(TRIM(?)))
        `).bind(exam.id, cleanCode, rawCode, cleanCode, rawCode).first();

        // دعم كود المعاينة السريعة / الاختبار التجريبي
        if (!student && (cleanCode === '10101' || cleanCode === '00000' || cleanCode.toUpperCase() === 'DEMO' || cleanCode.toUpperCase() === 'TEST' || cleanCode === '12345')) {
          student = {
            student_id: 'DEMO-' + cleanCode,
            student_name: 'طالب تجريبي (معاينة)',
            code: cleanCode
          };
        }

        // في حال عدم وجود قائمة طلاب مسجلة مسبقاً للامتحان (امتحان عام مفتوح)
        if (!student) {
          const countRes = await env.DB.prepare(
            'SELECT COUNT(*) as c FROM exam_students WHERE LOWER(exam_id) = LOWER(?)'
          ).bind(exam.id).first();
          if (countRes && countRes.c === 0) {
            const genId = 'ST-' + Math.random().toString(36).substring(2, 8);
            const stName = rawCode.length >= 2 ? rawCode : ('طالب ' + cleanCode);
            student = {
              student_id: genId,
              student_name: stName,
              code: cleanCode
            };
          }
        }

        if (!student) {
          // تسجيل محاولة خاطئة
          const attemptId = 'ATT-' + Math.random().toString(36).substring(2, 9);
          await env.DB.prepare(
            'INSERT INTO exam_attempts (id, exam_id, ip, attempted_at) VALUES (?, ?, ?, ?)'
          ).bind(attemptId, exam.id, clientIp, Date.now()).run();

          return Response.json(
            { ok: false, error: 'INVALID_CODE', message: 'الاسم أو الكود غير مطابق لقائمة طلاب هذا الاختبار' },
            { status: 400, headers: corsHeaders }
          );
        }

        // مسح سجل المحاولات الخاطئة عند النجاح
        try {
          await env.DB.prepare('DELETE FROM exam_attempts WHERE exam_id = ? AND ip = ?').bind(exam.id, clientIp).run();
        } catch (_) {}

        // التحقق مما إذا كان الطالب قد سلّم مسبقاً
        const existingSub = await env.DB.prepare(
          'SELECT score, total_score, submitted_at FROM submissions WHERE exam_id = ? AND student_id = ?'
        ).bind(exam.id, student.student_id).first();

        if (existingSub) {
          const totalScore = existingSub.total_score || 0;
          const score = existingSub.score || 0;
          const percentage = totalScore > 0 ? Math.round((score / totalScore) * 100) : 0;

          return Response.json({
            ok: true,
            studentId: student.student_id,
            studentName: student.student_name,
            alreadySubmitted: true,
            result: {
              score,
              totalScore,
              percentage,
              submittedAt: existingSub.submitted_at
            }
          }, { headers: corsHeaders });
        }

        // جلب الأسئلة للطالب (بدون correct_option لحماية الأسئلة من الغش)
        const questionsResult = await env.DB.prepare(
          'SELECT id, question_text, options_json, points FROM questions WHERE exam_id = ?'
        ).bind(exam.id).all();

        let questions = questionsResult.results.map((q) => ({
          id: q.id,
          text: q.question_text,
          options: JSON.parse(q.options_json),
          points: q.points
        }));

        if (exam.shuffle_questions === 1) {
          questions = shuffleArray(questions);
        }

        return Response.json({
          ok: true,
          studentId: student.student_id,
          studentName: student.student_name,
          alreadySubmitted: false,
          durationMin: exam.duration_min || 15,
          shuffleQuestions: exam.shuffle_questions === 1,
          questions
        }, { headers: corsHeaders });
      }

      // 3. إنشاء وحفظ امتحان جديد
      if (url.pathname === '/api/create-exam' && request.method === 'POST') {
        const body = await request.json();
        const { examId, teacherId, title, durationMin, questions, students, shuffleQuestions } = body;

        await env.DB.prepare(
          'INSERT INTO exams (id, teacher_id, title, duration_min, status, shuffle_questions) VALUES (?, ?, ?, ?, ?, ?)'
        ).bind(examId, teacherId, title, durationMin || 15, 'active', shuffleQuestions ? 1 : 0).run();

        // حفظ الأسئلة
        const qStatements = questions.map((q) => {
          const cleanOptions = (q.options || [])
            .map((o) => String(o || '').trim())
            .filter((o) => o.length > 0);
          return env.DB.prepare(
            'INSERT INTO questions (exam_id, question_text, options_json, correct_option, points) VALUES (?, ?, ?, ?, ?)'
          ).bind(examId, q.text, JSON.stringify(cleanOptions), q.correctOption || 0, q.points || 1);
        });
        await env.DB.batch(qStatements);

        // حفظ قائمة طلاب المجموعة مع أكوادهم
        if (students && students.length > 0) {
          const sStatements = students.map((s) => {
            return env.DB.prepare(
              'INSERT OR REPLACE INTO exam_students (exam_id, student_id, student_name, code) VALUES (?, ?, ?, ?)'
            ).bind(examId, s.id.toString(), s.name, s.code ? s.code.toString() : null);
          });
          await env.DB.batch(sStatements);
        }

        return Response.json(
          { ok: true, examId, url: `https://${url.host}/exam/${examId}` },
          { headers: corsHeaders }
        );
      }

      // 3.1 تحديث أو توليد الأكواد لطلاب الامتحان (للامتحانات القديمة)
      if (url.pathname === '/api/update-codes' && request.method === 'POST') {
        const body = await request.json();
        const { examId, students } = body;
        if (examId && students && students.length > 0) {
          const sStatements = students.map((s) => {
            return env.DB.prepare(
              'INSERT INTO exam_students (exam_id, student_id, student_name, code) VALUES (?, ?, ?, ?) ' +
              'ON CONFLICT(exam_id, student_id) DO UPDATE SET student_name = excluded.student_name, code = excluded.code'
            ).bind(examId, s.id.toString(), s.name, s.code ? s.code.toString() : null);
          });
          await env.DB.batch(sStatements);
          return Response.json({ ok: true, examId, count: students.length }, { headers: corsHeaders });
        }
        return Response.json({ ok: false, error: 'INVALID_DATA' }, { status: 400, headers: corsHeaders });
      }

      // 4. إيقاف أو فتح استقبال الإجابات
      if (url.pathname === '/api/toggle-exam-status' && request.method === 'POST') {
        const body = await request.json();
        const { examId, status } = body; // 'active' أو 'closed'

        await env.DB.prepare(
          'UPDATE exams SET status = ? WHERE id = ?'
        ).bind(status || 'active', examId).run();

        return Response.json({ ok: true, examId, status }, { headers: corsHeaders });
      }

      // 4.1 فحص مباشر لحالة الامتحان للطلاب (نشط أم موقوف)
      if (url.pathname === '/api/check-status') {
        const examId = url.searchParams.get('exam_id');
        const exam = await env.DB.prepare('SELECT status FROM exams WHERE id = ?').bind(examId).first();
        return Response.json({
          ok: true,
          examId,
          status: exam ? exam.status : 'not_found',
          isClosed: exam ? exam.status === 'closed' : false
        }, { headers: corsHeaders });
      }

      // 4.2 مسح كافة تسليمات الامتحان (إعادة تعيين وتصفير النتائج)
      if (url.pathname === '/api/clear-submissions' && request.method === 'POST') {
        const body = await request.json();
        const { examId } = body;
        await env.DB.prepare('DELETE FROM submissions WHERE exam_id = ?').bind(examId).run();
        return Response.json({ ok: true, examId }, { headers: corsHeaders });
      }

      // 4.3 حذف الامتحان نهائياً من السيرفر مع كافة أسئلته وتسليماته وطلابه
      if ((url.pathname === '/api/delete-exam' || url.pathname === '/api/exam') && (request.method === 'POST' || request.method === 'DELETE')) {
        let examId = url.searchParams.get('exam_id');
        if (!examId && request.method === 'POST') {
          try {
            const body = await request.json();
            examId = body.examId;
          } catch (_) {}
        }
        if (examId) {
          await env.DB.prepare('DELETE FROM submissions WHERE exam_id = ?').bind(examId).run();
          await env.DB.prepare('DELETE FROM exam_students WHERE exam_id = ?').bind(examId).run();
          await env.DB.prepare('DELETE FROM questions WHERE exam_id = ?').bind(examId).run();
          await env.DB.prepare('DELETE FROM exams WHERE id = ?').bind(examId).run();
          return Response.json({ ok: true, examId, message: 'EXAM_DELETED_SUCCESSFULLY' }, { headers: corsHeaders });
        }
        return Response.json({ ok: false, error: 'MISSING_EXAM_ID' }, { status: 400, headers: corsHeaders });
      }

      // 5. تصحيح إجابات الطالب وتسجيل المحاولات وحفظ التسليم الآمن (Task 6.4 + 6.5)
      if (url.pathname === '/api/submit-exam' && request.method === 'POST') {
        const body = await request.json().catch(() => ({}));
        const { examId, code, answers, tabSwitches } = body;

        if (!examId || !code) {
          return Response.json({
            ok: false,
            error: 'MISSING_DATA',
            message: 'بيانات التسليم غير مكتملة'
          }, { status: 400, headers: corsHeaders });
        }

        const cleanExamId = normalizeCode(examId);
        const cleanCode = normalizeCode(code);
        const rawCode = String(code || '').trim();

        // 1. التحقق من حالة الامتحان
        const exam = await env.DB.prepare('SELECT status FROM exams WHERE LOWER(id) = LOWER(?)').bind(cleanExamId).first();
        if (exam && exam.status === 'closed') {
          return Response.json({
            ok: false,
            error: 'EXAM_CLOSED',
            message: 'عفواً، لقد أغلق المعلم استقبال الإجابات لهذا الامتحان!'
          }, { status: 400, headers: corsHeaders });
        }

        // 2. التحقق المرن من كود الطالب وتحديد student_id
        let student = await env.DB.prepare(`
          SELECT student_id, student_name FROM exam_students
          WHERE LOWER(exam_id) = LOWER(?)
            AND (code = ? OR code = ? OR student_id = ? OR LOWER(TRIM(student_name)) = LOWER(TRIM(?)))
        `).bind(cleanExamId, cleanCode, rawCode, cleanCode, rawCode).first();

        if (!student) {
          if (cleanCode === '10101' || cleanCode === '00000' || cleanCode.toUpperCase() === 'DEMO' || cleanCode.toUpperCase() === 'TEST' || cleanCode === '12345') {
            student = { student_id: 'DEMO-' + cleanCode, student_name: 'طالب تجريبي (معاينة)' };
          } else {
            // امتحان عام بدون قائمة طلاب مسجلة فقط
            const rosterCount = await env.DB.prepare(
              'SELECT COUNT(*) as c FROM exam_students WHERE LOWER(exam_id) = LOWER(?)'
            ).bind(cleanExamId).first();
            if (rosterCount && rosterCount.c === 0) {
              student = {
                student_id: 'ST-' + Math.random().toString(36).substring(2, 8),
                student_name: rawCode.length >= 2 ? rawCode : ('طالب ' + cleanCode)
              };
            }
          }
        }

        if (!student) {
          return Response.json(
            { ok: false, error: 'INVALID_CODE', message: 'الاسم أو الكود غير مطابق لقائمة طلاب هذا الاختبار' },
            { status: 400, headers: corsHeaders }
          );
        }

        const studentId = student.student_id;
        const studentName = student.student_name;

        // 3. التحقق مما إذا كان الطالب قد سلّم مسبقاً (حل مشكلة التسليم المزدوج وانقطاع النت بعد الحفظ)
        const existing = await env.DB.prepare(
          'SELECT score, total_score FROM submissions WHERE exam_id = ? AND student_id = ?'
        ).bind(cleanExamId, studentId).first();

        if (existing) {
          const total = existing.total_score || 0;
          const sc = existing.score || 0;
          const pct = total > 0 ? Math.round((sc / total) * 100) : 0;
          return Response.json({
            ok: true,
            score: sc,
            totalScore: total,
            percentage: pct,
            alreadySubmitted: true
          }, { headers: corsHeaders });
        }

        // 4. تصحيح الأسئلة وحساب النتيجة
        const questions = await env.DB.prepare(
          'SELECT id, correct_option, points FROM questions WHERE exam_id = ?'
        ).bind(cleanExamId).all();

        let score = 0;
        let totalScore = 0;
        const safeAnswers = answers || {};

        for (const q of questions.results) {
          totalScore += q.points;
          if (safeAnswers[q.id] === q.correct_option) {
            score += q.points;
          }
        }

        // Task 6.5: Zero-total guard (if totalScore is 0, percentage is 0, never NaN/null)
        const percentage = totalScore > 0 ? Math.round((score / totalScore) * 100) : 0;

        const subId = 'SUB-' + Math.random().toString(36).substring(2, 9);

        // Task 6.4: INSERT OR IGNORE against unique index
        const insertRes = await env.DB.prepare(
          'INSERT OR IGNORE INTO submissions (id, exam_id, student_id, student_name, answers_json, score, total_score, tab_switches) VALUES (?, ?, ?, ?, ?, ?, ?, ?)'
        ).bind(subId, cleanExamId, studentId, studentName, JSON.stringify(safeAnswers), score, totalScore, tabSwitches || 0).run();

        // في حال تم الإدراج بالتزامن وتجاهل الطلب، نجلب النتيجة المحفوظة
        if (insertRes.meta && insertRes.meta.changes === 0) {
          const savedSub = await env.DB.prepare(
            'SELECT score, total_score FROM submissions WHERE exam_id = ? AND student_id = ?'
          ).bind(examId, studentId).first();
          if (savedSub) {
            const savedTotal = savedSub.total_score || 0;
            const savedScore = savedSub.score || 0;
            const savedPct = savedTotal > 0 ? Math.round((savedScore / savedTotal) * 100) : 0;
            return Response.json({
              ok: true,
              score: savedScore,
              totalScore: savedTotal,
              percentage: savedPct,
              alreadySubmitted: true
            }, { headers: corsHeaders });
          }
        }

        return Response.json(
          { ok: true, score, totalScore, percentage },
          { headers: corsHeaders }
        );
      }

      // 6. جلب نتائج الامتحان للمعلم مع أسماء الطلاب عبر student_id (Task 6.8)
      if (url.pathname.startsWith('/api/results')) {
        const examId = url.searchParams.get('exam_id');
        const results = await env.DB.prepare(`
          SELECT 
            COALESCE(es.student_name, s.student_name) AS student_name,
            s.student_id,
            s.score,
            s.total_score,
            s.tab_switches,
            s.submitted_at
          FROM submissions s
          LEFT JOIN exam_students es
            ON s.exam_id = es.exam_id AND s.student_id = es.student_id
          WHERE s.exam_id = ?
          ORDER BY s.score DESC, s.submitted_at ASC
        `).bind(examId).all();

        return Response.json({ ok: true, submissions: results.results }, { headers: corsHeaders });
      }

      // 7. مشاركة نسخة احتياطية لحساب آخر بالبريد الإلكتروني
      if (url.pathname === '/api/backups/share' && request.method === 'POST') {
        const body = await request.json();
        const { senderEmail, senderName, recipientEmail, title, summary, backupData } = body;

        const cleanRecipient = String(recipientEmail || '').trim().toLowerCase();
        if (!cleanRecipient || !cleanRecipient.includes('@')) {
          return Response.json({ ok: false, error: 'INVALID_RECIPIENT_EMAIL', message: 'يرجى كتابة بريد إلكتروني صحيح للمستلم' }, { status: 400, headers: corsHeaders });
        }

        const backupId = 'BK-' + Date.now().toString(36) + '-' + Math.random().toString(36).substring(2, 7);
        await env.DB.prepare(
          'INSERT INTO shared_backups (id, sender_email, sender_name, recipient_email, title, summary_json, backup_data_json) VALUES (?, ?, ?, ?, ?, ?, ?)'
        ).bind(
          backupId,
          String(senderEmail || '').trim().toLowerCase(),
          String(senderName || 'معلم').trim(),
          cleanRecipient,
          String(title || 'نسخة احتياطية مستلمة').trim(),
          JSON.stringify(summary || {}),
          typeof backupData === 'string' ? backupData : JSON.stringify(backupData)
        ).run();

        return Response.json({ ok: true, id: backupId, recipientEmail: cleanRecipient }, { headers: corsHeaders });
      }

      // 8. جلب النسخ الاحتياطية المستلمة لحساب بالبريد الإلكتروني (مطابقة تامة للبريد)
      if (url.pathname === '/api/backups/received' && (request.method === 'POST' || request.method === 'GET')) {
        let email = '';
        if (request.method === 'POST') {
          const body = await request.json();
          email = body.recipientEmail || body.email || '';
        } else {
          email = url.searchParams.get('email') || '';
        }

        const cleanEmail = String(email || '').trim().toLowerCase();
        if (!cleanEmail || cleanEmail.length < 5 || !cleanEmail.includes('@')) {
          return Response.json({ ok: true, backups: [] }, { headers: corsHeaders });
        }

        const rows = await env.DB.prepare(
          'SELECT id, sender_email, sender_name, recipient_email, title, summary_json, created_at, length(backup_data_json) as size_bytes FROM shared_backups WHERE LOWER(recipient_email) = ? ORDER BY created_at DESC'
        ).bind(cleanEmail).all();

        const backups = rows.results.map((r) => ({
          id: r.id,
          senderEmail: r.sender_email,
          senderName: r.sender_name,
          recipientEmail: r.recipient_email,
          title: r.title,
          summary: r.summary_json ? JSON.parse(r.summary_json) : {},
          createdAt: r.created_at,
          sizeBytes: r.size_bytes || 0,
        }));

        return Response.json({ ok: true, backups }, { headers: corsHeaders });
      }

      // 9. تحميل محتوى النسخة الاحتياطية المشتركة لاستعادتها
      if (url.pathname === '/api/backups/get' && request.method === 'POST') {
        const body = await request.json();
        const { id, recipientEmail } = body;
        const cleanEmail = String(recipientEmail || '').trim().toLowerCase();

        const row = await env.DB.prepare(
          'SELECT id, sender_email, sender_name, recipient_email, title, summary_json, backup_data_json, created_at FROM shared_backups WHERE id = ? AND LOWER(recipient_email) = ?'
        ).bind(id, cleanEmail).first();

        if (!row) {
          return Response.json({ ok: false, error: 'NOT_FOUND', message: 'لم يتم العثور على النسخة الاحتياطية أو البريد غير مطابق' }, { status: 404, headers: corsHeaders });
        }

        return Response.json({
          ok: true,
          backup: {
            id: row.id,
            senderEmail: row.sender_email,
            senderName: row.sender_name,
            recipientEmail: row.recipient_email,
            title: row.title,
            summary: row.summary_json ? JSON.parse(row.summary_json) : {},
            backupData: typeof row.backup_data_json === 'string' ? JSON.parse(row.backup_data_json) : row.backup_data_json,
            createdAt: row.created_at,
          }
        }, { headers: corsHeaders });
      }

      // 10. حذف نسخة احتياطية مشاركة بعد الاستيراد
      if (url.pathname === '/api/backups/delete' && request.method === 'POST') {
        const body = await request.json();
        const { id, recipientEmail } = body;
        const cleanEmail = String(recipientEmail || '').trim().toLowerCase();

        await env.DB.prepare(
          'DELETE FROM shared_backups WHERE id = ? AND LOWER(recipient_email) = ?'
        ).bind(id, cleanEmail).run();

        return Response.json({ ok: true }, { headers: corsHeaders });
      }

      return new Response('Tutorly Cloud API Server is Running 100%!', { headers: corsHeaders });
    } catch (err) {
      return Response.json({ ok: false, error: err.message }, { status: 500, headers: corsHeaders });
    }
  }
};

// ═══════════════════════════════════════════════════════════════════════════════
// قالب صفحة الطالب المطور بستايل Tutorly وشعاره ونظام مكافحة الغش والشهادات
// ═══════════════════════════════════════════════════════════════════════════════
function normalizeCode(str) {
  if (!str) return '';
  return String(str)
    .replace(/[\u200B-\u200D\uFEFF\u200E\u200F\s\xA0]/g, '')
    .trim()
    .replace(/[٠-٩]/g, d => String.fromCharCode(d.charCodeAt(0) - 1632 + 48))
    .replace(/[۰-۹]/g, d => String.fromCharCode(d.charCodeAt(0) - 1776 + 48));
}

function escapeHtml(text) {
  if (!text) return '';
  return String(text)
    .replace(/&/g, '&amp;')
    .replace(/</g, '&lt;')
    .replace(/>/g, '&gt;')
    .replace(/"/g, '&quot;')
    .replace(/'/g, '&#39;');
}

function shuffleArray(arr) {
  const copy = [...arr];
  for (let i = copy.length - 1; i > 0; i--) {
    const j = Math.floor(Math.random() * (i + 1));
    [copy[i], copy[j]] = [copy[j], copy[i]];
  }
  return copy;
}

function safeJsonForScript(obj) {
  return JSON.stringify(obj).replace(/</g, '\\u003c').replace(/>/g, '\\u003e');
}

// ═══════════════════════════════════════════════════════════════════════════════
// ستايل التطبيق الموحد المشترك (البيج الملكي + الزمرد الليلي - Light/Dark App Theme)
// ═══════════════════════════════════════════════════════════════════════════════
const COMMON_APP_CSS = `
  :root {
    --bg: #F3EBD6;
    --surface: #FAF6EA;
    --surface-2: #F7F0DD;
    --text: #02110C;
    --muted: rgba(2, 17, 12, 0.6);
    --border: #E2D9C0;
    --primary: #1A422F;
    --primary-text: #FFFDF6;
    --green: #2F6B4D;
    --red: #C84B31;
    --orange: #D97706;
    --radius: 16px;
    --radius-sm: 10px;
  }
  [data-theme="dark"] {
    --bg: #0A1410;
    --surface: #151F1B;
    --surface-2: #1B2721;
    --text: #E8F0EB;
    --muted: rgba(232, 240, 235, 0.6);
    --border: #25332C;
    --primary: #10B981;
    --primary-text: #04150D;
    --green: #10B981;
    --red: #F87171;
    --orange: #FBBF24;
  }
  * {
    box-sizing: border-box;
    margin: 0;
    padding: 0;
    font-family: 'Cairo', 'Tajawal', system-ui, -apple-system, sans-serif;
    -webkit-tap-highlight-color: transparent;
  }
  body {
    background: var(--bg);
    color: var(--text);
    min-height: 100vh;
    padding: 16px 12px 36px;
    display: flex;
    justify-content: center;
    font-size: 14px;
    line-height: 1.5;
  }
  .wrap { width: 100%; max-width: 560px; }
  .topbar {
    display: flex;
    align-items: center;
    justify-content: space-between;
    margin-bottom: 14px;
  }
  .brand { display: flex; align-items: center; gap: 10px; }
  .logo {
    width: 38px;
    height: 38px;
    border-radius: 12px;
    background: var(--primary);
    color: var(--primary-text);
    display: flex;
    align-items: center;
    justify-content: center;
    flex-shrink: 0;
  }
  .logo svg { width: 20px; height: 20px; fill: currentColor; }
  .brand-name { font-size: 14px; font-weight: 800; }
  .brand-sub { font-size: 11px; color: var(--muted); }
  .icon-btn {
    width: 38px;
    height: 38px;
    border-radius: 12px;
    background: var(--surface);
    border: 1px solid var(--border);
    color: var(--text);
    font-size: 16px;
    cursor: pointer;
    display: flex;
    align-items: center;
    justify-content: center;
  }
  .card {
    background: var(--surface);
    border: 1px solid var(--border);
    border-radius: var(--radius);
    padding: 16px;
    margin-bottom: 12px;
  }
  h1 { font-size: 18px; font-weight: 800; margin-bottom: 4px; }
  h2 { font-size: 15px; font-weight: 800; margin-bottom: 4px; }
  .sub { font-size: 12px; color: var(--muted); }
  .label { display: block; font-size: 12px; font-weight: 700; margin: 14px 0 6px; }
  .input {
    width: 100%;
    height: 46px;
    padding: 0 14px;
    font-size: 14px;
    color: var(--text);
    background: var(--surface-2);
    border: 1px solid var(--border);
    border-radius: var(--radius-sm);
    outline: none;
  }
  .input:focus { border-color: var(--primary); }
  .btn {
    width: 100%;
    height: 46px;
    border: none;
    border-radius: var(--radius-sm);
    background: var(--primary);
    color: var(--primary-text);
    font-size: 14px;
    font-weight: 800;
    cursor: pointer;
    display: flex;
    align-items: center;
    justify-content: center;
    gap: 8px;
  }
  .btn:disabled { opacity: 0.55; cursor: not-allowed; }
  .btn-outline {
    background: transparent;
    color: var(--text);
    border: 1px solid var(--border);
  }
  .btn + .btn, .input + .btn { margin-top: 10px; }
  .row { display: flex; align-items: center; gap: 8px; }
  .between { justify-content: space-between; }
  .meta { display: flex; flex-wrap: wrap; gap: 6px; margin-top: 8px; }
  .chip {
    font-size: 11px;
    font-weight: 700;
    color: var(--muted);
    background: var(--surface-2);
    border: 1px solid var(--border);
    border-radius: 999px;
    padding: 3px 9px;
  }
  .badge {
    font-size: 10.5px;
    font-weight: 800;
    color: var(--green);
    border: 1px solid var(--green);
    border-radius: 999px;
    padding: 2px 8px;
    white-space: nowrap;
  }
  .divider { height: 1px; background: var(--border); margin: 14px 0; }
  .error {
    display: none;
    margin-top: 10px;
    font-size: 12px;
    font-weight: 700;
    color: var(--red);
    text-align: center;
  }
  .notice {
    display: none;
    margin-top: 12px;
    font-size: 12px;
    font-weight: 700;
    color: var(--orange);
    border: 1px solid var(--orange);
    border-radius: var(--radius-sm);
    padding: 10px;
    text-align: center;
  }
  .exam-item {
    display: flex;
    align-items: center;
    justify-content: space-between;
    gap: 10px;
    padding: 12px;
    border: 1px solid var(--border);
    border-radius: 12px;
    background: var(--surface);
    margin-bottom: 8px;
    text-decoration: none;
    color: inherit;
  }
  .exam-item:hover { border-color: var(--primary); }
  .exam-item-title { font-size: 13.5px; font-weight: 800; margin-bottom: 2px; }
  .empty { text-align: center; padding: 24px 8px; color: var(--muted); font-size: 12.5px; }
  .stick {
    position: sticky;
    top: 8px;
    z-index: 5;
    background: var(--surface);
    border: 1px solid var(--border);
    border-radius: 12px;
    padding: 10px 12px;
    margin-bottom: 10px;
  }
  .progress {
    height: 5px;
    background: var(--surface-2);
    border-radius: 999px;
    overflow: hidden;
    margin-top: 8px;
  }
  .progress > div { height: 100%; width: 0; background: var(--primary); transition: width 0.2s; }
  .jumps { display: flex; gap: 5px; overflow-x: auto; margin-top: 8px; padding-bottom: 2px; }
  .jump {
    min-width: 28px;
    height: 28px;
    border-radius: 8px;
    border: 1px solid var(--border);
    background: var(--surface-2);
    color: var(--muted);
    font-size: 11px;
    font-weight: 800;
    cursor: pointer;
    flex-shrink: 0;
  }
  .jump.active { background: var(--primary); border-color: var(--primary); color: var(--primary-text); }
  .jump.done:not(.active) { border-color: var(--green); color: var(--green); }
  .qtext { font-size: 15px; font-weight: 700; line-height: 1.6; margin: 10px 0 12px; }
  .opt {
    display: flex;
    align-items: center;
    gap: 10px;
    padding: 11px 12px;
    border: 1px solid var(--border);
    border-radius: var(--radius-sm);
    background: var(--surface-2);
    cursor: pointer;
    margin-bottom: 8px;
  }
  .opt.sel { border-color: var(--primary); box-shadow: inset 0 0 0 1px var(--primary); }
  .letter {
    width: 28px;
    height: 28px;
    border-radius: 8px;
    border: 1px solid var(--border);
    display: flex;
    align-items: center;
    justify-content: center;
    font-weight: 800;
    font-size: 12px;
    flex-shrink: 0;
    background: var(--surface);
  }
  .opt.sel .letter { background: var(--primary); border-color: var(--primary); color: var(--primary-text); }
  .opt .txt { font-size: 13.5px; font-weight: 600; flex: 1; }
  .nav { display: flex; gap: 8px; margin-top: 6px; }
  .nav .btn { flex: 1; }
  .nav .btn-outline { width: 96px; flex: none; }
  .score { text-align: center; padding: 6px 0 14px; }
  .score b { font-size: 34px; font-weight: 900; }
  .pct {
    display: inline-block;
    margin-top: 6px;
    border: 1px solid var(--primary);
    color: var(--primary);
    border-radius: 999px;
    padding: 3px 14px;
    font-weight: 800;
  }
  .grade { font-size: 14px; font-weight: 800; margin-top: 8px; }
  .modal {
    display: none;
    position: fixed;
    inset: 0;
    background: rgba(0, 0, 0, 0.55);
    z-index: 50;
    align-items: center;
    justify-content: center;
    padding: 16px;
  }
  .modal .card { max-width: 420px; width: 100%; margin: 0; }
  .modal-actions { display: flex; gap: 8px; margin-top: 16px; }
  .modal-actions .btn { flex: 1; margin-top: 0; }
`;

// ═══════════════════════════════════════════════════════════════════════════════
// 1. بوابة الاختبارات العامة
// ═══════════════════════════════════════════════════════════════════════════════
function renderExamsPortalHtml(exams) {
  const examsList = exams || [];

  return `<!DOCTYPE html>
<html lang="ar" dir="rtl">
<head>
  <meta charset="UTF-8">
  <meta name="viewport" content="width=device-width, initial-scale=1.0">
  <title>الاختبارات الإلكترونية | Tutorly</title>
  <link rel="preconnect" href="https://fonts.googleapis.com">
  <link rel="preconnect" href="https://fonts.gstatic.com" crossorigin>
  <link href="https://fonts.googleapis.com/css2?family=Cairo:wght@400;600;700;800&display=swap" rel="stylesheet">
  <style>${COMMON_APP_CSS}</style>
</head>
<body>
<div class="wrap">
  <div class="topbar">
    <div class="brand">
      <div class="logo">
        <svg viewBox="0 0 24 24"><path d="M12 3L1 9l4 2.18v6L12 21l7-3.82v-6l2-1.09V17h2V9L12 3zm6.82 6L12 12.72 5.18 9 12 5.28 18.82 9zM17 15.99l-5 2.73-5-2.73v-3.72l5 2.73 5-2.73v3.72z"/></svg>
      </div>
      <div>
        <div class="brand-name">Tutorly</div>
        <div class="brand-sub">الاختبارات الإلكترونية</div>
      </div>
    </div>
    <button class="icon-btn" onclick="toggleTheme()" aria-label="تبديل الوضع"><span id="theme-icon">☾</span></button>
  </div>

  <div class="card">
    <h1>ادخل على اختبارك</h1>
    <p class="sub">اكتب كود الاختبار أو الكود الذي أعطاه لك المعلم.</p>
    <label class="label" for="direct-code-input">كود الدخول</label>
    <input class="input" type="text" id="direct-code-input" placeholder="EX-XXXX" autocomplete="off"
      onkeyup="if(event.key==='Enter') goToDirectExam();">
    <button class="btn" onclick="goToDirectExam()">دخول</button>
    <div class="error" id="direct-code-err">اكتب كود الاختبار أولاً</div>
  </div>

  <div class="card">
    <div class="row between">
      <h2>الاختبارات المتاحة</h2>
      <span class="badge">${examsList.length} اختبار</span>
    </div>
    <div class="divider"></div>
    ${examsList.length === 0 ? `
      <div class="empty">لا توجد اختبارات منشورة حالياً.<br>استخدم كود الاختبار من المعلم.</div>
    ` : examsList.map((e) => `
      <a class="exam-item" href="/exam/${encodeURIComponent(e.id)}">
        <div>
          <div class="exam-item-title">${escapeHtml(e.title)}</div>
          <div class="meta">
            <span class="chip">${e.duration_min || 15} دقيقة</span>
            <span class="chip">${e.questions_count || 0} سؤال</span>
          </div>
        </div>
        <span class="badge">دخول</span>
      </a>
    `).join('')}
  </div>
</div>

<script>
  function toggleTheme() {
    const cur = document.documentElement.getAttribute('data-theme') === 'dark' ? 'light' : 'dark';
    document.documentElement.setAttribute('data-theme', cur);
    localStorage.setItem('tutorly_theme', cur);
    document.getElementById('theme-icon').textContent = cur === 'dark' ? '☀' : '☾';
  }
  (function initTheme() {
    const saved = localStorage.getItem('tutorly_theme');
    const theme = saved || 'light';
    document.documentElement.setAttribute('data-theme', theme);
    document.getElementById('theme-icon').textContent = theme === 'dark' ? '☀' : '☾';
  })();

  function goToDirectExam() {
    const input = document.getElementById('direct-code-input');
    const err = document.getElementById('direct-code-err');
    const val = (input ? input.value : '').trim().replace(/\\s+/g, '');
    if (!val || val.length < 2) {
      err.style.display = 'block';
      return;
    }
    err.style.display = 'none';
    window.location.href = '/exam/' + encodeURIComponent(val);
  }
</script>
</body>
</html>`;
}

// ═══════════════════════════════════════════════════════════════════════════════
// 2. صفحة الطالب: دخول ← تعليمات ← أسئلة ← نتيجة
// ═══════════════════════════════════════════════════════════════════════════════
function renderStudentExamHtml(exam) {
  const safeTitle = escapeHtml(exam.title);
  const examDuration = exam.duration_min || 15;

  return `<!DOCTYPE html>
<html lang="ar" dir="rtl">
<head>
  <meta charset="UTF-8">
  <meta name="viewport" content="width=device-width, initial-scale=1.0">
  <title>${safeTitle} | Tutorly</title>
  <link rel="preconnect" href="https://fonts.googleapis.com">
  <link rel="preconnect" href="https://fonts.gstatic.com" crossorigin>
  <link href="https://fonts.googleapis.com/css2?family=Cairo:wght@400;600;700;800&display=swap" rel="stylesheet">
  <style>${COMMON_APP_CSS}</style>
</head>
<body>
<div class="wrap">
  <div class="topbar">
    <div class="brand">
      <div class="logo">
        <svg viewBox="0 0 24 24"><path d="M12 3L1 9l4 2.18v6L12 21l7-3.82v-6l2-1.09V17h2V9L12 3zm6.82 6L12 12.72 5.18 9 12 5.28 18.82 9zM17 15.99l-5 2.73-5-2.73v-3.72l5 2.73 5-2.73v3.72z"/></svg>
      </div>
      <div>
        <div class="brand-name">Tutorly</div>
        <div class="brand-sub">اختبار إلكتروني</div>
      </div>
    </div>
    <button class="icon-btn" onclick="toggleTheme()" aria-label="تبديل الوضع"><span id="theme-icon">☾</span></button>
  </div>

  <div class="notice" id="status-alert"></div>

  <div class="card" id="step-code">
    <h1>${safeTitle}</h1>
    <p class="sub">اختبار إلكتروني من معلمك.</p>
    <div class="meta">
      <span class="chip">${examDuration} دقيقة</span>
      <span class="chip">تصحيح فوري</span>
    </div>
    <label class="label" for="student-code-input">اسمك أو كود الدخول</label>
    <input class="input" type="text" id="student-code-input" placeholder="مثال: محمد أحمد" autocomplete="off" autofocus
      onkeyup="if(event.key==='Enter') verifyStudent();">
    <button class="btn" id="verify-code-btn" onclick="verifyStudent()">دخول الاختبار</button>
    <div class="error" id="code-err-msg"></div>
    <div class="notice" id="resume-hint" style="display:none;margin-top:12px;"></div>
  </div>

  <div class="card" id="step-welcome" style="display:none;">
    <h2>أهلاً <span id="student-name-display"></span></h2>
    <p class="sub">${safeTitle}</p>
    <div class="meta">
      <span class="chip" id="welcome-duration-text">${examDuration} دقيقة</span>
      <span class="chip" id="welcome-q-count-text">-- سؤال</span>
    </div>
    <div class="notice" id="restore-note" style="display:none;">تم استعادة إجاباتك السابقة.</div>
    <div class="notice" style="display:block;margin-top:12px;">لا تغلق الصفحة ولا تنتقل لتطبيق آخر أثناء الحل، فمغادرة الشاشة تُسجل في تقرير المعلم.</div>
    <button class="btn" id="start-session-btn" style="margin-top:14px;" onclick="startExamSession()">بدء الاختبار</button>
  </div>

  <div id="step-exam" style="display:none;">
    <div class="stick">
      <div class="row between">
        <strong id="progress-text">سؤال 1 من 1</strong>
        <span class="chip" id="timer-text">00:00</span>
      </div>
      <div class="progress"><div id="progress-fill-bar"></div></div>
      <div class="jumps" id="jump-strip"></div>
    </div>
    <div class="card">
      <div class="row between">
        <span class="badge" id="card-q-badge">سؤال 1</span>
        <span class="sub" id="card-q-points">1 درجة</span>
      </div>
      <div class="qtext" id="card-q-text"></div>
      <div id="card-options-list"></div>
    </div>
    <div class="nav">
      <button class="btn btn-outline" id="btn-prev" onclick="prevQuestion()" disabled>السابق</button>
      <button class="btn" id="btn-next" onclick="nextQuestion()">التالي</button>
    </div>
  </div>

  <div class="card" id="step-result" style="display:none;">
    <div class="score">
      <h2>نتيجة الاختبار</h2>
      <p class="sub" id="res-student-name"></p>
      <div class="score" style="padding-bottom:0;">
        <b><span id="res-score-num">--</span> / <span id="res-total-num">--</span></b>
        <div><span class="pct" id="res-pct-badge">--%</span></div>
        <div class="grade" id="res-grade-text"></div>
      </div>
    </div>
    <div class="divider"></div>
    <p class="sub" style="text-align:center;">تم تسليم إجاباتك وحفظ النتيجة بنجاح.</p>
    <div id="cert-btn-box" style="display:none;margin-top:12px;">
      <button class="btn" onclick="downloadCertificate()">تحميل شهادة التقدير</button>
    </div>
    <button class="btn btn-outline" style="margin-top:10px;" onclick="shareWhatsApp()">مشاركة النتيجة</button>
    <button class="btn btn-outline" style="margin-top:8px;" onclick="window.location.reload()">تحديث الصفحة</button>
  </div>
</div>

<div class="modal" id="confirm-submit-modal">
  <div class="card">
    <h2>تأكيد التسليم</h2>
    <p class="sub" id="confirm-modal-msg"></p>
    <div class="modal-actions">
      <button class="btn btn-outline" onclick="closeConfirmModal()">مراجعة</button>
      <button class="btn" onclick="proceedSubmitExam(false)">تسليم</button>
    </div>
  </div>
</div>

<canvas id="cert-canvas" width="1200" height="840" style="display:none;"></canvas>

<script>
  const examId = ${safeJsonForScript(exam.id)};
  const examTitle = ${safeJsonForScript(exam.title)};
  const examDurationSec = ${examDuration} * 60;
  const storageKey = 'tutorly_quiz_' + examId;
  const bubbleLetters = ['أ', 'ب', 'ج', 'د', 'هـ', 'و'];

  let verifiedCode = '';
  let studentName = '';
  let displayQuestions = [];
  let totalQuestions = 0;
  let currentIndex = 0;
  let answers = {};
  let timeLeft = examDurationSec;
  let timerInterval = null;
  let statusInterval = null;
  let isSubmitted = false;
  let tabSwitches = 0;
  let finalResultData = null;

  function toggleTheme() {
    const cur = document.documentElement.getAttribute('data-theme') === 'dark' ? 'light' : 'dark';
    document.documentElement.setAttribute('data-theme', cur);
    localStorage.setItem('tutorly_theme', cur);
    document.getElementById('theme-icon').textContent = cur === 'dark' ? '☀' : '☾';
  }
  (function initTheme() {
    const saved = localStorage.getItem('tutorly_theme');
    const theme = saved || 'light';
    document.documentElement.setAttribute('data-theme', theme);
    document.getElementById('theme-icon').textContent = theme === 'dark' ? '☀' : '☾';
  })();

  (function initResumeHint() {
    try {
      const raw = localStorage.getItem(storageKey);
      if (!raw) return;
      const saved = JSON.parse(raw);
      if (!saved || !saved.name) return;
      const input = document.getElementById('student-code-input');
      if (input && !input.value) input.value = saved.name;
      const hint = document.getElementById('resume-hint');
      hint.textContent = 'لديك محاولة غير مكتملة باسم "' + saved.name + '". اضغط دخول الاختبار لمتابعة الحل من حيث توقفت.';
      hint.style.display = 'block';
    } catch (e) {}
  })();

  function saveProgress() {
    try {
      localStorage.setItem(storageKey, JSON.stringify({
        name: studentName,
        answers: answers,
        index: currentIndex,
        remaining: timeLeft,
        savedAt: Date.now()
      }));
    } catch (e) {}
  }

  function loadProgress() {
    try {
      const raw = localStorage.getItem(storageKey);
      if (!raw) return null;
      const data = JSON.parse(raw);
      return data && data.name === studentName ? data : null;
    } catch (e) {
      return null;
    }
  }

  async function verifyStudent() {
    const input = document.getElementById('student-code-input');
    const errBox = document.getElementById('code-err-msg');
    const btn = document.getElementById('verify-code-btn');
    const code = (input ? input.value : '').trim();

    errBox.style.display = 'none';
    if (code.length < 2) {
      errBox.textContent = 'اكتب اسمك كما هو مسجل عند المعلم أو كود الدخول';
      errBox.style.display = 'block';
      if (input) input.focus();
      return;
    }

    btn.disabled = true;
    btn.textContent = 'جاري التحقق...';

    try {
      const res = await fetch('/api/start', {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({ examId: examId, code: code })
      });
      const data = await res.json();
      btn.disabled = false;
      btn.textContent = 'دخول الاختبار';

      if (!data.ok) {
        errBox.textContent = data.message || 'الاسم أو الكود غير صحيح';
        errBox.style.display = 'block';
        return;
      }

      verifiedCode = code;
      studentName = data.studentName;

      if (data.alreadySubmitted && data.result) {
        document.getElementById('step-code').style.display = 'none';
        showResultView({
          studentName: data.studentName,
          score: data.result.score,
          totalScore: data.result.totalScore,
          percentage: data.result.percentage
        });
        return;
      }

      displayQuestions = data.questions || [];
      totalQuestions = displayQuestions.length;
      if (data.durationMin) timeLeft = data.durationMin * 60;

      document.getElementById('step-code').style.display = 'none';
      document.getElementById('student-name-display').textContent = studentName;
      document.getElementById('welcome-duration-text').textContent = (data.durationMin || ${examDuration}) + ' دقيقة';
      document.getElementById('welcome-q-count-text').textContent = totalQuestions + ' سؤال';

      const saved = loadProgress();
      if (saved) {
        document.getElementById('restore-note').style.display = 'block';
        document.getElementById('start-session-btn').textContent = 'متابعة الاختبار';
      }
      document.getElementById('step-welcome').style.display = 'block';
    } catch (e) {
      btn.disabled = false;
      btn.textContent = 'دخول الاختبار';
      errBox.textContent = 'تعذر الاتصال بالإنترنت، حاول مرة أخرى';
      errBox.style.display = 'block';
    }
  }

  function startExamSession() {
    document.getElementById('step-welcome').style.display = 'none';
    document.getElementById('step-exam').style.display = 'block';

    const saved = loadProgress();
    if (saved) {
      answers = saved.answers || {};
      currentIndex = Math.min(saved.index || 0, Math.max(0, totalQuestions - 1));
      const elapsed = Math.max(0, Math.round((Date.now() - (saved.savedAt || Date.now())) / 1000));
      timeLeft = Math.max(1, (saved.remaining || timeLeft) - elapsed);
    }

    renderJumpStrip();
    renderCurrentQuestion(currentIndex);
    startTimer();
    startStatusPoll();
    saveProgress();
  }

  function startStatusPoll() {
    statusInterval = setInterval(async () => {
      if (isSubmitted) return;
      try {
        const res = await fetch('/api/check-status?exam_id=' + encodeURIComponent(examId));
        const data = await res.json();
        const box = document.getElementById('status-alert');
        if (data.isClosed) {
          box.textContent = 'أوقف المعلم استقبال الإجابات. إجاباتك محفوظة على جهازك حتى يعاد الفتح.';
          box.style.display = 'block';
        } else {
          box.style.display = 'none';
        }
      } catch (e) {}
    }, 30000);
  }

  function renderJumpStrip() {
    const strip = document.getElementById('jump-strip');
    strip.innerHTML = '';
    displayQuestions.forEach((q, idx) => {
      const pill = document.createElement('button');
      pill.className = 'jump' + (idx === currentIndex ? ' active' : '') + (answers[q.id] !== undefined ? ' done' : '');
      pill.textContent = String(idx + 1);
      pill.addEventListener('click', function () { jumpTo(idx); });
      strip.appendChild(pill);
    });
  }

  function updateJumpStrip() {
    const pills = document.querySelectorAll('.jump');
    pills.forEach(function (pill, idx) {
      const q = displayQuestions[idx];
      pill.classList.toggle('active', idx === currentIndex);
      pill.classList.toggle('done', q && answers[q.id] !== undefined);
    });
  }

  function renderCurrentQuestion(idx) {
    if (idx < 0 || idx >= totalQuestions) return;
    currentIndex = idx;
    const q = displayQuestions[idx];

    document.getElementById('progress-text').textContent = 'سؤال ' + (idx + 1) + ' من ' + totalQuestions;
    document.getElementById('card-q-badge').textContent = 'سؤال ' + (idx + 1);
    document.getElementById('card-q-points').textContent = (q.points || 1) + ' درجة';
    document.getElementById('card-q-text').textContent = q.text || '';

    const optList = document.getElementById('card-options-list');
    optList.innerHTML = '';
    (q.options || []).forEach(function (optText, oIdx) {
      const div = document.createElement('div');
      div.className = 'opt' + (answers[q.id] === oIdx ? ' sel' : '');

      const letter = document.createElement('div');
      letter.className = 'letter';
      letter.textContent = bubbleLetters[oIdx] || String(oIdx + 1);

      const txt = document.createElement('span');
      txt.className = 'txt';
      txt.textContent = String(optText || '');

      div.appendChild(letter);
      div.appendChild(txt);
      div.addEventListener('click', function () { selectOption(q.id, oIdx); });
      optList.appendChild(div);
    });

    document.getElementById('btn-prev').disabled = idx === 0;
    const nextBtn = document.getElementById('btn-next');
    nextBtn.textContent = idx === totalQuestions - 1 ? 'إنهاء وتسليم' : 'التالي';

    updateJumpStrip();
    updateProgress();
  }

  function selectOption(qId, oIdx) {
    answers[qId] = oIdx;
    saveProgress();
    renderCurrentQuestion(currentIndex);
  }

  function nextQuestion() {
    if (currentIndex < totalQuestions - 1) {
      currentIndex++;
      saveProgress();
      renderCurrentQuestion(currentIndex);
      window.scrollTo({ top: 0, behavior: 'smooth' });
    } else {
      confirmSubmitModal();
    }
  }

  function prevQuestion() {
    if (currentIndex > 0) {
      currentIndex--;
      saveProgress();
      renderCurrentQuestion(currentIndex);
      window.scrollTo({ top: 0, behavior: 'smooth' });
    }
  }

  function jumpTo(idx) {
    currentIndex = idx;
    saveProgress();
    renderCurrentQuestion(idx);
    window.scrollTo({ top: 0, behavior: 'smooth' });
  }

  function updateProgress() {
    const answered = Object.keys(answers).length;
    const pct = totalQuestions > 0 ? Math.round((answered / totalQuestions) * 100) : 0;
    document.getElementById('progress-fill-bar').style.width = pct + '%';
  }

  function startTimer() {
    updateTimerText();
    timerInterval = setInterval(function () {
      timeLeft--;
      updateTimerText();
      if (timeLeft <= 0) {
        clearInterval(timerInterval);
        alert('انتهى الوقت المحدد، سيتم تسليم إجاباتك.');
        proceedSubmitExam(true);
      }
    }, 1000);
  }

  function updateTimerText() {
    const m = Math.floor(Math.max(0, timeLeft) / 60);
    const s = Math.max(0, timeLeft) % 60;
    document.getElementById('timer-text').textContent = (m < 10 ? '0' : '') + m + ':' + (s < 10 ? '0' : '') + s;
  }

  function confirmSubmitModal() {
    const answered = Object.keys(answers).length;
    const msg = document.getElementById('confirm-modal-msg');
    if (answered < totalQuestions) {
      const missing = [];
      displayQuestions.forEach(function (q, idx) {
        if (answers[q.id] === undefined) missing.push(idx + 1);
      });
      msg.textContent = 'لم تجب على ' + (totalQuestions - answered) + ' سؤال (' + missing.join('، ') + '). هل تريد التسليم الآن؟';
    } else {
      msg.textContent = 'أجبت على كل الأسئلة. هل أنت جاهز للتسليم؟';
    }
    document.getElementById('confirm-submit-modal').style.display = 'flex';
  }

  function closeConfirmModal() {
    document.getElementById('confirm-submit-modal').style.display = 'none';
  }

  async function proceedSubmitExam(isAuto) {
    closeConfirmModal();
    const btn = document.getElementById('btn-next');
    if (btn) {
      btn.disabled = true;
      btn.textContent = 'جاري التسليم...';
    }

    try {
      const res = await fetch('/api/submit-exam', {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({ examId: examId, code: verifiedCode, answers: answers, tabSwitches: tabSwitches })
      });
      const data = await res.json();

      if (data.ok) {
        showResultView({
          studentName: studentName,
          score: data.score,
          totalScore: data.totalScore,
          percentage: data.percentage
        });
      } else {
        alert(data.message || 'تعذر تسليم الإجابات');
        if (btn) {
          btn.disabled = false;
          btn.textContent = 'إنهاء وتسليم';
        }
      }
    } catch (e) {
      alert('تعذر الاتصال بالإنترنت. إجاباتك محفوظة، حاول التسليم مرة أخرى.');
      if (btn) {
        btn.disabled = false;
        btn.textContent = 'إنهاء وتسليم';
      }
    }
  }

  function showResultView(resData) {
    isSubmitted = true;
    if (timerInterval) clearInterval(timerInterval);
    if (statusInterval) clearInterval(statusInterval);
    finalResultData = resData;
    try { localStorage.removeItem(storageKey); } catch (e) {}

    document.getElementById('step-code').style.display = 'none';
    document.getElementById('step-welcome').style.display = 'none';
    document.getElementById('step-exam').style.display = 'none';

    const pct = resData.percentage !== undefined ? resData.percentage : 0;
    document.getElementById('res-student-name').textContent = resData.studentName;
    document.getElementById('res-score-num').textContent = resData.score;
    document.getElementById('res-total-num').textContent = resData.totalScore;
    document.getElementById('res-pct-badge').textContent = pct + '%';

    const gradeEl = document.getElementById('res-grade-text');
    if (pct >= 90) { gradeEl.textContent = 'ممتاز'; gradeEl.style.color = 'var(--green)'; }
    else if (pct >= 75) { gradeEl.textContent = 'جيد جداً'; gradeEl.style.color = 'var(--green)'; }
    else if (pct >= 50) { gradeEl.textContent = 'ناجح'; gradeEl.style.color = 'var(--orange)'; }
    else { gradeEl.textContent = 'دون درجة النجاح'; gradeEl.style.color = 'var(--red)'; }

    if (pct >= 75) {
      document.getElementById('cert-btn-box').style.display = 'block';
    }

    document.getElementById('step-result').style.display = 'block';
    window.scrollTo({ top: 0, behavior: 'smooth' });
  }

  document.addEventListener('visibilitychange', function () {
    if (document.hidden && !isSubmitted && verifiedCode) {
      tabSwitches++;
      saveProgress();
      const box = document.getElementById('status-alert');
      if (box && tabSwitches > 0) {
        box.textContent = 'تم تسجيل مغادرة شاشة الاختبار (' + tabSwitches + ').';
        box.style.display = 'block';
      }
    }
  });

  window.addEventListener('beforeunload', function () {
    if (!isSubmitted && verifiedCode) saveProgress();
  });

  window.addEventListener('offline', function () {
    const box = document.getElementById('status-alert');
    if (box) {
      box.textContent = 'انقطع الاتصال بالإنترنت. لا تغلق الصفحة حتى يعود الاتصال.';
      box.style.display = 'block';
    }
  });

  function shareWhatsApp() {
    if (!finalResultData) return;
    const pct = finalResultData.percentage !== undefined ? finalResultData.percentage : 0;
    const msg = 'أنهيت اختبار "' + examTitle + '" عبر Tutorly.\\n' +
      'الطالب: ' + finalResultData.studentName + '\\n' +
      'النتيجة: ' + finalResultData.score + ' من ' + finalResultData.totalScore + ' (' + pct + '%)';
    window.open('https://wa.me/?text=' + encodeURIComponent(msg), '_blank');
  }

  function downloadCertificate() {
    if (!finalResultData) return;
    const canvas = document.getElementById('cert-canvas');
    const ctx = canvas.getContext('2d');
    const pct = finalResultData.percentage !== undefined ? finalResultData.percentage : 0;

    ctx.fillStyle = '#FAF6EA';
    ctx.fillRect(0, 0, 1200, 840);

    ctx.strokeStyle = '#1A422F';
    ctx.lineWidth = 10;
    ctx.strokeRect(32, 32, 1136, 776);

    ctx.strokeStyle = '#2F6B4D';
    ctx.lineWidth = 2;
    ctx.strokeRect(52, 52, 1096, 736);

    ctx.textAlign = 'center';
    ctx.fillStyle = '#1A422F';
    ctx.font = 'bold 42px Cairo, Tajawal, sans-serif';
    ctx.fillText('شهادة إتمام اختبار', 600, 150);

    ctx.fillStyle = '#02110C';
    ctx.font = '24px Cairo, Tajawal, sans-serif';
    ctx.fillText('تُمنح هذه الشهادة إلى الطالب', 600, 230);

    ctx.fillStyle = '#1A422F';
    ctx.font = 'bold 52px Cairo, Tajawal, sans-serif';
    ctx.fillText(finalResultData.studentName, 600, 330);

    ctx.fillStyle = '#02110C';
    ctx.font = '24px Cairo, Tajawal, sans-serif';
    ctx.fillText('لاجتيازه اختبار: ' + examTitle, 600, 420);

    ctx.fillStyle = '#2F6B4D';
    ctx.font = 'bold 32px Cairo, Tajawal, sans-serif';
    ctx.fillText('الدرجة: ' + finalResultData.score + ' من ' + finalResultData.totalScore + ' (' + pct + '%)', 600, 510);

    ctx.fillStyle = '#02110C';
    ctx.font = '20px Cairo, Tajawal, sans-serif';
    ctx.fillText('التاريخ: ' + new Date().toLocaleDateString('ar-EG'), 300, 660);
    ctx.fillText('Tutorly', 900, 660);

    const link = document.createElement('a');
    link.download = 'شهادة_' + finalResultData.studentName + '.png';
    link.href = canvas.toDataURL('image/png');
    link.click();
  }
</script>
</body>
</html>`;
}

// ═══════════════════════════════════════════════════════════════════════════════
// 3. الاختبار المغلق
// ═══════════════════════════════════════════════════════════════════════════════
function renderExamClosedHtml(exam) {
  return `<!DOCTYPE html><html lang="ar" dir="rtl"><head>
  <meta charset="UTF-8"><meta name="viewport" content="width=device-width, initial-scale=1.0">
  <title>الاختبار مغلق | Tutorly</title>
  <link href="https://fonts.googleapis.com/css2?family=Cairo:wght@400;600;700;800&display=swap" rel="stylesheet">
  <style>${COMMON_APP_CSS}</style>
</head><body>
<div class="wrap">
  <div class="card" style="text-align:center;margin-top:40px;">
    <h1 style="color:var(--red);">استقبال الإجابات متوقف</h1>
    <p class="sub" style="margin-top:8px;">أغلق المعلم استقبال الإجابات لاختبار <strong>"${escapeHtml(exam.title)}"</strong>.</p>
    <p class="sub" style="margin-top:8px;">راجع المعلم لإعادة فتح الاختبار.</p>
    <a class="btn" style="margin-top:18px;text-decoration:none;" href="/">العودة للاختبارات</a>
  </div>
</div>
</body></html>`;
}

// ═══════════════════════════════════════════════════════════════════════════════
// 4. الاختبار غير موجود
// ═══════════════════════════════════════════════════════════════════════════════
function renderNotFoundHtml(examId) {
  return `<!DOCTYPE html><html lang="ar" dir="rtl"><head>
  <meta charset="UTF-8"><meta name="viewport" content="width=device-width, initial-scale=1.0">
  <title>الاختبار غير موجود | Tutorly</title>
  <link href="https://fonts.googleapis.com/css2?family=Cairo:wght@400;600;700;800&display=swap" rel="stylesheet">
  <style>${COMMON_APP_CSS}</style>
</head><body>
<div class="wrap">
  <div class="card" style="text-align:center;margin-top:40px;">
    <h1 style="color:var(--orange);">الاختبار غير موجود</h1>
    <p class="sub" style="margin-top:8px;">كود الاختبار المطلوب: <strong>${escapeHtml(examId)}</strong></p>
    <p class="sub" style="margin-top:8px;">تأكد من الكود أو راجع المعلم.</p>
    <a class="btn" style="margin-top:18px;text-decoration:none;" href="/">تصفح الاختبارات</a>
  </div>
</div>
</body></html>`;
}
