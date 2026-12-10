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
