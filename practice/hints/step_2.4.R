# Hint for step 2.4: replace each ___ with the right option or threshold.
# 1. Measure missing calls for each sample and each variant.
out <- guided_path(cfg, "2.4", "missing")
run_plink(cfg, c("--pfile", guided_path(cfg, "2.2"), "___", "--out", out))
smiss <- guided_table(paste0(out, ".smiss")); vmiss <- guided_table(paste0(out, ".vmiss"))
summary(as.numeric(smiss$F_MISS)); summary(as.numeric(vmiss$F_MISS))
# 2. Record how many samples and variants miss more than 2% of their calls.
# chrY variants have no value (NaN) here because sex is not set yet, so they are left out of the count.
practice_record(cfg, "2.4", samples_above_2pc = sum(as.numeric(smiss$F_MISS) > 0.02, na.rm = TRUE),
  variants_above_2pc = sum(as.numeric(vmiss$F_MISS) > 0.02, na.rm = TRUE))
