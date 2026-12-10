# Module P: session report

Work on branch `module-p/steps-1-4`, created from `module-p/step-4` (PR #2). The plan is in `docs/post_gwas_plan.md`.

## Phase 1: make P.4 work and test it (10 December 2026)

Operating system: Windows 11 Pro, R 4.5.2, httr2 1.3.0 (installed in this session), jsonlite already present.

### What ran

1. `source("R/postgwas.R")` and `annotate_vep("my_variants.txt", "results/test_vep")` on `rs429358`, `rs7903146` and `19:44908684:T:C`, against the live Ensembl REST API. Ensembl release 116 answered. The test list and its results were local only and were deleted.
2. The saved JSON was read field by field against the code of `postgwas_vep_table()`.
3. A second live run added edge cases: a repeated variant written with `chr` and lower case, a GRCh37 position (`19:45411941:T:C`), a multi-allelic rsID (`rs10811661`) and an unknown rsID.

### What the real answer showed

| Field read by the helper | Real answer (release 116) | Change |
| --- | --- | --- |
| `transcript_consequences` | Present. With `pick=1`, one block for the whole variant, whatever the allele. | Now `pick_allele=1`: one block per alternative allele. The row takes the block of its allele. |
| `cadd_phred` | Present in each block (`CADD=1`). Also in `intergenic_consequences` for variants outside every transcript. | Read from the intergenic block too. |
| `alphamissense` | An object with `am_pathogenicity` and `am_class`, only for missense blocks. | None. |
| `colocated_variants` | Several records: rsIDs, but also HGMD (`CM900020`) and COSMIC (`COSV...`) records without frequencies. | The helper keeps the rsID record that lists the allele of the row. For an rsID input, it prefers the record with the same rsID. |
| `frequencies` | Keyed by allele, then by source: `gnomadg`, `gnomade`, `af` (1000 Genomes, all), `eur`, `afr`, `amr`, `eas`, `sas`, and gnomAD groups such as `gnomadg_nfe`. Only alternative alleles appear. | Keys confirmed. The helper reads `gnomadg`, `gnomade`, `eur` and `af`. |
| `clin_sig` | The union of all ClinVar classes of the rsID, for all alleles. | Replaced by `clin_sig_allele` ("C:pathogenic;C:risk_factor;..."), filtered to the allele of the row. For rs7903146 the T row now shows `risk_factor` only, not the G class `likely_risk_allele`. |
| `input` | For a position, VEP answers "19 44908684 . T C", not the line of the list. | The input is written back as `19:44908684:T:C`. The first run wrongly reported "no annotation" for this variant. |

**Frequencies need no option.** The official REST documentation of `POST vep/:species/region` (Ensembl REST API version 15.12) lists no option for gnomAD or 1000 Genomes frequencies. The real answers carry them under `colocated_variants` in every call. `postgwas_vep_options()` is unchanged on this point. The `curl` explanation of P.4 now says that frequencies and ClinVar need no option.

**VEP does not check the reference allele.** `19 44908684 . G C` (wrong reference) was annotated as an APOE missense variant without any warning. The GRCh37 position of rs429358, sent as GRCh38, was annotated as an ERCC1 intron variant, again without a warning. So the helper now reads the GRCh38 base of every position from the official endpoint `POST sequence/region/:species` (at most 50 regions per request, from its documentation). It skips variants whose reference allele differs and warns: "The reference allele of N variant(s) does not match the GRCh38 genome ... Their positions may be on GRCh37: convert them to GRCh38 first (step 2.6)."

**Multi-allelic rsIDs.** rs7903146 is C/G/T. With `pick=1`, VEP picked the G block (rare), while the frequencies exist only for T. The row now describes the most common alternative allele in gnomAD genomes (then 1000 Genomes, then gnomAD exomes) and names the others in `other_alleles`. The helper prints which rsIDs have more than one alternative allele. A position always describes its own alternative allele.

**`postgwas_ensembl_release()`.** `GET /info/data` answers `{"releases":[116]}`. The function was right. The release file now also records the date and the build.

### Other changes to `R/postgwas.R`

- The JSON file is now the answer exactly as Ensembl sent it (the pieces of several requests joined into one array). Before, `jsonlite::toJSON(auto_unbox = TRUE)` changed one-element arrays into plain values. New `read_vep_json()` rebuilds the table from this file offline.
- `postgwas_read_variants()` writes rsIDs in lower case and positions without `chr`, in upper case. So `chr19:44908684:t:c` and `19:44908684:T:C` count as one variant. Chromosomes are limited to 1 to 22, X, Y and MT. Position 0 is rejected. A UTF-8 byte order mark is removed. The error text is clearer.
- New columns: `reference`, `allele`, `other_alleles`, `transcript`, `canonical`, `amino_acids`. `consequence` is now the consequence of the allele of the row. The VEP field `most_severe_consequence` (over all alleles) is no longer copied.
- `req_throttle()` uses the arguments of httr2 1.3.0 (`capacity`, `fill_time_s`), 10 requests per second. The Ensembl limit is 15. The user agent no longer names the university.
- The table is written with `OutDec = "."` and without scientific notation for positions, whatever the student's settings.
- No function reads course data, `config.R` or `R/guided.R`.

### Test

`scripts/tests/test_postgwas.R` (new), with the fixture `scripts/tests/fixtures/vep_public_example.json` (6,281 bytes). The fixture is a real VEP answer of release 116 for rs429358, rs7903146, rs10811661 and two positions: `19:44908684:T:C` and `13:58000000:A:G`. The second position is a real GRCh38 base with an invented change, used because it gives an intergenic answer. Only fields that the helpers read were kept. It contains no course data. The test runs offline. It covers good and bad lines, the GRCh37 warning text and duplicates. It also covers the reference check with supplied bases, the joining of JSON pieces, the flattening of all five records and a round trip of the table with `OutDec = ","`.

### Checks (Windows 11, R 4.5.2, Python 3.12)

| Check | Result |
| --- | --- |
| `Rscript scripts/tests/test_postgwas.R` | passed |
| `python -I scripts/tests/test_course_exports.py` | 22 tests, OK |
| `python -I scripts/check_text.py` | 0 errors, 0 warnings, after the fix below |
| Live `annotate_vep()` with the edge cases above | as described; Ensembl release 116 |

### A check that failed after the commit

The first phase 1 commit (`9c9b36f`) was pushed although `check_text.py` reported two errors. The command chain took the exit code of `tail`, not of the check. The cause: `check_text.py` treats every file whose name starts with `module_` as a lesson, and this report is `docs/module_p_report.md`. The follow-up commit limits that rule to files outside `docs/`, shortens two long sentences, and records this here. History was not rewritten. From now on each check runs on its own, and its exit code is read before any commit.

### Codex tasks

| Task | Outcome |
| --- | --- |
| Write `scripts/tests/test_postgwas.R` from a brief, offline, in the style of the other R tests | Done and passing. Reviewed: added a header comment and one check after making empty `other_alleles` NA in the helper. Codex reported that its first run failed because R on Windows rejected the shell locale `C.UTF-8`; it reran with `English_United States.utf8`. The test passes from a normal Windows shell. |

### Open questions

1. Multi-allelic rsIDs: the row describes the most common alternative allele. A reader who cares about a rare allele should write the variant as a position. Is this rule acceptable for the course?
2. ClinVar classes are long for well-known variants (rs429358 has ten classes for allele C). The table keeps all of them. P.4 could show only the first few in the printed view.

## Phase 2: answers to the open questions of the plan (10 December 2026)

### What changed

`docs/post_gwas_plan.md` has a new section, "What the simulated loci allow". It replaces the open questions. It says what P.2 and P.3 can show and gives their expected outcomes. P.8 now lists MAGMA among the methods to read about.

### Instructor information stays out of the repository

The repository is what students download, and `docs/` travels with it. So the plan records only outcomes that students will see anyway in the expected results of P.2 and P.3. The number, positions and design odds ratios of the causal variants are in a note outside the repository: `C:\WEB_site\data_sources\codex_work\module-p-20261210\instructor_notes.md`.

### What ran

Windows 11, R 4.5.2, PLINK 2.0 b.1.4. Inputs: the main-path run in `C:\WEB_site\data_sources\codex_work\module-a-build-20261124\main_course`, whose clumps match `build_report.md`. Outputs in `C:\WEB_site\data_sources\codex_work\module-p-20261210\explore\`, outside the repository.

- Conditional analysis with the model of step 6.4, 500 kb on each side of each lead, conditioned on the lead. Smallest p after conditioning: 0.033 (chromosome 9), 0.033 (chromosome 3), 2.2e-4 (chromosome 12). No second signal.
- Contrast: chromosome 12 conditioned on its second credible-set variant (r2 0.78 with the lead). The lead drops to p 0.009.
- Wakefield approximate Bayes factors (W = 0.04) on the summary statistics of step 6.8. 95% credible sets: 1, 1 and 2 variants. Changing W to 0.01 or 0.09 changes each set by at most one variant.
- Chromosome 18 (L4, suggestive): a set of 3 array variants.

### Proposal for P.2

The simulation gives no second signal. P.2 teaches instead:

1. That the eight significant variants are three signals.
2. How to read a weak leftover.
3. Through a contrast, why conditioning alone cannot choose between correlated variants. This prepares P.3.

### Open questions

3. P.2 and P.3 use a window of 500 kb on each side of the lead. P.1 must define the loci in the same way. Is 500 kb acceptable? The clumps of step 7.5 use 250 kb.
4. Chromosome 18 (L4) as an optional extra example in P.3: yes or no? It shows that fine-mapping cannot find a variant that was not measured. The proposal keeps it as a short optional block.

## Phase 3: the lesson, steps P.1 to P.4 (10 December 2026)

### What changed

- `lessons/module_P_post_gwas.Rmd` is new. It follows `lessons/module_A_imputation.Rmd`: front matter, knit setup, setup chunk, `module_meta`, "Module P at a glance" with the two routes and a direct link to P.4, steps P.1 to P.4 and "Module P recap". Every step has the fixed blocks in order and a `step_meta`.
- P.4 moved from `lessons/drafts/module_P_step_4_draft.Rmd` into the lesson. The draft is deleted in the same commit. The "Start here" box is now at the start of "What we do", because the exporter keeps only the text inside the fixed blocks.
- P.3 has SuSiE as "Another approach (optional)", with in-sample LD from `--r-unphased square ref-based`. It explains why `ref-based` is needed: without it, the signs of the correlations do not match the z-scores and SuSiE finds false sets.
- `docs/glossary.md`: nine new entries (locus, conditional analysis, approximate Bayes factor, prior, posterior probability, credible set, CADD, AlphaMissense, ClinVar), each linked at first use in the lesson.
- `R/postgwas.R`: `postgwas_module_inputs`, `postgwas_check_module()` and `postgwas_output_path()`.
- `scripts/course_exports.py`: module P in `ADDITIONAL_HELPERS`, with helpers in the project (see below).
- `scripts/student_notebooks.py`: fix. With two additional modules, the notebook of module A said it ended "at the checkpoint at step 6.8", the checkpoint of module P. Additional modules do not build on each other, so none now ends at the checkpoint of the next one. The notebook of module A is unchanged against the last commit.
- `scripts/tests/test_postgwas.R`: a new check that `postgwas_module_inputs` and the `module_meta` of the lesson list the same files.
- Generated: `notebooks/module_P_post_gwas.qmd`, `site_content/steps/step-p-1.json` to `step-p-4.json` and `site_content/modules/module-p.json`.

### How module P loads its helpers

Choice: the helpers live in the project, in `R/postgwas.R`, not in a data download as for module A.

- The annotation route must work without course data, the data password or `R/guided.R`. A data download would break this.
- The setup chunk of the lesson sources only `R/postgwas.R`. The first chunk of the notebook sources it and runs `postgwas_check_module()`. This check never stops. It reports missing packages and the course files that P.1 to P.3 still need, and says that P.4 works without them.
- Steps P.1 to P.3 load `R/guided.R` in their own first lines. P.4 does not.
- P.4 finds its files with `postgwas_output_path()`, which follows `COURSE_OUTPUT_DIR` like the course helpers, without loading them.

### What ran

Windows 11, R 4.5.2, PLINK 2.0 b.1.4, httr2 1.3.0, susieR 0.14.2. The whole lesson was knitted with `rmarkdown::render` (pandoc from RStudio) against the course data (`classroom-stage-2026.1-final`), outputs in `C:\WEB_site\data_sources\codex_work\module-p-20261210\guided\`. It took 29 seconds, including the Ensembl request. Every number in the expected results comes from this run.

- P.1: three loci, 42, 66 and 94 variants, 202 in the locus fileset.
- P.2: no locus keeps a variant below 5e-8 after conditioning (smallest p 0.0326, 0.0328 and 0.000205). Contrast at L3: the lead keeps p 0.00892.
- P.3: credible sets of 1, 1 and 2 variants; four variants to annotate.
- P.4: Ensembl release 116. All four variants are MODIFIER, with no AlphaMissense score and no ClinVar entry. The table is identical, byte for byte, to the offline copy in the staging folder.
- Optional SuSiE block (run earlier in this phase on the same files): one set per locus, the same variants as the Bayes factor method.

### Checks (each run on its own, exit code checked)

| Check | Result |
| --- | --- |
| `python -B scripts/build_tutorial.py --export-notebooks notebooks` | passed |
| `... --export-notebooks notebooks --check-notebooks` | passed, 11 files up to date |
| `python -B scripts/build_tutorial.py --export-steps site_content/steps` | passed, 14 additional steps |
| `python -I scripts/tests/test_course_exports.py` | passed (it failed first because the step JSON of P was not exported yet) |
| `python -I scripts/tests/test_student_notebooks.py` | passed |
| `python -I scripts/tests/test_project_package.py` | passed |
| `python -I scripts/check_text.py` | 0 errors, 0 warnings (one long sentence fixed) |
| `source("scripts/check_course.R")` | passed |
| `Rscript scripts/tests/test_postgwas.R` | passed |

### Literature

Every PubMed ID in the lesson was checked against its PubMed record (title, first author, DOI): 27268795, 22955828, 38183205, 37733863, 38057664, 26432245, 29165669, 18642345, 23104008, 22426310, 29844615 and 35853082. SuSiE (Wang et al. 2020) is not in PubMed. It is linked by DOI, doi:10.1111/rssb.12388, which resolves to JRSS-B 82(5):1273.

### Codex tasks

None in this phase. The lesson text depended on the numbers of the run and on the exporter rules, so I wrote it myself. The link and PubMed audit was short enough to do directly.

### Files waiting for the author

The offline copy of the P.4 answer is in `C:\WEB_site\data_sources\module_p_staging_20261210\`. It is not in any release.

| File | Bytes | SHA-256 |
| --- | ---: | --- |
| `module_p/sP-4_vep.tsv` | 888 | `66f2f693b68232c5358ac15d2ffcb65b4736affcff3b9d45697770b8814eff7e` |
| `module_p/sP-4_vep.json` | 4,986 | `23fa58f1bc34d700ba7ccc57116e1b07bc751a1153ee6f2bcc24905419fe3000` |
| `module_p/sP-4_vep_release.txt` | 59 | `a60c8a2fbd4260a00cb8795a6a0feda1779d05219e815f4a0d5dd69e79aa8e19` |

`SHA256SUMS.txt` lists the three files.

### Open questions

5. The lesson tells students without internet to read `data/course/module_p/sP-4_vep.tsv`, "if your course data include it". The file reaches students only if a future release adds it. Should it go into the next data release, or should the lesson stop mentioning it?
6. P.4 shows only the course variants. A second short example with public variants (rs429358, rs7903146), as in the tests, would show a missense row with CADD, AlphaMissense and ClinVar. Should it be added for the annotation route?
7. The recap says that further steps (P.5 to P.9) are "in preparation". Is this wording acceptable until they exist?
8. The optional L4 example on chromosome 18 (question 4) is not in the lesson. It can be added to P.3 as a short note if you want it.

## Decisions on the open questions (10 December 2026)

The author accepted every proposal.

| Question | Decision | Change |
| --- | --- | --- |
| 1. Multi-allelic rsIDs | Keep the rule: the row describes the most common alternative allele. | None. |
| 2. Long ClinVar lists | Shorten them in the printed view only. | New helper `vep_view()`: at most three classes, then "(+N more)". The saved table keeps every class. Test added. |
| 3. Window of 500 kb | Keep it. | None. |
| 4 and 8. L4 example | Add a short note to P.3. | Expected result of P.3: the credible set of chromosome 18 (three array variants, posterior 0.477, 0.261 and 0.230), recomputed on Windows with the code of P.3. |
| 5. Offline copy of P.4 | Add `sP-4_vep.tsv` to the next data release. | The lesson keeps its wording. Changing a release is the author's action: the files wait in `C:\WEB_site\data_sources\module_p_staging_20261210\`. |
| 6. Public example in P.4 | Add it. | Expected result of P.4: the three lines of the example file, annotated on Windows with Ensembl release 116 (APOE missense, TCF7L2 intron with two alternative alleles). |
| 7. "In preparation" | Keep the wording. | None. |

Checks after these changes, each run on its own: lesson knitted again against the course data (exit 0, `sP-4_vep.tsv` unchanged), notebook export and `--check-notebooks`, step export, `test_course_exports.py`, `test_student_notebooks.py`, `check_text.py` (0 errors, 0 warnings), `check_course.R` and `test_postgwas.R`. All passed.

## Session 2: steps P.5 to P.9 (10 December 2026)

Branch `module-p/steps-5-9`, from `course/2026-guided-training` after the merge of PRs #1, #2 and #3.

### Fix in P.1

What changed: two sentences in the "Why" block of P.1. They say why the locus window (500 kb on each side) is wider than the 250 kb of clumping in step 7.5. Clumping groups correlated association results. A locus must also hold every variant that fine-mapping and annotation will look at.

What ran (Windows 11, R 4.5.2, Python 3.12), each check on its own: notebook export, step export, `--check-notebooks`, `test_course_exports.py`, `test_student_notebooks.py`, `test_project_package.py`, `check_text.py` (0 errors, 0 warnings), `check_course.R` and `test_postgwas.R`. All passed. No code changed, so the lesson was not knitted again for this fix.

### Steps P.5 and P.6

What changed:

- Lesson: steps P.5 (regulatory annotation) and P.6 (known associations and target genes), with the fixed blocks and a `step_meta` each. Both say at the start that they need the internet and how to continue from a saved copy. Both read only `sP-4_vep.tsv`, so the annotation route works without course data, password or `R/guided.R`. Both show the public example of P.4 (rs429358, rs7903146) beside the course variants.
- `R/postgwas.R`: a shared request layer for public services. It throttles requests, retries on HTTP 429 and 5xx, and gives a clear message when a service is down. New helpers in the style of `annotate_vep()`: `annotate_regulomedb()`, `annotate_gtex()`, `annotate_gwas_catalog()`, `annotate_open_targets()`, with readers for their saved answers, `regulatory_summary()`, `known_summary()` and `read_postgwas_table()`. Each helper saves the raw JSON, a flat TSV and a release file with the date.
- Numbers written as text (p-values, the strongest eQTL) always use a full stop, also when R uses a decimal comma. Codex found this bug; the test suite now runs with `OutDec = ","`.
- Glossary: transcription factor, chromatin accessibility, eQTL, colocalisation, locus-to-gene score, and for P.8 Mendelian randomisation, polygenic score, heritability, LD score regression and gene-based test.

Services, as documented and tested on 10 December 2026:

| Service | Address | Release recorded |
| --- | --- | --- |
| RegulomeDB | `api.regulomedb.org/summary/` (the address of the "Download TSV" button of regulomedb.org) | version 3.0 beta |
| GTEx | `gtexportal.org/api/v2/association/singleTissueEqtl` | GTEx Analysis v10, GENCODE v39 (pinned) |
| GWAS Catalog | REST API v2, `/associations` and `/single-nucleotide-polymorphisms` | data release 2026-12-08 |
| Open Targets Platform | GraphQL, `variant { credibleSetsView }` | 26.12 |

What ran (Windows 11, R 4.5.2, httr2 1.3.0, Python 3.12):

- The lesson knitted against the course data (exit 0, 53 seconds, no warning). RegulomeDB ranked 4 of 4 course variants 1f. GTEx gave 104 eQTLs. The GWAS Catalog gave 52 associations at 2 of 4 variants. Open Targets gave credible sets for 3 of 4 variants (HNF1A at L3, ZNF367 at L2). Every expected result comes from this run.
- The public example ran through the same helpers (rank 1f; APOE and TCF7L2 eQTLs; 1,468 and 353 catalog associations; 1,833 and 879 credible sets, pointing to APOE and TCF7L2).
- Checks, each on its own, all exit 0: notebook export, step export, `--check-notebooks`, `test_course_exports.py` (22 tests), `test_student_notebooks.py`, `test_project_package.py` (17 tests), `check_text.py` (0 errors), `check_course.R`, `test_postgwas.R`.

Codex task: offline tests for the new helpers, with five small fixtures of public variants in `scripts/tests/fixtures/` (each below 7,000 bytes). I reviewed the diff and switched the suite to a decimal comma.

Offline copy: `C:\WEB_site\data_sources\module_p_staging_20261210b\module_p\` holds the P.4, P.5 and P.6 answers for the course variants (16 files), with `SHA256SUMS.txt`. The P.4 table is identical to the first staging copy; only its raw JSON differs. It is not in any release.

Open questions (the lesson uses the choice in brackets):

1. GTEx v10 or v11 (v10: the release described in the GTEx papers; v11 also answers).
2. RegulomeDB has no documented API. The helper uses the download address of the site (version 3.0 beta). It may change without notice; the saved copy is the fallback.
3. GWAS Catalog nearby window (100 kb on each side).
4. Should the next data release include the P.5 and P.6 answers? (The lessons say "if your course data include them".)

### Steps P.7, P.8 and P.9, and the module frame

What changed:

- P.7 (integrated web platforms). A short R chunk writes `sP-7_variants_for_upload.vcf` from the P.4 table, with the new helper `write_upload_vcf()`. The student uploads it by hand to SNPnexus and compares the answer with P.4 to P.6. Nothing is sent from R, and nothing is scraped. OpenCRAVAT is the alternative. Its web version did not answer on 10 December 2026, so the lesson says so and points to the local installation. The "Why" block holds the table of classical resources (HaploReg v4.2, dbSNP, UCSC Genome Browser, LDlink, eQTL Catalogue, SpliceAI, ANNOVAR, ENCODE SCREEN, SNPnexus, OpenCRAVAT). Each row has what it does, genome build, access and a PubMed reference, and links only to the official site. One Gemini prompt marks a figure placeholder.
- P.8 (what comes next, reading only, about 4 minutes, as the exporter counts). Colocalisation, Mendelian randomisation, polygenic scores, LD score regression for heritability, and MAGMA. Each has its question, its input, why the course cohort cannot be used, and two or three PubMed references.
- P.9 (reporting the loci). An R chunk joins the files of P.1, P.3, P.4, P.5, P.6 and the summary statistics of step 6.8 with the new helper `locus_report()`, and writes `sP-9_locus_table.tsv`. The columns are: locus, lead, rsID, effect allele, odds ratio with 95% CI (exp(beta ± 1.96 SE)), p-value, credible-set size, gene and consequence, regulatory evidence, and known associations. A table lists the STREGA items that apply, with the step that covers each one. The item numbers and wording come from Table 1 of Little et al. 2009, read from the published table.
- Module frame: the overview now covers what you learn, both routes and the time (about 3 hours for the full route, 1 hour 30 minutes for the annotation route). It says that steps P.4 to P.7 need the internet. The recap covers P.5 to P.9, and "in preparation" is gone. `module_meta` is unchanged: P.9 reads only files that P.1 to P.6 write and the step 6.8 file, which is already a prerequisite.
- Glossary: confidence interval.
- Tests: `test_postgwas.R` now also checks `write_upload_vcf()` (one line per distinct SNV, sorted) and `locus_report()` (the interval keeps trailing zeros, "not annotated" for a missing lead).

What ran (Windows 11, R 4.5.2, Python 3.12):

- The whole lesson knitted against the course data (exit 0, 1 minute, no warning). P.7 wrote 4 variants. P.9 wrote 3 loci: L1 1.75 (1.50 to 2.03), L2 2.14 (1.79 to 2.57), L3 0.624 (0.542 to 0.719). The P.5 and P.6 tables of this run are byte-identical to the staging copy.
- Checks, each on its own, all exit 0: notebook export, step export, `--check-notebooks`, `test_course_exports.py`, `test_student_notebooks.py`, `test_project_package.py`, `check_text.py` (0 errors, 0 warnings), `check_course.R`, `test_postgwas.R`.
- PubMed: every PMID of module P was checked against PubMed in this session (44 distinct PMIDs). New in P.8: Skrivankova 2021 (34698778), Wand 2021 (33692554), Bulik-Sullivan 2015 genetic correlation (26414676), Watanabe 2017 FUMA (29184056).

Agents: one subagent read STREGA Table 1 for the exact item numbers. A second one read the official SNPnexus and OpenCRAVAT pages for their input formats. Codex was not used for these steps.

Files waiting for the author:

- The upload to SNPnexus was not run by me. The expected result of P.7 says what to compare, not exact SNPnexus values. Please run it once and check the steps of the browser list.
- Two figure placeholders with Gemini prompts (P.1 and P.7).
- The staging folder `C:\WEB_site\data_sources\module_p_staging_20261210b\` (not in any release).

Open questions (the lesson uses the choice in brackets):

5. Nearest gene for an intergenic lead. VEP over REST gives no nearest gene, so P.9 writes "no gene" at L2 and points to the regional plot of step 7.6 and to the eQTL genes. (Kept simple; a call to the Ensembl overlap endpoint could add it.)
6. OpenCRAVAT web version did not answer. (SNPnexus is the main platform; OpenCRAVAT is an option.)
7. Licences of SpliceAI and ANNOVAR. (The table says "see the licence" instead of stating it.)

### Decisions on the open questions of P.5 to P.9 (10 December 2026)

| Question | Decision | Change |
| --- | --- | --- |
| 1. GTEx release | v10 | None. |
| 2. RegulomeDB address | Keep the "Download TSV" address. | P.5 now says that RegulomeDB does not document it as an API, that it may change without notice, and that the saved copy is then the fallback. |
| 3. GWAS Catalog window | 100 kb | None. |
| 4. Offline copy of P.5 and P.6 | Into the next data release, not now. | None in the lesson ("if your course data include them" stays). The files wait in the staging folder. |
| 5. Nearest gene | Ensembl `overlap/region`, protein-coding genes, 500 kb on each side of the lead. | New helper `annotate_nearest_gene()`, its reader and a new column of the locus table. Offline test with a trimmed saved answer. |
| 6. Platforms | SNPnexus main, OpenCRAVAT alternative. | None. |
| 7. Licences | State the real licences, code and precomputed data separately. | P.7 table, checked on the official pages (below). |

Nearest gene (P.9):

- The Ensembl documentation of `GET overlap/region` allows regions of at most 5 Mb and a `biotype` filter. The helper asks for `feature=gene` and `biotype=protein_coding` in a 1 Mb window, one request per distinct position. It uses the throttling and retries of the other Ensembl calls. The distance is 0 inside a gene, otherwise the distance to the nearest end of the gene.
- It saves `sP-9_nearest_genes.json`, `.tsv` and `_release.txt` (Ensembl release 116, the window and the date).
- Course result: L1 none within 500,000 bp (a gene desert; the lead lies in a non-coding RNA gene), L2 ZNF367 at 8,503 bp, L3 HNF1A at 12,622 bp. The public example gives APOE and TCF7L2, both with the variant inside the gene.
- Test fixture `scripts/tests/fixtures/ensembl_overlap_public_example.json` (1,859 bytes): the real answer for rs429358 and rs7903146, trimmed to the three nearest genes. The test also moves rs7903146 upstream of TCF7L2 to check a non-zero distance (50,015 bp), and checks "none within 500,000 bp".
- Whole numbers with a thousands comma now use a helper that works with a decimal comma. The old `format(big.mark = ",")` call warned when R used a decimal comma. The text it writes is unchanged.

Licences (P.7), from the official pages on 10 December 2026:

- ANNOVAR, from its [download form](https://www.openbioinformatics.org/annovar/annovar_download_form.php): free for personal, academic and non-profit use; commercial users buy a licence from QIAGEN. The annotation databases keep their own terms; dbNSFP, for example, has academic and commercial versions.
- SpliceAI, from its [repository](https://github.com/Illumina/SpliceAI) and [LICENSE](https://github.com/Illumina/SpliceAI/blob/master/LICENSE): code under the PolyForm Strict License 1.0.0 (non-commercial use only). The trained models are under CC BY-NC 4.0. The precomputed scores are free for academic and not-for-profit use, and other use needs a licence from Illumina. The repository has been archived (read-only) since April 2026.

What ran (Windows 11, R 4.5.2, Python 3.12):

- The whole lesson knitted against the course data (exit 0, no warning). The P.4 to P.6 tables of this run are byte-identical to the staging copy. Two sentences of P.9 were shortened after the run; no code changed.
- Checks, each on its own, all exit 0: notebook export, step export, `--check-notebooks`, `test_course_exports.py`, `test_student_notebooks.py`, `test_project_package.py`, `check_text.py` (0 errors, 0 warnings), `check_course.R`, `test_postgwas.R`.
- Agents: one subagent read the official ANNOVAR and SpliceAI pages. Codex was not used.

Staging: `sP-9_nearest_genes.json`, `.tsv` and `_release.txt` were added to `C:\WEB_site\data_sources\module_p_staging_20261210b\module_p\` (now 19 files), and `SHA256SUMS.txt` was rebuilt and verified.

Open question:

8. Should the next data release also include `sP-9_nearest_genes.tsv`? (P.9 offers it as a saved copy, with the same wording as P.5 and P.6.)
