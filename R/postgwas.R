# Helpers for module C (post-GWAS analysis). Source R/guided.R first, except for postgwas_check_module().
# This file ships in the module C data (R/postgwas.R inside data/course/module_c). The first chunk of the
# module C notebook sources R/postgwas.R of the project if it is there, otherwise that copy.
# Fine-mapping (steps C.3 and C.4) uses the student's own simulated genotypes. Steps C.5 to C.9 use public
# summary statistics of real studies, listed with their licences in ATTRIBUTION.md of the module C data.

# Files module C needs. The same list is in module_meta of lessons/module_C_post_gwas.Rmd: a test checks that
# they agree. module_c: under the module C data folder. output: the student's saved files of the main path
# (checkpoint 6.3). Step C.4 also needs the module A data; it is optional and checked in its own step.
postgwas_module_inputs <- list(
  checkpoint = "6.3", restart_step = "6.4",
  module_c = c("annotation/genes_protein_coding_grch38.tsv.gz", "coloc/eqtl_gtex_v8_adipose_l3mbtl3_region.tsv.gz",
    "coloc/eqtl_gtex_v8_pancreas_tcf7l2_region.tsv.gz", "coloc/t2d_epic_interact_tcf7l2_region.tsv.gz", "ldsc/eur_w_ld_chr.tgz", "ldsc/w_hm3.snplist.gz",
    "magma/t2d_epic_interact.genes.out.tsv.gz", "mr/bmi_t2d_instruments.tsv", "sumstats/bmi_giant_ukbb_hm3.tsv.gz",
    "sumstats/t2d_epic_interact_hm3.tsv.gz"),
  output = c("s5-7_state.pgen", "s5-7_state.pvar", "s5-7_state.psam", "s6-3_covariates.tsv"),
  packages = c("susieR", "coloc", "MendelianRandomization", "GenomicSEM"))

# The input check of module C, run by the first chunk of its notebook. It needs only base R, so it works with the
# R/guided.R of any course version. The messages follow guided_check_module().
postgwas_check_module <- function() {
  if (!file.exists("config.R") || !file.exists("R/guided.R")) {
    stop("Open GWAS_course.Rproj and run this notebook from the project root.", call. = FALSE)
  }
  if (requireNamespace("knitr", quietly = TRUE)) knitr::opts_knit$set(root.dir = normalizePath("."))
  spec <- postgwas_module_inputs
  data_dir <- Sys.getenv("COURSE_DATA_DIR", unset = "data/course")
  module_c_dir <- Sys.getenv("COURSE_MODULE_C_DIR", unset = file.path(data_dir, "module_c"))
  output_dir <- Sys.getenv("COURSE_OUTPUT_DIR", unset = "results/guided")
  module_c_files <- file.path(module_c_dir, spec$module_c)
  if (any(!file.exists(module_c_files))) {
    stop("Some module C data are missing. Run the download command of step C.1 again with overwrite = TRUE. Missing: ",
         paste(module_c_files[!file.exists(module_c_files)], collapse = ", "), call. = FALSE)
  }
  output_files <- file.path(output_dir, spec$output)
  if (any(!file.exists(output_files))) {
    arguments <- encodeString(spec$restart_step, quote = '"')
    if (data_dir != "data/course") arguments <- c(arguments, paste0("data_dir = ", encodeString(data_dir, quote = '"')))
    if (output_dir != "results/guided") arguments <- c(arguments, paste0("work_dir = ", encodeString(output_dir, quote = '"')))
    restart <- paste0("restore_checkpoint(", paste(arguments, collapse = ", "), ")")
    stop("Some saved files from step ", spec$checkpoint, " are missing: ",
         paste(output_files[!file.exists(output_files)], collapse = ", "),
         ". Finish module 6 up to step ", spec$checkpoint, " first. Or restore them with: ", restart,
         " (use an empty folder).", call. = FALSE)
  }
  missing <- spec$packages[!vapply(spec$packages, requireNamespace, logical(1), quietly = TRUE)]
  if (length(missing)) {
    stop("Some R packages of module C are missing: ", paste(missing, collapse = ", "),
         ". Run the installation command of step C.1, then run this chunk again.", call. = FALSE)
  }
  cat("Module C input files and packages are present.\n")
  invisible(TRUE)
}

# Folder of the module C data. COURSE_MODULE_C_DIR can point to another folder.
postgwas_data_dir <- function(cfg) {
  path <- Sys.getenv("COURSE_MODULE_C_DIR", unset = file.path(cfg$data_dir, "module_c"))
  if (!dir.exists(path)) stop("The module C data were not found in ", path, ". Run the download command of step C.1.")
  normalizePath(path, winslash = "/", mustWork = TRUE)
}

# Read a tab-separated table, plain or gzip-compressed, with every column as text first.
postgwas_read <- function(path, numeric = character()) {
  require_files(path)
  x <- utils::read.delim(path, colClasses = "character", check.names = FALSE, quote = "", comment.char = "",
                         na.strings = c("NA", ""))
  for (column in intersect(numeric, names(x))) x[[column]] <- as.numeric(x[[column]])
  x
}

# Steps C.3 and C.4: association and LD in one region, on the same samples and variants.
# The window is centre +/- flank base pairs. With dose (a Minimac4 VCF), PLINK reads the dosages (step A.9 model).
# Returns the association table, the signed LD matrix (variants in the same order) and the sample size.
postgwas_region <- function(cfg, step, chrom, centre, flank = 500000L, dose = NULL,
                            state = guided_path(cfg, "5.7"), covariates = guided_path(cfg, "6.3", "covariates.tsv"),
                            min_r2 = 0.3) {
  from <- max(1L, as.integer(centre) - as.integer(flank))
  to <- as.integer(centre) + as.integer(flank)
  require_files(c(paste0(state, ".psam"), covariates, dose))
  input <- if (is.null(dose)) {
    c("--pfile", state)
  } else {
    c("--vcf", dose, "dosage=DS", "--double-id", "--extract-if-info", paste("R2 >=", min_r2),
      "--update-sex", paste0(state, ".psam"), "col-num=3", "--pheno", paste0(state, ".psam"), "--pheno-name", "Disease")
  }
  window <- c("--chr", chrom, "--from-bp", from, "--to-bp", to, "--maf", "0.01")
  assoc <- guided_path(cfg, step, "assoc")
  run_plink(cfg, c(input, window, "--covar", covariates, "--covar-name", "Age,PC1-PC10", "--covar-variance-standardize",
    "--glm", "sex", "hide-covar", "firth-fallback", "cols=+a1freq", "--out", assoc),
    expected = paste0(assoc, ".Disease.glm.logistic.hybrid"))
  ld <- guided_path(cfg, step, "ld")
  run_plink(cfg, c(input, window, "--r-unphased", "square", "ref-based", "--out", ld),
    expected = paste0(ld, ".unphased.vcor1"))
  stats <- guided_table(paste0(assoc, ".Disease.glm.logistic.hybrid"))
  for (column in c("POS", "A1_FREQ", "OR", "LOG(OR)_SE", "Z_STAT", "P", "OBS_CT")) stats[[column]] <- as.numeric(stats[[column]])
  ids <- readLines(paste0(ld, ".unphased.vcor1.vars"))
  R <- as.matrix(utils::read.table(paste0(ld, ".unphased.vcor1"), colClasses = "numeric"))
  dimnames(R) <- list(ids, ids)
  # PLINK reports z for the allele A1. The LD matrix is signed for REF (equal to the sign for ALT).
  # So every z is turned to the ALT allele: rows where A1 is REF change sign.
  stats$Z_ALT <- ifelse(stats$A1 == stats$ALT, stats$Z_STAT, -stats$Z_STAT)
  stats <- stats[!is.na(stats$Z_ALT) & stats$ID %in% ids, ]
  keep <- ids[ids %in% stats$ID]
  stats <- stats[match(keep, stats$ID), ]
  rownames(stats) <- NULL
  list(stats = stats, R = R[keep, keep, drop = FALSE], n = max(stats$OBS_CT), from = from, to = to)
}

# Steps C.3 and C.4: SuSiE on summary statistics. Returns the variant probabilities (PIP) and the credible sets.
postgwas_finemap <- function(region, L = 10L, coverage = 0.95) {
  fit <- susieR::susie_rss(z = region$stats$Z_ALT, R = region$R, n = region$n, L = L, verbose = FALSE)
  sets <- susieR::susie_get_cs(fit, Xcorr = region$R, coverage = coverage)
  pip <- data.frame(ID = region$stats$ID, POS = region$stats$POS, P = region$stats$P, PIP = round(fit$pip, 4),
                    stringsAsFactors = FALSE)
  pip <- pip[order(-pip$PIP, pip$P), ]
  rownames(pip) <- NULL
  cs <- if (length(sets$cs)) {
    do.call(rbind, lapply(seq_along(sets$cs), function(k) {
      v <- sets$cs[[k]]
      data.frame(set = k, variants = length(v), min_abs_r = round(sets$purity[k, "min.abs.corr"], 3),
                 top = region$stats$ID[v[which.max(fit$pip[v])]], top_pip = round(max(fit$pip[v]), 4))
    }))
  } else {
    data.frame(set = integer(), variants = integer(), min_abs_r = numeric(), top = character(), top_pip = numeric())
  }
  list(fit = fit, pip = pip, sets = cs, members = lapply(sets$cs, function(v) region$stats$ID[v]))
}

# Step C.5: the n protein-coding genes closest to each variant (GRCh38), at any distance.
# distance_kb 0 means that the variant lies inside the gene.
postgwas_nearby_genes <- function(cfg, ids, n = 3L) {
  genes <- postgwas_read(file.path(postgwas_data_dir(cfg), "annotation", "genes_protein_coding_grch38.tsv.gz"),
                         numeric = c("start", "end"))
  out <- do.call(rbind, lapply(ids, function(id) {
    parts <- strsplit(sub("^chr", "", id), ":", fixed = TRUE)[[1]]
    pos <- as.numeric(parts[2])
    g <- genes[genes$chr == parts[1], ]
    distance <- ifelse(pos < g$start, g$start - pos, ifelse(pos > g$end, pos - g$end, 0))
    k <- head(order(distance), n)
    data.frame(variant = id, gene = g$symbol[k], distance_kb = round(distance[k] / 1000, 1), stringsAsFactors = FALSE)
  }))
  rownames(out) <- NULL
  out
}

# Step C.6: colocalisation of a trait (GRCh37) and one gene's eQTL (GRCh38) in a supplied window.
# trait "t2d": type 2 diabetes around TCF7L2 with GTEx v8 pancreas. trait "bmi": BMI around L3MBTL3 with GTEx v8
# subcutaneous adipose; the BMI statistics are the HapMap3 file of step C.8, so fewer variants enter the test.
# The two builds differ, so the variants are matched by rsID, and the alleles are checked.
# flank: half-width of the window around the eQTL lead variant of the gene, in GRCh38 base pairs (NULL = all).
postgwas_coloc <- function(cfg, gene_id, trait = c("t2d", "bmi"), flank = NULL) {
  trait <- match.arg(trait)
  data <- postgwas_data_dir(cfg)
  numeric <- c("EAF", "BETA", "SE", "P", "N")
  eqtl_file <- c(t2d = "eqtl_gtex_v8_pancreas_tcf7l2_region.tsv.gz", bmi = "eqtl_gtex_v8_adipose_l3mbtl3_region.tsv.gz")
  eqtl <- postgwas_read(file.path(data, "coloc", eqtl_file[[trait]]),
                        numeric = c("position", "maf", "pvalue", "beta", "se", "an"))
  eqtl <- eqtl[eqtl$gene_id == gene_id & eqtl$type == "SNP" & !is.na(eqtl$rsid) & !is.na(eqtl$se), ]
  if (!nrow(eqtl)) stop("No eQTL rows for ", gene_id, ". Check the gene ID.")
  eqtl <- eqtl[!duplicated(eqtl$rsid), ]
  if (!is.null(flank)) {
    centre <- eqtl$position[which.min(eqtl$pvalue)]
    eqtl <- eqtl[abs(eqtl$position - centre) <= flank, ]
  }
  gwas <- if (trait == "t2d") {
    postgwas_read(file.path(data, "coloc", "t2d_epic_interact_tcf7l2_region.tsv.gz"), numeric = numeric)
  } else {
    x <- postgwas_read(file.path(data, "sumstats", "bmi_giant_ukbb_hm3.tsv.gz"))
    x <- x[x$SNP %in% eqtl$rsid, ]
    for (column in numeric) x[[column]] <- as.numeric(x[[column]])
    x
  }
  gwas <- gwas[!duplicated(gwas$SNP), ]
  m <- merge(gwas, eqtl, by.x = "SNP", by.y = "rsid")
  same <- m$A1 == m$alt & m$A2 == m$ref
  swap <- m$A1 == m$ref & m$A2 == m$alt
  m <- m[same | swap, ]
  # Both effects must refer to the same allele: the eQTL effect is for alt, the trait effect for A1.
  m$beta_eqtl <- ifelse(m$A1 == m$alt, m$beta, -m$beta)
  maf <- pmin(m$EAF, 1 - m$EAF)
  d1 <- if (trait == "t2d") {
    list(snp = m$SNP, beta = m$BETA, varbeta = m$SE^2, type = "cc", s = 9978 / 22326, N = 22326, MAF = maf)
  } else {
    # BMI is in standard deviation units, so sdY = 1.
    list(snp = m$SNP, beta = m$BETA, varbeta = m$SE^2, type = "quant", N = stats::median(m$N), MAF = maf, sdY = 1)
  }
  d2 <- list(snp = m$SNP, beta = m$beta_eqtl, varbeta = m$se^2, type = "quant", N = max(m$an) / 2, MAF = m$maf, sdY = 1)
  result <- NULL
  utils::capture.output(result <- suppressWarnings(suppressMessages(coloc::coloc.abf(d1, d2))))
  summary <- result$summary
  list(snps = nrow(m), eqtl_min_p = min(m$pvalue), gwas_min_p = min(m$P),
       probabilities = round(summary[c("PP.H0.abf", "PP.H1.abf", "PP.H2.abf", "PP.H3.abf", "PP.H4.abf")], 3),
       top = m$SNP[which.max(result$results$SNP.PP.H4)], result = result)
}

# Step C.7: put the BMI and type 2 diabetes effects on the same allele. Palindromic variants (A/T, C/G) whose
# allele frequency is between 0.42 and 0.58 are dropped: their strand cannot be read from the frequency.
postgwas_harmonise <- function(cfg) {
  x <- postgwas_read(file.path(postgwas_data_dir(cfg), "mr", "bmi_t2d_instruments.tsv"),
                     numeric = c("bmi_eaf", "bmi_beta", "bmi_se", "bmi_p", "t2d_eaf", "t2d_beta", "t2d_se", "t2d_p"))
  start <- nrow(x)
  x <- x[!is.na(x$t2d_beta), ]
  no_outcome <- start - nrow(x)
  same <- x$bmi_effect_allele == x$t2d_effect_allele & x$bmi_other_allele == x$t2d_other_allele
  flip <- x$bmi_effect_allele == x$t2d_other_allele & x$bmi_other_allele == x$t2d_effect_allele
  x <- x[same | flip, ]
  x$t2d_beta_aligned <- ifelse(x$bmi_effect_allele == x$t2d_effect_allele, x$t2d_beta, -x$t2d_beta)
  palindromic <- paste0(x$bmi_effect_allele, x$bmi_other_allele) %in% c("AT", "TA", "CG", "GC")
  ambiguous <- palindromic & x$bmi_eaf > 0.42 & x$bmi_eaf < 0.58
  x <- x[!ambiguous, ]
  attr(x, "counts") <- c(instruments = start, no_outcome = no_outcome, ambiguous = sum(ambiguous), used = nrow(x))
  rownames(x) <- NULL
  x
}

# Step C.8: SNP heritability and genetic correlation with LD score regression (GenomicSEM).
# munge() and ldsc() write their files in the working folder, so they run inside guided_path(cfg, "C.8", "ldsc").
# Type 2 diabetes is put on the liability scale: sample prevalence 9,978 / 22,326 and population prevalence
# population_prev (an assumption that the lesson states).
postgwas_ldsc <- function(cfg, population_prev = 0.08) {
  data <- postgwas_data_dir(cfg)
  work <- guided_path(cfg, "C.8", "ldsc")
  dir.create(work, recursive = TRUE, showWarnings = FALSE)
  work <- normalizePath(work, winslash = "/", mustWork = TRUE)
  if (!dir.exists(file.path(work, "eur_w_ld_chr"))) utils::untar(file.path(data, "ldsc", "eur_w_ld_chr.tgz"), exdir = work)
  hm3 <- file.path(work, "w_hm3.snplist")
  if (!file.exists(hm3)) writeLines(readLines(gzfile(file.path(data, "ldsc", "w_hm3.snplist.gz"))), hm3)
  previous <- setwd(work)
  on.exit(setwd(previous), add = TRUE)
  utils::capture.output(GenomicSEM::munge(
    files = file.path(data, "sumstats", c("t2d_epic_interact_hm3.tsv.gz", "bmi_giant_ukbb_hm3.tsv.gz")),
    hm3 = hm3, trait.names = c("T2D", "BMI"), N = c(22326, NA)))
  ld <- file.path(work, "eur_w_ld_chr/")
  utils::capture.output(fit <- GenomicSEM::ldsc(traits = c("T2D.sumstats.gz", "BMI.sumstats.gz"),
    sample.prev = c(9978 / 22326, NA), population.prev = c(population_prev, NA), ld = ld, wld = ld,
    trait.names = c("T2D", "BMI")))
  se <- matrix(0, 2, 2)
  se[lower.tri(se, diag = TRUE)] <- sqrt(diag(fit$V))
  se[upper.tri(se)] <- t(se)[upper.tri(se)]
  h2 <- diag(fit$S)
  data.frame(
    quantity = c("h2 T2D (liability scale)", "h2 BMI", "genetic correlation", "intercept T2D", "intercept BMI",
                 "cross-trait intercept"),
    estimate = round(c(h2, fit$S[2, 1] / sqrt(prod(h2)), diag(fit$I), fit$I[2, 1]), 4),
    se = round(c(diag(se), se[2, 1] / sqrt(prod(h2)), NA, NA, NA), 4))
}

# Step C.9: the precomputed MAGMA gene results, with a Bonferroni threshold over the tested genes.
postgwas_magma <- function(cfg) {
  x <- postgwas_read(file.path(postgwas_data_dir(cfg), "magma", "t2d_epic_interact.genes.out.tsv.gz"),
                     numeric = c("NSNPS", "ZSTAT", "P"))
  x <- x[order(x$P), ]
  x$bonferroni <- x$P < 0.05 / nrow(x)
  rownames(x) <- NULL
  x
}
