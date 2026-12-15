"""Build the printable student handouts (HTML for print) from site_content.

The handouts are generated from the same tested export as the website, so the
code and the expected results never become a second copy to maintain.

Generate the HTML files:
    python -B scripts/handout/build_handout.py --out handouts
Then print them to PDF with Chromium (Playwright):
    node scripts/handout/render_handout.mjs handouts

Requirements: pandoc on the PATH and the Python package qrcode.
"""
from __future__ import annotations

import argparse
import base64
import html
import io
import json
import re
import subprocess
from pathlib import Path

import qrcode
import qrcode.image.svg

ROOT = Path(__file__).resolve().parents[2]
HERE = Path(__file__).resolve().parent
SITE = "https://www.manuelgentiluomo.it"
MAIN_PATH = ["0", "1", "2", "3", "4", "5", "6", "7"]
ADDITIONAL = ["A", "P"]
EXTRA_BLOCKS = [
    ("try_other_thresholds", "Optional: try other thresholds"),
    ("under_the_hood", "Under the hood"),
    ("another_approach", "Another approach"),
]
VERIFICATION = re.compile(
    r"\n*The tested PLINK version is defined in `config\.R` and recorded in\s*`software_versions\.txt`\..*", re.S)
DETAILS = re.compile(r"<details>\s*<summary>(.*?)</summary>(.*?)</details>", re.S)
# Innermost box first, so that nested boxes open correctly.
INNER_DETAILS = re.compile(r"<details>\s*<summary>(.*?)</summary>((?:(?!<details>).)*?)</details>", re.S)


def config_value(name: str) -> str:
    match = re.search(rf'{name}\s*=\s*"([^"]+)"', (ROOT / "config.R").read_text(encoding="utf-8"))
    return match.group(1) if match else ""


def data_release() -> str:
    match = re.search(r"releases/download/([^/]+)/", (ROOT / "config.R").read_text(encoding="utf-8"))
    return match.group(1) if match else ""


def copyright_year() -> str:
    """The year of the data release, so that a rebuild gives the same file."""
    match = re.search(r"(\d{4})", data_release())
    return match.group(1) if match else ""


def load_glossary() -> dict[str, tuple[str, str]]:
    text = (ROOT / "docs/glossary.md").read_text(encoding="utf-8")
    pattern = re.compile(r"^### (.+?) \{#([\w-]+)\}\n\n(.+?)(?=\n### |\Z)", re.S | re.M)
    return {m.group(2): (m.group(1), m.group(3).strip()) for m in pattern.finditer(text)}


def step_url(step_id: str) -> str:
    module, number = step_id.split(".")
    return f"{SITE}/teaching/gwas/module-{module.lower()}/step-{module.lower()}-{number}"


def module_url(module: str) -> str:
    return f"{SITE}/teaching/gwas/module-{module.lower()}"


def qr_svg(url: str) -> str:
    image = qrcode.make(url, image_factory=qrcode.image.svg.SvgPathImage, box_size=10, border=1)
    buffer = io.BytesIO()
    image.save(buffer)
    return buffer.getvalue().decode().split("?>", 1)[-1]


class Renderer:
    def __init__(self) -> None:
        self.glossary = load_glossary()
        self.used: dict[str, tuple[str, str]] = {}

    def prepare(self, text: str) -> str:
        text = VERIFICATION.sub("", text or "")
        text = re.sub(r"```\{r[^}]*\}", "```r", text)
        text = re.sub(r"(^#+ .*?)\s*\{#[\w-]+\}\s*$", r"\1", text, flags=re.M)

        def glossary_link(match: re.Match) -> str:
            label, key = match.group(1), match.group(2)
            if key in self.glossary:
                self.used[key] = self.glossary[key]
                return f'<span class="gl">{label}</span>'
            return label

        text = re.sub(r"\[([^\]]+)\]\((?:\.\./)?docs/glossary\.md#([\w-]+)\)", glossary_link, text)
        text = re.sub(r"\[([^\]]+)\]\((?:\.\./)?docs/troubleshooting\.md[^)]*\)",
                      r"\1 (course guide, `docs/troubleshooting.md`)", text)
        # Links inside the repository become plain text: the reader holds paper, not the project.
        text = re.sub(r"\[([^\]]+)\]\((?!https?:)[^)]*\)", r"\1", text)
        return text

    def md(self, text: str | None) -> str:
        if not text or not text.strip():
            return ""
        text = self.prepare(text)
        # Collapsed boxes are opened on paper, with their label as a heading.
        # Balance stray tags left by the export (for example a closing tag before an optional box).
        text = balance_details(text)
        while INNER_DETAILS.search(text):
            text = INNER_DETAILS.sub(lambda m: f'\n\n<div class="open-box"><div class="box-label">{m.group(1).strip()}</div>\n\n'
                                     f'{m.group(2).strip()}\n\n</div>\n\n', text)
        result = subprocess.run(["pandoc", "-f", "markdown-auto_identifiers+raw_html", "-t", "html", "--wrap=none"],
                                input=text, capture_output=True, text=True, check=True, encoding="utf-8")
        return result.stdout


def balance_details(text: str) -> str:
    """Drop closing tags without an opening tag and close boxes left open."""
    out, depth, pos = [], 0, 0
    for match in re.finditer(r"<details>|</details>", text):
        out.append(text[pos:match.start()])
        if match.group(0) == "<details>":
            depth += 1
            out.append(match.group(0))
        elif depth:
            depth -= 1
            out.append(match.group(0))
        pos = match.end()
    out.append(text[pos:])
    return "".join(out) + "\n\n</details>" * depth


def code(text: str, kind: str) -> str:
    return f'<pre class="{kind}"><code>{html.escape(text.strip())}</code></pre>'


def split_quick_check(text: str) -> list[tuple[str, str]]:
    """Return (question, answer) pairs; a quick check can hold several questions."""
    pairs, start = [], 0
    for match in DETAILS.finditer(text or ""):
        pairs.append((text[start:match.start()].strip(), match.group(2).strip()))
        start = match.end()
    return pairs


def figure_html(fig: dict) -> str:
    alt = html.escape(fig.get("alt_text", ""))
    asset = fig.get("asset")
    if asset and (ROOT / asset).is_file():
        data = base64.b64encode((ROOT / asset).read_bytes()).decode()
        caption = html.escape(fig.get("caption") or fig.get("alt_text", ""))
        return f'<figure><img src="data:image/png;base64,{data}" alt="{alt}"><figcaption>{caption}</figcaption></figure>'
    return f'<div class="figph"><b>Figure in preparation.</b> {alt}</div>'


def render_step(step: dict, r: Renderer, answers: list) -> str:
    blocks, sid = step["blocks"], step["id"]
    # A screenshot not yet captured is left out on paper: the other platform, or the text, already covers it.
    figures = [f for f in (step.get("figures") or []) if f.get("kind") != "screenshot" or f.get("asset")]
    out = [f'<section class="step" id="{step["anchor"]}">',
           '<header class="stephead"><div>',
           f'<div class="num">Step {sid}</div><h2>{html.escape(step["title"])}</h2>',
           f'<p class="summary">{html.escape(step.get("student_summary") or "")}</p></div>',
           f'<div class="qr">{qr_svg(step_url(sid))}<span>Interactive page</span></div></header>']

    def place(where: str) -> None:
        out.extend(figure_html(f) for f in figures if (f.get("placement") or "what_we_do") == where)

    for key, label in [("what_we_do", "What we do"), ("why", "Why"), ("you_need", "You need")]:
        if blocks.get(key):
            out.append(f'<div class="blk"><h3>{label}</h3>{r.md(blocks[key])}</div>')
        place(key)
    commands = step.get("r_commands") or []
    if commands:
        out.append('<div class="blk do"><h3>Do this</h3>')
        if step.get("setup_code"):
            out.append('<p class="where">If you have started a new R session, paste this first in the '
                       '<b>RStudio Console</b>:</p>' + code(step["setup_code"], "r"))
        out.append('<p class="where">Paste in the <b>RStudio Console</b>:</p>')
        out.extend(code(c["code"], "r") for c in commands)
        plink = step.get("plink") or {}
        if plink.get("applicable") and plink.get("commands"):
            out.append('<p class="where">The same in a <b>terminal</b> (use <code>bin\\plink2.exe</code> on Windows):</p>')
            out.append(code("\n".join(plink["commands"]), "sh"))
        options: dict[str, str] = {}
        for group in step.get("student_plink_options") or []:
            for option in group["options"]:
                options.setdefault(option["name"], option["explanation"])
        if options:
            rows = "".join(f'<tr><td><code>{html.escape(n)}</code></td><td>{html.escape(e)}</td></tr>'
                           for n, e in options.items())
            out.append('<table class="opts"><thead><tr><th>Option</th><th>What it does</th></tr></thead>'
                       f'<tbody>{rows}</tbody></table>')
        out.append('</div>')
        place("command")
    elif blocks.get("command"):
        out.append(f'<div class="blk"><h3>Command</h3>{r.md(blocks["command"])}</div>')
        place("command")
    if blocks.get("expected_result"):
        # The figures follow the shaded box instead of sitting inside it: a figure that moves to the next
        # page would otherwise leave an empty shaded area at the foot of the page.
        out.append(f'<div class="blk expected"><h3>Expected result</h3>{r.md(blocks["expected_result"])}</div>')
        out.extend(figure_html(f) for f in figures if f.get("placement") == "expected_result")
    if blocks.get("what_this_check_can_reveal"):
        out.append(f'<div class="blk"><h3>What this check can reveal</h3>{r.md(blocks["what_this_check_can_reveal"])}</div>')
    for key, label in EXTRA_BLOCKS:
        if blocks.get(key):
            out.append(f'<div class="blk extra"><h3>{label}</h3>{r.md(blocks[key])}</div>')
    if blocks.get("browser_tour"):
        out.append(f'<div class="blk extra"><h3>Browser tour</h3>{r.md(blocks["browser_tour"])}'
                   '<p class="note">The annotated screenshots of this tour are on the interactive page (QR code above).</p></div>')
    if blocks.get("troubleshooting"):
        out.append(f'<div class="blk small"><h3>If something goes wrong</h3>{r.md(blocks["troubleshooting"])}</div>')
        out.extend(figure_html(f) for f in figures if f.get("placement") == "troubleshooting")
    if blocks.get("quick_check"):
        pairs = split_quick_check(blocks["quick_check"])
        questions = "".join(r.md(q) for q, _ in pairs) if pairs else r.md(blocks["quick_check"])
        out.append(f'<div class="blk quick"><h3>Quick check</h3>{questions}'
                   '<p class="ansref">The answers are at the end of the module.</p></div>')
        for question, answer in pairs:
            answers.append((sid, r.md(question), r.md(answer)))
    if blocks.get("files_created"):
        out.append(f'<div class="blk small"><h3>Files created</h3>{r.md(blocks["files_created"])}</div>')
    out.append("</section>")
    return "\n".join(out)


def load_course() -> tuple[dict, dict]:
    modules, steps = {}, {}
    for path in (ROOT / "site_content/modules").glob("module-*.json"):
        data = json.loads(path.read_text(encoding="utf-8"))
        modules[str(data["module"])] = data
    for path in (ROOT / "site_content/steps").glob("step-*.json"):
        data = json.loads(path.read_text(encoding="utf-8"))
        steps.setdefault(str(data["module"]), []).append(data)
    for items in steps.values():
        items.sort(key=lambda s: int(s["step"]))
    return modules, steps


READING_META = re.compile(r"<!--\s*reading:\s*(\{.*?\})\s*-->", re.S)
READING_FIGURE = re.compile(r"<!--\s*reading_figure:\s*(\{.*?\})\s*-->", re.S)


def load_readings(key: str) -> list[dict]:
    """Optional reading notes of a module, in docs/readings/module_<key>_*.md, printed after its steps."""
    readings = []
    for path in sorted((ROOT / "docs" / "readings").glob(f"module_{key.zfill(2) if key.isdigit() else key}_*.md")):
        text = path.read_text(encoding="utf-8")
        meta = READING_META.search(text)
        if not meta:
            raise ValueError(f"{path.name}: no reading header")
        info = json.loads(meta.group(1))
        body = READING_META.sub("", text, count=1)
        # The reading title is the section heading, so its own headings move one level down.
        body = re.sub(r"^(#{2,5}) ", lambda m: "#" + m.group(1) + " ", body, flags=re.M)
        # Figures are course PNG files, embedded like the step figures.
        body = READING_FIGURE.sub(lambda m: "\n\n" + figure_html(json.loads(m.group(1))) + "\n\n", body)
        readings.append({"title": info["title"], "credit": info.get("credit", ""), "body": body})
    return readings


def reading_html(reading: dict, r: "Renderer") -> str:
    credit = f'<p class="credit">{html.escape(reading["credit"])}</p>' if reading["credit"] else ""
    return f'<section class="reading"><h2>{html.escape(reading["title"])}</h2>{credit}{r.md(reading["body"])}</section>'


def toc_html(steps: list[dict]) -> str:
    return "".join(f'<li><span>{s["id"]}</span> {html.escape(s["title"])}</li>' for s in steps)


def module_html(key: str, module: dict, steps: list[dict], r: Renderer, volume: bool) -> str:
    answers: list = []
    body = "".join(render_step(s, r, answers) for s in steps)
    readings = load_readings(key)
    body += "".join(reading_html(x, r) for x in readings)
    reading_toc = "".join(f'<li><span>+</span> {html.escape(x["title"])}</li>' for x in readings)
    recap = r.md(module.get("recap_markdown", ""))
    kind = "Additional module" if key in ADDITIONAL else "Module"
    cover_class = "modcover" if volume else "cover"
    eyebrow = "" if volume else '<div class="eyebrow">GWAS practical course · Student handout · Beta 2026</div>'
    answers_html = "".join(f'<div class="ans"><div class="num">Step {sid}</div>{q}<div class="a">{a}</div></div>'
                           for sid, q, a in answers)
    parts = [f'<section class="{cover_class}" id="module-{key.lower()}">{eyebrow}',
             f'<div class="modnum">{kind} {key}</div><h1>{html.escape(module["title"])}</h1>',
             f'<div class="overview">{r.md(module.get("overview_markdown", ""))}</div>',
             f'<div class="tocbox"><h3>Steps in this module</h3><ol class="toc">{toc_html(steps)}{reading_toc}</ol></div>',
             f'<div class="modqr">{qr_svg(module_url(key))}<span>Module page on the course website</span></div>']
    if not volume:
        parts.append(cover_footer())
    parts.append('</section>')
    parts.append(body)
    if recap.strip():
        parts.append(f'<section class="recap"><h2>{kind} {key} in short</h2>{recap}</section>')
    if answers_html:
        parts.append(f'<section class="answers"><h2>Quick check answers, {kind.lower()} {key}</h2>{answers_html}</section>')
    return "\n".join(parts)


def cover_footer() -> str:
    return ('<div class="coverfoot"><p>Course website: manuelgentiluomo.it/teaching/gwas. '
            'Each step has a QR code that opens its interactive page.</p>'
            f'<p class="lic">Commands tested with {html.escape(config_value("tested_plink_version"))} '
            f'on the course data release {html.escape(data_release())}. The data are simulated and deterministic, '
            'so correct work gives exactly the expected results.</p>'
            f'<p class="lic">© {copyright_year()} M. Gentiluomo, University of Pisa. '
            'Text, figures and simulated data: CC BY-NC-SA 4.0. Code: MIT.</p></div>')


def glossary_html(r: Renderer, scope: str) -> str:
    items = sorted(r.used.items(), key=lambda kv: kv[1][0].lower())
    entries = "".join(f'<dt>{html.escape(t)}</dt><dd>{r.md(d)}</dd>' for _, (t, d) in items)
    return (f'<section class="glossary"><h2>Glossary of the terms in {scope}</h2>'
            '<p class="small">Terms with a dotted underline in the text are explained here.</p>'
            f'<dl>{entries}</dl></section>')


def page(title: str, body: str) -> str:
    def font(name: str) -> str:
        return base64.b64encode((HERE / "fonts" / name).read_bytes()).decode()
    css = (HERE / "handout.css").read_text(encoding="utf-8")
    css = (css.replace("@SANS@", font("dm-sans-latin-wght-normal.woff2"))
              .replace("@SANSITALIC@", font("dm-sans-latin-wght-italic.woff2"))
              .replace("@SERIF@", font("dm-serif-display-latin-400-normal.woff2")))
    return (f'<!DOCTYPE html><html lang="en-GB"><head><meta charset="utf-8"><title>{html.escape(title)}</title>'
            f'<style>{css}</style></head><body>{body}</body></html>')


def file_stem(key: str, module: dict) -> str:
    slug = re.sub(r"[^a-z0-9]+", "_", module["title"].lower()).strip("_")
    return f"gwas_handout_module_{key.zfill(2) if key.isdigit() else key}_{slug}"


def build(out: Path) -> list[Path]:
    modules, steps = load_course()
    out.mkdir(parents=True, exist_ok=True)
    written = []
    for key in MAIN_PATH + ADDITIONAL:
        r = Renderer()
        body = module_html(key, modules[key], steps[key], r, volume=False)
        body += glossary_html(r, "this module")
        path = out / f"{file_stem(key, modules[key])}.html"
        path.write_text(page(f"GWAS practical course. Module {key}. {modules[key]['title']}", body), encoding="utf-8")
        written.append(path)
    # Complete volume of the main path, modules 0 to 7.
    r = Renderer()
    course_map = "".join(
        f'<li><span>{k}</span> {html.escape(modules[k]["title"])}'
        f'<small>{len(steps[k])} steps</small></li>' for k in MAIN_PATH)
    cover = ('<section class="cover"><div class="eyebrow">GWAS practical course · Student handout · Beta 2026</div>'
             '<div class="modnum">Main path, modules 0 to 7</div>'
             '<h1>From array data to a Manhattan plot</h1>'
             '<div class="overview"><p>This handout follows the practical course step by step. It starts from an '
             'Illumina Global Screening Array export and ends with an interpreted Manhattan plot and QQ plot. '
             'Every step explains what we do, why we do it and what result to expect. You run every command from '
             'the R console. Each step also shows the plain PLINK 2 command that you could type in a terminal.</p>'
             '<p>Each module ends with a short summary and the answers to its quick checks. '
             'The glossary at the end explains the technical terms.</p></div>'
             f'<div class="tocbox"><h3>Course map</h3><ol class="toc map">{course_map}</ol></div>'
             f'<div class="modqr">{qr_svg(SITE + "/teaching/gwas")}<span>Course website</span></div>'
             f'{cover_footer()}</section>')
    body = cover + "".join(module_html(k, modules[k], steps[k], r, volume=True) for k in MAIN_PATH)
    body += glossary_html(r, "the course")
    path = out / "gwas_handout_main_path_modules_0_to_7.html"
    path.write_text(page("GWAS practical course. Main path, modules 0 to 7", body), encoding="utf-8")
    written.append(path)
    return written


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--out", type=Path, default=ROOT / "handouts", help="output folder (default: handouts/)")
    args = parser.parse_args()
    for path in build(args.out):
        print(path.relative_to(args.out.parent) if args.out.is_absolute() else path)


if __name__ == "__main__":
    main()
