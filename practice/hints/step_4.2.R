# Hint for step 4.2: replace each ___ with the right option or threshold.
report <- guided_path(cfg, "4.2", "missing")
run_plink(cfg, c("--pfile", guided_path(cfg, "4.1"), "___", "--out", report))
x <- guided_table(paste0(report, ".missing"))
p <- as.numeric(x$P)
exclude <- guided_list(x$ID[!is.na(p) & p < ___], guided_path(cfg, "4.2", "exclude.txt"))
run_plink(cfg, c("--pfile", guided_path(cfg, "4.1"), "___", exclude, "--make-pgen", "--out", guided_path(cfg, "4.2")))
practice_record(cfg, "4.2", guided_path(cfg, "4.2"), differential_missingness = sum(!is.na(p) & p < ___))
