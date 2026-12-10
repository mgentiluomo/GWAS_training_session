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

# Read a variant list: one variant per line, written either as an rsID (rs429358) or as GRCh38
# chromosome:position:reference:alternative (19:44908684:T:C). A "chr" prefix is accepted. Empty lines and
# lines that start with # are ignored. Returns a data frame with the original text and its type.
postgwas_read_variants <- function(path) {
  if (!file.exists(path)) stop("The variant list was not found: ", path, call. = FALSE)
  lines <- trimws(readLines(path, warn = FALSE, encoding = "UTF-8"))
  lines <- lines[nzchar(lines) & !startsWith(lines, "#")]
  if (!length(lines)) stop("The variant list ", path, " has no variants.", call. = FALSE)
  is_rsid <- grepl("^rs[0-9]+$", lines)
  is_position <- grepl("^(chr)?([0-9]{1,2}|X|Y|MT):[0-9]+:[ACGT]+:[ACGT]+$", lines, ignore.case = TRUE)
  bad <- lines[!is_rsid & !is_position]
  if (length(bad)) {
    stop("These lines are neither an rsID nor chromosome:position:reference:alternative: ",
      paste(utils::head(bad, 5), collapse = ", "), call. = FALSE)
  }
  if (anyDuplicated(lines)) message("Removed ", sum(duplicated(lines)), " repeated line(s).")
  lines <- unique(lines)
  data.frame(input = lines, type = ifelse(grepl("^rs", lines), "rsid", "position"), stringsAsFactors = FALSE)
}

# chromosome:position:reference:alternative as the "region" input of Ensembl VEP: "19 44908684 . T C".
postgwas_vep_region <- function(x) {
  parts <- strsplit(sub("^chr", "", x, ignore.case = TRUE), ":", fixed = TRUE)
  vapply(parts, function(p) paste(toupper(p[1]), p[2], ".", toupper(p[3]), toupper(p[4])), character(1))
}

postgwas_ensembl <- "https://rest.ensembl.org"

postgwas_request <- function(path) {
  httr2::req_user_agent(
    httr2::req_retry(
      httr2::req_throttle(httr2::request(paste0(postgwas_ensembl, path)), rate = 10 / 1),
      max_tries = 4, is_transient = function(resp) httr2::resp_status(resp) %in% c(429, 500, 502, 503, 504)),
    "GWAS practical course (University of Pisa), module P")
}

# The Ensembl release that answered, so that the results can be dated.
postgwas_ensembl_release <- function() {
  postgwas_require()
  resp <- httr2::req_perform(httr2::req_headers(postgwas_request("/info/data"), Accept = "application/json"))
  releases <- unlist(httr2::resp_body_json(resp)$releases)
  if (!length(releases)) NA_integer_ else as.integer(max(releases))
}

# Options sent to VEP. Each one is explained in step P.4.
postgwas_vep_options <- function() {
  list(canonical = 1, pick = 1, variant_class = 1, CADD = 1, AlphaMissense = 1)
}

# Send the variants to Ensembl VEP in blocks of at most 200 and return the parsed answers as a list.
postgwas_vep_query <- function(variants, block = 200) {
  postgwas_require()
  answers <- list()
  for (type in c("rsid", "position")) {
    values <- variants$input[variants$type == type]
    if (!length(values)) next
    if (type == "position") values <- postgwas_vep_region(values)
    endpoint <- if (type == "rsid") "/vep/human/id" else "/vep/human/region"
    field <- if (type == "rsid") "ids" else "variants"
    for (first in seq(1, length(values), by = block)) {
      chunk <- values[first:min(first + block - 1, length(values))]
      body <- c(stats::setNames(list(as.list(chunk)), field), postgwas_vep_options())
      req <- httr2::req_body_json(httr2::req_headers(postgwas_request(endpoint), Accept = "application/json"), body)
      answers <- c(answers, httr2::resp_body_json(httr2::req_perform(req)))
    }
  }
  answers
}

# One value or NA, so that missing fields become empty cells and not errors.
postgwas_first <- function(x) if (is.null(x) || !length(x)) NA else x[[1]]

# One row per variant: the consequence that VEP picked, its scores and the frequencies of the known variant at
# the same position.
postgwas_vep_table <- function(answers) {
  rows <- lapply(answers, function(v) {
    tc <- postgwas_first(v$transcript_consequences)
    if (!is.list(tc)) tc <- list()
    known <- Filter(function(c) !is.null(c$id) && startsWith(c$id, "rs"), v$colocated_variants)
    known <- postgwas_first(known)
    if (!is.list(known)) known <- list()
    alt <- utils::tail(strsplit(postgwas_first(v$allele_string) %||% "", "/", fixed = TRUE)[[1]], 1)
    freq <- if (length(alt) && !is.null(known$frequencies[[alt]])) known$frequencies[[alt]] else list()
    data.frame(
      input = v$input %||% v$id,
      rsid = known$id %||% NA,
      chromosome = v$seq_region_name %||% NA, position = v$start %||% NA,
      alleles = v$allele_string %||% NA, variant_class = v$variant_class %||% NA,
      most_severe_consequence = v$most_severe_consequence %||% NA,
      gene = tc$gene_symbol %||% NA, gene_id = tc$gene_id %||% NA,
      consequence = paste(unlist(tc$consequence_terms), collapse = ","), impact = tc$impact %||% NA,
      cadd_phred = tc$cadd_phred %||% NA,
      alphamissense_score = postgwas_first(tc$alphamissense$am_pathogenicity),
      alphamissense_class = postgwas_first(tc$alphamissense$am_class),
      af_gnomad_genomes = freq$gnomadg %||% NA, af_gnomad_exomes = freq$gnomade %||% NA,
      af_1000g_eur = freq$eur %||% NA, af_1000g_all = freq$af %||% NA,
      clinvar = paste(unlist(known$clin_sig), collapse = ","),
      stringsAsFactors = FALSE)
  })
  do.call(rbind, rows)
}

`%||%` <- function(a, b) if (is.null(a) || !length(a)) b else a

# Step P.4: annotate a variant list with Ensembl VEP. Saves <out_prefix>.json (what Ensembl sent back),
# <out_prefix>.tsv (one row per variant) and <out_prefix>_release.txt (the Ensembl release).
annotate_vep <- function(variant_file, out_prefix) {
  variants <- postgwas_read_variants(variant_file)
  message("Sending ", nrow(variants), " variant(s) to Ensembl VEP. This needs an internet connection.")
  answers <- postgwas_vep_query(variants)
  release <- postgwas_ensembl_release()
  dir.create(dirname(out_prefix), recursive = TRUE, showWarnings = FALSE)
  writeLines(jsonlite::toJSON(answers, auto_unbox = TRUE, pretty = TRUE, null = "null"),
    paste0(out_prefix, ".json"), useBytes = TRUE)
  table <- postgwas_vep_table(answers)
  utils::write.table(table, paste0(out_prefix, ".tsv"), sep = "\t", quote = FALSE, row.names = FALSE,
    na = "", dec = ".", fileEncoding = "UTF-8")
  writeLines(paste("Ensembl release", release), paste0(out_prefix, "_release.txt"))
  missing <- setdiff(variants$input, table$input)
  if (length(missing)) message("Ensembl returned no annotation for: ", paste(missing, collapse = ", "))
  message("Annotated ", nrow(table), " variant(s) with Ensembl release ", release, ".")
  invisible(table)
}

# Read a saved annotation table, for example the supplied copy when there is no internet connection.
read_vep_table <- function(path) {
  utils::read.delim(path, sep = "\t", quote = "", stringsAsFactors = FALSE, na.strings = "",
    fileEncoding = "UTF-8", colClasses = c(position = "integer"))
}
