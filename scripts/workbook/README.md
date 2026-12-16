# Lab workbooks (PDF)

A lab workbook is the hands-on companion of a module's study guide. The study guide explains the theory. The workbook is what the student keeps open next to RStudio in the computer lab. The workbooks are generated from `site_content/`, the same tested export that the website and the handouts use, and from optional workbook extras in `docs/workbook/`. Never edit a workbook by hand: change the lesson or the extras, export the content again and rebuild the workbooks.

## What is built

One PDF for each module: 0 to 7, A and P. Each workbook has:

- A cover with the module overview, a session plan (time, what you produce, a checklist with tick boxes), the list of steps, a QR code to the module page and a pointer to the study guide.
- One lab card for each step: goal, what you need, the R commands to paste in the RStudio Console, the same command in a terminal with a table of its options, what to look at, the expected output, a table for your results, exercises, troubleshooting and the files created. A card starts on a new page only when less than about a third of the page is left.
- A compact card for each reading-only step, with its summary and a pointer to the study guide.
- A results sheet with every value to record, and the instructions for a short lab report.
- An answer key with the expected values and the answers to the exercises.

The "why" block, the quick check and "what this check can reveal" are left out: they belong to the study guide and the website. File names in backticks that exist in the repository become links to GitHub.

A module without extras still gets a workbook. Its cards have no results table and no exercises, and it has no results sheet or answer key. The session plan then takes the time from the module overview and the checklist from the module prerequisites. The extras are described in `docs/workbook/README.md`.

## How to build

Requirements: Python 3 with the package `qrcode`, `pandoc` on the PATH, and Node.js with Playwright and Chromium.

```sh
python -B scripts/workbook/build_workbook.py --out workbooks
node scripts/handout/render_handout.mjs workbooks
```

The first command writes one HTML file for each workbook, for example `workbooks/gwas_workbook_module_03_sample_quality_control.html`. Add `--modules 3 5 A` to build some modules only. The second command prints every HTML file of the folder to an A4 PDF file in the same folder. It is the handout printer, used unchanged. Set `PLAYWRIGHT_MODULE` to the `index.mjs` of Playwright if a bare import fails.

The ownership marks of `scripts/handout/stamp_handout.py` can be added in the same way as for the handouts.

The `workbooks/` folder is not tracked in Git. Before publishing, check the spelling in UK English and review a sample of pages by eye.

## Fonts

The workbooks embed DM Sans and DM Serif Display from `scripts/handout/fonts/`, released under the SIL Open Font License 1.1. The palette and spacing follow the study guides, so that a study guide and a workbook look like two parts of one book.
