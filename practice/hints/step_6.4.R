# Hint for step 6.4: replace each ___ with the right option or threshold.
out <- guided_path(cfg, "6.4", "association")
run_plink(cfg, c("--pfile", final, "___", "0.01", "___", guided_path(cfg, "6.3", "covariates.tsv"),
  "___", "Age,PC1-PC10", "___", "___", "sex", "hide-covar", "firth-fallback", "--out", out))
results <- guided_association(out)
valid <- valid_p(results$P)
practice_record(cfg, "6.4", final, tests = sum(valid), genome_wide = sum(results$P[valid] < 5e-8),
  lambda_autosomes = lambda_gc(results$P[results$CHROM %in% as.character(1:22)]))
