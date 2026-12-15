# Hint for step 3.5: replace each ___ with the right option or threshold.
# 1. Measure F on the pruned variants.
report <- guided_path(cfg, "3.5", "het")
run_plink(cfg, c("--pfile", guided_path(cfg, "3.3"), "___", paste0(guided_path(cfg, "3.4", "prune"), ".prune.in"), "___", "--out", report))
het <- guided_table(paste0(report, ".het"))
f <- as.numeric(het$F)
mean_f <- mean(f); sd_f <- sqrt(mean((f - mean_f)^2))
# 2. Remove samples with low F (excess heterozygosity) and flag samples with high F for review.
low <- het$IID[f < mean_f - ___ * sd_f]
high <- het$IID[f > mean_f + ___ * sd_f]
guided_list(high, guided_path(cfg, "3.5", "flag_high.txt"), TRUE)
remove_file <- guided_list(low, guided_path(cfg, "3.5", "remove.txt"), TRUE)
run_plink(cfg, c("--pfile", guided_path(cfg, "3.3"), "___", remove_file, "--make-pgen", "--out", guided_path(cfg, "3.5")))
practice_record(cfg, "3.5", guided_path(cfg, "3.5"), mean_F = mean_f, SD_F = sd_f, low_removed = length(low),
  high_flagged = length(high))
