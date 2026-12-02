# Platform check for GitHub Actions (see .github/workflows/platform-checks.yml). Run from the project root:
#   Rscript scripts/ci/platform_check.R <folder made by scripts/ci/make_aes_zip.py>
# 1. The course packages, with the function of step 0.5.
# 2. The module C packages, with the commands of step C.1 (CRAN and the MRC IEU R-universe, binaries).
# 3. download_course_data() opens the AES-256 test archive with the right password and refuses a wrong one.
# 4. prepare_course_plink() prepares PLINK 2 as at step 0.6, then PLINK prints its version.
work <- normalizePath(commandArgs(trailingOnly = TRUE)[1], winslash = "/", mustWork = TRUE)
report <- file.path(work, "report.txt")
say <- function(...) {
  line <- paste0(...)
  cat(line, "\n")
  cat(line, "\n", file = report, append = TRUE)
}
say("R: ", R.version.string, " on ", R.version$platform)

# 1. Course packages (step 0.5).
source("R/package_setup.R")
install_course_packages()
for (p in c("archive", "digest", "getPass", "knitr", "rmarkdown")) say(p, " ", as.character(packageVersion(p)))

# 2. Module C packages (step C.1). Linux would need Posit Package Manager instead of type = "binary".
cran <- "https://cloud.r-project.org"
mrc_ieu <- "https://mrcieu.r-universe.dev"
binary <- .Platform$OS.type == "windows" || Sys.info()[["sysname"]] == "Darwin"
type <- if (binary) "binary" else getOption("pkgType")
started <- Sys.time()
install.packages(c("susieR", "coloc", "MendelianRandomization", "data.table"), repos = cran, type = type)
install.packages(c("TwoSampleMR", "GenomicSEM"), repos = c(MRCIEU = mrc_ieu, CRAN = cran), type = type)
say("module C packages installed in ", round(as.numeric(difftime(Sys.time(), started, units = "mins")), 1), " min")
for (p in c("susieR", "coloc", "MendelianRandomization", "data.table", "TwoSampleMR", "GenomicSEM")) {
  suppressPackageStartupMessages(library(p, character.only = TRUE))
  say(p, " ", as.character(packageVersion(p)))
}

# 3. AES-256 archive through the course download function (local-file route).
source("R/course.R")
hash <- function(path) digest::digest(path, algo = "sha256", file = TRUE)
zip <- file.path(work, "test.zip")
manifest <- file.path(work, "MANIFEST.tsv")
release <- list(archive_url = "https://example.invalid/test.zip", manifest_url = "https://example.invalid/MANIFEST.tsv",
                archive_sha256 = hash(zip), manifest_sha256 = hash(manifest))
password <- readLines(file.path(work, "password.txt"), warn = FALSE)
wrong <- tryCatch({
  download_course_data(password = "not-the-password", destination = file.path(work, "wrong"), release = release,
                       zip_path = zip, manifest_path = manifest)
  "accepted"
}, error = function(e) conditionMessage(e))
if (!grepl("password is wrong", wrong, fixed = TRUE)) stop("A wrong password was not refused: ", wrong)
say("AES-256: wrong password refused")
download_course_data(password = password, destination = file.path(work, "extracted"), release = release,
                     zip_path = zip, manifest_path = manifest)
stopifnot(file.exists(file.path(work, "extracted", "sub", "second.tsv")))
say("AES-256: archive opened and verified with archive ", as.character(packageVersion("archive")))

# 4. PLINK 2 as at step 0.6. In a Git clone the builds are not in third_party/, so R downloads the pinned build
# and checks its SHA-256, as the lesson says.
source("R/plink_setup.R")
prepare_course_plink()
exe <- file.path("bin", if (.Platform$OS.type == "windows") "plink2.exe" else "plink2")
version <- system2(exe, "--version", stdout = TRUE)
say("PLINK: ", version[1])
if (Sys.info()[["sysname"]] == "Darwin") {
  say("macOS architecture: ", system2("uname", "-m", stdout = TRUE),
      "; PLINK file: ", system2("file", exe, stdout = TRUE))
}
say("Platform check passed.")
