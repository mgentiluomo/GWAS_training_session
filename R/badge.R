# Completion codes for the course badge.
#
# At the end of each module of the main path, module_code("3") reads a fixed list of files that the
# module creates (its "evidence"), turns them into a canonical text that is the same on Windows, macOS
# and Linux, and takes its SHA-256 fingerprint. The fingerprint is combined with the course edition,
# the module and the student's email address into a short personal code such as M3-7KQ2-X9F4.
# The badge page on manuelgentiluomo.it knows the expected fingerprints (they are never published)
# and recomputes each code from the email address.
#
# The evidence files are files that the checkpoints of the data package do not contain, so a
# student has to run the module to obtain them. Nothing here is sent anywhere: the email address
# stays in a local file of the project.

badge_crockford <- "0123456789ABCDEFGHJKMNPQRSTVWXYZ"

# Files read for each module, relative to the output folder (module 0: the data folder), in this order.
# Module 1 is reading only: it creates no file, so it has no completion code.
badge_evidence <- list(
  `0` = list(base = "data", files = c("checkpoints/index.tsv")),
  `2` = list(base = "output", files = c("s2-4_missing.smiss", "s2-4_missing.vmiss",
                                        "s2-6_update_map.tsv", "s2-6_mapped.txt")),
  `3` = list(base = "output", files = c("s3-3_sexcheck.sexcheck", "s3-5_het.het",
                                        "s3-6_king.kin0", "s3-7_missing.smiss")),
  `4` = list(base = "output", files = c("s4-2_missing.missing", "s4-4_hardy.hardy", "s4-5_sexchr.raw")),
  `5` = list(base = "output", files = c("s5-7_prune.prune.in", "s5-7_prune.prune.out")),
  `6` = list(base = "output", files = c("s6-6_firth.Disease.glm.firth", "s6-6_variant.txt")),
  `7` = list(base = "output", files = c("s7-2_lambda.tsv", "s7-4_thresholds.tsv", "s7-7_all_ages.tsv",
                                        "s7-7_no_pcs.Disease.glm.logistic.hybrid",
                                        "s7-7_no_qc_no_pcs.Disease.glm.logistic.hybrid"))
)

badge_sha256 <- function(text) {
  if (!requireNamespace("digest", quietly = TRUE)) stop("Install the digest course package first (step 0.5).", call. = FALSE)
  digest::digest(enc2utf8(text), algo = "sha256", serialize = FALSE)
}

# The course edition is the tag of the data release named in config.R, for example data-2026.1.
badge_edition <- function(root = ".") {
  env <- new.env(parent = baseenv())
  sys.source(file.path(root, "config.R"), envir = env)
  url <- env$course_settings$data_release$archive_url
  if (is.null(url) || !nzchar(url)) stop("config.R does not name a data release.", call. = FALSE)
  basename(dirname(url))
}

badge_identity_file <- function(output_dir = Sys.getenv("COURSE_OUTPUT_DIR", unset = "results/guided")) {
  file.path(output_dir, "course_identity.txt")
}

badge_normalise_email <- function(email) {
  if (!is.character(email) || length(email) != 1L || is.na(email)) stop("Give one email address in quotes.", call. = FALSE)
  email <- tolower(trimws(email))
  if (!grepl("^[a-z0-9._%+-]+@[a-z0-9.-]+[.][a-z]{2,}$", email)) {
    stop("This does not look like an email address: ", email, call. = FALSE)
  }
  email
}

# Records the email address used for the badge. Run it once, at the end of module 0.
course_identity <- function(email, output_dir = Sys.getenv("COURSE_OUTPUT_DIR", unset = "results/guided")) {
  email <- badge_normalise_email(email)
  dir.create(output_dir, recursive = TRUE, showWarnings = FALSE)
  writeLines(email, badge_identity_file(output_dir), useBytes = TRUE)
  cat("Saved. Your completion codes will be personal to ", email, ".\n",
      "Use the same address on the badge page. It stays on this computer.\n", sep = "")
  invisible(email)
}

badge_read_identity <- function(output_dir) {
  path <- badge_identity_file(output_dir)
  if (!file.exists(path)) {
    stop("No email address is recorded yet. Run course_identity(\"your.name@studenti.unipi.it\") first, ",
         "with the address you will use on the badge page.", call. = FALSE)
  }
  badge_normalise_email(readLines(path, n = 1L, warn = FALSE))
}

# One number written the same way on every system: integers as they are, other numbers with four
# significant digits, a decimal point and a short exponent.
badge_number <- function(token) {
  x <- as.numeric(token)
  out <- trimws(formatC(signif(x, 4L), digits = 4L, format = "g", decimal.mark = "."))
  out <- sub("e([-+])0*([0-9])", "e\\1\\2", out)
  whole <- grepl("^[-+]?[0-9]+$", token)
  out[whole] <- sub("^[+]", "", sub("^([-]?)0+([0-9])", "\\1\\2", token[whole]))
  out
}

# Canonical text of one table: no carriage returns, no blank or "##" lines, tokens separated by one
# tab, numbers rewritten by badge_number(), header first and the other rows sorted bytewise.
badge_canonical_lines <- function(lines) {
  lines <- sub("\r$", "", lines)
  lines <- lines[nzchar(trimws(lines)) & !startsWith(lines, "##")]
  if (!length(lines)) return(character(0))
  header <- if (startsWith(lines[1], "#")) sub("^#", "", lines[1]) else NULL
  rows <- if (is.null(header)) lines else lines[-1]
  tokens <- strsplit(trimws(rows), "[ \t]+")
  flat <- unlist(tokens, use.names = FALSE)
  numeric <- grepl("^[-+]?([0-9]+[.]?[0-9]*|[.][0-9]+)([eE][-+]?[0-9]+)?$", flat)
  flat[numeric] <- badge_number(flat[numeric])
  rows <- vapply(split(flat, rep(seq_along(tokens), lengths(tokens))), paste, character(1), collapse = "\t")
  rows <- sort(unname(rows), method = "radix")
  if (!is.null(header)) header <- paste(strsplit(trimws(header), "[ \t]+")[[1]], collapse = "\t")
  c(header, rows)
}

badge_step_of <- function(file) {
  step <- sub("^s([0-9]+)-([0-9]+)_.*$", "\\1.\\2", file)
  if (identical(step, file)) NA_character_ else step
}

# SHA-256 of the module's evidence. Stops with the step to run again when a file is missing.
module_fingerprint <- function(module,
                               data_dir = Sys.getenv("COURSE_DATA_DIR", unset = "data/course"),
                               output_dir = Sys.getenv("COURSE_OUTPUT_DIR", unset = "results/guided"),
                               quiet = FALSE) {
  module <- as.character(module)
  spec <- badge_evidence[[module]]
  if (identical(module, "1")) stop("Module 1 is reading only, so it has no completion code. Codes exist for modules 0 and 2 to 7.", call. = FALSE)
  if (is.null(spec)) stop("Completion codes exist for modules 0 and 2 to 7.", call. = FALSE)
  base <- if (spec$base == "data") data_dir else output_dir
  paths <- file.path(base, spec$files)
  missing <- spec$files[!file.exists(paths)]
  if (length(missing)) {
    steps <- unique(stats::na.omit(vapply(missing, badge_step_of, character(1))))
    advice <- if (length(steps)) paste0(" Run step ", paste(steps, collapse = ", "), " again, then try once more.") else
      " Complete step 0.7 (download the course data) first."
    stop("Module ", module, " is not complete: ", paste(missing, collapse = ", "), " not found.", advice, call. = FALSE)
  }
  parts <- character(0)
  for (i in seq_along(paths)) {
    if (!quiet) cat("  reading ", spec$files[i], "\n", sep = "")
    lines <- readLines(paths[i], warn = FALSE, encoding = "UTF-8")
    parts <- c(parts, paste0("== ", spec$files[i]), badge_canonical_lines(lines))
  }
  badge_sha256(paste(parts, collapse = "\n"))
}

# The code: SHA-256 of "edition|M<module>|fingerprint|email", first 40 bits, eight Crockford
# base-32 characters, written M3-XXXX-XXXX. The website computes exactly the same.
badge_code <- function(edition, module, fingerprint, email) {
  hash <- badge_sha256(paste(edition, paste0("M", module), tolower(fingerprint), badge_normalise_email(email), sep = "|"))
  bits <- unlist(lapply(strsplit(substr(hash, 1L, 10L), "")[[1]], function(h) {
    v <- strtoi(h, 16L)
    rev(as.integer(intToBits(v))[1:4])
  }))
  symbols <- vapply(0:7, function(i) {
    value <- sum(bits[i * 5L + 1:5] * c(16L, 8L, 4L, 2L, 1L))
    substr(badge_crockford, value + 1L, value + 1L)
  }, character(1))
  paste0("M", module, "-", paste(symbols[1:4], collapse = ""), "-", paste(symbols[5:8], collapse = ""))
}

badge_codes_file <- function(output_dir) file.path(output_dir, "completion_codes.tsv")

badge_saved_codes <- function(output_dir) {
  path <- badge_codes_file(output_dir)
  if (!file.exists(path)) return(data.frame(module = character(0), code = character(0), date = character(0)))
  read.delim(path, colClasses = "character", quote = "")
}

# Prints and saves the completion code of one module. Run it after the last step of the module.
module_code <- function(module,
                        data_dir = Sys.getenv("COURSE_DATA_DIR", unset = "data/course"),
                        output_dir = Sys.getenv("COURSE_OUTPUT_DIR", unset = "results/guided"),
                        root = ".") {
  module <- as.character(module)
  email <- badge_read_identity(output_dir)
  edition <- badge_edition(root)
  cat("Checking the files of module ", module, " ...\n", sep = "")
  fingerprint <- module_fingerprint(module, data_dir, output_dir)
  code <- badge_code(edition, module, fingerprint, email)
  saved <- badge_saved_codes(output_dir)
  saved <- saved[saved$module != module, , drop = FALSE]
  saved <- rbind(saved, data.frame(module = module, code = code, date = format(Sys.Date())))
  saved <- saved[order(saved$module), , drop = FALSE]
  write.table(saved, badge_codes_file(output_dir), sep = "\t", quote = FALSE, row.names = FALSE, fileEncoding = "UTF-8")
  cat("\nModule ", module, " complete. Your completion code:\n\n    ", code, "\n\n",
      "Saved in ", badge_codes_file(output_dir), ".\n",
      "After module 7, course_codes() prints all seven codes for the badge page.\n", sep = "")
  invisible(code)
}

# Prints every saved code in one block, ready to paste on the badge page.
course_codes <- function(output_dir = Sys.getenv("COURSE_OUTPUT_DIR", unset = "results/guided")) {
  saved <- badge_saved_codes(output_dir)
  missing <- setdiff(names(badge_evidence), saved$module)
  if (nrow(saved)) cat(saved$code[order(saved$module)], sep = "\n")
  if (length(missing)) {
    cat("\nStill missing: module ", paste(missing, collapse = ", "), ". Run module_code(\"N\") at the end of each.\n", sep = "")
  } else {
    cat("\nAll seven codes are ready. Paste them on https://www.manuelgentiluomo.it/teaching/gwas/badge\n")
  }
  invisible(saved)
}
