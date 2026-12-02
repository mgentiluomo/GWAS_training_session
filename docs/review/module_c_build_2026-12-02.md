# Module C build, 2 December 2026

Goal: module C (post-GWAS analysis) written and tested, in preview only. **Module C ships with release 2026.5.**
It needs `download_course_data()` with the new `encrypted` field, which is in the 2026.5 project only. No merge,
no data release and no production change were made.

The research and the data proposal are outside the repository, in
`C:\WEB_site\data_sources\codex_work\postgwas-data-20261202\` (`proposta.md`, `struttura.md`, the build script
`pack/scripts/build_module_c.py` and its logs).

## Design (agreed with the author)

- Hybrid module. Fine-mapping with susieR on the course's own simulated data: L1 (step C.3) is the worked
  success, L4 (step C.4, optional, needs the module A data) is the lesson on limits. The simulated risk
  variants stay in the instructor key.
- Real public data, only analyses that need no redistributed LD matrix: colocalisation (C.6: L3MBTL3 with
  BMI, TCF7L2 and CASP7 with type 2 diabetes),
  Mendelian randomisation BMI to type 2 diabetes (C.7), SNP heritability and genetic correlation (C.8), and
  MAGMA gene results (C.9, a local run is optional).
- The module C data are public summary statistics (CC0 and CC BY 4.0). The archive is not encrypted.

## Course code

- `R/course.R`, `download_course_data()`: new optional field `encrypted` in `release`. Missing or `TRUE`:
  the release is encrypted and nothing changes. `FALSE`: no password prompt and no password argument (a
  supplied password stops with "This release is not encrypted"); `archive` reads and extracts without a
  password. Any other value stops with "encrypted must be TRUE or FALSE". SHA-256 and manifest checks are
  unchanged.
- Encrypted path compared with the 2026.4 function (`project-2026.4`, whose `R/course.R` is byte-identical to
  the base of this branch, line ends aside) on an AES-256 ZIP made with 7-Zip and a throwaway password: right
  password, wrong password, no password and empty password give the same result and the same message in both.
- `R/postgwas.R`: the module C helpers. It ships in the module C data (`R/postgwas.R`), as `R/imputation.R`
  does for module A. `postgwas_check_module()` checks the module C data, the files of step 6.3 and the four
  analysis packages, with the messages of `guided_check_module()`.
- `scripts/student_notebooks.py`: module C in `ADDITIONAL_HELPERS`. The first line of the module C notebook
  says that steps C.5 to C.9 use real data (every other notebook keeps "All data are simulated").
  Bug fix: previous, next and end checkpoint now chain the numbered modules only. With two letter modules,
  module A pointed to module C and claimed the checkpoint of step 6.3 as its end. The module A notebook is
  unchanged after the fix (line ends aside).
- Tests: `scripts/tests/test_course_setup.R` (two new tests for `encrypted`), `scripts/tests/test_postgwas.R`
  (new), `scripts/tests/test_student_notebooks.py` (module C loader and `module_meta` agreement).
- Lesson `lessons/module_C_post_gwas.Rmd` (drafted by Codex from `struttura.md`, checked and corrected),
  notebook `notebooks/module_C_post_gwas.qmd`, export `site_content/steps/step-c-*.json` and
  `site_content/modules/module-c.json`, ten glossary entries.

## Numbers of the lesson

Measured on Windows 11, R 4.5.2, PLINK 2.0 b.1.4, with the student files of the 2026.4 main path (the run of
the tag in `codex_work/module-a-build-20261124/main_tag`: `s5-7_state`, `s6-3_covariates.tsv`) and the
module A data of release `module-a-2026.1`. The notebook render reproduced them (see Checks).

- C.3, L1 lead 3:163224115 +/- 500 kb: 42 variants, n = 1,811. One 95% credible set of 1 variant
  (3:163224115:T:C, PIP 1.000).
- C.4, A.9 lead chr18:38106879 +/- 500 kb, module A dosages: 3,689 variants. No 95% or 90% credible set.
  Top PIP 0.061. The L4 risk variant has PIP 0.002.
- C.5: nearest genes ZNF367 (8.3 kb), OTOL1 (1,720 kb, a gene desert), HNF1A (11.9 kb).
- C.6: BMI and L3MBTL3 (adipose) PP.H4 1.000; T2D and TCF7L2 (pancreas) PP.H4 0.086 (PP.H1 0.724); T2D and
  CASP7 PP.H3 1.000 on the supplied window.
- C.7: 532 of 543 instruments; IVW 0.794 (SE 0.076), OR 2.21 per SD of BMI.
- C.8: h2 T2D 0.208 (liability, prevalence 0.08), h2 BMI 0.204, rg 0.475, cross-trait intercept -0.0095.
- C.9: 18,215 genes, 5 Bonferroni-significant (TCF7L2, HHEX, ZC3H4, CDKAL1, KCNQ1), seed 20261202.

## Data package

### Positive colocalisation example (step C.6)

At TCF7L2 the type 2 diabetes signal does not colocalise with bulk pancreas expression (PP.H4 0.086), and no
other type 2 diabetes locus reached PP.H4 0.8 with pancreas. So the BMI regions were scanned: each of the 543 BMI
instrument regions (lead +/- 500 kb, the HapMap3 BMI statistics of the package) against every gene of three GTEx
v8 tissues of the eQTL Catalogue, subcutaneous adipose (QTD000116), visceral adipose (QTD000121) and brain
cerebellum (QTD000166, the largest GTEx brain sample). The three full files were downloaded once (about 11 GB)
rather than sending hundreds of regional requests. 74, 75 and 72 regions reached PP.H4 > 0.8.

Chosen: BMI and L3MBTL3 in subcutaneous adipose, lead rs9375702, window chr6:129,563,042-130,563,042 (GRCh38),
557 shared SNPs, PP.H4 1.000 (also above 0.9999 in visceral adipose), top SNP rs6569648. It is the only gene of
its window that colocalises. The extract is 0.75 MB. Step C.6 now shows the three outcomes: L3MBTL3 (H4),
TCF7L2 (H1) and CASP7 (H3, with the window explained), plus a box with three reviews on why many GWAS loci do
not colocalise with bulk-tissue eQTL.

### The package

`build_module_c.py --zip` (outside the repository) downloads every source, checks its SHA-256, and writes
`module_c/`, then a deterministic ZIP (fixed dates, sorted members, deflate level 9), `MANIFEST.tsv` and
`SHA256SUMS.txt`. 13 files, 86,424,575 bytes; ZIP 86,389,537 bytes.

- `module-c-data-2026.1.zip` SHA-256 `a0ccec72bf6ef092e04ca8d94bdc364d5917b7cfa742fcbbf7c36fb4c4aeeaf1`
- `MANIFEST.tsv` SHA-256 `aa1c679e9b13919dd3e5256c9aeb311cbe170314b2d6c03e1185f2eb2bc7ad01`

Both are pinned in step C.1. `R/postgwas.R` inside the package is the file of this branch: if it changes, the
package and the two checksums must be made again.

Two independent builds from the original sources (MAGMA seed 20261202): the ZIP, `MANIFEST.tsv` and every
payload file are byte-identical. The two eQTL extracts have recorded SHA-256 values in the script; a change in
the eQTL Catalogue files would show as a warning.

## Checks

Windows 11, R 4.5.2, Python 3.12, PLINK 2.0 b.1.4, Quarto 1.10.18.

- R: `scripts/check_course.R` and every file in `scripts/tests/`, with `COURSE_DATA_DIR` and
  `COURSE_STAGE_DIR` set to `classroom-stage-2026.1-final` and `COURSE_CANONICAL_RUN` to the run of the tag:
  16 of 16 exit 0 (new: `test_postgwas.R`; `test_course_setup.R` 32 tests).
- Python, `python -B -m unittest discover -s scripts/tests`: 99 tests OK, 2 skipped (the encrypted round trip
  without a password). `python -I scripts/author/tests/test_sim2026.py`: 36 of 36.
- `python -B scripts/check_text.py`: 0 errors, 0 warnings. `--check-notebooks`: up to date, 11 files.
- JSON of modules 0 to 7 (64 steps and 8 modules) against `origin/main` of the website (git blobs):
  72 of 72 byte-identical. The module A notebook and JSON are unchanged.
- Render from a clean project of this branch (tracked files only, PLINK in `bin/`, the files of step 6.3 from
  the run of the tag, the module A chr18 dosages): the download command of step C.1, run as written with the
  local ZIP and manifest (the release is not published), printed "Course data are ready: 13 files verified."
  without a password. Quarto render of `notebooks/module_C_post_gwas.qmd`: exit 0, 101 s. Every number of the
  expected results matched (C.3 set, C.4 no set, C.6 probabilities, C.7, C.8, C.9).

## Note for a future simulation release

**An "intermediate" locus.** Module C fine-mapping has two simulated cases: L1 (array only, a one-variant
credible set) and L4 (dense imputed window, OR 1.4, no 95% credible set). Add a locus between the two: a dense
imputed window around a planted causal variant, with an effect size and local LD that give the course sample
enough power for a 95% credible set of several variants that contains the causal variant. Check that the set
survives the planned dosage filters (R2 > 0.3, MAF >= 1%). Measured on 2 December 2026 with the current data:
with the module A dosages and the model of step 6.4, L4 lead p = 4.2e-08, risk variant p = 1.7e-06, no 95% set.

## Before publication (2026.5)

1. Publish the release `module-c-2026.1` with the three files made by `build_module_c.py --zip`
   (`module-c-data-2026.1.zip`, `MANIFEST.tsv`, `SHA256SUMS.txt`), not encrypted, not "Latest". The SHA-256
   values in step C.1 pin exactly those files: rebuild with the same sources and seed, or update step C.1.
2. `scripts/package_release.py` has no module C package. The archive comes from `build_module_c.py`, which
   rebuilds it from the original sources byte for byte. Decide whether to port it into the repository.
3. The 2026.5 project must contain the new `R/course.R`. With the 2026.4 project, step C.1 would still open
   the password prompt.
4. Website: set `ADDITIONAL_MODULE_DATA.C.url` in `release.ts`, then add "C" to
   `PUBLISHED_ADDITIONAL_MODULES`.
5. Untested: macOS and Linux installation of the packages, MAGMA under Rosetta on Apple Silicon.
