# Module P: post-GWAS analysis (plan)

Status: outline approved by the author on 10 December 2026, including a separate annotation-only route. No lesson code yet.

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
| P.8 | What comes next (reading only) | Colocalisation, Mendelian randomisation, polygenic scores, heritability (LD score regression). Theory and PubMed references, no code: the course cohort is too small for these methods. | none |
| P.9 | Reporting the loci | A final locus table in the style of a paper, with the relevant STREGA items. | R |

## Resource status checked on 10 December 2026

- PhenoScanner: unavailable since at least 2024. Not used. GWAS Catalog and Open Targets cover its role.
- Open Targets Genetics: retired and merged into Open Targets Platform. Use the Platform.
- HaploReg v4.2 (2023): online, but based on hg19, and the site warns that parts may not work. Listed in the P.7 table with its citation, without exercises.
- SNPnexus: 2025 update available, GRCh38.

## Open questions for the author

1. In the simulator, does each strong locus have one causal variant or more? This decides what P.2 and P.3 can show.
2. Keep MAGMA (gene-based tests) out of the module? Proposed: out, mention in P.8.

## Rules that apply

- Steps that need the internet (P.4 to P.7) say so at the start. Each saves its result to a file, so a student without a connection can continue from a supplied copy.
- External links only to the official sites of these resources, their API documentation and PubMed or DOI records. Never to their tutorial pages.
