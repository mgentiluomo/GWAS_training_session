# Hint for step 3.4: replace each ___ with the right option or threshold.
# 1. Select variants with weaker correlations, outside the long-range LD regions.
regions <- guided_high_ld(cfg)
run_plink(cfg, c("--pfile", guided_path(cfg, "3.3"), "___", "1-22", "___", "0.05", "___", "0.02",
  "___", "bed1", regions, "___", "200kb", "0.2", "--out", guided_path(cfg, "3.4", "prune")))
pruned <- readLines(paste0(guided_path(cfg, "3.4", "prune"), ".prune.in"))
practice_record(cfg, "3.4", pruned_variants = length(pruned))
