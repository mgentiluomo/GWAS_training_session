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
  list(canonical = 1, pick_allele = 1, variant_class = 1, CADD = 1, AlphaMissense = 1, REVEL = 1)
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
    revel = postgwas_first(tc$revel),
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
    "revel", "af_gnomad_genomes", "clinvar")
  # A table saved before REVEL was added has no revel column: show it as empty.
  if (!"revel" %in% names(table)) table$revel <- rep(NA_real_, nrow(table))
  view <- table[, columns]
  classes <- strsplit(ifelse(is.na(view$clinvar), "", view$clinvar), ",", fixed = TRUE)
  view$clinvar <- vapply(classes, function(x) {
    if (!length(x)) return(NA_character_)
    shown <- paste(utils::head(x, clinvar_classes), collapse = ",")
    if (length(x) > clinvar_classes) paste0(shown, " (+", length(x) - clinvar_classes, " more)") else shown
  }, character(1))
  view
}

# ---------------------------------------------------------------------------------------------------------------
# Steps P.5 and P.6: regulatory evidence, eQTLs, known associations and target genes.
# Each function reads the table of step P.4 (sP-4_vep.tsv), which already holds the GRCh38 position, the
# reference allele and the allele of every variant. It saves the raw answer (.json), a flat table (.tsv) and the
# release or date of the data (_release.txt), like annotate_vep().

# The services, their addresses and how fast we may ask. The GWAS Catalog allows 100 requests per minute.
# The others publish no number, so we stay at about two requests per second.
postgwas_services <- list(
  regulomedb = list(name = "RegulomeDB", base = "https://api.regulomedb.org", capacity = 2, fill_time_s = 1),
  gtex = list(name = "GTEx", base = "https://gtexportal.org/api/v2", capacity = 2, fill_time_s = 1),
  gwas_catalog = list(name = "the GWAS Catalog", base = "https://www.ebi.ac.uk/gwas/rest/api/v2",
    capacity = 90, fill_time_s = 60),
  open_targets = list(name = "the Open Targets Platform", base = "https://api.platform.opentargets.org",
    capacity = 2, fill_time_s = 1),
  encode = list(name = "The ENCODE portal", base = "https://www.encodeproject.org", capacity = 2, fill_time_s = 1))

postgwas_service_request <- function(service, path) {
  s <- postgwas_services[[service]]
  req <- httr2::request(paste0(s$base, path))
  req <- httr2::req_throttle(req, capacity = s$capacity, fill_time_s = s$fill_time_s)
  req <- httr2::req_retry(req, max_tries = 4,
    is_transient = function(resp) httr2::resp_status(resp) %in% c(429, 500, 502, 503, 504))
  req <- httr2::req_timeout(req, 180)
  req <- httr2::req_headers(req, Accept = "application/json")
  httr2::req_user_agent(req, "GWAS practical course, module P")
}

# Send a request. If the service fails, stop with a message that says what to do, not only the HTTP error.
postgwas_service_perform <- function(req, service) {
  tryCatch(httr2::req_perform(req), error = function(e) {
    stop(postgwas_services[[service]]$name, " did not answer as expected (", conditionMessage(e), "). ",
      "The service may be busy or down. Wait a few minutes and run the chunk again, or continue from the ",
      "saved copy, as the step explains.", call. = FALSE)
  })
}

postgwas_service_json <- function(req, service) {
  httr2::resp_body_string(postgwas_service_perform(req, service))
}

# The variants of the P.4 table, with the identifiers that each service expects.
postgwas_annotated_variants <- function(vep) {
  vep <- vep[!is.na(vep$position) & !is.na(vep$allele), , drop = FALSE]
  if (!nrow(vep)) stop("The table of step P.4 has no annotated variant.", call. = FALSE)
  snv <- grepl("^[ACGT]$", vep$reference) & grepl("^[ACGT]$", vep$allele)
  data.frame(input = vep$input, rsid = vep$rsid, chromosome = as.character(vep$chromosome),
    position = as.numeric(vep$position), reference = vep$reference, allele = vep$allele, snv = snv,
    gtex_id = ifelse(snv, paste0("chr", vep$chromosome, "_", format(vep$position, scientific = FALSE, trim = TRUE),
      "_", vep$reference, "_", vep$allele, "_b38"), NA),
    open_targets_id = ifelse(snv, paste(vep$chromosome, format(vep$position, scientific = FALSE, trim = TRUE),
      vep$reference, vep$allele, sep = "_"), NA),
    stringsAsFactors = FALSE)
}

postgwas_skip_message <- function(variants, service) {
  if (any(!variants$snv)) message(service, " is queried for single-letter variants (SNVs) only. Skipped: ",
    paste(variants$input[!variants$snv], collapse = ", "), ".")
}

postgwas_write_release <- function(lines, out_prefix) {
  writeLines(c(lines, paste("Date", format(Sys.Date(), "%Y-%m-%d")), "Genome build GRCh38"),
    paste0(out_prefix, "_release.txt"))
}

postgwas_number <- function(x) if (is.null(x) || !length(x)) NA_real_ else suppressWarnings(as.numeric(x[[1]]))

# Numbers written as text always use a full stop as the decimal mark, even when R uses a decimal comma.
postgwas_number_text <- function(x, digits = 6, keep_zeros = FALSE) {
  x <- suppressWarnings(as.numeric(x))
  out <- formatC(x, digits = digits, format = "g", flag = if (keep_zeros) "#" else "", decimal.mark = ".")
  out[is.na(x)] <- NA_character_
  trimws(out)
}

# Whole numbers with a comma between thousands (500,000), whatever the decimal mark of R.
postgwas_count_text <- function(x) formatC(as.numeric(x), format = "d", big.mark = ",", decimal.mark = ".")

postgwas_p_text <- function(mantissa, exponent, digits = 6) {
  ifelse(is.na(suppressWarnings(as.numeric(mantissa))) | is.na(exponent), NA_character_,
    paste0(postgwas_number_text(mantissa, digits), "e", exponent))
}

# Reads a flat table written by this module (P.4 to P.9), for example a saved copy from data/course/module_p/.
read_postgwas_table <- function(path) {
  if (!file.exists(path)) stop("File not found: ", path, ". Run the earlier steps first, or use the saved copy.",
    call. = FALSE)
  header <- names(utils::read.delim(path, sep = "\t", quote = "", nrows = 0L, check.names = FALSE,
    fileEncoding = "UTF-8"))
  utils::read.delim(path, sep = "\t", quote = "", na.strings = "", check.names = FALSE, stringsAsFactors = FALSE,
    fileEncoding = "UTF-8", colClasses = if ("chromosome" %in% header) c(chromosome = "character") else NA)
}

# ---- RegulomeDB ------------------------------------------------------------------------------------------------
# The Summary table of regulomedb.org, as JSON. It is the same address that the "Download TSV" button of the site
# uses. A query with no known variant answers with a redirect instead of a table, so redirects are not followed.
postgwas_regulomedb_query <- function(regions, block = 20) {
  pieces <- character()
  for (first in seq(1, length(regions), by = block)) {
    chunk <- regions[first:min(first + block - 1, length(regions))]
    req <- httr2::req_url_query(postgwas_service_request("regulomedb", "/summary/"),
      regions = paste(chunk, collapse = " "), genome = "GRCh38", format = "json")
    req <- httr2::req_options(req, followlocation = 0L)
    resp <- postgwas_service_perform(req, "regulomedb")
    if (httr2::resp_status(resp) == 200L) pieces <- c(pieces, httr2::resp_body_string(resp))
  }
  pieces
}

# One row per input variant. RegulomeDB gives one record per alternative allele; the rank and the score belong
# to the position, so we keep the record of the allele of step P.4 when it exists.
regulomedb_table <- function(answers, variants) {
  records <- unlist(lapply(answers, function(a) a$variants), recursive = FALSE)
  rows <- lapply(seq_len(nrow(variants)), function(i) {
    v <- variants[i, ]
    here <- Filter(function(r) identical(r$chrom, paste0("chr", v$chromosome)) &&
      isTRUE(as.numeric(r$end) == v$position), records)
    same <- Filter(function(r) identical(r$alt, v$allele), here)
    r <- postgwas_first(if (length(same)) same else here)
    if (!is.list(r)) r <- list()
    f <- r$features %||% list()
    data.frame(input = v$input, rsid = v$rsid, chromosome = v$chromosome, position = v$position,
      regulome_rank = r$regulome_score$ranking %||% NA,
      regulome_probability = postgwas_number(r$regulome_score$probability),
      tf_binding = f$ChIP %||% NA, chromatin_accessibility = f$Chromatin_accessibility %||% NA,
      footprint = f$Footprint %||% NA, motif = f$PWM %||% NA, qtl = f$QTL %||% NA,
      stringsAsFactors = FALSE)
  })
  do.call(rbind, rows)
}

annotate_regulomedb <- function(vep_file, out_prefix) {
  postgwas_require()
  variants <- postgwas_annotated_variants(read_vep_table(vep_file))
  message("Sending ", nrow(variants), " variant(s) to RegulomeDB. This step needs an internet connection.")
  regions <- paste0("chr", variants$chromosome, ":", format(variants$position - 1, scientific = FALSE, trim = TRUE),
    "-", format(variants$position, scientific = FALSE, trim = TRUE))
  pieces <- postgwas_regulomedb_query(unique(regions))
  json <- paste0("[", paste(pieces, collapse = ","), "]")
  dir.create(dirname(out_prefix), recursive = TRUE, showWarnings = FALSE)
  writeLines(json, paste0(out_prefix, ".json"), useBytes = TRUE)
  table <- regulomedb_table(jsonlite::fromJSON(json, simplifyVector = FALSE), variants)
  postgwas_write_table(table, paste0(out_prefix, ".tsv"))
  postgwas_write_release("RegulomeDB summary service (api.regulomedb.org), version 3.0 beta", out_prefix)
  absent <- table$input[is.na(table$regulome_rank)]
  if (length(absent)) message("RegulomeDB has no record for: ", paste(absent, collapse = ", "), ".")
  message("RegulomeDB ranked ", sum(!is.na(table$regulome_rank)), " of ", nrow(table), " variant(s).")
  invisible(table)
}

read_regulomedb_json <- function(path, vep_file) {
  postgwas_require()
  answers <- jsonlite::fromJSON(paste(readLines(path, warn = FALSE, encoding = "UTF-8"), collapse = "\n"),
    simplifyVector = FALSE)
  regulomedb_table(answers, postgwas_annotated_variants(read_vep_table(vep_file)))
}

# ---- GTEx ------------------------------------------------------------------------------------------------------
# Significant single-tissue eQTLs of each variant, from the GTEx Portal API v2. GTEx names a variant by its GRCh38
# position and alleles, for example chr12_120987058_A_G_b38. The effect size (NES) is for the alternative allele.
postgwas_gtex_query <- function(ids, dataset, block = 50) {
  pieces <- character()
  for (first in seq(1, length(ids), by = block)) {
    chunk <- ids[first:min(first + block - 1, length(ids))]
    page <- 0L
    repeat {
      req <- httr2::req_url_query(postgwas_service_request("gtex", "/association/singleTissueEqtl"),
        variantId = chunk, datasetId = dataset, page = page, itemsPerPage = 1000L, .multi = "explode")
      text <- postgwas_service_json(req, "gtex")
      pieces <- c(pieces, text)
      info <- jsonlite::fromJSON(text, simplifyVector = FALSE)$paging_info
      page <- page + 1L
      if (is.null(info$numberOfPages) || page >= info$numberOfPages) break
    }
  }
  pieces
}

gtex_table <- function(answers, variants) {
  records <- unlist(lapply(answers, function(a) a$data), recursive = FALSE)
  columns <- c("input", "rsid", "gtex_variant_id", "gene", "gencode_id", "tissue", "nes", "p_value", "dataset")
  if (!length(records)) return(stats::setNames(data.frame(matrix(nrow = 0, ncol = length(columns))), columns))
  table <- do.call(rbind, lapply(records, function(r) data.frame(gtex_variant_id = r$variantId,
    gene = r$geneSymbol %||% NA, gencode_id = r$gencodeId %||% NA, tissue = r$tissueSiteDetailId %||% NA,
    nes = postgwas_number(r$nes), p_value = postgwas_number(r$pValue), dataset = r$datasetId %||% NA,
    stringsAsFactors = FALSE)))
  # Two inputs can name the same variant (an rsID and its position): each gets the eQTLs.
  table <- merge(variants[!is.na(variants$gtex_id), c("input", "rsid", "gtex_id")], table,
    by.x = "gtex_id", by.y = "gtex_variant_id")
  names(table)[names(table) == "gtex_id"] <- "gtex_variant_id"
  table <- table[order(match(table$input, variants$input), table$p_value), columns]
  rownames(table) <- NULL
  table
}

annotate_gtex <- function(vep_file, out_prefix, dataset = "gtex_v10") {
  postgwas_require()
  variants <- postgwas_annotated_variants(read_vep_table(vep_file))
  postgwas_skip_message(variants, "GTEx")
  ids <- unique(stats::na.omit(variants$gtex_id))
  if (!length(ids)) stop("No variant to send to GTEx.", call. = FALSE)
  message("Sending ", length(ids), " variant(s) to GTEx (", dataset, "). This step needs an internet connection.")
  pieces <- postgwas_gtex_query(ids, dataset)
  json <- paste0("[", paste(pieces, collapse = ","), "]")
  dir.create(dirname(out_prefix), recursive = TRUE, showWarnings = FALSE)
  writeLines(json, paste0(out_prefix, ".json"), useBytes = TRUE)
  table <- gtex_table(jsonlite::fromJSON(json, simplifyVector = FALSE), variants)
  postgwas_write_table(table, paste0(out_prefix, ".tsv"))
  meta <- jsonlite::fromJSON(postgwas_service_json(httr2::req_url_query(
    postgwas_service_request("gtex", "/metadata/dataset"), datasetId = dataset), "gtex"), simplifyVector = FALSE)
  meta <- postgwas_first(meta)
  postgwas_write_release(paste0(meta$displayName %||% paste("GTEx", dataset), " (", dataset, "), GENCODE ",
    meta$gencodeVersion %||% "unknown"), out_prefix)
  message("GTEx returned ", nrow(table), " significant eQTL(s) for ", length(unique(table$input)), " of ",
    nrow(variants), " variant(s).")
  invisible(table)
}

read_gtex_json <- function(path, vep_file) {
  postgwas_require()
  answers <- jsonlite::fromJSON(paste(readLines(path, warn = FALSE, encoding = "UTF-8"), collapse = "\n"),
    simplifyVector = FALSE)
  gtex_table(answers, postgwas_annotated_variants(read_vep_table(vep_file)))
}

# One line per variant: the RegulomeDB rank and the eQTLs, summarised. Used in steps P.5 and P.9.
regulatory_summary <- function(regulome, gtex) {
  rows <- lapply(seq_len(nrow(regulome)), function(i) {
    e <- gtex[gtex$input == regulome$input[i], , drop = FALSE]
    best <- if (nrow(e)) e[which.min(e$p_value), ] else NULL
    data.frame(input = regulome$input[i], rsid = regulome$rsid[i], regulome_rank = regulome$regulome_rank[i],
      regulome_probability = regulome$regulome_probability[i], eqtls = nrow(e),
      eqtl_genes = if (nrow(e)) paste(unique(e$gene), collapse = ",") else NA,
      eqtl_tissues = length(unique(e$tissue)),
      strongest_eqtl = if (nrow(e)) paste0(best$gene, " in ", best$tissue, " (p ", postgwas_number_text(best$p_value, 2), ")") else NA,
      stringsAsFactors = FALSE)
  })
  do.call(rbind, rows)
}

# ---- ENCODE-rE2G -----------------------------------------------------------------------------------------------
# Enhancer-gene links predicted by ENCODE-rE2G (Gschwind et al. 2026), one set per biosample, on the ENCODE portal.
# Each set (an "annotation", ENCSR...) has a GRCh38 BED file of the links that pass the model's threshold, about
# 3 to 6 MB compressed. One row is one link: a regulatory element (chr, start, end), the gene it is predicted to
# regulate, the distance to that gene's TSS, an estimate of 3D contact between them and a score from 0 to 1.
# The course uses five biosamples that suit the course traits and the public example: liver, liver cells (two
# kinds), pancreatic beta cells and fat cells. Another list can be passed as `biosamples`.
postgwas_e2g_biosamples <- function() {
  data.frame(
    annotation = c("ENCSR845CMR", "ENCSR540LPL", "ENCSR932TWZ", "ENCSR960KWV", "ENCSR031GVW"),
    biosample = c("liver", "hepatocyte", "HepG2", "beta cell", "adipocyte"),
    stringsAsFactors = FALSE)
}

# The thresholded link file of one ENCODE-rE2G annotation: its accession, download path, size and checksum.
postgwas_e2g_file <- function(annotation) {
  req <- httr2::req_url_query(postgwas_service_request("encode", paste0("/annotations/", annotation, "/")),
    format = "json")
  a <- jsonlite::fromJSON(postgwas_service_json(req, "encode"), simplifyVector = FALSE)
  files <- Filter(function(f) is.list(f) && identical(f$output_type, "thresholded element gene links") &&
    identical(f$assembly, "GRCh38") && identical(f$status, "released") && isTRUE(f$preferred_default), a$files)
  if (!length(files)) stop("The ENCODE annotation ", annotation, " has no released GRCh38 file of thresholded ",
    "element gene links.", call. = FALSE)
  f <- files[[1]]
  list(annotation = annotation, file = f$accession, href = f$href, size = f$file_size, md5 = f$md5sum,
    term_name = a$biosample_ontology$term_name %||% NA_character_)
}

# Download a file once into `folder`; a copy with the right checksum is used again.
postgwas_e2g_download <- function(f, folder) {
  dir.create(folder, recursive = TRUE, showWarnings = FALSE)
  path <- file.path(folder, basename(f$href))
  if (file.exists(path) && identical(unname(tools::md5sum(path)), f$md5)) return(path)
  message("Downloading ", f$file, " (", f$term_name, ", ", round(f$size / 1e6, 1), " MB) from the ENCODE portal.")
  req <- httr2::req_timeout(postgwas_service_request("encode", f$href), 600)
  tryCatch(httr2::req_perform(req, path = path), error = function(e) {
    unlink(path)
    stop("The ENCODE portal did not send ", f$file, " (", conditionMessage(e), "). Check the internet connection ",
      "and run the chunk again.", call. = FALSE)
  })
  if (!identical(unname(tools::md5sum(path)), f$md5)) {
    unlink(path)
    stop("The download of ", f$file, " is incomplete. Run the chunk again.", call. = FALSE)
  }
  path
}

# Read one link file (BED, gzip-compressed, with a header line that starts with #chr).
read_e2g_bed <- function(path) {
  bed <- utils::read.delim(path, sep = "\t", quote = "", check.names = FALSE, stringsAsFactors = FALSE,
    na.strings = c("", "NA"), comment.char = "")
  names(bed)[1] <- sub("^#", "", names(bed)[1])
  bed
}

# The links whose element contains a variant. BED counts from 0: the element covers start + 1 to end.
e2g_links <- function(bed, variants, biosample, annotation, file) {
  columns <- c("input", "rsid", "chromosome", "position", "biosample", "element", "element_class", "target_gene",
    "target_gene_id", "distance_to_tss", "contact_3d", "e2g_score", "annotation", "file")
  rows <- lapply(seq_len(nrow(variants)), function(i) {
    v <- variants[i, ]
    hit <- bed[bed$chr == paste0("chr", v$chromosome) & bed$start < v$position & bed$end >= v$position, ,
      drop = FALSE]
    if (!nrow(hit)) return(NULL)
    data.frame(input = v$input, rsid = v$rsid, chromosome = v$chromosome, position = v$position,
      biosample = biosample, element = hit$name, element_class = hit$class, target_gene = hit$TargetGene,
      target_gene_id = hit$TargetGeneEnsemblID, distance_to_tss = as.numeric(hit$distanceToTSS.Feature),
      contact_3d = as.numeric(hit$`3DContact.Feature`), e2g_score = as.numeric(hit$Score),
      annotation = annotation, file = file, stringsAsFactors = FALSE)
  })
  rows <- Filter(Negate(is.null), rows)
  if (!length(rows)) return(stats::setNames(data.frame(matrix(nrow = 0, ncol = length(columns))), columns))
  do.call(rbind, rows)[, columns]
}

annotate_encode_e2g <- function(vep_file, out_prefix, biosamples = postgwas_e2g_biosamples()) {
  postgwas_require()
  variants <- postgwas_annotated_variants(read_vep_table(vep_file))
  message("Looking up ", nrow(variants), " variant(s) in the ENCODE-rE2G links of ", nrow(biosamples),
    " biosample(s). The first run downloads about 18 MB from the ENCODE portal.")
  folder <- paste0(out_prefix, "_files")
  sources <- list()
  tables <- list()
  for (i in seq_len(nrow(biosamples))) {
    f <- postgwas_e2g_file(biosamples$annotation[i])
    path <- postgwas_e2g_download(f, folder)
    tables[[i]] <- e2g_links(read_e2g_bed(path), variants, biosamples$biosample[i], f$annotation, f$file)
    sources[[i]] <- data.frame(biosample = biosamples$biosample[i], encode_biosample = f$term_name,
      annotation = f$annotation, file = f$file, md5 = f$md5, stringsAsFactors = FALSE)
  }
  table <- do.call(rbind, tables)
  if (nrow(table)) table <- table[order(match(table$input, variants$input), -table$e2g_score), ]
  rownames(table) <- NULL
  postgwas_write_table(table, paste0(out_prefix, ".tsv"))
  postgwas_write_table(do.call(rbind, sources), paste0(out_prefix, "_sources.tsv"))
  postgwas_write_release(paste("ENCODE-rE2G thresholded element gene links, ENCODE portal (encodeproject.org),",
    "annotations", paste(biosamples$annotation, collapse = ", ")), out_prefix)
  message("ENCODE-rE2G links: ", nrow(table), " for ", length(unique(table$input)), " of ", nrow(variants),
    " variant(s).")
  invisible(table)
}

# One line per variant: the gene of step P.4 and the genes that ENCODE-rE2G links to the variant's element.
e2g_summary <- function(vep, e2g) {
  rows <- lapply(seq_len(nrow(vep)), function(i) {
    e <- e2g[e2g$input == vep$input[i], , drop = FALSE]
    e <- e[order(-e$e2g_score), , drop = FALSE]
    best <- if (nrow(e)) e[1, ] else NULL
    data.frame(input = vep$input[i], rsid = vep$rsid[i], vep_gene = vep$gene[i], e2g_links = nrow(e),
      e2g_genes = if (nrow(e)) paste(unique(e$target_gene), collapse = ",") else NA,
      e2g_biosamples = if (nrow(e)) paste(unique(e$biosample), collapse = ",") else NA,
      strongest_link = if (nrow(e)) paste0(best$target_gene, " in ", best$biosample, " (score ",
        postgwas_number_text(best$e2g_score, 2), ")") else NA,
      stringsAsFactors = FALSE)
  })
  do.call(rbind, rows)
}

# ---- GWAS Catalog ------------------------------------------------------------------------------------------------
# REST API v2 (v1 was retired in August 2026). For each rsID: the reported associations, smallest p-value first
# (at most `max_associations`, with the total count). For each position: the catalogued variants within `window`
# base pairs.
postgwas_gwas_catalog_query <- function(variants, window, max_associations) {
  out <- list()
  for (i in seq_len(nrow(variants))) {
    v <- variants[i, ]
    hits <- NULL
    if (!is.na(v$rsid)) {
      req <- httr2::req_url_query(postgwas_service_request("gwas_catalog", "/associations"), rs_id = v$rsid,
        size = max_associations, sort = "p_value", direction = "asc")
      hits <- jsonlite::fromJSON(postgwas_service_json(req, "gwas_catalog"), simplifyVector = FALSE)
    }
    nearby <- list()
    page <- 0L
    repeat {
      req <- httr2::req_url_query(postgwas_service_request("gwas_catalog", "/single-nucleotide-polymorphisms"),
        chromosome = v$chromosome, bp_start = format(max(1, v$position - window), scientific = FALSE),
        bp_end = format(v$position + window, scientific = FALSE), size = 200L, page = page)
      answer <- jsonlite::fromJSON(postgwas_service_json(req, "gwas_catalog"), simplifyVector = FALSE)
      nearby <- c(nearby, answer$`_embedded`$snps %||% list())
      page <- page + 1L
      if (is.null(answer$page$totalPages) || page >= answer$page$totalPages || page >= 10L) break
    }
    out[[i]] <- list(input = v$input, rsid = v$rsid, associations = hits, nearby = nearby)
  }
  out
}

gwas_catalog_table <- function(answers) {
  rows <- lapply(answers, function(a) {
    hits <- a$associations$`_embedded`$associations %||% list()
    if (!length(hits)) return(NULL)
    total <- as.integer(a$associations$page$totalElements %||% length(hits))
    do.call(rbind, lapply(hits, function(h) data.frame(input = a$input, rsid = a$rsid, associations_total = total,
      trait = paste(vapply(h$efo_traits %||% list(), function(t) t$efo_trait %||% "", character(1)), collapse = ";"),
      reported_trait = paste(unlist(h$reported_trait), collapse = ";"),
      p_value = postgwas_p_text(postgwas_number(h$pvalue_mantissa), h$pvalue_exponent %||% NA),
      effect_allele = paste(unlist(h$snp_effect_allele), collapse = ";"),
      study = h$accession_id %||% NA, pubmed_id = h$pubmed_id %||% NA, first_author = h$first_author %||% NA,
      stringsAsFactors = FALSE)))
  })
  table <- do.call(rbind, rows)
  if (is.null(table)) table <- data.frame(input = character(), rsid = character(), associations_total = integer(),
    trait = character(),
    reported_trait = character(), p_value = character(), effect_allele = character(), study = character(),
    pubmed_id = character(), first_author = character(), stringsAsFactors = FALSE)
  table
}

gwas_catalog_nearby_table <- function(answers, variants) {
  rows <- lapply(answers, function(a) {
    v <- variants[variants$input == a$input, ][1, ]
    snps <- Filter(function(s) !identical(s$rs_id, a$rsid), a$nearby)
    if (!length(snps)) return(NULL)
    do.call(rbind, lapply(snps, function(s) {
      position <- postgwas_number(s$locations[[1]]$chromosome_position)
      data.frame(input = a$input, nearby_rsid = s$rs_id, position = position, distance = position - v$position,
        mapped_genes = paste(unlist(s$mapped_genes), collapse = ","), stringsAsFactors = FALSE)
    }))
  })
  table <- do.call(rbind, rows)
  if (is.null(table)) table <- data.frame(input = character(), nearby_rsid = character(), position = numeric(),
    distance = numeric(), mapped_genes = character(), stringsAsFactors = FALSE)
  table[order(match(table$input, variants$input), abs(table$distance)), ]
}

annotate_gwas_catalog <- function(vep_file, out_prefix, window = 100000, max_associations = 200L) {
  postgwas_require()
  variants <- postgwas_annotated_variants(read_vep_table(vep_file))
  message("Asking the GWAS Catalog about ", nrow(variants), " variant(s). This step needs an internet connection.")
  answers <- postgwas_gwas_catalog_query(variants, window, max_associations)
  dir.create(dirname(out_prefix), recursive = TRUE, showWarnings = FALSE)
  writeLines(jsonlite::toJSON(answers, auto_unbox = TRUE, null = "null", digits = NA), paste0(out_prefix, ".json"),
    useBytes = TRUE)
  table <- gwas_catalog_table(answers)
  nearby <- gwas_catalog_nearby_table(answers, variants)
  postgwas_write_table(table, paste0(out_prefix, ".tsv"))
  postgwas_write_table(nearby, paste0(out_prefix, "_nearby.tsv"))
  meta <- jsonlite::fromJSON(postgwas_service_json(postgwas_service_request("gwas_catalog", "/metadata"),
    "gwas_catalog"), simplifyVector = FALSE)
  postgwas_write_release(c(paste("GWAS Catalog data release", meta$data_release_date %||% "unknown"),
    paste("GWAS Catalog REST API", meta$version %||% "2"), paste("Window for nearby variants", postgwas_count_text(window), "bp on each side")),
    out_prefix)
  totals <- vapply(answers, function(a) as.integer(a$associations$page$totalElements %||% 0L), integer(1))
  message("The GWAS Catalog lists ", sum(totals), " association(s) at ", sum(totals > 0), " of ", nrow(variants),
    " variant(s). The table keeps at most ", max_associations, " per variant, smallest p-value first.")
  invisible(table)
}

read_gwas_catalog_json <- function(path) {
  postgwas_require()
  gwas_catalog_table(jsonlite::fromJSON(paste(readLines(path, warn = FALSE, encoding = "UTF-8"), collapse = "\n"),
    simplifyVector = FALSE))
}

# ---- Open Targets Platform ---------------------------------------------------------------------------------------
# GraphQL API. For each variant: the GWAS credible sets that contain it, with the posterior probability of the
# variant in each set and the gene with the highest locus-to-gene (L2G) score. Sets with the highest posterior
# probability come first; at most `max_sets` per variant, with the total count.
postgwas_open_targets_graphql <- function(query, variables = stats::setNames(list(), character())) {
  req <- httr2::req_body_json(postgwas_service_request("open_targets", "/graphql"),
    list(query = query, variables = variables), auto_unbox = TRUE)
  # GraphQL reports a wrong query with HTTP 400 and a message in the body: read the message.
  req <- httr2::req_error(req, is_error = function(resp) !httr2::resp_status(resp) %in% c(200L, 400L))
  text <- postgwas_service_json(req, "open_targets")
  errors <- jsonlite::fromJSON(text, simplifyVector = FALSE)$errors
  if (length(errors)) stop("The Open Targets Platform rejected the query: ", errors[[1]]$message, call. = FALSE)
  text
}

postgwas_open_targets_query <- paste(
  "query($id: String!, $size: Int!) { variant(variantId: $id) { variantId rsIds",
  "credibleSetsView(studyTypes: [gwas], sort: [{key: POSTERIOR_PROBABILITY, direction: DESCENDING}],",
  "page: {index: 0, size: $size}) { count rows { credibleSetId studyId traitFromSource posteriorProbability",
  "locusSize leadVariantId pValueMantissa pValueExponent fineMappingMethod confidence",
  "topL2GApprovedSymbol topL2GScore } } } }")

open_targets_table <- function(answers) {
  rows <- lapply(answers, function(a) {
    sets <- a$data$variant$credibleSetsView
    if (is.null(sets) || !length(sets$rows)) return(NULL)
    do.call(rbind, lapply(sets$rows, function(r) data.frame(input = a$input, open_targets_id = a$open_targets_id,
      credible_sets_total = sets$count, credible_set = r$credibleSetId, study = r$studyId,
      trait = r$traitFromSource %||% NA, posterior_probability = postgwas_number(r$posteriorProbability),
      set_size = r$locusSize %||% NA, lead_variant = r$leadVariantId %||% NA,
      p_value = postgwas_p_text(postgwas_number(r$pValueMantissa), r$pValueExponent %||% NA, 3),
      method = r$fineMappingMethod %||% NA, confidence = r$confidence %||% NA,
      top_l2g_gene = r$topL2GApprovedSymbol %||% NA, top_l2g_score = postgwas_number(r$topL2GScore),
      stringsAsFactors = FALSE)))
  })
  table <- do.call(rbind, rows)
  if (is.null(table)) table <- data.frame(input = character(), open_targets_id = character(),
    credible_sets_total = integer(), credible_set = character(), study = character(), trait = character(),
    posterior_probability = numeric(), set_size = integer(), lead_variant = character(), p_value = character(),
    method = character(), confidence = integer(), top_l2g_gene = character(), top_l2g_score = numeric(),
    stringsAsFactors = FALSE)
  table
}

annotate_open_targets <- function(vep_file, out_prefix, max_sets = 25L) {
  postgwas_require()
  variants <- postgwas_annotated_variants(read_vep_table(vep_file))
  postgwas_skip_message(variants, "The Open Targets Platform")
  variants <- variants[variants$snv, , drop = FALSE]
  message("Asking the Open Targets Platform about ", nrow(variants), " variant(s). This step needs an internet connection.")
  answers <- lapply(seq_len(nrow(variants)), function(i) {
    text <- postgwas_open_targets_graphql(postgwas_open_targets_query,
      list(id = variants$open_targets_id[i], size = as.integer(max_sets)))
    c(list(input = variants$input[i], open_targets_id = variants$open_targets_id[i]),
      jsonlite::fromJSON(text, simplifyVector = FALSE))
  })
  dir.create(dirname(out_prefix), recursive = TRUE, showWarnings = FALSE)
  writeLines(jsonlite::toJSON(answers, auto_unbox = TRUE, null = "null", digits = NA), paste0(out_prefix, ".json"),
    useBytes = TRUE)
  table <- open_targets_table(answers)
  postgwas_write_table(table, paste0(out_prefix, ".tsv"))
  meta <- jsonlite::fromJSON(postgwas_open_targets_graphql("{ meta { dataVersion { year month } } }"),
    simplifyVector = FALSE)$data$meta$dataVersion
  postgwas_write_release(paste0("Open Targets Platform release ", meta$year, ".", meta$month), out_prefix)
  absent <- vapply(answers, function(a) is.null(a$data$variant), logical(1))
  if (any(absent)) message("The Open Targets Platform has no record for: ",
    paste(variants$input[absent], collapse = ", "), ".")
  message("The Open Targets Platform lists GWAS credible sets for ", length(unique(table$input)), " of ",
    nrow(variants), " variant(s). The table keeps at most ", max_sets, " per variant, highest posterior probability first.")
  invisible(table)
}

read_open_targets_json <- function(path) {
  postgwas_require()
  open_targets_table(jsonlite::fromJSON(paste(readLines(path, warn = FALSE, encoding = "UTF-8"), collapse = "\n"),
    simplifyVector = FALSE))
}

# One line per variant: what the GWAS Catalog and the Open Targets Platform report. Used in steps P.6 and P.9.
known_summary <- function(vep, catalog, nearby, targets) {
  rows <- lapply(seq_len(nrow(vep)), function(i) {
    id <- vep$input[i]
    g <- catalog[catalog$input == id, , drop = FALSE]
    t <- targets[targets$input == id, , drop = FALSE]
    best_gene <- if (nrow(t) && any(!is.na(t$top_l2g_gene))) {
      genes <- table(t$top_l2g_gene)
      names(genes)[which.max(genes)]
    } else NA
    data.frame(input = id, rsid = vep$rsid[i], catalog_associations = if (nrow(g)) g$associations_total[1] else 0L,
      catalog_traits = if (nrow(g)) paste(utils::head(unique(g$trait[nzchar(g$trait)]), 3), collapse = "; ") else NA,
      catalog_nearby = sum(nearby$input == id),
      credible_sets = if (nrow(t)) t$credible_sets_total[1] else 0L,
      most_frequent_l2g_gene = best_gene, stringsAsFactors = FALSE)
  })
  do.call(rbind, rows)
}

# ---- Step P.9: the nearest protein-coding gene ------------------------------------------------------------------
# The Ensembl overlap service lists the genes in a region (at most 5 Mb per request). We ask for the protein-coding
# genes within `window` base pairs on each side of each variant. The distance is 0 when the variant lies inside a
# gene, otherwise the number of base pairs to the nearest end of the gene.
postgwas_overlap_query <- function(variants, window) {
  answers <- list()
  for (i in seq_len(nrow(variants))) {
    region <- paste0(variants$chromosome[i], ":", format(max(1, variants$position[i] - window), scientific = FALSE),
      "-", format(variants$position[i] + window, scientific = FALSE))
    done <- Filter(function(a) identical(a$region, region), answers)
    if (length(done)) {
      answers[[variants$input[i]]] <- utils::modifyList(done[[1]], list(input = variants$input[i]))
      next
    }
    req <- httr2::req_url_query(postgwas_request(paste0("/overlap/region/human/", region)),
      feature = "gene", biotype = "protein_coding")
    resp <- tryCatch(httr2::req_perform(req), error = function(e) stop("Ensembl did not answer as expected (",
      conditionMessage(e), "). The service may be busy or down. Wait a few minutes and run the chunk again.",
      call. = FALSE))
    answers[[variants$input[i]]] <- list(input = variants$input[i], region = region, window = window,
      genes = jsonlite::fromJSON(httr2::resp_body_string(resp), simplifyVector = FALSE))
  }
  answers
}

nearest_gene_table <- function(answers, variants, window = 500000) {
  rows <- lapply(seq_len(nrow(variants)), function(i) {
    genes <- answers[[variants$input[i]]]$genes %||% list()
    position <- variants$position[i]
    distance <- vapply(genes, function(g) if (g$start <= position && position <= g$end) 0 else
      min(abs(position - g$start), abs(position - g$end)), numeric(1))
    best <- if (length(genes)) genes[[order(distance, vapply(genes, function(g) g$start, numeric(1)))[1]]] else NULL
    data.frame(input = variants$input[i], rsid = variants$rsid[i], chromosome = variants$chromosome[i],
      position = position, protein_coding_genes = length(genes),
      nearest_gene = if (is.null(best)) NA else best$external_name %||% best$id,
      nearest_gene_id = if (is.null(best)) NA else best$id,
      distance = if (is.null(best)) NA else min(distance), window = as.numeric(window), stringsAsFactors = FALSE)
  })
  do.call(rbind, rows)
}

# Saves <out_prefix>.json (what Ensembl sent back), <out_prefix>.tsv (one row per variant) and the release file.
annotate_nearest_gene <- function(vep_file, out_prefix, window = 500000) {
  postgwas_require()
  vep <- read_vep_table(vep_file)
  vep <- vep[!is.na(vep$position), , drop = FALSE]
  if (!nrow(vep)) stop("The table of step P.4 has no annotated variant.", call. = FALSE)
  variants <- data.frame(input = vep$input, rsid = vep$rsid, chromosome = as.character(vep$chromosome),
    position = vep$position, stringsAsFactors = FALSE)
  message("Asking Ensembl for the protein-coding genes near ", nrow(variants), " variant(s). ",
    "This step needs an internet connection.")
  answers <- postgwas_overlap_query(variants, window)
  writeLines(jsonlite::toJSON(unname(answers), auto_unbox = TRUE, pretty = FALSE, digits = NA),
    paste0(out_prefix, ".json"), useBytes = TRUE)
  table <- nearest_gene_table(answers, variants, window)
  postgwas_write_table(table, paste0(out_prefix, ".tsv"))
  postgwas_write_release(c(paste("Ensembl release", postgwas_ensembl_release()),
    paste("Window", postgwas_count_text(window), "bp on each side, protein-coding genes only")),
    out_prefix)
  message("Found a protein-coding gene within ", postgwas_count_text(window),
    " bp for ", sum(!is.na(table$nearest_gene)), " of ", nrow(table), " variant(s).")
  table
}

read_nearest_gene_json <- function(path, vep_file) {
  vep <- read_vep_table(vep_file)
  vep <- vep[!is.na(vep$position), , drop = FALSE]
  answers <- jsonlite::fromJSON(path, simplifyVector = FALSE)
  names(answers) <- vapply(answers, function(a) a$input, character(1))
  nearest_gene_table(answers, data.frame(input = vep$input, rsid = vep$rsid,
    chromosome = as.character(vep$chromosome), position = vep$position, stringsAsFactors = FALSE),
    window = if (length(answers)) answers[[1]]$window else NA)
}

# ---- Step P.9: the final locus table ---------------------------------------------------------------------------
# One row per locus, in the style of a results table of a paper. `loci` is the table of step P.1, `stats` the
# summary statistics of step 6.8, `sets` the credible sets of step P.3, `vep` the table of step P.4, and
# `regulatory` and `known` the summaries of steps P.5 and P.6. The odds ratio and its 95% confidence interval come
# from the effect size (beta) and its standard error: exp(beta - 1.96 SE) to exp(beta + 1.96 SE).
locus_report <- function(loci, stats, sets, vep, regulatory, known, nearest = NULL) {
  text <- function(x, digits = 3) postgwas_number_text(x, digits)
  ratio <- function(x) postgwas_number_text(x, 3, keep_zeros = TRUE)
  plural <- function(n, word) paste0(n, " ", word, if (isTRUE(n == 1)) "" else "s")
  rows <- lapply(seq_len(nrow(loci)), function(i) {
    lead <- loci$lead[i]
    s <- stats[match(lead, stats$variant_id), ]
    if (is.na(s$variant_id)) stop("The lead variant ", lead, " is not in the summary statistics.", call. = FALSE)
    low <- exp(s$beta - 1.96 * s$standard_error)
    high <- exp(s$beta + 1.96 * s$standard_error)
    v <- vep[match(lead, vep$input), ]
    gene <- if (is.na(v$input)) NA else if (!is.na(v$gene) && nzchar(v$gene)) v$gene else
      if (!is.na(v$gene_id) && nzchar(v$gene_id)) v$gene_id else "no gene"
    r <- regulatory[match(lead, regulatory$input), ]
    k <- known[match(lead, known$input), ]
    n <- if (is.null(nearest)) NULL else nearest[match(lead, nearest$input), ]
    nearest_text <- if (is.null(n) || is.na(n$input)) "not annotated" else if (is.na(n$nearest_gene))
      paste("none within", postgwas_count_text(n$window), "bp") else paste0(n$nearest_gene, " (", if (n$distance == 0) "inside the gene" else
      paste(postgwas_count_text(n$distance), "bp"), ")")
    regulatory_text <- if (is.na(r$input)) "not annotated" else paste0("RegulomeDB ", r$regulome_rank, " (score ",
      text(r$regulome_probability), "); ", plural(r$eqtls, "GTEx eQTL"),
      if (r$eqtls > 0) paste0(", strongest ", r$strongest_eqtl) else "")
    known_text <- if (is.na(k$input)) "not annotated" else paste0(plural(k$catalog_associations,
      "GWAS Catalog association"), if (k$catalog_associations > 0) paste0(" (top: ", sub(";.*", "", k$catalog_traits),
      ")") else "", "; ", plural(k$credible_sets, "Open Targets credible set"),
      if (!is.na(k$most_frequent_l2g_gene)) paste0(", most often L2G ", k$most_frequent_l2g_gene) else "")
    data.frame(locus = loci$locus[i], lead = lead, rsid = loci$rsid[i], effect_allele = s$effect_allele,
      odds_ratio_95ci = paste0(ratio(s$odds_ratio), " (", ratio(low), " to ", ratio(high), ")"),
      p_value = text(s$p_value), credible_set_size = sum(sets$locus == loci$locus[i]),
      nearest_protein_coding_gene = nearest_text,
      gene_and_consequence = if (is.na(v$input)) "not annotated" else paste0(gene, ": ", v$consequence),
      regulatory_evidence = regulatory_text, known_associations = known_text, stringsAsFactors = FALSE)
  })
  do.call(rbind, rows)
}

# ---- Step P.7: a file to upload by hand to web platforms -------------------------------------------------------
# Writes the single-letter variants of the P.4 table as a minimal VCF (GRCh38), one line per distinct variant.
# SNPnexus and OpenCRAVAT both accept this format. Nothing is sent: the student uploads the file by hand.
write_upload_vcf <- function(vep_file, path) {
  variants <- postgwas_annotated_variants(read_vep_table(vep_file))
  postgwas_skip_message(variants, "The upload file")
  variants <- variants[variants$snv, , drop = FALSE]
  key <- paste(variants$chromosome, variants$position, variants$reference, variants$allele)
  variants <- variants[!duplicated(key), , drop = FALSE]
  chromosome_order <- match(variants$chromosome, c(1:22, "X", "Y", "MT"))
  variants <- variants[order(chromosome_order, variants$position), , drop = FALSE]
  id <- ifelse(is.na(variants$rsid) | !nzchar(variants$rsid), ".", variants$rsid)
  lines <- c("##fileformat=VCFv4.2", "##reference=GRCh38",
    paste("#CHROM", "POS", "ID", "REF", "ALT", "QUAL", "FILTER", "INFO", sep = "\t"),
    paste(variants$chromosome, format(variants$position, scientific = FALSE, trim = TRUE), id,
      variants$reference, variants$allele, ".", ".", ".", sep = "\t"))
  con <- file(path, open = "wb")
  on.exit(close(con))
  writeLines(lines, con, sep = "\n", useBytes = TRUE)
  message("Wrote ", nrow(variants), " variant(s) to ", basename(path), ".")
  invisible(variants)
}
