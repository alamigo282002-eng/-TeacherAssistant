# -*- coding: utf-8 -*-
"""
verify.py — فحص PDF الناتج: حجم الصفحة، عدد الصفحات، روابط التنقّل، وتحويل صفحات محددة إلى PNG.

الاستخدام: python3 verify.py <pdf> <out_png_dir> [page1,page2,...]
"""
import pathlib
import sys

from pypdf import PdfReader


def main() -> int:
    pdf_path = pathlib.Path(sys.argv[1])
    out_dir = pathlib.Path(sys.argv[2])
    pages = []
    if len(sys.argv) > 3 and sys.argv[3].strip():
        pages = [int(x) for x in sys.argv[3].split(",") if x.strip()]

    reader = PdfReader(str(pdf_path))
    n = len(reader.pages)
    box = reader.pages[0].mediabox
    w_pt, h_pt = float(box.width), float(box.height)
    print("pages:", n)
    print("page size pt: %.3f x %.3f" % (w_pt, h_pt))
    print("page size mm: %.1f x %.1f" % (w_pt * 25.4 / 72, h_pt * 25.4 / 72))
    print("A4 expected pt: 595.276 x 841.890")

    annots = 0
    for p in reader.pages:
        annots += len(p.get("/Annots") or [])
    print("link annotations:", annots)

    try:
        outline = reader.outline
        flat = 0
        stack = list(outline) if isinstance(outline, list) else []
        while stack:
            item = stack.pop()
            if isinstance(item, list):
                stack.extend(item)
            else:
                flat += 1
        print("outline items:", flat)
    except Exception as exc:  # noqa: BLE001
        print("outline error:", exc)

    if pages:
        import pypdfium2 as pdfium

        out_dir.mkdir(parents=True, exist_ok=True)
        doc = pdfium.PdfDocument(str(pdf_path))
        for pno in pages:
            if pno < 1 or pno > n:
                print("skip page", pno, "(out of range)")
                continue
            page = doc[pno - 1]
            bitmap = page.render(scale=2.0)
            img = bitmap.to_pil()
            out = out_dir / ("page-%02d.png" % pno)
            img.save(out)
            print("rendered:", out, img.size)
    print("file size KB:", round(pdf_path.stat().st_size / 1024))
    return 0


if __name__ == "__main__":
    sys.exit(main())
