"""Build the combined course volume: every study guide followed by its lab workbook.

The volume joins finished PDF files. It does not change their content. For each
module it takes the study guide (gwas-study-guide-module-<key>.pdf) and the lab
workbook (gwas_workbook_module_<key>_*.pdf), in the order 0 to 7, A and P. It adds a
title page and a table of contents, numbers every page of the volume at the top
right, and writes PDF bookmarks for each module and part.

    python -B scripts/volume/build_volume.py --guides <folder> --workbooks <folder> --out <file.pdf>

Requirements: the Python packages pikepdf and reportlab, and Node.js with Playwright
(the title page and contents are printed with scripts/handout/render_handout.mjs).
"""
from __future__ import annotations

import argparse
import base64
import html
import io
import os
import subprocess
import sys
import tempfile
from pathlib import Path

import pikepdf
from reportlab.pdfgen import canvas
from reportlab.lib.pagesizes import A4

ROOT = Path(__file__).resolve().parents[2]
HANDOUT = ROOT / "scripts" / "handout"
sys.path.insert(0, str(HANDOUT))
import build_handout as bh  # noqa: E402

KEYS = ["0", "1", "2", "3", "4", "5", "6", "7", "A", "P"]


def key_label(key: str) -> str:
    return key.zfill(2) if key.isdigit() else key


def find_parts(guides: Path, workbooks: Path) -> list[dict]:
    modules, _ = bh.load_course()
    parts = []
    for key in KEYS:
        label = key_label(key)
        guide = guides / f"gwas-study-guide-module-{label}.pdf"
        books = sorted(workbooks.glob(f"gwas_workbook_module_{label}_*.pdf"))
        if not guide.is_file() or not books:
            raise SystemExit(f"Missing study guide or workbook for module {key}")
        parts.append({"key": key, "title": modules[key]["title"], "guide": guide, "workbook": books[0],
                      "kind": "Additional module" if key in bh.ADDITIONAL else "Module"})
    return parts


def front_html(parts: list[dict], starts: dict, n_front: int) -> str:
    rows = []
    for p in parts:
        g, w = starts[(p["key"], "guide")], starts[(p["key"], "workbook")]
        rows.append(f'<tr class="mod"><td class="k">{p["kind"]} {p["key"]}</td><td>{html.escape(p["title"])}</td><td></td></tr>'
                    f'<tr><td></td><td class="sub">Study guide</td><td class="pg">{g}</td></tr>'
                    f'<tr><td></td><td class="sub">Lab workbook</td><td class="pg">{w}</td></tr>')
    release = bh.data_release()
    year = bh.copyright_year()
    body = f"""
<section class="cover">
  <div class="eyebrow">GWAS practical course · University of Pisa</div>
  <h1>Genome-wide association studies from array data</h1>
  <p class="sub">Study guides and lab workbooks for modules 0 to 7, A and P</p>
  <div class="howto">
    <p>Each module has two parts. The study guide is a textbook chapter for home study: the reasoning behind every
    step, worked examples, check questions with answers, a glossary and references. The lab workbook is the
    companion for the computer lab: the commands, where to paste them, what to look at, the values to record,
    exercises and what to do when something goes wrong.</p>
    <p>Read the study guide of a module before its practical session, keep the workbook open next to RStudio
    during the session, and return to the guide afterwards. The course website has an interactive page for every
    step; the QR codes in the workbooks open it.</p>
    <p>Page numbers at the top right of each page count through the whole volume. Each part also keeps its own
    page numbers at the foot of the page.</p>
  </div>
  <div class="qr">{bh.qr_svg(bh.SITE + "/teaching/gwas")}<span>Course website: manuelgentiluomo.it/teaching/gwas</span></div>
  <div class="foot">Version 2026.2, December 2026. Commands tested on the course data release {html.escape(release)}.
  © {year} M. Gentiluomo, University of Pisa. Text, figures and simulated data: CC BY-NC-SA 4.0. Code: MIT.</div>
</section>
<section class="contents"><h2>Contents</h2><table>{''.join(rows)}</table></section>
"""
    css = (HANDOUT / "handout.css").read_text(encoding="utf-8")
    font = lambda name: base64.b64encode((HANDOUT / "fonts" / name).read_bytes()).decode()
    css = (css.replace("@SANS@", font("dm-sans-latin-wght-normal.woff2"))
              .replace("@SANSITALIC@", font("dm-sans-latin-wght-italic.woff2"))
              .replace("@SERIF@", font("dm-serif-display-latin-400-normal.woff2")))
    extra = """
@page { size: A4; margin: 20mm; }
body { font-family: 'DM Sans', sans-serif; color: #1d1d1b; }
.cover { height: 255mm; position: relative; border-top: 6pt solid #24496b; padding-top: 14mm; box-sizing: border-box; break-after: page; }
.cover .eyebrow { font-size: 8.5pt; letter-spacing: .1em; text-transform: uppercase; color: #6b6b66; }
.cover h1 { font-family: 'DM Serif Display', serif; font-weight: 400; color: #24496b; font-size: 32pt; line-height: 1.12; margin: 4mm 0 3mm; border: 0; padding: 0; }
.cover .sub { font-size: 13pt; color: #4a4a45; margin: 0 0 12mm; }
.cover .howto { background: #f4f0e6; padding: 4mm 5mm; font-size: 9.8pt; line-height: 1.5; max-width: 150mm; }
.cover .howto p { margin: 0 0 2mm; }
.cover .qr { margin-top: 10mm; display: flex; align-items: center; gap: 4mm; font-size: 8.5pt; color: #4a4a45; }
.cover .qr svg { width: 22mm; height: 22mm; }
.cover .foot { position: absolute; bottom: 0; left: 0; right: 0; font-size: 8pt; color: #6b6b66; border-top: .6pt solid #cfcabd; padding-top: 2.5mm; }
.contents h2 { font-family: 'DM Serif Display', serif; font-weight: 400; color: #24496b; font-size: 20pt; border-top: 1.5pt solid #24496b; padding-top: 3mm; margin: 0 0 2mm; }
.contents table { width: 100%; border-collapse: collapse; font-size: 10pt; }
.contents td { padding: 0.4mm 2mm; border: 0; font-size: 9.5pt; }
.contents tr.mod td { padding-top: 2mm; font-weight: 600; color: #24496b; border-bottom: .5pt solid #cfcabd; }
.contents td.k { width: 38mm; white-space: nowrap; }
.contents td.sub { color: #4a4a45; }
.contents td.pg { text-align: right; width: 18mm; }
"""
    return (f'<!DOCTYPE html><html lang="en-GB"><head><meta charset="utf-8"><title>GWAS practical course volume</title>'
            f'<style>{css}{extra}</style></head><body>{body}</body></html>')


def render_front(html_text: str, folder: Path) -> Path:
    path = folder / "front.html"
    path.write_text(html_text, encoding="utf-8")
    env = dict(os.environ)
    env.setdefault("PLAYWRIGHT_MODULE", "/opt/node22/lib/node_modules/playwright/index.mjs")
    subprocess.run(["node", str(HANDOUT / "render_handout.mjs"), str(folder)], check=True, env=env,
                   capture_output=True)
    return folder / "front.pdf"


def copy_destinations(src: pikepdf.Pdf, volume: pikepdf.Pdf, offset: int, prefix: str,
                      dests: pikepdf.Dictionary) -> None:
    """Keep the internal links of one part: rename its named destinations and point them at the copied pages."""
    if "/Dests" not in src.Root:
        return
    index = {page.objgen: i for i, page in enumerate(src.pages)}
    for name, target in src.Root.Dests.items():
        array = target.D if isinstance(target, pikepdf.Dictionary) else target
        page = index.get(array[0].objgen)
        if page is None:
            continue
        new = pikepdf.Array([volume.pages[offset + page].obj] + list(array[1:]))
        dests[pikepdf.Name("/" + prefix + name[1:])] = new
    # The copy can rename a destination that collides with an earlier part, so the new name is taken
    # from the source annotation in the same position, not from the copied one.
    for i, page in enumerate(src.pages):
        for original, annot in zip(page.get("/Annots", []), volume.pages[offset + i].get("/Annots", [])):
            if original.get("/Subtype") == "/Link" and isinstance(original.get("/Dest"), pikepdf.Name):
                annot.Dest = pikepdf.Name("/" + prefix + str(original.Dest)[1:])


def number_overlay(n_pages: int, first: int) -> pikepdf.Pdf:
    buffer = io.BytesIO()
    c = canvas.Canvas(buffer, pagesize=A4)
    width, height = A4
    for i in range(n_pages):
        number = first + i
        c.setFont("Helvetica", 7.5)
        c.setFillColorRGB(0.42, 0.42, 0.40)
        c.drawRightString(width - 20 * 72 / 25.4, height - 11 * 72 / 25.4, str(number))
        c.showPage()
    c.save()
    buffer.seek(0)
    return pikepdf.open(buffer)


def build(guides: Path, workbooks: Path, out: Path) -> int:
    parts = find_parts(guides, workbooks)
    sources = []
    for p in parts:
        sources.append(((p["key"], "guide"), pikepdf.open(p["guide"])))
        sources.append(((p["key"], "workbook"), pikepdf.open(p["workbook"])))
    with tempfile.TemporaryDirectory() as tmp:
        tmp = Path(tmp)
        # Two passes: the length of the front matter fixes the start page of each part.
        n_front = 2
        for _ in range(3):
            starts, page = {}, n_front + 1
            for ident, pdf in sources:
                starts[ident] = page
                page += len(pdf.pages)
            front = pikepdf.open(render_front(front_html(parts, starts, n_front), tmp))
            if len(front.pages) == n_front:
                break
            n_front = len(front.pages)
        volume = pikepdf.new()
        # add_pages_from keeps the named destinations, so the internal links of each part still work.
        volume.add_pages_from(front, outlines="ignore")
        dests = pikepdf.Dictionary()
        for part, (ident, pdf) in enumerate(sources):
            offset = len(volume.pages)
            volume.add_pages_from(pdf, outlines="ignore")
            copy_destinations(pdf, volume, offset, f"p{part}-", dests)
        if len(dests):
            volume.Root.Dests = volume.make_indirect(dests)
        overlay = number_overlay(len(volume.pages), 1)
        for index, target in enumerate(volume.pages):
            if index == 0:
                continue  # no number on the title page
            target.add_overlay(overlay.pages[index])
        with volume.open_outline() as outline:
            outline.root.append(pikepdf.OutlineItem("Contents", 1))
            for p in parts:
                item = pikepdf.OutlineItem(f'{p["kind"]} {p["key"]}. {p["title"]}', starts[(p["key"], "guide")] - 1)
                item.children.append(pikepdf.OutlineItem("Study guide", starts[(p["key"], "guide")] - 1))
                item.children.append(pikepdf.OutlineItem("Lab workbook", starts[(p["key"], "workbook")] - 1))
                outline.root.append(item)
        volume.docinfo["/Title"] = "GWAS practical course: study guides and lab workbooks"
        volume.docinfo["/Author"] = "Manuel Gentiluomo, University of Pisa"
        volume.save(out)
        return len(volume.pages)


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--guides", type=Path, required=True, help="folder with gwas-study-guide-module-<key>.pdf")
    parser.add_argument("--workbooks", type=Path, required=True, help="folder with the workbook PDF files")
    parser.add_argument("--out", type=Path, required=True, help="output PDF file")
    args = parser.parse_args()
    pages = build(args.guides, args.workbooks, args.out)
    print(f"{args.out}: {pages} pages")


if __name__ == "__main__":
    main()
