# Student handouts (PDF)

The handouts are printable versions of the course for students. They are generated from `site_content/`, the same tested export that the website renders. Never edit a handout by hand: change the lesson, export the content again and rebuild the handouts.

## What is built

- One PDF for each module: 0 to 7, A and P.
- One complete volume of the main path, modules 0 to 7, with a course map and one glossary at the end.

Each step starts on a new page and keeps the order of the website blocks. Expected results and the boxes that are collapsed on the website are open on paper. The quick check answers are at the end of each module. Every step has a QR code that opens its interactive page. Figure placeholders stay visible until the author adds the images.

A module can also have reading notes in `docs/readings/module_<key>_<name>.md`, for example the lecture notes on principal component analysis of module 5. They are printed after the steps of the module and listed in its table of contents. The first line of the file is a header comment, `<!-- reading: {"module": ..., "title": ..., "credit": ...} -->`. A figure is a comment `<!-- reading_figure: {"asset": ..., "alt_text": ..., "caption": ...} -->` that names a course PNG file.

## How to build

Requirements: Python 3 with the packages `qrcode` and `pikepdf`, `pandoc` on the PATH, and Node.js with Playwright and Chromium.

```sh
python -B scripts/handout/build_handout.py --out handouts
node scripts/handout/render_handout.mjs handouts
```

The first command writes one HTML file for each handout. The second prints them to A4 PDF files in the same folder.

Then add the ownership marks:

```sh
python -B scripts/handout/stamp_handout.py handouts --label <distribution-label> --register <path-outside-the-repository>.json
```

This writes the author, the copyright notice, the licence and a handout identifier into the document information and the XMP metadata. It also adds one line of invisible text to every page. The line is never printed or shown, but a text search finds it. The identifier joins the data release, the distribution label and a short hash of the file, so each distributed set can be traced. The register records the identifier and the SHA-256 of every file. Keep the register outside the repository. These marks show ownership and origin, but a determined person can remove them. The `handouts/` folder is not tracked in Git. The PDF files are published on the course website.

Before publishing, check the spelling in UK English and review a sample of pages by eye.

## Fonts

The handouts embed DM Sans and DM Serif Display, released under the SIL Open Font License 1.1. The licence texts are in `fonts/`.
