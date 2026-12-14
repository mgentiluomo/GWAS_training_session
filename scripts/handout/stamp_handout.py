"""Add ownership metadata and an invisible, traceable mark to the handout PDFs.

Usage:
    python -B scripts/handout/stamp_handout.py handouts --label "course-code-2026-27" --register register.json

What it adds to every PDF:
- Document information and XMP metadata: author, copyright notice, licence,
  rights web statement and a handout identifier.
- One line of invisible text (PDF text rendering mode 3) on every page. It is
  not printed or shown, but text extraction and search find it.
- The identifier joins the data release, the distribution label and a short
  hash of the file before stamping, so each distributed set can be told apart.

The register lists the identifier and the SHA-256 of every stamped file. Keep
it outside the repository: it proves which copy went to which course.
These marks show ownership and origin. A determined person can remove them.

Requirement: the Python package pikepdf.
"""
from __future__ import annotations

import argparse
import hashlib
import json
import re
from datetime import datetime, timezone
from pathlib import Path

import pikepdf

ROOT = Path(__file__).resolve().parents[2]
AUTHOR = "Manuel Gentiluomo"
AFFILIATION = "Department of Biology, University of Pisa"
WEBSITE = "https://www.manuelgentiluomo.it/teaching/gwas"
LICENCE_URL = "https://creativecommons.org/licenses/by-nc-sa/4.0/"


def data_release() -> str:
    match = re.search(r"releases/download/([^/]+)/", (ROOT / "config.R").read_text(encoding="utf-8"))
    return match.group(1) if match else "unknown-release"


def pdf_text(text: str) -> str:
    return text.replace("\\", "\\\\").replace("(", "\\(").replace(")", "\\)")


def stamp(path: Path, label: str) -> dict:
    before = hashlib.sha256(path.read_bytes()).hexdigest()
    release = data_release()
    year = re.search(r"\d{4}", release)
    year = year.group(0) if year else str(datetime.now(timezone.utc).year)
    ident = f"GWAS-HO-{release}-{label}-{before[:10]}"
    notice = (f"(c) {year} {AUTHOR}, {AFFILIATION}. GWAS practical course handout. "
              f"Licence CC BY-NC-SA 4.0 for text and figures, MIT for code. ID {ident}.")
    with pikepdf.open(path, allow_overwriting_input=True) as pdf:
        title = str(pdf.docinfo.get("/Title", path.stem))
        pdf.docinfo["/Author"] = AUTHOR
        pdf.docinfo["/Subject"] = "GWAS practical course, student handout"
        pdf.docinfo["/Keywords"] = f"GWAS; PLINK 2; R; handout; {ident}"
        pdf.docinfo["/Copyright"] = notice
        pdf.docinfo["/HandoutID"] = ident
        with pdf.open_metadata(set_pikepdf_as_editor=False) as meta:
            meta["dc:title"] = title
            meta["dc:creator"] = [AUTHOR]
            meta["dc:rights"] = notice
            meta["dc:identifier"] = ident
            meta["dc:publisher"] = [AFFILIATION]
            meta["xmpRights:Marked"] = "True"
            meta["xmpRights:WebStatement"] = LICENCE_URL
            meta["xmpRights:UsageTerms"] = notice
            meta["xmp:CreatorTool"] = "scripts/handout (GWAS practical course)"
        font = pdf.make_indirect(pikepdf.Dictionary(Type=pikepdf.Name.Font, Subtype=pikepdf.Name.Type1,
                                                    BaseFont=pikepdf.Name.Helvetica))
        line = pdf_text(notice).encode("latin-1")
        for number, page in enumerate(pdf.pages, start=1):
            if "/Resources" not in page.obj:
                page.obj["/Resources"] = pikepdf.Dictionary()
            resources = page.obj["/Resources"]
            if "/Font" not in resources:
                resources["/Font"] = pikepdf.Dictionary()
            resources["/Font"]["/FHandoutMark"] = font
            # Text rendering mode 3: neither filled nor stroked, so nothing is drawn.
            mark = b"q BT 3 Tr /FHandoutMark 4 Tf 12 6 Td (" + line + b" Page " + str(number).encode() + b".) Tj ET Q"
            page.contents_add(pdf.make_stream(mark), prepend=False)
        pdf.save(path)
    after = hashlib.sha256(path.read_bytes()).hexdigest()
    return {"file": path.name, "id": ident, "label": label, "sha256": after}


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("folder", type=Path)
    parser.add_argument("--label", required=True, help="distribution label, for example a course code and year")
    parser.add_argument("--register", type=Path, help="JSON register to write (keep it outside the repository)")
    args = parser.parse_args()
    if not re.fullmatch(r"[A-Za-z0-9._-]+", args.label):
        parser.error("use only letters, digits, dots, hyphens and underscores in --label")
    records = [stamp(p, args.label) for p in sorted(args.folder.glob("*.pdf"))]
    for record in records:
        print(record["id"], record["file"])
    if args.register:
        payload = {"stamped": datetime.now(timezone.utc).isoformat(timespec="seconds"), "files": records}
        args.register.write_text(json.dumps(payload, indent=2) + "\n", encoding="utf-8")


if __name__ == "__main__":
    main()
