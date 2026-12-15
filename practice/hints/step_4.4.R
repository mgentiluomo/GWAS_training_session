# Hint for step 4.4: replace each ___ with the right option or threshold.
# 1. Test HWE in the controls on chromosomes 1 to 22, with the sample-size-aware cutoff of the course.
psam <- guided_table(paste0(guided_path(cfg, "4.3"), ".psam"))
controls <- guided_list(psam$IID[psam$Disease == "1"], guided_path(cfg, "4.4", "controls.txt"), TRUE)
report <- guided_path(cfg, "4.4", "hardy")
run_plink(cfg, c("--pfile", guided_path(cfg, "4.3"), "___", controls, "___", "1-22", "___", "midp", "--out", report))
hwe <- guided_table(paste0(report, ".hardy"))
n_control <- as.numeric(hwe$HOM_A1_CT) + as.numeric(hwe$HET_A1_CT) + as.numeric(hwe$TWO_AX_CT)
cutoff <- 10^(log10(___) - 0.001 * pmax(0, n_control - 1000))
p <- as.numeric(hwe$MIDP)
exclude <- guided_list(hwe$ID[!is.na(p) & p < cutoff], guided_path(cfg, "4.4", "exclude.txt"))
run_plink(cfg, c("--pfile", guided_path(cfg, "4.3"), "___", exclude, "--make-pgen", "--out", guided_path(cfg, "4.4")))
practice_record(cfg, "4.4", guided_path(cfg, "4.4"), hwe_failures = sum(!is.na(p) & p < cutoff))
