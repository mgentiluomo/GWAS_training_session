# Offline checks for the module P helpers (R/postgwas.R): variant lists, the GRCh38 reference check and the
# processing of saved public service answers. The answers are trimmed to the fields that the helpers read.
# No course data or network access is needed.
source("R/postgwas.R")

local({
  expect_error <- function(expr, pattern) {
    error <- tryCatch({
      force(expr)
      ""
    }, error = conditionMessage)
    stopifnot(grepl(pattern, error, fixed = TRUE))
    invisible(error)
  }
  root <- tempfile("postgwas-tests-")
  dir.create(root)
  old <- options("OutDec", "scipen")
  on.exit({
    options(old)
    unlink(root, recursive = TRUE)
  })
  variant_path <- file.path(root, "variants.txt")

  # Include a UTF-8 BOM and CRLF line endings.
  variant_lines <- c("RS429358", "# Variant list", "", "chr19:44908684:t:c",
    "1:1000:AT:A", "chrx:100:C:G", "chrmt:200:G:A")
  writeBin(c(as.raw(c(0xEF, 0xBB, 0xBF)),
    charToRaw(paste0(paste(variant_lines, collapse = "\r\n"), "\r\n"))), variant_path)
  variants <- postgwas_read_variants(variant_path)
  stopifnot(
    identical(variants$input, c("rs429358", "19:44908684:T:C", "1:1000:AT:A", "X:100:C:G", "MT:200:G:A")),
    identical(variants$type, c("rsid", rep("position", 4L)))
  )

  writeLines(c("19:44908684:T:C", "chr19:44908684:T:C", "rs429358", "rs429358"), variant_path)
  messages <- character()
  variants <- withCallingHandlers(postgwas_read_variants(variant_path), message = function(m) {
    messages <<- c(messages, trimws(conditionMessage(m)))
    invokeRestart("muffleMessage")
  })
  stopifnot(
    identical(variants$input, c("19:44908684:T:C", "rs429358")),
    identical(variants$type, c("position", "rsid")),
    identical(messages, "Removed 2 repeated variant(s).")
  )

  bad_lines <- c("19 44908684 T C", "23:100:T:C", "19:0:T:C", "19:100:T:N", "rs12a")
  bad_format <- "neither an rsID nor chromosome:position:reference:alternative"
  for (line in bad_lines) {
    writeLines(line, variant_path)
    expect_error(postgwas_read_variants(variant_path), bad_format)
  }
  writeLines(c(bad_lines, "bad-six", "bad-seven"), variant_path)
  error <- expect_error(postgwas_read_variants(variant_path), bad_format)
  stopifnot(
    grepl(paste0(paste(bad_lines, collapse = ", "), " and 2 more."), error, fixed = TRUE),
    !any(vapply(c("bad-six", "bad-seven"), grepl, logical(1), x = error, fixed = TRUE))
  )
  expect_error(postgwas_read_variants(file.path(root, "missing.txt")), "The variant list was not found")
  writeLines(c("# Variant list", "  # No entries"), variant_path)
  expect_error(postgwas_read_variants(variant_path), "has no variants")

  # Check reference regions and mismatch messages with supplied bases.
  stopifnot(identical(
    postgwas_reference_region(c("19:44908684:T:C", "1:1000:AT:A", "2:100000000:A:G")),
    c("19:44908684..44908684:1", "1:1000..1001:1", "2:100000000..100000000:1")
  ))
  mismatches <- postgwas_reference_mismatches(c("19:44908684:T:C", "19:45411941:T:C"), c("T", "c"))
  stopifnot(identical(mismatches, data.frame(input = "19:45411941:T:C", grch38 = "C")))
  warning_text <- postgwas_reference_warning(mismatches)
  warning_fragments <- c("does not match the GRCh38 genome", "19:45411941:T:C (GRCh38 has C)",
    "may be on GRCh37", "step 2.6")
  stopifnot(all(vapply(warning_fragments, grepl, logical(1), x = warning_text, fixed = TRUE)))

  positions <- paste0("19:", seq_len(7L), ":T:C")
  mismatches <- postgwas_reference_mismatches(positions, rep("C", 7L))
  warning_text <- postgwas_reference_warning(mismatches)
  shown <- vapply(positions, grepl, logical(1), x = warning_text, fixed = TRUE, USE.NAMES = FALSE)
  stopifnot(identical(shown, c(rep(TRUE, 5L), FALSE, FALSE)),
    grepl("and 2 more", warning_text, fixed = TRUE))

  stopifnot(identical(postgwas_vep_region("19:44908684:T:C"), "19 44908684 . T C"))
  joined <- postgwas_join_json(c('[{"a":1}]', "[]", '[{"a":2}]'))
  stopifnot(identical(jsonlite::fromJSON(joined, simplifyVector = FALSE),
    list(list(a = 1L), list(a = 2L))))

  # Flatten the saved Ensembl VEP answer offline.
  annotations <- read_vep_json("scripts/tests/fixtures/vep_public_example.json")
  stopifnot(
    nrow(annotations) == 5L,
    identical(annotations$input, c("rs429358", "rs7903146", "rs10811661", "19:44908684:T:C", "13:58000000:A:G"))
  )
  apoe <- annotations[1L, ]
  clinvar_c <- c("pathogenic", "drug_response", "not_provided", "risk_factor", "uncertain_significance",
    "conflicting_classifications_of_pathogenicity", "likely_pathogenic", "benign",
    "pathogenic/established_risk_allele", "association")
  stopifnot(
    identical(apoe$rsid, "rs429358"), identical(apoe$allele, "C"), identical(apoe$gene, "APOE"),
    identical(apoe$consequence, "missense_variant"), identical(apoe$impact, "MODERATE"), isTRUE(apoe$canonical),
    identical(apoe$cadd_phred, 16.6), identical(apoe$alphamissense_class, "likely_benign"),
    identical(apoe$revel, 0.229),
    identical(apoe$af_gnomad_genomes, 0.1574), identical(apoe$af_1000g_eur, 0.1551),
    identical(strsplit(apoe$clinvar, ",", fixed = TRUE)[[1L]], clinvar_c)
  )

  tcf7l2 <- annotations[2L, ]
  stopifnot(
    identical(tcf7l2$allele, "T"), identical(tcf7l2$other_alleles, "G"), identical(tcf7l2$gene, "TCF7L2"),
    identical(tcf7l2$consequence, "intron_variant"), identical(tcf7l2$af_gnomad_genomes, 0.274),
    identical(tcf7l2$clinvar, "risk_factor"), is.na(tcf7l2$revel)
  )

  apoe_position <- annotations[4L, ]
  stopifnot(
    identical(apoe_position$rsid, "rs429358"), identical(apoe_position$gene, apoe$gene),
    identical(apoe_position$cadd_phred, apoe$cadd_phred),
    identical(apoe_position$alphamissense_score, apoe$alphamissense_score),
    identical(apoe_position$alphamissense_class, apoe$alphamissense_class),
    identical(apoe_position$revel, apoe$revel)
  )

  frequency_columns <- c("af_gnomad_genomes", "af_gnomad_exomes", "af_1000g_eur", "af_1000g_all")
  intergenic <- annotations[5L, ]
  stopifnot(
    is.na(intergenic$gene), identical(intergenic$consequence, "intergenic_variant"),
    identical(intergenic$impact, "MODIFIER"), identical(intergenic$cadd_phred, 3.201),
    is.na(intergenic$rsid), all(is.na(intergenic[frequency_columns]))
  )

  # Check text formatting and read-back with a decimal comma.
  options(OutDec = ",", scipen = -9)
  table_path <- file.path(root, "annotations.tsv")
  postgwas_write_table(annotations, table_path)
  lines <- readLines(table_path)
  fields <- strsplit(lines[-1L], "\t", fixed = TRUE)
  positions <- vapply(fields, `[`, character(1), match("position", names(annotations)))
  stopifnot(
    identical(positions, c("44908684", "112998590", "22134095", "44908684", "58000000")),
    grepl("\t16.6\t", lines[2L], fixed = TRUE),
    grepl("\t0.1574\t", lines[2L], fixed = TRUE)
  )
  saved <- read_vep_table(table_path)
  stopifnot(
    nrow(saved) == nrow(annotations),
    is.numeric(saved$position), all(saved$position == annotations$position),
    identical(saved$chromosome, annotations$chromosome),
    identical(saved$cadd_phred, annotations$cadd_phred),
    identical(saved$af_gnomad_genomes, annotations$af_gnomad_genomes),
    is.na(saved$rsid[5L]), is.na(saved$gene[5L]), is.na(saved$other_alleles[1L]), is.na(annotations$other_alleles[1L]),
    all(is.na(saved[5L, frequency_columns]))
  )

  expect_error(postgwas_vep_table(list()), "The VEP answer has no variants.")

  # The Console view keeps one row per variant and shortens long ClinVar lists, not the saved table.
  long <- data.frame(input = c("a", "b", "c"), allele = "C", gene = "G", consequence = "x", impact = "LOW",
    cadd_phred = 1, alphamissense_class = NA, af_gnomad_genomes = 0.1,
    clinvar = c("p,q,r,s,t", "risk_factor", NA), stringsAsFactors = FALSE)
  view <- vep_view(long)
  # `long` has no revel column, like a table saved before REVEL was added: the view shows it as empty.
  stopifnot(identical(view$clinvar, c("p,q,r (+2 more)", "risk_factor", NA_character_)), nrow(view) == 3L,
    "revel" %in% names(view), all(is.na(view$revel)),
    identical(long$clinvar[1L], "p,q,r,s,t"))

  # The notebook check chunk and the module_meta of the lesson must list the same input files.
  lesson <- readLines("lessons/module_P_post_gwas.Rmd", warn = FALSE, encoding = "UTF-8")
  meta <- jsonlite::fromJSON(sub("^<!-- module_meta: (.*) -->$", "\\1", grep("^<!-- module_meta:", lesson, value = TRUE)))
  files <- meta$prerequisites$files
  stopifnot(
    identical(meta$prerequisites$checkpoint, postgwas_module_inputs$checkpoint),
    identical(meta$prerequisites$restart_step, postgwas_module_inputs$restart_step),
    setequal(files$path[files$base == "output"], postgwas_module_inputs$output),
    setequal(files$path[files$base == "data"], postgwas_module_inputs$data)
  )

  # Match the saved service answers from 10 December 2026 to their P.4 annotation table.
  # A decimal comma, as on many student computers, must not change any text the helpers write.
  options(OutDec = ",", scipen = 0)
  fixture <- function(name) file.path("scripts", "tests", "fixtures", paste0(name, "_public_example.json"))
  fixture_json <- function(name) jsonlite::fromJSON(fixture(name), simplifyVector = FALSE)
  vep_path <- file.path("scripts", "tests", "fixtures", "vep_public_example_table.tsv")
  vep <- read_vep_table(vep_path)
  annotated <- postgwas_annotated_variants(vep)
  inputs <- c("rs429358", "rs7903146", "19:44908684:T:C")
  gtex_ids <- c("chr19_44908684_T_C_b38", "chr10_112998590_C_T_b38", "chr19_44908684_T_C_b38")
  target_ids <- c("19_44908684_T_C", "10_112998590_C_T", "19_44908684_T_C")
  non_snv <- vep[1L, ]
  non_snv$allele <- "CC"
  indel <- postgwas_annotated_variants(non_snv)
  stopifnot(
    identical(annotated$input, inputs), all(annotated$snv),
    identical(annotated$gtex_id, gtex_ids), identical(annotated$open_targets_id, target_ids),
    identical(indel$snv, FALSE), is.na(indel$gtex_id), is.na(indel$open_targets_id)
  )

  regulome_answers <- fixture_json("regulomedb")
  regulome <- regulomedb_table(regulome_answers, annotated)
  stopifnot(
    identical(regulome$input, inputs),
    identical(regulome$regulome_rank, rep("1f", 3L)),
    identical(regulome$regulome_probability, rep(0.55436, 3L)),
    all(regulome$tf_binding), all(regulome$chromatin_accessibility),
    !any(regulome$footprint), !any(regulome$motif), all(regulome$qtl),
    identical(read_regulomedb_json(fixture("regulomedb"), vep_path), regulome)
  )

  # The real alleles share a rank. Give the first competing allele a different rank to make selection visible.
  apoe_records <- Filter(function(record) record$chrom == "chr19", regulome_answers[[1L]]$variants)
  stopifnot(identical(apoe_records[[1L]]$alt, "A"), identical(annotated$allele[1L], "C"))
  apoe_records[[1L]]$regulome_score$ranking <- "7"
  regulome_partial <- regulomedb_table(list(list(variants = apoe_records)), annotated)
  stopifnot(
    identical(regulome_partial$input, inputs),
    identical(regulome_partial$regulome_rank, c("1f", NA_character_, "1f")),
    is.na(regulome_partial$regulome_probability[2L])
  )

  gtex <- gtex_table(fixture_json("gtex"), annotated)
  eqtl_columns <- setdiff(names(gtex), "input")
  stopifnot(
    identical(gtex$input, rep(inputs, c(4L, 2L, 4L))),
    identical(gtex$gtex_variant_id, rep(gtex_ids, c(4L, 2L, 4L))),
    identical(order(match(gtex$input, inputs), gtex$p_value), seq_len(nrow(gtex))),
    identical(as.list(gtex[gtex$input == inputs[1L], eqtl_columns]),
      as.list(gtex[gtex$input == inputs[3L], eqtl_columns])),
    identical(gtex$gene[1L], "APOC1"), identical(gtex$tissue[1L], "Adrenal_Gland"),
    isTRUE(all.equal(gtex$nes[1L], -0.337916046380997)),
    identical(read_gtex_json(fixture("gtex"), vep_path), gtex)
  )

  regulatory <- regulatory_summary(regulome, gtex)
  regulatory_partial <- regulatory_summary(regulome_partial, gtex[gtex$input != inputs[2L], ])
  stopifnot(
    identical(regulatory$input, inputs), identical(regulatory$regulome_rank, regulome$regulome_rank),
    identical(regulatory$regulome_probability, regulome$regulome_probability),
    identical(regulatory$eqtls, c(4L, 2L, 4L)), identical(regulatory$eqtl_tissues, c(4L, 2L, 4L)),
    identical(regulatory$eqtl_genes, c("APOC1,ZNF227,APOE", "TCF7L2", "APOC1,ZNF227,APOE")),
    identical(regulatory$strongest_eqtl[1L], "APOC1 in Adrenal_Gland (p 5.2e-06)"),
    regulatory_partial$eqtls[2L] == 0L, regulatory_partial$eqtl_tissues[2L] == 0L,
    is.na(regulatory_partial$eqtl_genes[2L]), is.na(regulatory_partial$strongest_eqtl[2L])
  )

  catalog_answers <- fixture_json("gwas_catalog")
  catalog <- gwas_catalog_table(catalog_answers)
  no_hits <- catalog_answers[2L]
  no_hits[[1L]]$associations$`_embedded`$associations <- list()
  no_hits[[1L]]$associations$page$totalElements <- 0L
  empty_catalog <- gwas_catalog_table(no_hits)
  stopifnot(
    identical(catalog$input, rep(inputs, each = 2L)),
    identical(catalog$associations_total, rep(c(1468L, 353L, 1468L), each = 2L)),
    identical(catalog$p_value, c("1e-5698", "3e-5557", "3e-1315", "3e-695", "1e-5698", "3e-5557")),
    identical(catalog$pubmed_id, c("42951976", "42951976", "38374256", "32541925", "42951976", "42951976")),
    nrow(empty_catalog) == 0L,
    identical(names(empty_catalog), c("input", "rsid", "associations_total", "trait", "reported_trait",
      "p_value", "effect_allele", "study", "pubmed_id", "first_author")),
    identical(read_gwas_catalog_json(fixture("gwas_catalog")), catalog)
  )

  nearby <- gwas_catalog_nearby_table(catalog_answers, annotated)
  stopifnot(
    identical(nearby$input, rep(inputs, each = 2L)),
    identical(nearby$nearby_rsid, c("rs769455", "rs7412", "rs78025551", "rs4267006", "rs769455", "rs7412")),
    identical(nearby$distance, c(99, 138, -393, 430, 99, 138)),
    identical(nearby$distance, nearby$position - annotated$position[match(nearby$input, inputs)])
  )

  target_answers <- fixture_json("open_targets")
  targets <- open_targets_table(target_answers)
  absent_target <- target_answers
  absent_target[[2L]]$data["variant"] <- list(NULL)
  targets_partial <- open_targets_table(absent_target)
  stopifnot(
    identical(targets$input, rep(inputs, each = 3L)),
    identical(targets$open_targets_id, rep(target_ids, each = 3L)),
    identical(targets$credible_sets_total, rep(c(1833L, 879L, 1833L), each = 3L)),
    identical(targets$p_value[1L], "9.99e-10"), identical(targets$posterior_probability[1L], 1),
    identical(targets_partial$input, rep(inputs[c(1L, 3L)], each = 3L)),
    identical(read_open_targets_json(fixture("open_targets")), targets)
  )

  # A minority gene in the first row makes the frequency check distinguishable from taking the first gene.
  mixed_targets <- targets
  mixed_targets$top_l2g_gene[1L] <- "TCF7L2"
  known <- known_summary(vep, catalog, nearby, mixed_targets)
  known_partial <- known_summary(vep, empty_catalog, nearby[nearby$input != inputs[2L], ], targets_partial)
  stopifnot(
    identical(known$input, inputs),
    identical(known$catalog_associations, c(1468L, 353L, 1468L)),
    identical(known$catalog_nearby, rep(2L, 3L)),
    identical(known$credible_sets, c(1833L, 879L, 1833L)),
    identical(known$most_frequent_l2g_gene, c("APOE", "TCF7L2", "APOE")),
    known_partial$catalog_associations[2L] == 0L, known_partial$catalog_nearby[2L] == 0L,
    known_partial$credible_sets[2L] == 0L, is.na(known_partial$most_frequent_l2g_gene[2L])
  )
  # A saved table reads back with the same values, and chromosomes stay text.
  saved <- tempfile(fileext = ".tsv")
  postgwas_write_table(regulome, saved)
  reread <- read_postgwas_table(saved)
  stopifnot(
    is.character(reread$chromosome), identical(reread$regulome_rank, regulome$regulome_rank),
    identical(reread$regulome_probability, regulome$regulome_probability), identical(reread$input, inputs)
  )
  unlink(saved)
  # Step P.7: the upload file lists each distinct single-letter variant once, sorted, on GRCh38.
  vcf <- tempfile(fileext = ".vcf")
  written <- suppressMessages(write_upload_vcf(vep_path, vcf))
  vcf_lines <- readLines(vcf)
  stopifnot(
    identical(vcf_lines[1:2], c("##fileformat=VCFv4.2", "##reference=GRCh38")),
    identical(vcf_lines[-(1:3)], c("10\t112998590\trs7903146\tC\tT\t.\t.\t.", "19\t44908684\trs429358\tT\tC\t.\t.\t.")),
    nrow(written) == 2L
  )
  unlink(vcf)

  # Step P.9: one row per locus; the odds ratio interval is exp(beta +/- 1.96 SE) and keeps trailing zeros.
  loci <- data.frame(locus = c("A", "B"), lead = c("19:44908684:T:C", "1:1000:G:A"), rsid = c("rs429358", NA),
    stringsAsFactors = FALSE)
  stats <- data.frame(variant_id = c("19:44908684:T:C", "1:1000:G:A"), effect_allele = c("C", "A"),
    odds_ratio = c(1.5, 1.2), beta = c(log(1.5), log(1.2)), standard_error = c(0.05, 0.1),
    p_value = c(3.2e-16, 0.07), stringsAsFactors = FALSE)
  sets <- data.frame(locus = c("A", "A", "A", "B"), stringsAsFactors = FALSE)
  report <- locus_report(loci, stats, sets, vep, regulatory, known)
  stopifnot(
    identical(report$odds_ratio_95ci[1L], "1.50 (1.36 to 1.65)"), identical(report$p_value[1L], "3.2e-16"),
    identical(report$credible_set_size, c(3L, 1L)), identical(report$effect_allele, c("C", "A")),
    identical(report$gene_and_consequence[1L], "APOE: missense_variant"),
    startsWith(report$regulatory_evidence[1L], "RegulomeDB 1f (score 0.554); 4 GTEx eQTLs, strongest APOC1"),
    grepl("1468 GWAS Catalog associations", report$known_associations[1L], fixed = TRUE),
    grepl("most often L2G APOE", report$known_associations[1L], fixed = TRUE),
    identical(report$regulatory_evidence[2L], "not annotated"), identical(report$known_associations[2L], "not annotated")
  )
  # Step P.9: the nearest protein-coding gene, from a saved Ensembl overlap answer trimmed to three genes.
  overlap_path <- file.path("scripts", "tests", "fixtures", "ensembl_overlap_public_example.json")
  nearest <- read_nearest_gene_json(overlap_path, vep_path)
  stopifnot(
    identical(nearest$input, inputs), identical(nearest$nearest_gene, c("APOE", "TCF7L2", "APOE")),
    identical(nearest$distance, c(0, 0, 0)), identical(nearest$protein_coding_genes, c(3L, 2L, 3L)),
    identical(nearest$window, rep(500000, 3L))
  )
  overlap <- jsonlite::fromJSON(overlap_path, simplifyVector = FALSE)
  names(overlap) <- vapply(overlap, function(a) a$input, character(1))
  # Move the TCF7L2 variant upstream of the gene: TCF7L2 starts 50,015 bp away, VTI1A ends 81,103 bp away.
  moved <- data.frame(input = c("rs7903146", "rs429358"), rsid = c("rs7903146", "rs429358"),
    chromosome = c("10", "19"), position = c(112900000, 44908684), stringsAsFactors = FALSE)
  overlap$rs429358$genes <- list()
  moved_nearest <- nearest_gene_table(overlap, moved)
  stopifnot(
    identical(moved_nearest$nearest_gene, c("TCF7L2", NA)), identical(moved_nearest$distance, c(50015, NA)),
    identical(moved_nearest$protein_coding_genes, c(2L, 0L))
  )
  near_loci <- data.frame(locus = c("A", "B", "C"), lead = c("rs7903146", "rs429358", "19:44908684:T:C"),
    rsid = c("rs7903146", "rs429358", "rs429358"), stringsAsFactors = FALSE)
  near_stats <- data.frame(variant_id = near_loci$lead, effect_allele = "T", odds_ratio = 1.5, beta = log(1.5),
    standard_error = 0.05, p_value = 1e-10, stringsAsFactors = FALSE)
  near_report <- locus_report(near_loci, near_stats, sets, vep, regulatory, known,
    rbind(moved_nearest, nearest[nearest$input == "19:44908684:T:C", ]))
  stopifnot(identical(near_report$nearest_protein_coding_gene,
    c("TCF7L2 (50,015 bp)", "none within 500,000 bp", "APOE (inside the gene)")))
  # Step P.5: ENCODE-rE2G links, from three real rows of the liver file (ENCFF441ZFG) saved on 11 December 2026.
  e2g_bed <- read_e2g_bed(file.path("scripts", "tests", "fixtures", "encode_e2g_public_example.bed"))
  stopifnot(identical(names(e2g_bed)[1:3], c("chr", "start", "end")), nrow(e2g_bed) == 3L)
  # BED counts from 0: the element 44908605-44909356 covers positions 44908606 to 44909356.
  e2g_variants <- data.frame(input = c("rs429358", "start", "end", "rs7903146"),
    rsid = c("rs429358", NA, NA, "rs7903146"), chromosome = c("19", "19", "19", "10"),
    position = c(44908684, 44908605, 44909356, 112998590), stringsAsFactors = FALSE)
  e2g <- e2g_links(e2g_bed, e2g_variants, "liver", "ENCSR845CMR", "ENCFF441ZFG")
  stopifnot(
    identical(sort(unique(e2g$input)), c("end", "rs429358")),
    identical(sort(e2g$target_gene[e2g$input == "rs429358"]), c("APOC1", "APOE")),
    identical(e2g$distance_to_tss[e2g$target_gene == "APOE" & e2g$input == "rs429358"], 3232.5),
    all(e2g$biosample == "liver"), all(e2g$file == "ENCFF441ZFG"),
    nrow(e2g_links(e2g_bed, e2g_variants[4L, ], "liver", "A", "F")) == 0L
  )
  e2g_vep <- data.frame(input = c("rs429358", "rs7903146"), rsid = c("rs429358", "rs7903146"),
    gene = c("APOE", "TCF7L2"), stringsAsFactors = FALSE)
  e2g_sum <- e2g_summary(e2g_vep, e2g)
  stopifnot(identical(e2g_sum$e2g_links, c(2L, 0L)), identical(e2g_sum$e2g_genes, c("APOC1,APOE", NA)),
    identical(e2g_sum$strongest_link, c("APOC1 in liver (score 0.75)", NA)))
  stopifnot(identical(nrow(postgwas_e2g_biosamples()), 5L), all(grepl("^ENCSR", postgwas_e2g_biosamples()$annotation)))
  options(OutDec = ".")
  cat("Post-GWAS helper tests passed offline.\n")
})
