# Hint for step 6.7: replace each ___ with the right option or threshold.
summary <- data.frame(samples = nrow(psam), finite_tests = sum(valid_p(results$P)),
  genome_wide = sum(results$P[valid_p(results$P)] < 5e-8),
  lambda_autosomes = lambda_gc(results$P[results$CHROM %in% as.character(1:22)]))
guided_write(summary, guided_path(cfg, "6.7", "summary.tsv"))
print(summary)
practice_record(cfg, "6.7", genome_wide = summary$genome_wide, lambda_autosomes = summary$lambda_autosomes)
