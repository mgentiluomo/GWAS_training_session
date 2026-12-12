# Author tool: prints the expected badge fingerprints of modules 0 to 7 from a complete reference run.
# The output goes into the website's secret BADGE_EXPECTED setting on Vercel. Never commit it,
# never paste it into the repository, an issue or the site content.
#
# Usage, from the project root of a finished reference run:
#   Rscript scripts/author/badge_expected.R [data_dir] [output_dir]
source("R/badge.R")
args <- commandArgs(trailingOnly = TRUE)
data_dir <- if (length(args) >= 1L) args[[1]] else "data/course"
output_dir <- if (length(args) >= 2L) args[[2]] else "results/guided"
edition <- badge_edition(".")
started <- Sys.time()
fingerprints <- vapply(names(badge_evidence), function(m) {
  cat("Module ", m, "\n", sep = "")
  module_fingerprint(m, data_dir = data_dir, output_dir = output_dir)
}, character(1))
json <- paste0('{"edition":"', edition, '","modules":{',
               paste0('"', names(fingerprints), '":"', fingerprints, '"', collapse = ","), "}}")
cat("\nBADGE_EXPECTED (", format(round(difftime(Sys.time(), started, units = "secs"), 1)), "):\n", json, "\n", sep = "")
