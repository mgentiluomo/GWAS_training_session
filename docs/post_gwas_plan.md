# Module P: post-GWAS analysis (plan)

Status: outline approved by the author on 10 December 2026, including a separate annotation-only route. The open questions of the outline are answered below ("What the simulated loci allow").

Module P is an additional module, like modules A and B. The main path (modules 0 to 7) works without it. It starts from outputs that students already have: the three clumps of step 7.5 (chromosomes 3, 9 and 12) and the summary statistics file of step 6.8.

The data are simulated, but the variant positions and identifiers are real GRCh38 positions. Every step that queries a public resource must say this clearly. A public record at the same position describes real biology. It does not confirm or explain a simulated signal.

## File and step names

- Lesson: `lessons/module_P_post_gwas.Rmd`. The exporter already accepts one-letter additional modules (`module_[A-Z]_*.Rmd`).
- Steps: P.1 to P.9. Output prefix `sP-1_` and so on. Anchors `#step-p-1`.

## Two ways in

The module aims to be as complete as possible, but the annotation part must also work on its own.

- **Full route.** Students follow P.1 to P.9 in order, from the course clumps to the final locus table.
- **Annotation only.** A reader who already has loci of interest, from this course or from their own study, starts at P.4 and needs nothing from P.1 to P.3 or from modules 0 to 7. P.4 opens with a short "Start here if you only want to annotate" box. Its input is a plain text file with one variant per line, as an rsID or as GRCh38 `chr:pos:ref:alt`. The box shows how to write this file by hand, and how to convert GRCh37 positions first (link to step 2.6). Steps P.4 to P.7 then read only this file and the files that P.4 to P.6 write. They need no course data and no password. The course list (leads and credible-set variants from P.3) is one example input, not a requirement.
- The site shows both routes on the module page, with a direct link to P.4.

## Steps

| Step | Title | What students do | Tools |
| --- | --- | --- | --- |
| P.1 | From clumps to loci | Define the boundaries of each locus and build a locus table. | R, PLINK 2 |
| P.2 | Conditional analysis | Test each locus again, adjusted for its lead variant, to look for a second signal. | PLINK 2 `--condition` |
| P.3 | Fine-mapping and credible sets | Build 95% credible sets with Wakefield approximate Bayes factors from summary statistics. Optional: SuSiE with LD measured in the course cohort. | base R; optional `susieR` |
| P.4 | Functional consequence | Annotate leads and credible-set variants in one call: gene, consequence, gnomAD and 1000 Genomes frequencies, ClinVar, CADD, AlphaMissense. | Ensembl VEP REST API from R |
| P.5 | Regulatory annotation | Regulatory evidence and expression QTLs. | RegulomeDB (GRCh38) and GTEx API from R; ENCODE SCREEN as reference |
| P.6 | Known associations and target genes | Earlier associations at the same positions and candidate target genes. | GWAS Catalog REST API from R; Open Targets Platform (locus-to-gene) |
| P.7 | Integrated web platforms | Upload the variant list by hand and compare the result with P.4 to P.6. A reference table of classical resources: what each does, genome build, citation. | SNPnexus, OpenCRAVAT; table with HaploReg, dbSNP, UCSC Genome Browser, LDlink, eQTL Catalogue, SpliceAI, ANNOVAR |
| P.8 | What comes next (reading only) | Colocalisation, Mendelian randomisation, polygenic scores, heritability (LD score regression), gene-based tests (MAGMA). Theory and PubMed references, no code: the course cohort is too small for these methods. | none |
| P.9 | Reporting the loci | A final locus table in the style of a paper, with the relevant STREGA items. | R |

## Resource status checked on 10 December 2026

- PhenoScanner: unavailable since at least 2024. Not used. GWAS Catalog and Open Targets cover its role.
- Open Targets Genetics: retired and merged into Open Targets Platform. Use the Platform.
- HaploReg v4.2 (2023): online, but based on hg19, and the site warns that parts may not work. Listed in the P.7 table with its citation, without exercises.
- SNPnexus: 2025 update available, GRCh38.

## What the simulated loci allow (answered 10 December 2026)

This section is for the author. The repository is what students download, so it records only outcomes that the students will also see in the expected results of P.2 and P.3. The number and the positions of the causal variants, read from the generator (`scripts/author/`) and the instructor key, are in a note outside the repository: `C:\WEB_site\data_sources\codex_work\module-p-20261210\instructor_notes.md`.

The answer to the open question, without the details: the design of the simulation gives no locus a second independent signal. The moderate locus L4 (chromosome 18) is not on the array, as module A already tells students (step A.9).

### P.2 Conditional analysis: expected outcome

Measured on Windows with PLINK 2.0 b.1.4. Model of step 6.4 (sex, age, PC1 to PC10, Firth fallback) on `s5-7_state` and `s6-3_covariates.tsv`, window of 500 kb on each side of the lead, `--condition <lead>`.

| Locus | Variants tested | Smallest p after conditioning | Below 1e-5 |
| --- | --- | --- | --- |
| Chromosome 9 (L2) | 65 | 0.033 | 0 |
| Chromosome 3 (L1) | 41 | 0.033 | 0 |
| Chromosome 12 (L3) | 93 | 2.2e-4 | 0 |

So there is no second signal to find. P.2 should not promise one. Proposal for what P.2 teaches instead:

1. **The eight significant variants are three signals.** Students condition each locus on its lead and see every other significant variant fall to background. This is the real use of conditional analysis: it shows that a clump with many significant variants is one signal carried by LD.
2. **How to read a weak leftover.** The smallest p at chromosome 12 (2.2e-4) is far from 5e-8. The step explains the threshold for a new signal (genome-wide, 5e-8) and why a p-value of 2e-4 among about 200 tests is expected by chance.
3. **A contrast that prepares P.3.** Conditioning chromosome 12 on its second variant (`12:120987058:A:G`, r2 0.78 with the lead) instead of the lead leaves the lead at p 0.009. Two correlated variants explain the same signal, and conditioning alone cannot say which one is the better candidate. Fine-mapping answers that question.

No step text says how many causal variants the simulation planted.

### P.3 Fine-mapping: expected outcome

Wakefield approximate Bayes factors on the summary statistics of step 6.8, same windows, prior standard deviation 0.2 on the log odds ratio (W = 0.04). The method assumes one causal variant per locus.

| Locus | Variants | 95% credible set | Largest posterior probability |
| --- | --- | --- | --- |
| Chromosome 9 (L2) | 66 | 1 variant, the lead | 0.994 |
| Chromosome 3 (L1) | 42 | 1 variant, the lead | 1.000 |
| Chromosome 12 (L3) | 94 | 2 variants: the lead and `12:120987058:A:G` | 0.904 |

A sensitivity check with W = 0.01 and W = 0.09 changes each set by at most one variant. With W = 0.01, chromosome 12 has 3 variants and chromosome 9 has 2. P.3 can show this: the prior matters a little, the conclusion does not change.

The optional SuSiE block (in-sample LD from `s5-7_state`) should give the same sets, because each locus has one signal. The earlier test of 2 December 2026 (`codex_work/postgwas-data-20261202/`, another fileset and five PCs) found one variant with posterior 1.000 at chromosome 3. The step will report its own run.

The suggestive region on chromosome 18 (L4) is a possible extra example, not a required one: with the same method it gives a set of 3 array variants (posterior 0.48, 0.26, 0.23). The simulated L4 variant is not on the array, so it cannot be in this set. The lesson is general: fine-mapping chooses only among the variants that were measured or imputed. Students who did module A can look for it in the imputed data.

### MAGMA

Decision: MAGMA (gene-based tests) stays out of the module. P.8 mentions it with its reference, among the methods that need larger samples.

## Rules that apply

- Steps that need the internet (P.4 to P.7) say so at the start. Each saves its result to a file, so a student without a connection can continue from a supplied copy.
- External links only to the official sites of these resources, their API documentation and PubMed or DOI records. Never to their tutorial pages.
