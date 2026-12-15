# Hint for step 5.4: replace each ___ with the right option or threshold.
reference <- file.path(cfg$data_dir, "pca_reference", "ref1000g_grch38")
common <- guided_path(cfg, "5.2", "common.txt")
fit <- guided_path(cfg, "5.4", "reference")
run_plink(cfg, c("--pfile", reference, "___", common, "___", "___", "10", "allele-wts", "--out", fit))
weights <- guided_table(paste0(fit, ".eigenvec.allele"))
id_column <- match("ID", names(weights)); allele_column <- match("A1", names(weights))
first_pc <- match("PC1", names(weights))
score <- c("___", paste0(fit, ".afreq"), "___", paste0(fit, ".eigenvec.allele"),
  id_column, allele_column, "header-read", "no-mean-imputation", "variance-standardize",
  "___", paste0(first_pc, "-", first_pc + 9L))
run_plink(cfg, c("--pfile", reference, "___", common, score, "--out", guided_path(cfg, "5.4", "ref_scores")))
run_plink(cfg, c("--pfile", guided_path(cfg, "4.5"), "___", common, score, "--out", guided_path(cfg, "5.4", "study_scores")))
