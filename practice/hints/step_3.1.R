# Hint for step 3.1: replace each ___ with the right option or threshold.
# 1. Remove samples, then variants, with more than 10% of calls missing.
rough <- guided_path(cfg, "3.1", "samples")
run_plink(cfg, c("--pfile", guided_path(cfg, "2.7"), "___", ___, "--make-pgen", "--out", rough))
run_plink(cfg, c("--pfile", rough, "___", ___, "--make-pgen", "--out", guided_path(cfg, "3.1")))
practice_record(cfg, "3.1", guided_path(cfg, "3.1"))
