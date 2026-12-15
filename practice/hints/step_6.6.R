# Hint for step 6.6: replace each ___ with the right option or threshold.
minor <- pmin(results$A1_FREQ, 1 - results$A1_FREQ)
candidates <- which(results$CHROM %in% as.character(1:22) & valid_p(results$P) & minor > 0)
chosen <- results$ID[candidates[which.min(minor[candidates])]]
guided_list(chosen, guided_path(cfg, "6.6", "variant.txt"))
run_plink(cfg, c("--pfile", final, "___", chosen, "___", guided_path(cfg, "6.3", "covariates.tsv"),
  "___", "Age,PC1-PC10", "___", "___", "firth", "sex", "hide-covar", "--out", guided_path(cfg, "6.6", "firth")))
comparison <- guided_association(guided_path(cfg, "6.6", "firth"))
print(results[results$ID == chosen, c("ID", "A1", "OR", "P")]); print(comparison[, c("ID", "A1", "OR", "P")])
practice_record(cfg, "6.6", variant = chosen, firth_odds_ratio = comparison$OR[1])
