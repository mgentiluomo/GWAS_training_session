# Guided browser tours of the annotation tools: report

Date: 10 December 2026; OpenCRAVAT, CADD, REVEL and the 3D genome tools added on 11 December 2026. Operating system for every check: Windows 11 Pro.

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
| `tours/<tool>.json` | 18 tools: 13 tours with a card and numbered parts, and 5 cards without screenshots (CADD, REVEL, ENCODE-rE2G, 3D Genome Browser, 4DN Data Portal). |
| `Figures/tours/<tool>/*.png` | 22 screenshots, 1280 x 800, lossless PNG. |
| `scripts/author/capture_tours.py` | Takes the screenshots and writes `capture`, `status`, `image` and `frame`. Since 11 December it also captures a local installation (`--local-url`, `--job-id`). |
| `scripts/tests/test_tours.py` | Schema, images, frames, capture record, text rules and marker resolution (9 tests). |
| `scripts/check_text.py` | Now also reads the text fields of the tours. |
| `scripts/course_exports.py` | New optional block `browser_tour`; resolves `<!-- tour: <tool> short -->` markers into `tours`; writes `site_content/tours/*.json`. |
| `scripts/student_notebooks.py` | Notebooks show a collapsed callout with links to the atlas, no images. |
| `lessons/module_P_post_gwas.Rmd` | The block in P.4 (VEP, gnomAD, ClinVar), P.5 (RegulomeDB, GTEx), P.6 (GWAS Catalog, Open Targets) and P.7 (SNPnexus, OpenCRAVAT, UCSC). |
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
| CADD | Scores free for all non-commercial applications; commercial use needs a licence from the University of Washington. The website states "All rights reserved" and no terms for reuse of its pages, so CADD has a card only, without screenshots. | https://cadd.gs.washington.edu/ |
| REVEL | Scores free for non-commercial use; other uses need the authors' consent. No page to query: card only. | https://sites.google.com/site/revelgenomics/downloads |
| ENCODE SCREEN | No terms for its pages; the footer reads "Copyright © Weng Lab, Moore Lab 2026". It shows ENCODE data, which "may be freely" downloaded, analysed and published "without restrictions" (ENCODE data use policy). Screenshots taken, like RegulomeDB; confirmed by the author on 11 December 2026. | https://www.encodeproject.org/help/citing-encode/ |
| ENCODE-rE2G | ENCODE data use policy, as above. Files only: card without screenshots. | https://www.encodeproject.org/help/citing-encode/ |
| 3D Genome Browser | The website states "All rights reserved" and no terms for reuse: card without screenshots. | https://3dgenome.fsm.northwestern.edu/ |
| 4DN Data Portal | Data "made freely available"; for a publication, contact the lab that produced the data and cite the 4DN papers. A data repository: card only. | https://data.4dnucleome.org/ |
| OpenCRAVAT | Software under the MIT licence. The website states "All rights reserved", so the screenshots come from a local installation, not from run.opencravat.org. Included since 11 December 2026. | https://github.com/KarchinLab/open-cravat/blob/master/LICENSE |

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
| OpenCRAVAT (local installation, 11 December 2026) | `opencravat_submit.png`, `opencravat_annotators.png`, `opencravat_summary.png`, `opencravat_variant.png`, `opencravat_detail.png` | ready |
| ClinVar | none | awaiting capture |
| dbSNP | none | awaiting capture |
| UCSC Genome Browser | none | awaiting capture |

The page URLs of each image are in the `capture` field of its tour.

## OpenCRAVAT from a local installation (11 December 2026)

On 10 December run.opencravat.org refused the connection and the website states "All rights reserved". On
11 December the web server answered again (guest access, a new backend in beta). The author decided to take the
screenshots from a local installation of the software, whose code is under the MIT licence.

- **Installation.** Python 3.12 virtual environment in `C:\WEB_site\tools\opencravat\`, outside both
  repositories. PyPI gave `open-cravat` **3.2.4** (the same as the latest GitHub release). Base modules from
  `oc module install-base`, with the mapper `hg38` 1.47.2. OpenCRAVAT keeps its configuration in
  `C:\open-cravat\conf\` (fixed on Windows); modules, jobs and logs were moved to the tools folder. Metrics
  were switched off.
- **Local fixes on Windows, inside the virtual environment only.** Version 3.2.4 builds POSIX paths for its
  job queue, and its worker pool cannot share semaphores on Windows. Two files of the installed package were
  patched (`cravat/gui/config.py`, `cravat/gui/workers.py`; the originals are kept as `.orig`), and `pywin32`
  was added. The interface ran with `oc gui --headless --http-only` on 127.0.0.1 only.
- **Job.** The two public variants rs429358 and rs7903146, as the GRCh38 VCF lines of the VEP tour, genome
  hg38, submitted from the interface. Status: finished, 2 variants, no errors.
- **Capture.** `python -I scripts/author/capture_tours.py opencravat --local-url http://127.0.0.1:8080 --job-id <id>`.
  Chromium, 1280 x 800, light theme, scale 1. The interface is drawn for wide screens, so each page is zoomed
  (CSS zoom 1.12 on the job page, 1.25 on the summary, 1.4 on the result table) to keep the text readable on
  the site. The summary tab folds "Analysis Information", which shows the folder of the job on the computer. Every
  image was checked: no user name, e-mail address or local folder is visible. The tour records only the page
  paths and the version reported by the local server.
- **Caption.** "Screenshot of the OpenCRAVAT graphical interface, version 3.2.4, local installation, MIT
  licence, 11 December 2026; Pagel et al. 2020." The schema has an optional `capture.source` for this case.
- **Citation.** Pagel et al. 2020, JCO Clinical Cancer Informatics 4:310-317, doi:10.1200/CCI.19.00132,
  PMID 32228266 (checked on PubMed).
- **Genome build.** GRCh38 (hg38). The interface also offers hg19/GRCh37 and hg18/GRCh36 input, lifted over to
  hg38 by the converter (`cravat_convert.py`, `--genome`). The documentation start page does not state it, and
  its Quickstart link returned 404 on 11 December.

Annotation modules. The module records of the OpenCRAVAT store have no licence field, so the terms below are
those of each data source. Sizes are the store sizes.

| Module | Version (data) | Size | Terms of the source |
| --- | --- | --- | --- |
| ClinVar | 2026.12.01 | 1.8 GB | NCBI: public domain, acknowledge NLM. |
| AlphaMissense | 1.1.1 | 4.0 GB | Google DeepMind predictions: CC BY-NC-SA 4.0, non-commercial use only. |
| dbSNP Common | 1.1.1 (v156) | 1.3 GB | NCBI: public domain. |
| GWAS Catalog | 2026.12.01 | 256 MB | EMBL-EBI terms of use. |
| GTEx eQTLs | 8.0.0 (v8) | 18 MB | GTEx Portal: use with acknowledgement. |
| RegulomeDB | 1.0.1 (v2.0) | 1.1 GB | No specific terms; cite the publication. |
| Gene Ontology (base module, not used in the job) | 2025.11.01 | 47 MB | CC BY 4.0. |

Disk used by all modules: 9.6 GB, within the 20 GB budget.

Modules not installed: gnomAD4 (v4.1, 23.3 GB), gnomAD (v2.1, 17.4 GB) and gnomAD3 (44.0 GB) are all above the
5 GB limit, so the OpenCRAVAT tour has no gnomAD frequency; the gnomAD tour covers it. dbSNP (52.8 GB, replaced by
dbSNP Common), REVEL (7.0 GB) and CADD (86.6 GB) are also above the limit.

Checks for this change (11 December 2026, Windows 11 Pro), each exit code read directly:
`build_tutorial.py --export-notebooks` and `--export-steps` (12 tours) passed; `--check-notebooks` passed
(11 files up to date); `test_tours.py` 9 tests OK; `test_course_exports.py` 22 OK; `test_student_notebooks.py`
37 OK; `test_project_package.py` 17 OK; `test_package_release.py` 12 OK, 1 skipped; `check_text.py` 0 errors,
0 warnings. Website: `npx tsc --noEmit` passed; eslint on the three changed files passed.

## Tools not installed in OpenCRAVAT (11 December 2026)

gnomAD, CADD and REVEL are OpenCRAVAT modules that were not installed because of their size. The course covers
them elsewhere:

- **gnomAD.** Its own tour in the atlas and step P.4, and the gnomAD frequencies in the VEP table of P.4.
- **CADD.** Explained in P.4 (column `cadd_phred`) and in the glossary. New atlas card, without screenshots:
  the website states "All rights reserved" and no terms for reuse of its pages, so the case is unclear and
  no screenshot was taken. The card explains the phred scale, the lookup of one variant and the terms.
- **REVEL.** New in P.4. The Ensembl VEP REST API offers `REVEL=1` (non-commercial use only), so the R helper
  now asks for it and the table has a column `revel`. rs429358 scores 0.229; rs7903146, an intron variant, has
  none. New glossary entry, new row in the resource table of P.7 and an atlas card without screenshots (REVEL
  is a score file, with no page to query). Citation checked on PubMed: Ioannidis et al. 2016, PMID 27666373.
- **OpenCRAVAT tour.** The part on annotators names the three modules, their sizes and where the course covers
  them.

Cards without screenshots have the status `card_only` (see `docs/site_content_schema.md`). The notebook callout
now says when screenshots come from a local installation (OpenCRAVAT), from `scripts/student_notebooks.py`.

## 3D contacts and enhancer-gene links in P.5 (11 December 2026)

Sources checked on 11 December 2026:

- **ENCODE-rE2G** (Gschwind et al. 2026, Nature, PMID 42457959; the 2023 preprint, PMID 38014075, is updated by it). The
  ENCODE portal lists 1,460 released annotations made with the ENCODE-rE2G software (1,458 biosamples plus 2 of the
  "extended" model), all GRCh38. Each has a "thresholded element gene links" BED file of 3 to 6 MB (gzip). The
  JSON API (`/annotations/<ENCSR>/?format=json`) gives the file, its size and its md5 checksum.
- **Access route chosen.** `annotate_encode_e2g()` in `R/postgwas.R` asks the API for five fixed annotations,
  downloads each thresholded file once (about 18 MB in all) into `sP-5_encode_e2g_files/` in the output folder,
  checks the md5 sum and keeps the links whose element contains a variant. Nothing is committed. Biosamples: right lobe
  of liver (ENCSR845CMR), hepatocyte (ENCSR540LPL), HepG2 (ENCSR932TWZ), type B pancreatic cell (ENCSR960KWV),
  adipocyte (ENCSR031GVW).
- **Results.** Public example: rs429358 is in an element linked to APOE (beta cell 0.84, liver 0.71) and APOC1 (liver
  0.75); rs7903146 has no link in these five biosamples. Course variants (the P.4 table of the staging run): one link,
  rs7953249 to HNF1A-AS1 in hepatocytes (0.64). The helper was run on these two P.4 tables; the whole lesson was not
  knitted again.
- **Open Targets.** ENCODE-rE2G enters the locus-to-gene model as the features `e2gMean` and `e2gMeanNeighbourhood`
  (https://platform-docs.opentargets.org/gentropy/locus-to-gene-l2g). It is not a separate evidence source. P.6 says so.
- **ENCODE SCREEN.** For the cCRE of rs7903146 (EH38E2925613, distal enhancer) the Genes tab lists Intact Hi-C loops
  to the TCF7L2 promoter in sigmoid colon and psoas muscle, ChIA-PET, CRISPRi-FlowFISH, eQTLs and rE2G (HABP2 in A549).
  So its gene links do include 3D data. Tour of 6 parts, 3 short, in P.5. Citation Moore et al. 2026, PMID 41501460.
- **3D Genome Browser 2.0** reachable, hg38 data sets listed, "All rights reserved": card only (Wang et al. 2018, PMID
  30286773).
- **4DN Data Portal** reachable, human data on GRCh38: card only (Reiff et al. 2022, PMID 35501320; Dekker et al. 2017,
  PMID 28905911).
- **3DIV** not reachable (certificate error on 3div.kr): no card, a row in P.7 that says so (Kim et al. 2021, PMID
  33245777).
- **FUMA** closed for maintenance on 11 December 2026: a row in P.7 only (Watanabe et al. 2017, PMID 29184056).
- **WashU Epigenome Browser**: website free; local installation free for non-commercial use. A row in P.7 (Li et al.
  2022, PMID 35412637).
- Glossary: enhancer, Hi-C, TAD, chromatin loop, enhancer-gene link (Lieberman-Aiden et al. 2009, PMID 19815776;
  Dixon et al. 2012, PMID 22495300; Rao et al. 2014, PMID 25497547 in the lesson).
- The UCSC tour mentions its Hi-C and interaction tracks.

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
