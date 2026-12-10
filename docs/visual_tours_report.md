# Guided browser tours of the annotation tools: report

Date: 10 December 2026. Operating system for every check: Windows 11 Pro.

## What was built

Guided tours over real screenshots of the official pages of the tools used in module P.
Each tour has numbered parts. The current part is outlined and the rest of the page is dimmed.
Each part has a short text and a box that names the column of the R table with the same value,
or says "Not in the R table: look here". The tours appear in two places:

1. A collapsed block "See it in the browser (optional)" in steps P.4 to P.7, with the short parts.
2. A new page, "Atlas of annotation tools", with a card and the full tour of each tool.

## Course repository

Branch `module-p/visual-tours`, from `course/2026-guided-training` at `b353450`.
Pull request: https://github.com/mgentiluomo/GWAS_training_session/pull/5 (not merged).

| File | Change |
| --- | --- |
| `tours/<tool>.json` | 11 tours: tool card and numbered parts. |
| `Figures/tours/<tool>/*.png` | 13 screenshots, 1280 x 800, lossless PNG, 1.1 MB in total. |
| `scripts/author/capture_tours.py` | Takes the screenshots and writes `capture`, `status`, `image` and `frame`. |
| `scripts/tests/test_tours.py` | Schema, images, frames, capture record, text rules and marker resolution (9 tests). |
| `scripts/check_text.py` | Now also reads the text fields of the tours. |
| `scripts/course_exports.py` | New optional block `browser_tour`; resolves `<!-- tour: <tool> short -->` markers into `tours`; writes `site_content/tours/*.json`. |
| `scripts/student_notebooks.py` | Notebooks show a collapsed callout with links to the atlas, no images. |
| `lessons/module_P_post_gwas.Rmd` | The block in P.4 (VEP, gnomAD, ClinVar), P.5 (RegulomeDB, GTEx), P.6 (GWAS Catalog, Open Targets) and P.7 (SNPnexus, UCSC). |
| `docs/site_content_schema.md` | Sections "Optional block: See it in the browser" and "Guided browser tours". |
| `notebooks/`, `site_content/` | Regenerated. |

No data release changed. The student package does not include `tours/` or `Figures/`.

## Website repository

Branch `gwas/module-p` (pull request #47, preview only), commit `cb1830e`. Module P is still
absent from `PUBLISHED_ADDITIONAL_MODULES`.

| File | Change |
| --- | --- |
| `scripts/sync-gwas-content.mjs` | Copies the tours and their screenshots as files of module P. |
| `scripts/stage-gwas-modules.mjs` | Imports the tours of visible modules only (`ADDITIONAL_TOURS`). |
| `scripts/check-gwas-production.mjs` | Treats `src/content/gwas/tours/` as module files. |
| `src/components/gwas/BrowserTour.tsx` | Client component: frame, outline and dimming, pins, Previous and Next, arrow keys, dots, tabs. |
| `src/components/gwas/TourBlock.tsx` | Server side: renders the part text with `CourseMarkdown`. |
| `src/lib/gwas/tours.ts` | Types, order of the atlas, caption helpers. |
| `src/app/teaching/gwas/[module]/[step]/page.tsx` | The collapsed block and its entry in "On this page". |
| `src/app/teaching/gwas/[module]/annotation-tools/page.tsx` | The atlas page. |
| `src/app/teaching/gwas/[module]/page.tsx` | A card that links to the atlas. |
| `.gitignore` | `/public/gwas/tours/` (staged before each build). |

The sitemap lists only indexable pages, and every GWAS page is `noindex`. The atlas was
therefore not added to the sitemap.

## Checks that ran

Course repository, one at a time:

| Command | Result |
| --- | --- |
| `python -B scripts/build_tutorial.py --export-notebooks notebooks` | passed |
| `... --export-notebooks notebooks --check-notebooks` | passed, 11 files up to date |
| `python -B scripts/build_tutorial.py --export-steps site_content/steps` | passed: 64 + 19 steps, 11 tours |
| `python -B scripts/tests/test_course_exports.py` | 22 tests OK |
| `python -B scripts/tests/test_student_notebooks.py` | 37 tests OK |
| `python -B scripts/tests/test_project_package.py` | 17 tests OK |
| `python -B scripts/tests/test_package_release.py` | 12 tests OK, 1 skipped |
| `python -B scripts/tests/test_tours.py` | 9 tests OK |
| `python -B scripts/check_text.py` | 0 errors, 0 warnings |
| `Rscript scripts/check_course.R` | passed |

Website repository:

| Command | Result |
| --- | --- |
| `npx tsc --noEmit` | passed |
| `npm run lint` | 0 errors; 7 warnings in three files not touched here |
| `GWAS_REVIEW_BUILD=1 npm run build` | passed; `/teaching/gwas/module-p/annotation-tools` generated |
| `npm run build` (production) | passed; P hidden; the production check found no file or text of module P |

Screenshots of the atlas and of step P.4 at 390 and 1280 pixels, in light and dark themes,
were taken from the review build. They show the frame, the pins, the R-table box, the tabs and
the arrow keys working (part 3 reached from the keyboard). They are kept outside the
repositories in `C:\WEB_site\data_sources\visual_tours_review_20261210\` (16 PNG files).

## Terms of use checked

No site forbids screenshots. The caption of every screenshot reads "Screenshot from [tool],
[page], accessed [date]; [citation]". No logo is shown on its own. The highlight is drawn by the
website over the unchanged image.

| Site | Terms | Page |
| --- | --- | --- |
| Ensembl (VEP) | Images may be reused with a citation; modified images must be labelled. | https://www.ensembl.org/info/about/legal/image_reuse.html |
| gnomAD | Screenshots may be used without restriction; attribution and a link requested. | https://gnomad.broadinstitute.org/policies |
| NCBI (ClinVar, dbSNP) | Public domain; acknowledge NLM. | https://www.ncbi.nlm.nih.gov/home/about/policies/ |
| RegulomeDB | No specific terms; cite the publication. | https://regulomedb.org/help |
| GTEx Portal | Data, visualisations and tools may be used with acknowledgement. | https://gtexportal.org/home/license |
| GWAS Catalog | EMBL-EBI terms; visualisations under CC BY 4.0. | https://www.ebi.ac.uk/gwas/docs/about |
| Open Targets Platform | CC0; attribution expected. | https://platform-docs.opentargets.org/licence |
| UCSC Genome Browser | Reuse of all graphics permitted; cite a publication. | https://genome.ucsc.edu/license/ |
| LDlink | NCI material, free of copyright; cite LDlink. | https://ldlink.nih.gov/citations |
| SNPnexus | Free for academic use; some datasets need a commercial licence. | https://www.snpnexus.org/ |
| OpenCRAVAT | "All rights reserved"; run.opencravat.org refused the connection. Excluded. | |

## Screenshots and dates

All automatic captures: 10 December 2026, Playwright Chromium, 1280 x 800, light theme,
English, scale 1, no login, cookie banners dismissed.

| Tool | Images | Status |
| --- | --- | --- |
| Ensembl VEP | `vep_form.png`, `vep_variant.png` | ready |
| gnomAD browser | `gnomad_variant.png` | ready |
| RegulomeDB | `regulomedb_query.png`, `regulomedb_result.png` | ready |
| GTEx Portal | `gtex_variant.png` | ready |
| GWAS Catalog | `gwas_catalog_variant.png`, `gwas_catalog_associations.png` | ready |
| Open Targets Platform | `open_targets_variant.png`, `open_targets_credible_sets.png` | ready |
| LDlink | `ldlink_ldproxy.png` | ready |
| SNPnexus | `snpnexus_query.png`, `snpnexus_annotations.png` | ready |
| ClinVar | none | awaiting capture |
| dbSNP | none | awaiting capture |
| UCSC Genome Browser | none | awaiting capture |

The page URLs of each image are in the `capture` field of its tour.

## Open questions for the author

1. **ClinVar, dbSNP and UCSC.** NCBI shows reCAPTCHA and UCSC a Cloudflare check. They were not
   bypassed. To capture them, run
   `python -I scripts/author/capture_tours.py clinvar dbsnp ucsc --headed`, pass the check in the
   visible browser and press Enter. Until then the step blocks skip these tools, and the atlas
   shows their card, their parts as text and a link to the official page.
2. **Ensembl VEP job.** The new VEP web tool accepts VCF only, and two test jobs failed on
   10 December. The tour shows the filled form and the variant page, not a results table.
   A results screenshot can be added when the service runs jobs again.
3. **LDlink opens on GRCh37.** The tour says to switch to GRCh38. Keep LDlink in the atlas only,
   or add it to a step?
4. **Screenshot size.** At 390 pixels the text inside a screenshot is small. Each caption links
   to the full-size image. Is that enough, or should the site add a zoom?
5. **Preview source.** The website preview was synced from the course branch
   `module-p/visual-tours`, so its glossary links point to that branch on GitHub. After PR #5 is
   merged, sync again from `course/2026-guided-training`.
6. **Refresh.** Web pages change. Re-run the capture once a year, with the data release.
