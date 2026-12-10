# Offline checks for the module P helpers (R/postgwas.R): reading variant lists, the GRCh38 reference check and
# the flattening of a saved Ensembl VEP answer. The fixture is a public VEP answer (Ensembl release 116, GRCh38)
# for public variants, trimmed to the fields that the helpers read. No course data and no network are used.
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
    identical(apoe$af_gnomad_genomes, 0.1574), identical(apoe$af_1000g_eur, 0.1551),
    identical(strsplit(apoe$clinvar, ",", fixed = TRUE)[[1L]], clinvar_c)
  )

  tcf7l2 <- annotations[2L, ]
  stopifnot(
    identical(tcf7l2$allele, "T"), identical(tcf7l2$other_alleles, "G"), identical(tcf7l2$gene, "TCF7L2"),
    identical(tcf7l2$consequence, "intron_variant"), identical(tcf7l2$af_gnomad_genomes, 0.274),
    identical(tcf7l2$clinvar, "risk_factor")
  )

  apoe_position <- annotations[4L, ]
  stopifnot(
    identical(apoe_position$rsid, "rs429358"), identical(apoe_position$gene, apoe$gene),
    identical(apoe_position$cadd_phred, apoe$cadd_phred),
    identical(apoe_position$alphamissense_score, apoe$alphamissense_score),
    identical(apoe_position$alphamissense_class, apoe$alphamissense_class)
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
  stopifnot(identical(view$clinvar, c("p,q,r (+2 more)", "risk_factor", NA_character_)), nrow(view) == 3L,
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
  cat("Post-GWAS helper tests passed offline.\n")
})
