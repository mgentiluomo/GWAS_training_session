# Completion codes for the course badge: canonical text, code format and the shared test vector.
# Runs without course data or PLINK.
source("R/badge.R")

# Numbers are written the same way whatever the input spelling or line ending.
local({
  stopifnot(identical(badge_number(c("0.123456", "1.23456e-05", "1.23456E-005", "007", "-3", "+4", "2.0")),
                      c("0.1235", "1.235e-5", "1.235e-5", "7", "-3", "4", "2")))
  a <- badge_canonical_lines(c("#FID\tIID\tF", "B\tB\t0.0123456", "A\tA\t-0.25000001", ""))
  b <- badge_canonical_lines(c("#FID  IID   F\r", "A A -0.25\r", "B B 1.23456e-02\r"))
  stopifnot(identical(a, b), identical(a, c("FID\tIID\tF", "A\tA\t-0.25", "B\tB\t0.01235")))
  # "##" lines (PLINK headers) and blank lines are ignored; text tokens are kept as written.
  stopifnot(identical(badge_canonical_lines(c("##fileformat", "x\tNA\tnan")), "x\tNA\tnan"))
})

# Decimal commas in the R session do not change the result.
local({
  old <- options(OutDec = ",")
  on.exit(options(old))
  stopifnot(identical(badge_number("0.5"), "0.5"))
})

# Email addresses are normalised and checked.
local({
  stopifnot(identical(badge_normalise_email("  Maria.Rossi@Studenti.UNIPI.it "), "maria.rossi@studenti.unipi.it"))
  stopifnot(inherits(try(badge_normalise_email("not an address"), silent = TRUE), "try-error"))
})

# Shared test vector: the website must compute exactly this code (see the badge API tests).
local({
  fingerprint <- badge_sha256("== s3-5_het.het\nFID\tIID\tF\nA\tA\t-0.25")
  code <- badge_code("data-2026.1", "3", fingerprint, "maria.rossi@studenti.unipi.it")
  stopifnot(identical(fingerprint, "4501f1feebe6c2c9160af06e74294fd92d4b7a665ba88c742d319684b207ca95"), identical(code, "M3-8149-ZBR3"))
  stopifnot(grepl("^M3-[0-9A-HJKMNP-TV-Z]{4}-[0-9A-HJKMNP-TV-Z]{4}$", code))
  # The same evidence with another address gives another code.
  stopifnot(!identical(code, badge_code("data-2026.1", "3", fingerprint, "luca.bianchi@studenti.unipi.it")))
  # Another edition gives another code.
  stopifnot(!identical(code, badge_code("data-2027.1", "3", fingerprint, "maria.rossi@studenti.unipi.it")))
})

# A full module run on a temporary folder: missing files name the step to run again,
# codes are saved and printed together.
local({
  out <- tempfile("badge-out-")
  data <- tempfile("badge-data-")
  dir.create(out)
  dir.create(file.path(data, "checkpoints"), recursive = TRUE)
  on.exit(unlink(c(out, data), recursive = TRUE))
  writeLines(c("step\tkind", "2.2\tsource"), file.path(data, "checkpoints", "index.tsv"))
  invisible(capture.output(course_identity("Maria.Rossi@studenti.unipi.it", output_dir = out)))
  stopifnot(identical(readLines(badge_identity_file(out)), "maria.rossi@studenti.unipi.it"))
  error <- try(module_fingerprint("3", data_dir = data, output_dir = out, quiet = TRUE), silent = TRUE)
  stopifnot(inherits(error, "try-error"), grepl("Run step 3.3, 3.5, 3.6, 3.7 again", error, fixed = TRUE))
  invisible(capture.output(code0 <- module_code("0", data_dir = data, output_dir = out)))
  error <- try(module_code("1", data_dir = data, output_dir = out), silent = TRUE)
  stopifnot(inherits(error, "try-error"), grepl("Module 1 is reading only", error, fixed = TRUE))
  saved <- badge_saved_codes(out)
  stopifnot(identical(saved$module, "0"), identical(saved$code, code0))
  printed <- capture.output(course_codes(out))
  stopifnot(identical(printed[1], code0), any(grepl("Still missing: module 2, 3, 4, 5, 6, 7", printed)))
  # Running a module again replaces its code, it does not add a second line.
  invisible(capture.output(module_code("0", data_dir = data, output_dir = out)))
  stopifnot(nrow(badge_saved_codes(out)) == 1L)
})

cat("Badge tests passed.\n")
