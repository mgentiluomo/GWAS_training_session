# Website step content schema, version 1.1

The canonical sources are `lessons/module_00_*.Rmd` through
`lessons/module_07_*.Rmd`. Do not edit generated JSON or the combined R script.
Regenerate both without reading genotype data or building the older demo site:

```sh
python -B scripts/build_tutorial.py --export-steps site_content/steps --export-main-script scripts/run_main_path.R
```

The command creates 64 JSON files, one per main-path step. It does not generate
images, download data, publish a website or create an encrypted release.

| Field | Type | Meaning |
| --- | --- | --- |
| `schema_version` | string | Currently `1.1`. |
| `id`, `module`, `step` | string, integer, integer | Stable identifier such as `3.2` and its components. |
| `anchor` | string | Stable page anchor, such as `step-3-2`. |
| `title` | string | Step title from the notebook. |
| `source` | string | Repository-relative canonical notebook path. |
| `source_sha256` | string | SHA-256 of UTF-8 notebook text with normalised line endings. |
| `verification` | string | `windows_executed`, `manual_required` or `unverified`; read alongside the session report's limits. |
| `blocks` | object | The fixed teaching blocks, in their source order, as Markdown/HTML. |
| `setup_code` | string | Student setup required before the step. Excludes the `knit_setup` chunk. Empty when no setup is needed. |
| `r_commands` | array | Source chunk `label`, literal R `code`, boolean `run_by_default`, and optional `where` (default `console`). |
| `actions` | optional array | Button records `{label, url, kind, os?}`. `kind` is `download` or `page`; optional `os` is `windows`, `macos` or `linux`. An empty array means no button is needed. |
| `success_line` | optional string | At most 180 characters, one exact excerpt of the step's expected result as the reader sees it (a link counts as its label). Plain words only: no Markdown link, because students compare the line with their screen. Omit when no single visible result is suitable. |
| `notebook_only_expected_code` | array | Render-only R helpers extracted from expected-result blocks; never display these as student instructions on the website. |
| `plink` | object | Boolean `applicable`, literal `commands`, and one explanation per unique option name. |
| `interactive_data` | optional object | Count-only threshold table at step 3.2; see below. |
| `figures` | array | Schematic placeholders, finished schematics (`kind: schematic`, declared with `<!-- schematic_figure: {...} -->` and a PNG under `Figures/schematics/`), result figures or screenshot records. All have `kind`, nullable `asset`, `alt_text` and `reviewed`. Screenshot fields are described below. |

The block keys are `what_we_do`, `why`, `you_need`, `command`,
`expected_result`, `troubleshooting`, optional `what_this_check_can_reveal`,
`quick_check`, `files_created`, optional `try_other_thresholds` and optional `under_the_hood`. Preserve this order. Expected results and
troubleshooting are collapsed by default; quick-check answers retain their
native `<details>` markup. Keep step numbers visible and provide previous/next
navigation when the approved website design is implemented.

Chunks labelled `knit_setup` contain only notebook rendering configuration.
They run when knitting a notebook. The website setup and combined R script omit
them. Keep student setup, such as loading `R/guided.R` and initialising `cfg`,
in a separate chunk. Do not mix it into `knit_setup`.

Steps 0.1, 0.2, 0.3 and 0.6 use browser, installer and file-manager
instructions. Their `r_commands` arrays and `setup_code` are empty. Step 0.4
checks the project, operating system, R version and calculation. Step 0.5
installs packages and loads the data helper with `eval=FALSE`. Step 0.7 runs
the interactive data download with `eval=FALSE`. Step 0.8 runs preflight.
The whole-path script omits installation and download chunks.

`windows_executed` concerns executable R chunks. It does not verify installer
clicks, Gatekeeper, SmartScreen or masked GUI prompts. Manual-only steps use
`manual_required`. Old Windows verification statements describe the checks
before the preparation reordering; the current validation report records reruns.

Optional UI metadata is authored in a single notebook comment per step:

```html
<!-- step_meta: {"actions":[],"where":{"s0-4_project":"console"},"success_line":"[1] 5"} -->
```

The exporter removes this comment from visible blocks. It exports `actions`
and `success_line` at step level. The comment's `where` map uses source R chunk
labels and exports each value on the corresponding `r_commands` entry. Allowed
values are `console`, `terminal`, `editor` and `browser`. An omitted value means
`console`; an unknown label or location fails export. Steps without an R command
have no command location. Buttons require non-empty labels and HTTPS URLs.
`kind: download` denotes a file action; `kind: page` opens a page. An OS filter
only controls which button is displayed, not software compatibility.

All eight module 0 steps explicitly supply `actions` and `success_line`, and all
their R commands specify `where`. Console-only steps have `actions: []`.
Success excerpts for other executable steps remain in their canonical notebook
comments. Reading-only steps 1.8 to 1.11 omit `success_line`: their expected
results describe understanding, not one visible output. Never manufacture an
output or infer an unprinted PASS message. Source changes invalidate the old
excerpt and fail export until the author updates it.

PLINK option explanations come from the step's prose. Each `plink.options` entry has `name` and `explanation_markdown`, containing
only the sentence or clause explaining that option. Shared options may reuse
an explanation from an earlier step of the same module. These entries also
have `explained_at`, the originating step ID (for example `3.1`). Locally
explained options omit this field. Forward references and cross-module
fallbacks are forbidden; the exporter rejects an option with no explanation. Laboratory and R-only steps explicitly
have `plink.applicable = false`; do not invent a PLINK command for a laboratory
measurement. Terminal commands use the standard project paths; the R helper
prints exact safe paths at runtime. Rendering a command must preserve quotes,
dollar signs and template strings such as `@:#:$r:$a`.

Screenshot declarations are stored in notebook HTML comments beside the
relevant teaching block. They are removed from exported text blocks. For example:

```html
<!-- screenshot: {"kind":"screenshot","asset_path":"Figures/screenshots/s0-2_rstudio_console_windows.png","platform":"windows","placement":"expected_result","alt_text":"RStudio on Windows with the Console tab selected and an empty R prompt."} -->
```

The exporter adds a `figures` record with these fields:

| Field | Meaning |
| --- | --- |
| `kind` | `screenshot`. A real software capture, not an illustration prompt. |
| `asset_path` | Planned PNG path relative to the repository, under `Figures/screenshots/`. |
| `asset` | `null` until that file exists. Then the same repository-relative path as `asset_path`. |
| `platform` | `windows` or `macos`. |
| `placement` | A teaching block key, such as `what_we_do`, `command`, `expected_result` or `troubleshooting`. |
| `alt_text` | Draft accessible description from the notebook. |
| `reviewed` | `false`. File existence alone does not establish privacy or teaching review. |

Screenshot records have no `gemini_prompt`. The exporter never creates images.
It rejects paths outside the repository and duplicate screenshot paths within
a step. Rendering should show the matching platform capture beside its named
block. A `null` asset must not create a broken image. Keep expected results and
troubleshooting collapsed. The [capture list](screenshot_list.md) records what
to show, what to hide and the draft alt text for each planned file.

Figure placeholders are not generated images or verified result figures.
Gemini prompts request a schematic to complement the actual analytical plot,
without invented results or individual identities. A future author must review
the image, add a suitable asset, and replace the provisional alt text before
publication. Tested data plots remain external generated outputs. Meaning must
not rely on colour alone; the renderer must preserve text summaries and labels.

Gemini production prompts are stored in notebook HTML comments and exported
only as figure metadata. They are not displayed in student-facing text blocks.

JSON contains code, teaching text and the explicitly allowed aggregate table
below, never the instructor key, phenotype records, sample identifiers,
passwords, archive bytes or individual analytical records. The R script
omits `eval=FALSE` chunks for interactive installation and data retrieval. It
starts from already installed tools and verified data, and executes modules
0â€“7 in order. Set `COURSE_DATA_DIR`, `COURSE_OUTPUT_DIR` and, if needed,
`COURSE_CHAIN_FILE` before running it from the project root.

This export prepares source content only. It is not a website implementation;
the visual mockup still requires approval before site work.

Step 3.2 has an `interactive_data` object with these fields:

| Field | Meaning |
| --- | --- |
| `kind` | `sample_call_rate_threshold_counts`. |
| `source_state` | `3.1`, after both rough sample and variant filters, before step 3.2. |
| `sample_count` | 2,013 measured wells in that fixed input state. |
| `comparison` | `strictly_below`: equality passes. Counts are cumulative, not histogram bins. |
| `call_rate_definition` | `100 * (OBS_CT - MISSING_CT) / OBS_CT`, using the PLINK sample report's integer counts and default hardcall missingness. |
| `source_report_sha256` | SHA-256 of the external `.smiss` report used for authoring. The report itself is never committed. |
| `rows` | 20 records with `threshold_percent` (90 to 99.5 inclusive, increment 0.5) and integer `samples_below`. No sample IDs or per-sample rates. |

All thresholds use the same state-3.1 denominator and variant set. They do not
rerun preceding QC filters. At 98%, the count is 42, matching the exclusions at
step 3.2. Other steps omit `interactive_data` when no aggregate is supplied.

The canonical aggregate is stored in a notebook HTML comment, removed from
student-facing blocks and exported as metadata. Ordinary JSON regeneration
still needs no data access. To refresh the aggregate after a validated data
change, generate a report outside the repository and update the notebook:

```sh
bin/plink2 --pfile <external-state-3.1-prefix> --missing sample-only --out <external-report-prefix> --threads 2 --memory 2048
python -B scripts/author/export_call_rate_counts.py --smiss <external-report-prefix>.smiss
python -B scripts/build_tutorial.py --export-steps site_content/steps --export-main-script scripts/run_main_path.R
```

The author tool checks the 2,013 input wells and the 42 exclusions at 98%.
It compares integer cross-products to avoid rounding `F_MISS` at boundaries.
The source report uses PLINK 2.0 b.1.4 (7 November 2026), on the verified Windows
main-path state. It stays external alongside its PLINK command and log.

## Optional block: Try other thresholds

`blocks.try_other_thresholds` is present only for the quality-control steps that carry an optional box with other thresholds
(3.1, 3.2, 3.5, 3.6, 4.1, 4.3 and 4.4). It comes after `files_created` and before `under_the_hood`. Its text holds an R chunk that is not run by default, a
PLINK 2 terminal example and a table of expected results. The numbers come from `site_content/threshold_sweeps.json`, which `scripts/author/threshold_sweeps.R`
writes from a main-path run. The course value of every trial must equal the count in `step_counts.tsv`; `scripts/tests/test_threshold_sweeps.py` checks this.
The key is absent for other steps. The notebooks show the box as a collapsed callout. The schema version stays `1.1` because the key is optional.

## Optional ninth block: Under the hood and literature

`blocks.under_the_hood` is present only for steps whose notebook carries the block.
Steps without it export exactly as before: the key is absent, not empty. Schema `1.1` documents this block together with the three optional UI fields.
The block was already present on the published guided branch at commit
`4c99e7c`; this revision does not remove it or alter its content. A site that ignores unknown block keys keeps working
unchanged; to show the block it must render the key.

In the notebook the block is a collapsed section placed after `### Files created`, so the
beginner path ends where it always did:

```html
<details><summary>Under the hood & literature</summary>

**What the tool computes.** ...

**Why these values.** ...

**Pitfalls.** ...

**References**

1. Author A et al. (year) Title. Journal volume:pages. PMID 12345678.

</details>
```

The exporter strips the closing `</details>`, as for the other collapsed blocks, and
rejects a step where the block is not last. The block has four to six paragraphs for a PhD
student: what the tool computes, why the course uses its values, edge cases and pitfalls, and
two to four primary references, each with a PMID or DOI checked against PubMed or the DOI
resolver. It stays between 150 and 350 words and adds no command. It is currently written for
steps 3.4, 3.5, 3.6, 5.4 and 6.6 only.

## Optional block: See it in the browser

`blocks.browser_tour` is present only for steps P.4 to P.7. It comes after `files_created`
(and after `try_other_thresholds` or `another_approach` when present) and before
`under_the_hood`. In the lesson it is a collapsed `<details>` block with the summary
`See it in the browser (optional)`. It holds a short text, a link to the atlas page and one
marker per tool:

```html
<!-- tour: vep short -->
```

The exporter resolves every marker and adds `tours` to the step record, in marker order:

```json
"tours": [{"tool": "vep", "mode": "short"}, {"tool": "gnomad", "mode": "short"}]
```

The export stops when a marker sits outside the block, when the block has no marker, when
`tours/<tool>.json` does not exist, when the tour does not list the step in `steps`, or when it
has no short part. The markers are removed from `blocks.browser_tour`, like every comment. The
website shows the short parts of each tour in the block. Notebooks show a collapsed callout with
one link per tool to the atlas page (`.../module-p/annotation-tools#<tool>`, with `_` written
as `-`), never the images. The schema version stays `1.1` because the key is optional.

## Guided browser tours

`tours/<tool>.json` describes real screenshots of the official web page of one tool, for the
two public example variants rs429358 and rs7903146 only. `scripts/author/capture_tours.py`
takes the screenshots and writes `capture`, `status` and each part's `image` and `frame`.
The other fields are written by the author. The exporter copies every tour to
`site_content/tours/<tool>.json`, adds `"module": "P"` and rewrites relative links as
repository paths (`../docs/glossary.md#eqtl` becomes `docs/glossary.md#eqtl`). Images stay
under `Figures/tours/<tool>/`. The website copies them as it copies result figures.
`scripts/tests/test_tours.py` checks every rule below.

| Field | Meaning |
| --- | --- |
| `schema_version` | `1.0`. |
| `tool` | Lower-case identifier, equal to the file name (`vep`, `gwas_catalog`). |
| `name` | Name shown on the tab and the card. |
| `url` | Official start page (https). |
| `steps` | Steps that show the short tour, a subset of P.4 to P.7. Empty for atlas-only tools. For a card (`card_only`), the steps that explain the tool, with no tour marker. |
| `question` | The question the tool answers, one sentence. |
| `genome_build` | Build or builds the tool uses. |
| `access` | Web, API, download, and whether it is free. |
| `licence` | Terms for data and screenshots, as stated on `terms_url`. |
| `terms_url` | Official page with the terms of use (https). |
| `citation` | `{"text", "url"}`: the publication to cite, with its PubMed or DOI link. |
| `example` | The example variant or variants on the screenshots. |
| `r_table` | The course table that holds the same values (`sP-4_vep.tsv`), or `null`. |
| `status` | `ready` (every part has an image), `awaiting_capture` (no images yet) or `card_only` (a card without screenshots, see below). |
| `capture` | `null` while awaiting capture; otherwise `date` (YYYY-MM-DD), `browser` and `pages`, one `{image, url}` per screenshot. Optional `source` for screenshots of a local installation (see below). |
| `parts` | The numbered parts, in order. |

Each part:

| Field | Meaning |
| --- | --- |
| `id` | Lower-case identifier, unique in the tour. |
| `title` | Short title. |
| `text` | Two or three short sentences. Markdown links only to the glossary or to https pages. |
| `r_columns` | Columns of `r_table` that hold the same value. Empty means "Not in the R table: look here". Always empty when `r_table` is `null`. |
| `image` | `Figures/tours/<tool>/<name>.png`, 1280 x 800 pixels, or `null` while awaiting capture. Several parts may share one image. |
| `alt_text` | Description of the screenshot and of the highlighted area. |
| `frame` | The highlighted area as percentages of the image: `{x, y, w, h}`, inside 0 to 100. `null` when `image` is `null`. |
| `short` | `true` when the part belongs to the short tour of a step. A tour used in a step has one to four short parts. |

Captions are built by the website from these fields: "Screenshot from [name], [capture page
url], accessed [capture date]; [citation text]." Screenshots are never edited except for the
highlight drawn by the website, so no image is labelled as modified.

**Screenshots of a local installation.** When a tool's public website does not allow reuse of
its pages, the screenshots may come from a local installation of free software, run on the
author's computer at a local address only. `capture.source` is then
`{"kind": "local_installation", "software_version", "software_licence"}`, and each page `url`
is the path of the local page only, starting with `/`: never a host, a query string, a user
name or a folder of the computer. The caption reads "Screenshot of the [name] graphical
interface, version [software_version], local installation, [software_licence] licence,
[capture date]; [citation text]." OpenCRAVAT uses this form.

**Cards without screenshots.** A tool whose pages may not be reused, or that has no page to show,
has a card only: `status` is `card_only`, `capture` is `null`, and every part has `image` and
`frame` `null` and `short` `false`. The parts are text that the website shows under the card. No
step has a tour marker for it. CADD and REVEL use this form.

## Links in exported text

Notebooks sit in `lessons/` and write relative links from that folder, for example
`../docs/glossary.md#r` or `module_02_files_and_formats.Rmd#step-2-5`. The exporter rewrites every
relative Markdown or HTML link in the blocks and in the module overview and recap as a path from
the repository root: `docs/glossary.md#r`, `lessons/module_02_files_and_formats.Rmd#step-2-5`,
`examples/formats/`. Absolute URLs, same-page anchors and fenced code are left alone, and a link
that would leave the repository stops the export. Never fix links by editing the exported JSON.

## Module pages

`site_content/modules/module-N.json` (N = 0 to 7) holds the text that sits around
the steps of one module. It is exported from the same notebook, so it is never
edited by hand.

| Field | Meaning |
| --- | --- |
| `schema_version` | `1.1`. |
| `module`, `title` | Module number and title from the notebook header. |
| `source`, `source_sha256` | Notebook path and the SHA-256 of its text. |
| `overview_markdown` | The "Module N at a glance" section: what the student will do, learn and how long it takes. |
| `recap_markdown` | The "Module N recap" section: a short list of what was done, and a **Next:** line. |

A step ends at the next level-2 heading, so the recap never becomes part of the
last step's "Files created" block.


## Invented format examples

The export also copies the authorised tiny files from `examples/formats/` to
`site_content/formats/examples/`. These are invented reading aids, not classroom
data. It generates one JSON description per example plus descriptions without
assets for IDAT, GTC, CEL, BAM, CRAM and POD5. The descriptions come from
`scripts/author/make_format_examples.py`. Exporting reads existing examples;
it does not run PLINK or generate new genotypes.

Each description has `file_name`, `format`, `encoding` (text or binary),
`producer`, `pipeline_position`, `columns_or_fields` (a name and one sentence per
field), `header_notes`, `magic_bytes` and `asset`. Concrete examples also record
`label`, `size_bytes` and `sha256`. `asset` is relative to the formats folder.
Description-only records have null `file_name`, `asset` and `magic_bytes`; they
link to official documentation. No vendor binary is supplied. Binary examples
have companion hex dumps. File names are descriptive and contain no spaces. Every JSON description retains
the literal label "invented example". Strict indexes and binaries use this JSON
label because arbitrary comments would corrupt them.
The copied bytes are identical, including newlines and FASTA index offsets.
When resolving notebook links under `../examples/formats/`, the website can use
this catalogue to select the matching asset under `formats/examples/`.

Steps 1.8 to 1.11 have no executable commands and no `setup_code`. Conversion
syntax appears in their reading text only. It never enters the main-path script.

The reading-only steps open with a reading-time note in the notebook. The exporter
preserves it at the start of `blocks.what_we_do` so the site can display it using
its existing first block. The stated minutes are the word count divided by 200,
rounded up. The count includes prose, tables, headings, answers and reference
labels. It excludes the reading-time note, URLs, fenced code and hidden figure
metadata. `reading_word_count()` in `scripts/course_exports.py` defines the rule.
Exporting fails if a stated time disagrees with this count.


## Student notebook fields

Modules can add `student_summary`, `student_expected_result`,
`verification_notes` and `student_plink_options` to their step records.
The summary is a short paragraph. The student expected result omits the author
verification note, which stays in `verification_notes` and in the site's expected
result block. Without a verification note, the student expected result is taken
from the expected-result block when a student summary is present.

Optional `student_kind` is `code`, `reading` or `outside_r`. It defaults to
`code` when R command chunks exist. A step with student metadata and no R
chunks must declare its kind. Code steps require R chunks; the other kinds
forbid them. Reading steps show the summary, the step link and an explicit
reading-only notice. Outside-R steps also require `student_action`, one or two
plain sentences describing what to do. Only outside-R steps accept that field.
Both new fields, like the summary, must be non-empty strings in one paragraph,
without an em dash. Non-code steps have no student option tables, expected-result
section or terminal-equivalent section. They must omit `student_plink_options`.

A module is enabled only when every step has a summary and all fields required
by its kind. Code steps need `student_plink_options` (possibly empty) and a
student expected result. Incomplete modules produce no notebook. The plain
models in `scripts/student_notebooks.py` preserve literal lesson chunk fences,
including options, separately from rendering. `RENDERERS["rmd"]` renders these
models. Another format can register its own renderer later.

`--export-notebooks DIR` writes one `.Rmd` per enabled module using its lesson
stem. Only when all eight modules are enabled does it also write
`gwas_course_complete.Rmd`, with one header and introduction, ordered module
headings and checks, and one shared setup at the first module that needs it.
`--check-notebooks` writes nothing and rejects missing, stale or unexpected
files matching `module_0[0-7]_*.Rmd` or `gwas_course_complete.Rmd`. CRLF checkout
line endings are accepted. Export retains unexpected files for author review;
checking continues to fail until they are resolved. Currently only module 3 is enabled.

`student_plink_options` is a list of command groups, in the same order as
`plink.commands`. Each group has a short `label` and an `options` list. Each
option has `name` and `explanation`, with an optional `modifiers` list containing
objects with their own `name` and `explanation`. For example:

```json
[
  {
    "label": "measure missing calls by sample",
    "options": [
      {"name": "--pfile", "explanation": "Reads the PGEN, PVAR and PSAM input files with the given prefix."},
      {"name": "--missing", "explanation": "Writes a report of missing genotype calls.",
       "modifiers": [{"name": "sample-only", "explanation": "Writes one row per sample and skips the variant report."}]},
      {"name": "--out", "explanation": "Sets the beginning of the output file names."}
    ]
  }
]
```

The exporter validates the authored option order against each terminal command:
input options, action options and output options. The per-command tables omit
`--threads` and `--memory`. Every real PLINK command must include exactly
`--threads 2` and `--memory 2048`, with performance options last. Missing,
duplicate or different resource values fail validation. After all tables in a
step, the notebook generates this line from the validated command values:
"Every command also uses --threads 2 (PLINK runs at most two tasks at the same time) and --memory 2048 (PLINK uses at most about 2 GB of memory)."
Steps without PLINK commands have no resource line.
It rejects missing, duplicate, extra or reordered options and modifiers within a
command. An option used by several commands must be explained in each group.
Named modifiers such as `max-female-xf`, `bed1` and `sample-only` must appear under
the option that uses them, in their command order. Explanations stand alone and
must not refer readers to earlier steps. Coverage also includes flags in the R
command chunks. The notebook shows a labelled table for each command when a
step has several commands. It omits the group label for a single command and
indents modifier rows beneath their parent. An R-only step uses an empty list.

Each enabled module's `module_meta` lesson comment supplies the module record's
`prerequisites`: `checkpoint`, `restart_step` and relative `files`, each with
`base` (`data` or `output`) and `path`. Notebook export generates the small input
table in `R/guided.R` from this comment. Notebook checking and a Python test fail
if the table disagrees with the lessons. `guided_check_module(N)` uses that table
and honours `COURSE_DATA_DIR` and `COURSE_OUTPUT_DIR`. The generated region uses
`BEGIN GENERATED MODULE INPUTS` and `END GENERATED MODULE INPUTS` markers and LF
line endings. Data-only prerequisites set both `checkpoint` and `restart_step`
to null and list only `data` files. They check the course data without checking
a checkpoint and direct missing-data errors to step 0.7.

Module 0 has empty prerequisites and needs only the project root. It may omit
`module_meta`. Its inline base R check shares its generated source with the
root-check helper in `R/guided.R`, but does not source course helpers or need
installed packages. All notebook checks retain the `setwd("..")` root fallback.
If knitr is available, the root check also sets its working directory for later
chunks. Absence of knitr does not block the check.

Authors can run `python -B scripts/author/prove_comment_only.py --base REV` to
compare all lesson R chunks, the main-path script and exported `r_commands`
against a Git revision. It permits added comment-only lines and changed source
hash comments, rejects executable changes and removed or changed existing
comments, and reports the first differences without writing files.
