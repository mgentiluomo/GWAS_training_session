# Hint for step 7.5: replace each ___ with the right option or threshold.
report <- guided_path(cfg, "7.5", "clump")
run_plink(cfg, c("--pfile", final, "___", paste0(guided_path(cfg, "6.4", "association"), ".Disease.glm.logistic.hybrid"),
  "___", "ID", "___", "P", "___", "5e-8", "___", "1e-5",
  "___", "0.1", "___", "250", "___", "--out", report))
clumps <- guided_table(paste0(report, ".clumps"))
print(clumps[, c("CHROM", "POS", "ID", "P", "TOTAL")])
practice_record(cfg, "7.5", clumps = nrow(clumps), leads = paste(sort(clumps$ID), collapse = ","))
