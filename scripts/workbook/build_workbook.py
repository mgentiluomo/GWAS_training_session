"""Build the printable lab workbooks (HTML for print) from site_content.

A lab workbook is the hands-on companion of a module's study guide: the page that
the student keeps open next to RStudio in the computer lab. It is generated from
the same tested export as the website and the handouts, plus optional workbook
extras in docs/workbook/module_<key>.json (see docs/workbook/README.md).

Generate the HTML files:
    python -B scripts/workbook/build_workbook.py --out workbooks [--modules 3 5 A]
Then print them to PDF with Chromium (Playwright):
    node scripts/handout/render_handout.mjs workbooks

Requirements: pandoc on the PATH and the Python package qrcode.
"""
from __future__ import annotations

import argparse
import base64
import html
import json
import re
import subprocess
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent / "handout"))
import build_handout as hb  # noqa: E402  (shared renderer, QR codes, URLs and course loading)

ROOT = hb.ROOT
REPO_URL = "https://github.com/mgentiluomo/GWAS_training_session"
BRANCH = "course/2026-guided-training"
EXTRAS_DIR = ROOT / "docs" / "workbook"
ORDER = hb.MAIN_PATH + hb.ADDITIONAL
KINDS = {"run": "Run", "interpret": "Interpret", "predict": "Predict"}
READING_TIME = re.compile(r"^\s*(Reading, about [^.]*\.)", re.I)
# The author's verification note (both wordings of the export) belongs to the website, not to the lab.
VERIFICATION = re.compile(r"\n*The tested PLINK version is (?:defined|set) in `config\.R` and recorded in\s*`software_versions\.txt`\..*", re.S)


def file_key(key: str) -> str:
    return key.zfill(2) if key.isdigit() else key


def file_stem(key: str, module: dict) -> str:
    return hb.file_stem(key, module).replace("gwas_handout_", "gwas_workbook_", 1)


def tracked_paths() -> tuple[set[str], set[str]]:
    """Files tracked in Git and the folders that hold them: only these get a GitHub link."""
    try:
        listing = subprocess.run(["git", "-C", str(ROOT), "ls-files"], capture_output=True, text=True,
                                 check=True, encoding="utf-8").stdout.splitlines()
    except (OSError, subprocess.CalledProcessError):
        listing = [p.relative_to(ROOT).as_posix() for p in ROOT.rglob("*")
                   if p.is_file() and ".git" not in p.parts and p.parts[len(ROOT.parts)] not in {"data", "results"}]
    files = set(listing)
    folders = {"/".join(f.split("/")[:i]) for f in files for i in range(1, f.count("/") + 1)}
    return files, folders


class WorkbookRenderer(hb.Renderer):
    """The handout renderer, with links to the repository for files that exist in it."""

    def __init__(self, files: set[str], folders: set[str]) -> None:
        super().__init__()
        self.files, self.folders = files, folders

    def repo_url(self, path: str) -> str | None:
        path = path.strip()
        if path.startswith(("results/", "/")) or " " in path:
            return None
        if path in self.files:
            return f"{REPO_URL}/blob/{BRANCH}/{path}"
        if path.rstrip("/") in self.folders:
            return f"{REPO_URL}/tree/{BRANCH}/{path.rstrip('/')}"
        return None

    def prepare(self, text: str) -> str:
        # A Markdown link to a file of the repository keeps its label and points to GitHub.
        # Links to the notebooks (other steps) stay plain text, as in the handout.
        def repo_link(match: re.Match) -> str:
            label, target = match.group(1), match.group(2).split("#")[0]
            url = None if target.startswith("lessons/") or "glossary.md" in target else self.repo_url(target)
            return f"[{label}]({url})" if url else match.group(0)

        text = VERIFICATION.sub("", text or "")
        text = re.sub(r"\[([^\]]+)\]\(((?!https?:|mailto:|#)[^)]+)\)", repo_link, text)
        return super().prepare(text)

    def link_code(self, markup: str) -> str:
        """Every file name in backticks that exists in the repository becomes a link."""
        def link(match: re.Match) -> str:
            if match.group(1):  # already inside a link or a code block
                return match.group(0)
            url = self.repo_url(html.unescape(match.group(2)))
            return f'<a class="gh" href="{url}">{match.group(0)}</a>' if url else match.group(0)

        return re.sub(r"(<a\b[^>]*>|<pre\b[^>]*>)?<code>([^<]*)</code>", link, markup)

    def md(self, text: str | None) -> str:
        return self.link_code(super().md(text))


def load_extras(key: str) -> dict:
    path = EXTRAS_DIR / f"module_{file_key(key)}.json"
    if not path.is_file():
        return {}
    data = json.loads(path.read_text(encoding="utf-8"))
    if not isinstance(data, dict):
        raise ValueError(f"{path.name}: the extras must be a JSON object")
    return data


def code(text: str, kind: str) -> str:
    return hb.code(text, kind)


def sec(cls: str, title: str, body: str) -> str:
    return f'<div class="sec {cls}"><h3>{title}</h3>{body}</div>' if body.strip() else ""


def figures_at(step: dict, where: str) -> str:
    # A figure without its picture is left out: the workbook is for the lab, not a draft.
    return "".join(hb.figure_html(f) for f in step.get("figures") or []
                   if f.get("asset") and (f.get("placement") or "what_we_do") == where)


def is_reading(step: dict) -> bool:
    if step.get("student_kind") == "reading":
        return True
    command = (step["blocks"].get("command") or "").strip()
    return not step.get("r_commands") and (not command or "reading-only" in command.lower())


def options_table(step: dict) -> str:
    groups = step.get("student_plink_options") or []
    rows, several = [], len(groups) > 1
    for number, group in enumerate(groups, 1):
        if several and group.get("options"):
            rows.append(f'<tr class="grp"><td colspan="2">Command {number}: {html.escape(group.get("label", ""))}</td></tr>')
        for option in group.get("options") or []:
            rows.append(f'<tr><td><code>{html.escape(option["name"])}</code></td><td>{html.escape(option["explanation"])}</td></tr>')
            for modifier in option.get("modifiers") or []:
                rows.append(f'<tr class="mod"><td><code>{html.escape(modifier["name"])}</code></td>'
                            f'<td>{html.escape(modifier["explanation"])}</td></tr>')
    if not rows:
        return ""
    return ('<table class="opts"><thead><tr><th>Option</th><th>What it does</th></tr></thead>'
            f'<tbody>{"".join(rows)}</tbody></table>')


def resource_line(commands: list[str]) -> str:
    joined = " ".join(commands)
    threads = re.search(r"--threads (\d+)", joined)
    memory = re.search(r"--memory (\d+)", joined)
    if not (threads and memory):
        return ""
    return (f'<p class="note">Every command also uses <code>--threads {threads.group(1)}</code> (PLINK runs at most '
            f'{threads.group(1)} tasks at the same time) and <code>--memory {memory.group(1)}</code> '
            f'(PLINK uses at most about {round(int(memory.group(1)) / 1024)} GB of memory).</p>')


def record_table(fields: list[dict], r: WorkbookRenderer) -> str:
    rows = "".join(f'<tr><td>{r.md(f.get("label", ""))}</td><td class="write"></td>'
                   f'<td class="unit">{html.escape(f.get("unit", ""))}</td></tr>' for f in fields)
    return ('<table class="record"><thead><tr><th>What to record</th><th>Your value</th><th>Unit</th></tr></thead>'
            f'<tbody>{rows}</tbody></table>')


def trouble_table(items: list[dict], r: WorkbookRenderer) -> str:
    if not items:
        return ""
    rows = "".join(f'<tr><td>{r.md(t.get("symptom", ""))}</td><td>{r.md(t.get("cause", ""))}</td>'
                   f'<td>{r.md(t.get("fix", ""))}</td></tr>' for t in items)
    return ('<table class="trouble"><thead><tr><th>Symptom</th><th>Likely cause</th><th>What to do</th></tr></thead>'
            f'<tbody>{rows}</tbody></table>')


class Module:
    """Collects the record fields and exercises of one module while its cards are rendered."""

    def __init__(self, key: str, module: dict, steps: list[dict], extras: dict, r: WorkbookRenderer) -> None:
        self.key, self.module, self.steps, self.extras, self.r = key, module, steps, extras, r
        self.kind = "Additional module" if key in hb.ADDITIONAL else "Module"
        self.records: list[tuple[str, dict]] = []
        self.exercises: list[tuple[str, str, dict]] = []

    def step_extras(self, sid: str) -> dict:
        return (self.extras.get("steps") or {}).get(sid) or {}

    def exercises_html(self, sid: str, items: list[dict]) -> str:
        if not items:
            return ""
        out = []
        for item in items:
            number = f"E{self.key}.{len(self.exercises) + 1}"
            self.exercises.append((number, sid, item))
            kind = KINDS.get(item.get("kind", ""), "")
            tag = f'<span class="kind {item.get("kind")}">{kind}</span>' if kind else ""
            out.append(f'<div class="exq"><div class="eid">{number}{tag}</div><div class="eq">{self.r.md(item.get("question", ""))}'
                       '<div class="space"></div></div></div>')
        out.append('<p class="ansref">Answers at the end of the workbook.</p>')
        return "".join(out)

    def card(self, step: dict) -> str:
        sid, blocks, r = step["id"], step["blocks"], self.r
        extra = self.step_extras(sid)
        head = ('<div class="keep"></div><header class="cardhead"><div>'
                f'<div class="num">Step {sid}</div><h2>{html.escape(step["title"])}</h2></div>'
                f'<div class="qr">{hb.qr_svg(hb.step_url(sid))}<span>Step page</span></div></header>')
        if is_reading(step):
            time = READING_TIME.match(blocks.get("what_we_do") or "")
            body = [f'<p class="summary">{html.escape(step.get("student_summary") or "")}</p>' if step.get("student_summary")
                    else r.md(extra.get("goal") or blocks.get("what_we_do", "")),
                    f'<p class="readref"><b>Read:</b> study guide, {self.kind.lower()} {self.key}, or the step page '
                    f'(QR code).{" " + html.escape(time.group(1)) if time else ""}</p>']
            body.append(self.extra_sections(sid, extra))
            return f'<section class="card reading" id="{step["anchor"]}">{head}{"".join(body)}</section>'

        out = [head]
        out.append(sec("goal", "Goal", r.md(extra.get("goal") or blocks.get("what_we_do", ""))))
        out.append(figures_at(step, "what_we_do"))
        out.append(sec("need", "You need", r.md(blocks.get("you_need", ""))))
        out.append(figures_at(step, "you_need"))
        commands = step.get("r_commands") or []
        if commands:
            parts = []
            if step.get("setup_code"):
                parts.append('<p class="where">If you opened a new R session, paste this first:</p>'
                             + code(step["setup_code"], "r setup"))
                parts.append('<p class="where">Then paste the step:</p>')
            parts.extend(code(c["code"], "r") for c in commands)
            plink = step.get("plink") or {}
            if plink.get("applicable") and plink.get("commands"):
                parts.append('<h4>The same in a terminal</h4><p class="where">Use <code>bin\\plink2.exe</code> '
                             'on Windows.</p>' + code("\n".join(plink["commands"]), "sh"))
                parts.append(options_table(step))
                parts.append(resource_line(plink["commands"]))
            out.append(sec("do", "Paste in the RStudio Console", "".join(parts)))
        elif blocks.get("command"):
            out.append(sec("do", "Do this", r.md(blocks["command"])))
        out.append(figures_at(step, "command"))
        out.append(sec("look", "Look at", r.md(extra.get("look_at", ""))))
        out.append(sec("check", "Check your output", r.md(blocks.get("expected_result", ""))))
        out.append(figures_at(step, "expected_result"))
        out.append(self.extra_sections(sid, extra))
        trouble = trouble_table(extra.get("troubleshooting") or [], r) + r.md(blocks.get("troubleshooting", ""))
        out.append(sec("trouble", "If something goes wrong", trouble))
        out.append(figures_at(step, "troubleshooting"))
        out.append(sec("files", "Files created", r.md(blocks.get("files_created", ""))))
        return f'<section class="card" id="{step["anchor"]}">{"".join(out)}</section>'

    def extra_sections(self, sid: str, extra: dict) -> str:
        fields = extra.get("record") or []
        self.records.extend((sid, f) for f in fields)
        return (sec("record", "Record your result", record_table(fields, self.r) if fields else "")
                + sec("ex", "Exercises", self.exercises_html(sid, extra.get("exercises") or [])))

    def session_plan(self) -> str:
        plan = self.extras.get("session_plan") or {}
        overview = self.module.get("overview_markdown", "")
        time = plan.get("time")
        if not time:
            match = re.search(r"\*\*How long it takes\.\*\*\s*(.+?\.)(?:\s|$)", overview)
            time = match.group(1) if match else ""
        checklist = plan.get("before_you_start") or self.default_checklist()
        rows = []
        if time:
            rows.append(f'<div class="planrow"><b>Time</b><div>{self.r.md(time)}</div></div>')
        if plan.get("you_produce"):
            rows.append(f'<div class="planrow"><b>You produce</b><div>{self.r.md(plan["you_produce"])}</div></div>')
        if checklist:
            items = "".join(f'<li><span class="tick"></span><div>{self.r.md(x)}</div></li>' for x in checklist)
            rows.append(f'<div class="planrow"><b>Before you start</b><ul class="ticks">{items}</ul></div>')
        return f'<div class="plan"><h3>Session plan</h3>{"".join(rows)}</div>' if rows else ""

    def default_checklist(self) -> list[str]:
        """Without extras, the checklist comes from the module prerequisites of the export."""
        items = [] if self.key == "0" else ["Open the course project, `GWAS_course.Rproj`, in RStudio."]
        prereq = self.module.get("prerequisites") or {}
        if prereq.get("checkpoint"):
            items.append(f'Your saved files of step {prereq["checkpoint"]} are in the results folder.')
        if any(f.get("base") == "data" for f in prereq.get("files") or []):
            items.append("The course data downloaded and checked at step 0.7.")
        return items

    def cover(self) -> str:
        overview = self.module.get("overview_markdown", "")
        first = overview.strip().split("\n\n")[0]
        first = re.sub(r"^\*\*What you will do\.\*\*\s*", "", first)
        toc = "".join(f'<li><span>{s["id"]}</span> {html.escape(s["title"])}'
                      f'{" <em>(reading)</em>" if is_reading(s) else ""}</li>' for s in self.steps)
        return (f'<section class="cover" id="module-{self.key.lower()}">'
                f'<div class="eyebrow">GWAS practical course · {self.kind} {self.key} · Lab workbook</div>'
                f'<h1>{html.escape(self.module["title"])}</h1>'
                f'<div class="overview">{self.r.md(first)}</div>'
                f'{self.session_plan()}'
                f'<div class="tocbox"><h3>Steps in this workbook</h3><ol class="toc">{toc}</ol></div>'
                f'<div class="modqr">{hb.qr_svg(hb.module_url(self.key))}<div><span>Module page on the course website</span>'
                f'<p class="theory">Theory for this module: Study guide, {self.kind.lower()} {self.key} '
                '(manuelgentiluomo.it/teaching/gwas)</p>'
                '<p class="small">Words with a dotted underline are explained in the course glossary.</p></div></div>'
                f'{hb.cover_footer()}</section>')

    def results_sheet(self) -> str:
        lab_report = self.r.md(self.extras.get("lab_report", ""))
        if not self.records and not lab_report:
            return ""
        out = ['<section class="sheet"><h2>Results sheet</h2>']
        if self.records:
            rows = "".join(f'<tr><td class="sid">{sid}</td><td>{self.r.md(f.get("label", ""))}</td><td class="write"></td>'
                           f'<td class="unit">{html.escape(f.get("unit", ""))}</td></tr>' for sid, f in self.records)
            out.append('<p class="small">Copy here the values that you recorded at each step. Use this sheet for your lab report.</p>'
                       '<table class="record all"><thead><tr><th>Step</th><th>What to record</th><th>Your value</th>'
                       f'<th>Unit</th></tr></thead><tbody>{rows}</tbody></table>')
        if lab_report:
            out.append(f'<div class="labreport"><h3>Lab report</h3>{lab_report}</div>')
        out.append("</section>")
        return "".join(out)

    def answer_key(self) -> str:
        if not self.records and not self.exercises:
            return ""
        out = ['<section class="key"><h2>Answer key</h2>']
        if self.records:
            rows = "".join(f'<tr><td class="sid">{sid}</td><td>{self.r.md(f.get("label", ""))}</td>'
                           f'<td class="exp">{self.r.md(str(f.get("expected", "")))}</td>'
                           f'<td class="unit">{html.escape(f.get("unit", ""))}</td></tr>' for sid, f in self.records)
            out.append('<h3>Expected values</h3><table class="record keyt"><thead><tr><th>Step</th><th>What to record</th>'
                       f'<th>Expected</th><th>Unit</th></tr></thead><tbody>{rows}</tbody></table>')
        if self.exercises:
            out.append('<h3>Exercises</h3>')
            out.extend(f'<div class="ans"><div class="eid">{number} <small>Step {sid}</small></div>'
                       f'<div class="q">{self.r.md(item.get("question", ""))}</div>'
                       f'<div class="a">{self.r.md(item.get("answer", ""))}</div></div>'
                       for number, sid, item in self.exercises)
        out.append("</section>")
        return "".join(out)

    def html(self) -> str:
        cover = self.cover()
        cards = "".join(self.card(s) for s in self.steps)
        return cover + f'<main class="cards">{cards}</main>' + self.results_sheet() + self.answer_key()


def page(title: str, body: str) -> str:
    def font(name: str) -> str:
        return base64.b64encode((HERE.parent / "handout" / "fonts" / name).read_bytes()).decode()
    css = (HERE / "workbook.css").read_text(encoding="utf-8")
    css = (css.replace("@SANS@", font("dm-sans-latin-wght-normal.woff2"))
              .replace("@SANSITALIC@", font("dm-sans-latin-wght-italic.woff2"))
              .replace("@SERIF@", font("dm-serif-display-latin-400-normal.woff2")))
    return (f'<!DOCTYPE html><html lang="en-GB"><head><meta charset="utf-8"><title>{html.escape(title)}</title>'
            f'<style>{css}</style></head><body>{body}</body></html>')


def normalise_keys(requested: list[str] | None) -> list[str]:
    if not requested:
        return ORDER
    keys = []
    for value in requested:
        key = value.upper().lstrip("0") or "0" if value.isdigit() else value.upper()
        if key not in ORDER:
            raise SystemExit(f"Unknown module: {value}. Use 0 to 7, A or P.")
        keys.append(key)
    return [k for k in ORDER if k in keys]


def build(out: Path, keys: list[str]) -> list[Path]:
    modules, steps = hb.load_course()
    files, folders = tracked_paths()
    out.mkdir(parents=True, exist_ok=True)
    written = []
    for key in keys:
        r = WorkbookRenderer(files, folders)
        module = Module(key, modules[key], steps[key], load_extras(key), r)
        kind = "Additional module" if key in hb.ADDITIONAL else "Module"
        title = f"GWAS practical course. {kind} {key} lab workbook. {modules[key]['title']}"
        path = out / f"{file_stem(key, modules[key])}.html"
        path.write_text(page(title, module.html()), encoding="utf-8")
        written.append(path)
    return written


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--out", type=Path, default=ROOT / "workbooks", help="output folder (default: workbooks/)")
    parser.add_argument("--modules", nargs="+", metavar="KEY", help="modules to build, for example 3 5 A (default: all)")
    args = parser.parse_args()
    for path in build(args.out, normalise_keys(args.modules)):
        print(path)


if __name__ == "__main__":
    main()
