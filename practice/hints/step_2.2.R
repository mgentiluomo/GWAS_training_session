# Hint for step 2.2: replace each ___ with the right option or threshold.
# 1. Convert the laboratory files to PGEN, PVAR and PSAM files.
out <- guided_path(cfg, "2.2")
run_plink(cfg, c("--bfile", cfg$input, "--make-pgen", "--out", out), paste0(out, c(".pgen", ".pvar", ".psam")))
# 2. Record the numbers of samples and variants.
practice_record(cfg, "2.2", out)
