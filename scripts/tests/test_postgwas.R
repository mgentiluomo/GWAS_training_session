# Synthetic checks for the module C helpers (R/postgwas.R). No course data and no network are used.
# The analysis packages (susieR, coloc, MendelianRandomization, GenomicSEM) are not needed: the tests cover the input
# check, the first chunk of the module C notebook, the gene lookup, the allele alignment of the MR instruments and the
# MAGMA reader. Run from the project root: Rscript scripts/tests/test_postgwas.R
source("R/session_locale.R")
normalise_course_locale()
source("R/guided.R")
source("R/postgwas.R")
local({
  expect_error <- function(expr, pattern) {
    message <- tryCatch({force(expr); ""}, error = conditionMessage)
    if (!grepl(pattern, message, fixed = TRUE)) stop("Expected an error with '", pattern, "', got: '", message, "'")
  }
  write_gz <- function(lines, path) {
    dir.create(dirname(path), recursive = TRUE, showWarnings = FALSE)
    con <- gzfile(path, "wb")
    writeLines(lines, con, sep = "\n")
    close(con)
  }
  root <- tempfile("postgwas-tests-")
  module_c <- file.path(root, "module_c")
  dir.create(module_c, recursive = TRUE)
  on.exit(unlink(root, recursive = TRUE))
  cfg <- list(data_dir = root)
  saved <- Sys.getenv(c("COURSE_DATA_DIR", "COURSE_OUTPUT_DIR", "COURSE_MODULE_C_DIR"), unset = NA)
  Sys.unsetenv(c("COURSE_DATA_DIR", "COURSE_OUTPUT_DIR", "COURSE_MODULE_C_DIR"))
  on.exit(for (n in names(saved)) if (is.na(saved[[n]])) Sys.unsetenv(n) else do.call(Sys.setenv, as.list(saved[n])), add = TRUE)

  # 1. Data folder: missing, then found.
  old_dir <- cfg$data_dir
  cfg$data_dir <- file.path(root, "nowhere")
  expect_error(postgwas_data_dir(cfg), "The module C data were not found")
  cfg$data_dir <- old_dir
  stopifnot(identical(postgwas_data_dir(cfg), normalizePath(module_c, winslash = "/")))

  # 2. Nearby genes: the n closest genes at any distance; 0 inside a gene; "chr" prefixes accepted.
  write_gz(c("entrez_id\tchr\tstart\tend\tstrand\tsymbol", "1\t3\t1000\t2000\t+\tINSIDE", "2\t3\t5000\t6000\t+\tNEAR",
             "3\t3\t900000\t901000\t-\tFAR", "4\t3\t2000000\t2000100\t+\tFARTHEST", "5\t18\t100\t200\t+\tOTHER"),
           file.path(module_c, "annotation", "genes_protein_coding_grch38.tsv.gz"))
  genes <- postgwas_nearby_genes(cfg, c("3:1500:A:G", "chr18:10200:C:T"), n = 3L)
  stopifnot(identical(genes$gene[genes$variant == "3:1500:A:G"], c("INSIDE", "NEAR", "FAR")),
            identical(genes$distance_kb[genes$variant == "3:1500:A:G"], c(0, 3.5, 898.5)),
            identical(genes$gene[genes$variant == "chr18:10200:C:T"], "OTHER"),
            identical(genes$distance_kb[genes$variant == "chr18:10200:C:T"], 10))

  # 3. MR instruments: same alleles kept, swapped alleles flipped, mismatched alleles dropped, missing outcome
  # dropped, palindromic variants dropped only with a frequency between 0.42 and 0.58.
  dir.create(file.path(module_c, "mr"))
  instruments <- data.frame(
    SNP = paste0("rs", 1:6), CHR = "1", BP = as.character(1:6),
    bmi_effect_allele = c("A", "A", "A", "A", "A", "C"), bmi_other_allele = c("G", "G", "C", "T", "T", "G"),
    bmi_eaf = c(0.3, 0.3, 0.3, 0.5, 0.2, 0.3), bmi_beta = 0.1, bmi_se = 0.01, bmi_p = 1e-9, bmi_n = 1000,
    t2d_effect_allele = c("A", "G", "T", "A", "A", NA), t2d_other_allele = c("G", "A", "G", "T", "T", NA),
    t2d_eaf = 0.3, t2d_beta = c(0.2, 0.2, 0.2, 0.2, 0.2, NA), t2d_se = 0.05, t2d_p = 0.01, t2d_n = 22326)
  utils::write.table(instruments, file.path(module_c, "mr", "bmi_t2d_instruments.tsv"), sep = "\t", quote = FALSE,
                     row.names = FALSE, na = "NA")
  h <- postgwas_harmonise(cfg)
  stopifnot(identical(h$SNP, c("rs1", "rs2", "rs5")), identical(h$t2d_beta_aligned, c(0.2, -0.2, 0.2)),
            identical(as.numeric(attr(h, "counts")), c(6, 1, 1, 3)))

  # 4. MAGMA results: sorted by p-value, Bonferroni over the genes in the file.
  write_gz(c("GENE\tCHR\tSTART\tSTOP\tNSNPS\tNPARAM\tN\tZSTAT\tP\tSYMBOL", "1\t1\t1\t2\t5\t2\t100\t1\t0.5\tB",
             "2\t1\t3\t4\t5\t2\t100\t5\t1e-08\tA", "3\t1\t5\t6\t5\t2\t100\t3\t0.02\tC"),
           file.path(module_c, "magma", "t2d_epic_interact.genes.out.tsv.gz"))
  magma <- postgwas_magma(cfg)
  stopifnot(identical(magma$SYMBOL, c("A", "C", "B")), identical(magma$bonferroni, c(TRUE, FALSE, FALSE)))

  # 5. The first chunk of the module C notebook in a project without R/postgwas.R: it loads the helpers from the
  # module C data and runs the input check. Every message names the step to go back to.
  repo <- getwd()
  chunk <- readLines(file.path(repo, "notebooks", "module_C_post_gwas.qmd"), encoding = "UTF-8")
  first <- which(chunk == "#| label: moduleC_check")
  chunk <- chunk[(first + 1L):(first + which(chunk[-seq_len(first)] == "```")[1] - 1L)]
  project <- file.path(root, "project")
  dir.create(file.path(project, "R"), recursive = TRUE)
  writeLines("# project", file.path(project, "config.R"))
  writeLines("# guided.R", file.path(project, "R", "guided.R"))
  run_chunk <- function() {
    env <- new.env(parent = globalenv())
    owd <- setwd(project)
    on.exit(setwd(owd))
    capture.output(eval(parse(text = chunk), envir = env))
  }
  expect_error(run_chunk(), "The module C data are not in data/course/module_c. Run the download command of step C.1 in the Console, then run this chunk again.")
  data_c <- file.path(project, "data", "course", "module_c")
  dir.create(data_c, recursive = TRUE)
  expect_error(run_chunk(), "R/postgwas.R was not found in the project or in the module C data.")
  dir.create(file.path(data_c, "R"))
  file.copy(file.path(repo, "R", "postgwas.R"), file.path(data_c, "R", "postgwas.R"))
  expect_error(run_chunk(), "Some module C data are missing. Run the download command of step C.1 again with overwrite = TRUE. Missing: data/course/module_c/annotation/genes_protein_coding_grch38.tsv.gz")
  for (f in postgwas_module_inputs$module_c) {
    dir.create(dirname(file.path(data_c, f)), recursive = TRUE, showWarnings = FALSE)
    writeLines("x", file.path(data_c, f))
  }
  expect_error(run_chunk(), "Some saved files from step 6.3 are missing: results/guided/s5-7_state.pgen")
  expect_error(run_chunk(), 'Or restore them with: restore_checkpoint("6.4") (use an empty folder).')
  dir.create(file.path(project, "results", "guided"), recursive = TRUE)
  for (f in postgwas_module_inputs$output) writeLines("x", file.path(project, "results", "guided", f))
  # A package that is not installed: the message points to step C.1.
  helper_copy <- file.path(data_c, "R", "postgwas.R")
  original <- readLines(helper_copy)
  writeLines(sub('packages = c("susieR", "coloc", "MendelianRandomization", "GenomicSEM"))',
                 'packages = c("stats", "aPackageThatDoesNotExist"))', original, fixed = TRUE), helper_copy)
  expect_error(run_chunk(), "Some R packages of module C are missing: aPackageThatDoesNotExist. Run the installation command of step C.1")
  writeLines(sub('packages = c("susieR", "coloc", "MendelianRandomization", "GenomicSEM"))', 'packages = c("stats"))',
                 original, fixed = TRUE), helper_copy)
  stopifnot(identical(run_chunk(), "Module C input files and packages are present."))
  # A project copy of R/postgwas.R comes first.
  writeLines('postgwas_check_module <- function() cat("project copy\\n")', file.path(project, "R", "postgwas.R"))
  stopifnot(identical(run_chunk(), "project copy"))
  cat("Module C post-GWAS helper checks passed.\n")
})
