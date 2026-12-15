# Hint for step 3.2: replace each ___ with the right option or threshold.
# 1. Remove samples with more than 2% of calls missing.
run_plink(cfg, c("--pfile", guided_path(cfg, "3.1"), "___", ___, "--make-pgen", "--out", guided_path(cfg, "3.2")))
practice_record(cfg, "3.2", guided_path(cfg, "3.2"))
