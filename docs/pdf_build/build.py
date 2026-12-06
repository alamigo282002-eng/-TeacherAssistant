# -*- coding: utf-8 -*-
"""
build.py — يبني صفحة HTML للطباعة من docs/ROADMAP.md (عربية RTL) لعرضها كـ PDF.

المخرجات: docs/.pdfbuild/page.html
المدخلات: docs/ROADMAP.md + خطوط المشروع في assets/fonts/
"""
import base64
import html as html_mod
import pathlib
import re
import sys

ROOT = pathlib.Path(__file__).resolve().parents[2]          # جذر المشروع
DOCS = ROOT / "docs"
BUILD = DOCS / "pdf_build"
FONT_DIR = ROOT / "assets" / "fonts"
SRC = DOCS / "ROADMAP.md"
OUT = BUILD / "page.html"

# ── لوحة ألوان التطبيق نفسها (docs/CONVENTIONS.md §4) ──────────────────────────
PRIMARY = "#1A422F"
CARD = "#FAF6EA"
BG = "#F3EBD6"
BORDER = "#E2D9C0"
INK = "#02110C"
MUTED = "rgba(2,17,12,.62)"
ACCENT = "#2F6B4D"


def b64(path: pathlib.Path) -> str:
    return base64.b64encode(path.read_bytes()).decode("ascii")


def font_face(family: str, filename: str, weight: str) -> str:
    f = FONT_DIR / filename
    if not f.exists():
        return ""
    return (
        "@font-face{font-family:'%s';src:url(data:font/ttf;base64,%s) format('truetype');"
        "font-weight:%s;font-style:normal;font-display:block;}"
        % (family, b64(f), weight)
    )


def build_css() -> str:
    faces = "".join(
        [
            font_face("PlexAr", "IBMPlexSansArabic-Regular.ttf", "400"),
            font_face("PlexAr", "IBMPlexSansArabic-Medium.ttf", "500"),
            font_face("PlexAr", "IBMPlexSansArabic-SemiBold.ttf", "600"),
            font_face("PlexAr", "IBMPlexSansArabic-Bold.ttf", "700"),
            font_face("Alexandria", "Alexandria-Regular.ttf", "400"),
            font_face("Alexandria", "Alexandria-SemiBold.ttf", "600"),
            font_face("Alexandria", "Alexandria-Bold.ttf", "700"),
        ]
    )
    return faces + CSS_BODY


CSS_BODY = """
@page { size: A4 portrait; margin: 15mm 13mm 14mm 13mm; }
* { -webkit-print-color-adjust: exact; print-color-adjust: exact; box-sizing: border-box; }
html { direction: rtl; }
body {
  font-family: 'PlexAr', 'Segoe UI', Tahoma, 'Noto Naskh Arabic', sans-serif;
  font-size: 9.6pt; line-height: 1.85; color: #14211B; margin: 0;
  background: #fff; text-align: right;
}
code, pre, .ltr { direction: ltr; unicode-bidi: isolate; }
code { font-family: Consolas, 'Courier New', monospace; font-size: .92em;
  background: #F1EDE0; border: 1px solid #E2D9C0; border-radius: 4px;
  padding: .5px 4px; color: #1A422F; white-space: nowrap; }
pre { background: #F6F2E6; border: 1px solid #E2D9C0; border-right: 3px solid #1A422F;
  border-radius: 6px; padding: 9px 11px; overflow: hidden; text-align: left;
  font-family: Consolas, 'Courier New', monospace; font-size: 8.4pt; line-height: 1.6;
  page-break-inside: avoid; white-space: pre-wrap; word-break: break-word; }
pre code { background: none; border: 0; padding: 0; color: #14211B; white-space: pre-wrap; }

/* ── الغلاف ─────────────────────────────────────────────────────────────────── */
.cover { height: 266mm; display: flex; flex-direction: column; justify-content: space-between;
  padding: 16mm 14mm; background: linear-gradient(160deg, #1A422F 0%, #2F6B4D 58%, #14332A 100%);
  color: #FAF6EA; page-break-after: always; border-radius: 3mm; }
.cover .eyebrow { font-size: 9pt; letter-spacing: .06em; color: #C9DFD2; }
.cover .accent-rule { width: 46mm; height: 3px; background: #D8C89A; margin: 7mm 0 9mm; }
.cover h1 { font-family: 'Alexandria', 'PlexAr', sans-serif; font-size: 30pt; line-height: 1.35;
  margin: 0 0 5mm; font-weight: 700; color: #FFFFFF; }
.cover .subtitle { font-size: 12.5pt; line-height: 1.85; color: #E6F0E9; max-width: 150mm; margin: 0; }
.cover .meta { width: 100%; border-collapse: collapse; font-size: 9.2pt; }
.cover .meta td { padding: 2.4mm 3mm; border-top: 1px solid rgba(250,246,234,.22); vertical-align: top; }
.cover .meta td:first-child { width: 34mm; color: #C9DFD2; font-weight: 600; }
.cover .meta tr:last-child td { border-bottom: 1px solid rgba(250,246,234,.22); }
.cover .foot { font-size: 8.6pt; color: #B9CFC4; }

/* ── الفهرس ─────────────────────────────────────────────────────────────────── */
.toc { page-break-after: always; }
.toc h2 { border: 0 !important; font-size: 15pt !important; margin: 0 0 3mm !important; padding: 0 !important; }
.toc ol { list-style: none; padding: 0; margin: 0; columns: 3; column-gap: 6mm; }
.toc li { margin: 0 0 1.15mm; font-size: 8.4pt; break-inside: avoid; }
.toc li.lvl3 { padding-right: 2.5mm; font-size: 7.9pt; color: #3C4A43; }
.toc a { color: #14211B; text-decoration: none; display: block; border-bottom: 1px dotted #C9BFA4; }
.toc a:hover { color: #1A422F; }
.toc .num { color: #1A422F; font-weight: 700; margin-left: 3mm; }

/* ── العناوين ───────────────────────────────────────────────────────────────── */
h2 { font-family: 'Alexandria', 'PlexAr', sans-serif; font-size: 15pt; color: #1A422F; margin: 9mm 0 3mm;
  padding-bottom: 1.8mm; border-bottom: 2px solid #1A422F; page-break-after: avoid; font-weight: 700; }
h2.phase { page-break-before: always; margin-top: 0; padding-top: 4mm; }
.toc h2, .cover h2 { page-break-before: avoid; }
h3 { font-family: 'Alexandria', 'PlexAr', sans-serif; font-size: 11.6pt; color: #14332A; margin: 5.5mm 0 2mm;
  padding-right: 3mm; border-right: 3px solid #2F6B4D; page-break-after: avoid; font-weight: 700; }
h4 { font-size: 10.2pt; color: #2F6B4D; margin: 4mm 0 1.5mm; page-break-after: avoid; }
h1 { font-size: 13pt; }

p { margin: 0 0 2.6mm; }
ul, ol { margin: 0 0 3mm; padding-right: 5mm; }
li { margin-bottom: 1.2mm; }
blockquote { margin: 0 0 3mm; padding: 2.4mm 4mm; background: #FAF6EA;
  border-right: 3px solid #D8C89A; border-radius: 0 5px 5px 0; color: #2C3A33; font-size: 9.2pt; }
blockquote p:last-child { margin-bottom: 0; }
hr { border: 0; border-top: 1px solid #E2D9C0; margin: 5mm 0; }

/* ── الجداول ────────────────────────────────────────────────────────────────── */
table { width: 100%; border-collapse: collapse; margin: 0 0 4mm; font-size: 8.5pt;
  table-layout: auto; page-break-inside: auto; }
thead { display: table-header-group; }
tr { page-break-inside: avoid; }
th { background: #1A422F; color: #FAF6EA; font-weight: 600; text-align: right;
  padding: 1.9mm 2.2mm; border: 1px solid #1A422F; font-size: 8.4pt; }
td { padding: 1.7mm 2.2mm; border: 1px solid #E2D9C0; vertical-align: top;
  word-break: break-word; overflow-wrap: anywhere; }
tbody tr:nth-child(even) td { background: #FAF6EA; }
table strong { color: #1A422F; }

/* ── صناديق البنود ──────────────────────────────────────────────────────────── */
h2 + h3 { margin-top: 6mm; }
h3 strong { color: #1A422F; }
"""


def slugify(text: str) -> str:
    text = re.sub(r"[`*_~]", "", text)
    text = re.sub(r"[^\w؀-ۿ\- ]+", "", text, flags=re.UNICODE)
    text = text.replace("—", "-").replace("–", "-").strip()
    parts = [p for p in re.split(r"[\s\-]+", text) if p]
    return "-".join(parts)[:70] or "sec"


def extract_cover_meta(md_text: str):
    rows = []
    for line in md_text.splitlines():
        if line.startswith("> |") and "---" not in line:
            cells = [c.strip() for c in line.strip("> |").split("|")]
            if len(cells) >= 2 and cells[0] and cells[1]:
                rows.append((cells[0], cells[1]))
    return rows[:6]


def main() -> int:
    md_text = SRC.read_text(encoding="utf-8")
    meta_rows = extract_cover_meta(md_text)

    from markdown_it import MarkdownIt

    md = MarkdownIt("commonmark", {"html": True, "linkify": True})
    md.enable(["table", "strikethrough"])

    # ارفع عنوان H1 إلى الغلاف
    lines = md_text.splitlines()
    title = "خطة التطوير الشاملة"
    for i, ln in enumerate(lines):
        if ln.startswith("# "):
            title = ln[2:].strip()
            lines[i] = ""
            break
    md_text = "\n".join(lines)

    body = md.render(md_text)

    # معرّفات فريدة للعناوين + بناء الفهرس
    seen = {}
    toc = []
    counter = [0]

    def heading_repl(m):
        level = int(m.group(1))
        inner = m.group(2)
        plain = re.sub(r"<[^>]+>", "", inner)
        plain = html_mod.unescape(plain).strip()
        base = slugify(plain)
        counter[0] += 1
        if base in seen:
            seen[base] += 1
            sid = "%s-%d" % (base, seen[base])
        else:
            seen[base] = 0
            sid = base
        toc.append((level, sid, plain))
        cls = ' class="phase"' if (level == 2 and "المرحلة" in plain) else ""
        return '<h%d id="%s"%s>%s</h%d>' % (level, sid, cls, inner, level)

    body = re.sub(r"<h([1-4])>(.*?)</h\1>", heading_repl, body, flags=re.S)

    # احذف رؤوس الجداول الفارغة (مثل جدول بيانات الغلاف داخل الـ blockquote)
    def strip_empty_thead(m):
        block = m.group(0)
        text_only = re.sub(r"<[^>]+>", "", block).strip()
        if not text_only:
            return ""
        return block

    body = re.sub(r"<thead>.*?</thead>", strip_empty_thead, body, flags=re.S)

    # الفهرس: h2always، h3 under them
    toc_items = []
    in_toc = True
    for level, sid, plain in toc:
        if level == 2:
            in_toc = True
            toc_items.append((2, sid, plain))
        elif level == 3 and in_toc:
            toc_items.append((3, sid, plain))

    toc_html = ['<section class="toc">', "<h2>فهرس المحتويات</h2>", "<ol>"]
    for level, sid, plain in toc_items:
        cls = " class=\"lvl3\"" if level == 3 else ""
        toc_html.append(
            '<li%s><a href="#%s"><span class="num">▸</span>%s</a></li>' % (cls, sid, html_mod.escape(plain))
        )
    toc_html.append("</ol></section>")
    toc_block = "\n".join(toc_html)

    def inline_md(text: str) -> str:
        t = html_mod.escape(text)
        t = re.sub(r"\*\*(.+?)\*\*", r"<strong>\1</strong>", t)
        t = re.sub(r"`(.+?)`", r"<code>\1</code>", t)
        return t

    meta_html = "".join(
        "<tr><td>%s</td><td>%s</td></tr>" % (inline_md(k), inline_md(v))
        for k, v in meta_rows
    )

    subtitle = (
        "مراجعة شاملة لتطبيق مُساعِد المُعلِّم: ما الذي يمكن إضافته وما الذي يمكن تعديله، "
        "مرتّبًا من الأهم إلى الأقل مع الأدلة البرمجية ومعايير القبول."
    )

    doc = """<!DOCTYPE html>
<html lang="ar" dir="rtl">
<head>
<meta charset="utf-8">
<title>%(title)s</title>
<style>%(css)s</style>
</head>
<body>
<section class="cover">
  <div>
    <div class="eyebrow">TUTORLY · مُساعِد المُعلِّم · وثيقة هندسية</div>
    <div class="accent-rule"></div>
    <h1>%(title)s</h1>
    <p class="subtitle">%(subtitle)s</p>
  </div>
  <table class="meta">%(meta)s</table>
  <div class="foot">مصدر البند: مراجعة مباشرة للكود بتاريخ 2026-11-12 + تدقيق 2026-11-04 · الملف قابل للتعديل داخل المستودع: docs/ROADMAP.md</div>
</section>
%(toc)s
%(body)s
</body>
</html>
""" % {
        "title": html_mod.escape(title),
        "subtitle": html_mod.escape(subtitle),
        "meta": meta_html,
        "toc": toc_block,
        "body": body,
        "css": build_css(),
    }

    BUILD.mkdir(parents=True, exist_ok=True)
    OUT.write_text(doc, encoding="utf-8")
    print("HTML written:", OUT)
    print("bytes:", OUT.stat().st_size)
    print("toc entries:", len(toc_items))
    print("title:", title)
    return 0


if __name__ == "__main__":
    sys.exit(main())
