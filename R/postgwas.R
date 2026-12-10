# Helpers for module P (post-GWAS analysis).
# Steps P.4 to P.7 must also work for a reader who has only a list of variants and no course data, so this file
# needs nothing from R/guided.R or config.R. It uses the httr2 package (and jsonlite, which httr2 installs).
# Every function that queries a public service saves what it received, so the student can continue offline
# from a saved copy.

postgwas_require <- function() {
  missing <- c("httr2", "jsonlite")[!vapply(c("httr2", "jsonlite"), requireNamespace, logical(1), quietly = TRUE)]
  if (length(missing)) {
    stop("Module P needs the package(s) ", paste(missing, collapse = ", "), ". Install them with ",
      "install.packages(c(", paste0("'", missing, "'", collapse = ", "), ")) and run the chunk again.", call. = FALSE)
  }
  invisible(TRUE)
}

`%||%` <- function(a, b) if (is.null(a) || !length(a)) b else a

# Files of the full route (steps P.1 to P.3). The same list is in module_meta of lessons/module_P_post_gwas.Rmd:
# a test checks that they agree. data: under the course data folder. output: the student's saved files of the
# main path. Step P.4 and the steps after it need none of them.
postgwas_module_inputs <- list(
  checkpoint = "6.8", restart_step = "7.1",
  data = "array/sim2026_array_annotation.tsv",
  output = c("s5-7_state.pgen", "s5-7_state.pvar", "s5-7_state.psam", "s6-3_covariates.tsv",
    "s6-8_gwas_summary_statistics.tsv", "s7-5_clump.clumps"))

# The input check of module P, run by the first chunk of its notebook. It never stops, because a reader who
# only wants to annotate starts at step P.4 without course files. It needs only base R.
postgwas_check_module <- function() {
  if (!file.exists("R/postgwas.R")) {
    stop("Open GWAS_course.Rproj and run this notebook from the project root.", call. = FALSE)
  }
  if (requireNamespace("knitr", quietly = TRUE)) knitr::opts_knit$set(root.dir = normalizePath("."))
  packages <- c("httr2", "jsonlite")
  absent <- packages[!vapply(packages, requireNamespace, logical(1), quietly = TRUE)]
  if (length(absent)) {
    message("Step P.4 needs the package(s) ", paste(absent, collapse = ", "), ". Install them once with: ",
      "install.packages(c(", paste0("\"", absent, "\"", collapse = ", "), "))")
  }
  spec <- postgwas_module_inputs
  data_dir <- Sys.getenv("COURSE_DATA_DIR", unset = "data/course")
  output_dir <- Sys.getenv("COURSE_OUTPUT_DIR", unset = "results/guided")
  files <- c(file.path(data_dir, spec$data), file.path(output_dir, spec$output))
  missing <- files[!file.exists(files)]
  if (length(missing)) {
    message("Steps P.1 to P.3 need your files from modules 5 to 7, and these are missing: ",
      paste(missing, collapse = ", "), ". Finish module 7 first, or restart with restore_checkpoint(\"7.1\") ",
      "and run module 7 again. Step P.4 works without them: you can start there with your own variant list.")
  } else {
    cat("Module P input files are present.\n")
  }
  invisible(!length(missing))
}

# The path of a module P output file, in the same folder as the course outputs (results/guided by default).
# It does not load R/guided.R, so step P.4 works without the course files.
postgwas_output_path <- function(name) {
  file.path(Sys.getenv("COURSE_OUTPUT_DIR", unset = "results/guided"), name)
}

# Read a variant list: one variant per line, written either as an rsID (rs429358) or as GRCh38
# chromosome:position:reference:alternative (19:44908684:T:C). A "chr" prefix is accepted. Empty lines and
# lines that start with # are ignored. Positions are rewritten in one form (19:44908684:T:C), so that
# "chr19:44908684:t:c" and "19:44908684:T:C" count as the same variant. Returns a data frame with the
# variant as written in the table (input) and its type (rsid or position).
postgwas_read_variants <- function(path) {
  if (!file.exists(path)) stop("The variant list was not found: ", path, call. = FALSE)
  lines <- trimws(readLines(path, warn = FALSE, encoding = "UTF-8"))
  lines <- sub("^﻿", "", lines)
  lines <- lines[nzchar(lines) & !startsWith(lines, "#")]
  if (!length(lines)) stop("The variant list ", path, " has no variants.", call. = FALSE)
  is_rsid <- grepl("^rs[0-9]+$", lines, ignore.case = TRUE)
  chromosome <- "([1-9]|1[0-9]|2[0-2]|X|Y|MT)"
  is_position <- grepl(paste0("^(chr)?", chromosome, ":[1-9][0-9]*:[ACGT]+:[ACGT]+$"), lines, ignore.case = TRUE)
  bad <- lines[!is_rsid & !is_position]
  if (length(bad)) {
    stop("These lines are neither an rsID nor chromosome:position:reference:alternative: ",
      paste(utils::head(bad, 5), collapse = ", "), if (length(bad) > 5) paste0(" and ", length(bad) - 5, " more"),
      ". Use colons between chromosome, position and alleles, for example 19:44908684:T:C.", call. = FALSE)
  }
  lines <- ifelse(is_rsid, tolower(lines), toupper(sub("^chr", "", lines, ignore.case = TRUE)))
  if (anyDuplicated(lines)) message("Removed ", sum(duplicated(lines)), " repeated variant(s).")
  lines <- unique(lines)
  data.frame(input = lines, type = ifelse(startsWith(lines, "rs"), "rsid", "position"), stringsAsFactors = FALSE)
}

# chromosome:position:reference:alternative as the "region" input of Ensembl VEP: "19 44908684 . T C".
postgwas_vep_region <- function(x) {
  parts <- strsplit(x, ":", fixed = TRUE)
  vapply(parts, function(p) paste(p[1], p[2], ".", p[3], p[4]), character(1))
}

# The genome region that holds the reference allele, as Ensembl writes it: "19:44908684..44908684:1".
postgwas_reference_region <- function(x) {
  parts <- strsplit(x, ":", fixed = TRUE)
  vapply(parts, function(p) {
    start <- as.numeric(p[2])
    sprintf("%s:%.0f..%.0f:1", p[1], start, start + nchar(p[3]) - 1)
  }, character(1))
}

# Compare the reference alleles of the list with the GRCh38 sequence. `genome` holds the GRCh38 bases, in the
# same order as `positions`. Returns the variants that do not match, with the base that GRCh38 has.
postgwas_reference_mismatches <- function(positions, genome) {
  reference <- vapply(strsplit(positions, ":", fixed = TRUE), `[`, character(1), 3)
  wrong <- toupper(genome) != reference
  data.frame(input = positions[wrong], grch38 = toupper(genome[wrong]), stringsAsFactors = FALSE)
}

# The warning for reference alleles that do not match GRCh38. The usual reason is a position on GRCh37.
postgwas_reference_warning <- function(mismatches) {
  shown <- utils::head(mismatches, 5)
  paste0("The reference allele of ", nrow(mismatches), " variant(s) does not match the GRCh38 genome: ",
    paste0(shown$input, " (GRCh38 has ", shown$grch38, ")", collapse = ", "),
    if (nrow(mismatches) > 5) paste0(" and ", nrow(mismatches) - 5, " more"), ". ",
    "These variants were not annotated. Their positions may be on GRCh37: convert them to GRCh38 first ",
    "(step 2.6). Otherwise check the order of the alleles: reference first, then alternative.")
}

postgwas_ensembl <- "https://rest.ensembl.org"

postgwas_request <- function(path) {
  req <- httr2::request(paste0(postgwas_ensembl, path))
  # Ensembl allows 15 requests per second. Ten keeps a margin.
  req <- httr2::req_throttle(req, capacity = 10, fill_time_s = 1)
  req <- httr2::req_retry(req, max_tries = 4,
    is_transient = function(resp) httr2::resp_status(resp) %in% c(429, 500, 502, 503, 504))
  req <- httr2::req_headers(req, Accept = "application/json")
  httr2::req_user_agent(req, "GWAS practical course, module P")
}

# POST a JSON body to Ensembl and return the answer as text, exactly as it arrived.
postgwas_post <- function(path, body) {
  resp <- httr2::req_perform(httr2::req_body_json(postgwas_request(path), body))
  httr2::resp_body_string(resp)
}

# The GRCh38 bases at the positions of the list, from the Ensembl sequence service (50 regions per request).
postgwas_reference_bases <- function(positions) {
  regions <- postgwas_reference_region(positions)
  bases <- stats::setNames(rep(NA_character_, length(regions)), regions)
  for (first in seq(1, length(regions), by = 50)) {
    chunk <- unique(regions[first:min(first + 49, length(regions))])
    answer <- jsonlite::fromJSON(postgwas_post("/sequence/region/human", list(regions = as.list(chunk))),
      simplifyVector = FALSE)
    for (a in answer) bases[names(bases) == a$query] <- a$seq
  }
  unname(bases)
}

# The Ensembl release that answered, so that the results can be dated. /info/data answers {"releases":[116]}.
postgwas_ensembl_release <- function() {
  postgwas_require()
  resp <- httr2::req_perform(postgwas_request("/info/data"))
  releases <- unlist(httr2::resp_body_json(resp)$releases)
  if (!length(releases)) NA_integer_ else as.integer(max(releases))
}

# Options sent to VEP. Each one is explained in step P.4. Allele frequencies (gnomAD, 1000 Genomes) and ClinVar
# come with every answer, in the known variants at the same position: they need no option.
postgwas_vep_options <- function() {
  list(canonical = 1, pick_allele = 1, variant_class = 1, CADD = 1, AlphaMissense = 1)
}

# Send the variants to Ensembl VEP in blocks of at most 200 (the Ensembl limit). Returns the answers as JSON
# text, one piece per request, exactly as Ensembl sent them.
postgwas_vep_query <- function(variants, block = 200) {
  postgwas_require()
  pieces <- character()
  for (type in c("rsid", "position")) {
    values <- variants$input[variants$type == type]
    if (!length(values)) next
    if (type == "position") values <- postgwas_vep_region(values)
    endpoint <- if (type == "rsid") "/vep/human/id" else "/vep/human/region"
    field <- if (type == "rsid") "ids" else "variants"
    for (first in seq(1, length(values), by = block)) {
      chunk <- values[first:min(first + block - 1, length(values))]
      body <- c(stats::setNames(list(as.list(chunk)), field), postgwas_vep_options())
      pieces <- c(pieces, postgwas_post(endpoint, body))
    }
  }
  pieces
}

# Join the answers of several requests into one JSON array.
postgwas_join_json <- function(pieces) {
  inner <- sub("^\\s*\\[", "", sub("\\]\\s*$", "", pieces))
  paste0("[", paste(inner[nzchar(trimws(inner))], collapse = ","), "]")
}

postgwas_first <- function(x) if (is.null(x) || !length(x)) NA else x[[1]]

# The input as written in the variant list: VEP answers "19 44908684 . T C" for 19:44908684:T:C.
postgwas_input_name <- function(v) {
  input <- v$input %||% v$id
  if (grepl(" ", input, fixed = TRUE)) {
    p <- strsplit(input, " ", fixed = TRUE)[[1]]
    input <- paste(p[1], p[2], p[4], p[5], sep = ":")
  }
  input
}

# The frequency used to choose between alternative alleles: gnomAD genomes, then 1000 Genomes, then gnomAD exomes.
postgwas_main_frequency <- function(f) {
  if (!is.list(f)) return(NA_real_)
  as.numeric(f$gnomadg %||% f$af %||% f$gnomade %||% NA)
}

# One row per variant. For a position, the row describes its alternative allele. An rsID can have several
# alternative alleles: the row describes the most common one in gnomAD genomes (or 1000 Genomes), and the
# others are named in the column other_alleles.
postgwas_vep_row <- function(v) {
  input <- postgwas_input_name(v)
  alleles <- strsplit(v$allele_string %||% "", "/", fixed = TRUE)[[1]]
  alternatives <- alleles[-1]
  known <- Filter(function(c) !is.null(c$id) && grepl("^rs[0-9]+$", c$id), v$colocated_variants %||% list())
  if (grepl(" ", v$input %||% "", fixed = TRUE)) {
    # A position: its alternative allele is fixed. The known rsID must list the same allele.
    allele <- utils::tail(strsplit(v$input, " ", fixed = TRUE)[[1]], 1)
    known <- Filter(function(c) allele %in% strsplit(c$allele_string %||% "", "/", fixed = TRUE)[[1]], known)
  } else {
    same <- Filter(function(c) identical(c$id, v$id), known)
    if (length(same)) known <- same
    frequencies <- postgwas_first(known)$frequencies %||% list()
    common <- vapply(alternatives, function(a) postgwas_main_frequency(frequencies[[a]]), numeric(1))
    allele <- if (length(alternatives) > 1 && any(!is.na(common))) alternatives[which.max(common)] else alternatives[1]
  }
  known <- postgwas_first(known)
  if (!is.list(known)) known <- list()
  blocks <- Filter(function(tc) identical(tc$variant_allele, allele), v$transcript_consequences %||% list())
  tc <- postgwas_first(blocks)
  if (!is.list(tc)) tc <- list()
  # A variant outside every transcript has an intergenic consequence instead.
  intergenic <- postgwas_first(Filter(function(x) identical(x$variant_allele, allele), v$intergenic_consequences %||% list()))
  terms <- unlist(tc$consequence_terms %||% if (is.list(intergenic)) intergenic$consequence_terms)
  freq <- known$frequencies[[allele]] %||% list()
  clinvar <- strsplit(known$clin_sig_allele %||% "", ";", fixed = TRUE)[[1]]
  clinvar <- sub("^[^:]*:", "", clinvar[startsWith(clinvar, paste0(allele, ":"))])
  data.frame(
    input = input,
    rsid = known$id %||% NA,
    chromosome = v$seq_region_name %||% NA, position = v$start %||% NA,
    reference = alleles[1] %||% NA, allele = allele %||% NA,
    other_alleles = if (length(setdiff(alternatives, allele))) paste(setdiff(alternatives, allele), collapse = ",") else NA,
    variant_class = v$variant_class %||% NA,
    gene = tc$gene_symbol %||% NA, gene_id = tc$gene_id %||% NA, transcript = tc$transcript_id %||% NA,
    canonical = identical(as.integer(tc$canonical %||% 0L), 1L),
    consequence = if (length(terms)) paste(terms, collapse = ",") else NA,
    impact = tc$impact %||% if (is.list(intergenic)) intergenic$impact else NA,
    amino_acids = tc$amino_acids %||% NA,
    cadd_phred = tc$cadd_phred %||% if (is.list(intergenic)) intergenic$cadd_phred else NA,
    alphamissense_score = postgwas_first(tc$alphamissense$am_pathogenicity),
    alphamissense_class = postgwas_first(tc$alphamissense$am_class),
    af_gnomad_genomes = freq$gnomadg %||% NA, af_gnomad_exomes = freq$gnomade %||% NA,
    af_1000g_eur = freq$eur %||% NA, af_1000g_all = freq$af %||% NA,
    clinvar = if (length(clinvar)) paste(unique(clinvar), collapse = ",") else NA,
    stringsAsFactors = FALSE)
}

# One row per variant, from the parsed VEP answers (a list, as jsonlite::fromJSON(simplifyVector = FALSE) gives).
postgwas_vep_table <- function(answers) {
  if (!length(answers)) stop("The VEP answer has no variants.", call. = FALSE)
  do.call(rbind, lapply(answers, postgwas_vep_row))
}

postgwas_write_table <- function(table, path) {
  old <- options(OutDec = ".", scipen = 100)
  on.exit(options(old))
  utils::write.table(table, path, sep = "\t", quote = FALSE, row.names = FALSE, na = "", dec = ".",
    fileEncoding = "UTF-8")
}

# Step P.4: annotate a variant list with Ensembl VEP. Saves <out_prefix>.json (what Ensembl sent back),
# <out_prefix>.tsv (one row per variant) and <out_prefix>_release.txt (the Ensembl release).
annotate_vep <- function(variant_file, out_prefix) {
  postgwas_require()
  variants <- postgwas_read_variants(variant_file)
  message("Read ", nrow(variants), " variant(s). This step needs an internet connection.")
  positions <- variants$input[variants$type == "position"]
  if (length(positions)) {
    message("Checking the reference alleles against GRCh38.")
    mismatches <- postgwas_reference_mismatches(positions, postgwas_reference_bases(positions))
    if (nrow(mismatches)) {
      warning(postgwas_reference_warning(mismatches), call. = FALSE)
      variants <- variants[!variants$input %in% mismatches$input, , drop = FALSE]
      if (!nrow(variants)) stop("No variant is left to annotate.", call. = FALSE)
    }
  }
  message("Sending ", nrow(variants), " variant(s) to Ensembl VEP.")
  json <- postgwas_join_json(postgwas_vep_query(variants))
  release <- postgwas_ensembl_release()
  dir.create(dirname(out_prefix), recursive = TRUE, showWarnings = FALSE)
  writeLines(json, paste0(out_prefix, ".json"), useBytes = TRUE)
  table <- postgwas_vep_table(jsonlite::fromJSON(json, simplifyVector = FALSE))
  table <- table[order(match(table$input, variants$input)), , drop = FALSE]
  rownames(table) <- NULL
  postgwas_write_table(table, paste0(out_prefix, ".tsv"))
  writeLines(c(paste("Ensembl release", release), paste("Date", format(Sys.Date(), "%Y-%m-%d")),
    "Genome build GRCh38"), paste0(out_prefix, "_release.txt"))
  missing <- setdiff(variants$input, table$input)
  if (length(missing)) message("Ensembl returned no annotation for: ", paste(missing, collapse = ", "),
    ". An rsID may be unknown or merged into another one.")
  several <- table$input[startsWith(table$input, "rs") & !is.na(table$other_alleles)]
  if (length(several)) message("These rsIDs have more than one alternative allele: ", paste(several, collapse = ", "),
    ". Each row describes the most common one (column allele). The others are in other_alleles.")
  message("Annotated ", nrow(table), " variant(s) with Ensembl release ", release, ".")
  invisible(table)
}

# Rebuild the table from a saved VEP answer (<out_prefix>.json), without the internet.
read_vep_json <- function(path) {
  postgwas_require()
  if (!file.exists(path)) stop("The saved VEP answer was not found: ", path, call. = FALSE)
  postgwas_vep_table(jsonlite::fromJSON(paste(readLines(path, warn = FALSE, encoding = "UTF-8"), collapse = "\n"),
    simplifyVector = FALSE))
}

# Read a saved annotation table, for example the supplied copy when there is no internet connection.
read_vep_table <- function(path) {
  if (!file.exists(path)) stop("The annotation table was not found: ", path, call. = FALSE)
  utils::read.delim(path, sep = "\t", quote = "", stringsAsFactors = FALSE, na.strings = "",
    fileEncoding = "UTF-8", colClasses = c(position = "numeric", chromosome = "character"))
}

# A short view of the annotation table for the Console: the most useful columns, with at most `clinvar_classes`
# ClinVar classes per variant and the number of the others. The saved table keeps every class.
vep_view <- function(table, clinvar_classes = 3L) {
  columns <- c("input", "allele", "gene", "consequence", "impact", "cadd_phred", "alphamissense_class",
    "af_gnomad_genomes", "clinvar")
  view <- table[, columns]
  classes <- strsplit(ifelse(is.na(view$clinvar), "", view$clinvar), ",", fixed = TRUE)
  view$clinvar <- vapply(classes, function(x) {
    if (!length(x)) return(NA_character_)
    shown <- paste(utils::head(x, clinvar_classes), collapse = ",")
    if (length(x) > clinvar_classes) paste0(shown, " (+", length(x) - clinvar_classes, " more)") else shown
  }, character(1))
  view
}
