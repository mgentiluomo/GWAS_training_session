# Hint for step 5.7: replace each ___ with the right option or threshold.
regions <- guided_high_ld(cfg)
prune <- guided_path(cfg, "5.7", "prune")
run_plink(cfg, c("--pfile", guided_path(cfg, "5.6"), "___", "1-22", "___", "0.05", "___", "bed1", regions,
  "___", "200kb", "0.2", "--out", prune))
report <- guided_path(cfg, "5.7", "pca")
run_plink(cfg, c("--pfile", guided_path(cfg, "5.6"), "___", paste0(prune, ".prune.in"), "___", "10", "--out", report))
eigenvalues <- scan(paste0(report, ".eigenval"), quiet = TRUE)
png(guided_path(cfg, "5.7", "scree.png"), width = 1000, height = 700, res = 130)
plot(seq_along(eigenvalues), eigenvalues, type = "b", pch = 16, xlab = "PC number", ylab = "Eigenvalue", main = "Final cohort: first ten PCs")
invisible(dev.off())
practice_record(cfg, "5.7", eigenvalue_PC1 = eigenvalues[1], eigenvalue_PC2 = eigenvalues[2])
