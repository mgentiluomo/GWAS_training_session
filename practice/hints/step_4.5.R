# Hint for step 4.5: replace each ___ with the right option or threshold.
# 1. Find X, Y and MT variants with impossible calls in more than 1% of the people checked.
report <- guided_path(cfg, "4.5", "sexchr")
run_plink(cfg, c("--pfile", guided_path(cfg, "4.4"), "___", "X,Y,MT", "___", "A", "--out", report))
header <- strsplit(readLines(paste0(report, ".raw"), n = 1L), "[[:space:]]+")[[1]]
raw <- read.table(paste0(report, ".raw"), header = TRUE, check.names = FALSE, quote = "", comment.char = "",
  colClasses = c(rep("character", 6), rep("integer", length(header) - 6L)), na.strings = "NA")
genotypes <- as.matrix(raw[, -(1:6), drop = FALSE]); genotypes[is.na(genotypes)] <- -1L
ids <- sub("_[^_]+$", "", names(raw)[-(1:6)])
pvar <- guided_table(paste0(guided_path(cfg, "4.4"), ".pvar"))
chromosome <- pvar$CHROM[match(ids, pvar$ID)]
wrong <- numeric(length(ids))
wrong[chromosome == "X"] <- colMeans(genotypes[raw$SEX == "1", chromosome == "X", drop = FALSE] == 1L)
wrong[chromosome == "Y"] <- colMeans(genotypes[raw$SEX == "2", chromosome == "Y", drop = FALSE] >= 0L)
wrong[chromosome == "MT"] <- colMeans(genotypes[, chromosome == "MT", drop = FALSE] == 1L)
exclude <- guided_list(ids[wrong > 0.01], guided_path(cfg, "4.5", "exclude.txt"))
sex_state <- guided_path(cfg, "4.5", "sex_state")
run_plink(cfg, c("--pfile", guided_path(cfg, "4.4"), "___", exclude, "--make-pgen", "--out", sex_state))
# 2. Rename variants by position and alleles and remove duplicated entries.
run_plink(cfg, c("--pfile", sex_state, "___", "@:#:$r:$a", "___", "exclude-mismatch", "list",
  "--make-pgen", "--out", guided_path(cfg, "4.5")))
practice_record(cfg, "4.5", guided_path(cfg, "4.5"), x_errors = sum(wrong[chromosome == "X"] > 0.01),
  y_errors = sum(wrong[chromosome == "Y"] > 0.01), mt_errors = sum(wrong[chromosome == "MT"] > 0.01))
rm(raw, genotypes); invisible(gc())
