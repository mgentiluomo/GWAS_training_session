# Hint for step 3.3: replace each ___ with the right option or threshold.
# 1. Label the pseudo-autosomal regions and compare recorded sex with the X and Y results.
split <- guided_path(cfg, "3.3", "par")
report <- guided_path(cfg, "3.3", "sexcheck")
run_plink(cfg, c("--pfile", guided_path(cfg, "3.2"), "___", "b38", "--make-pgen", "--out", split))
run_plink(cfg, c("--pfile", split, "___", "max-female-xf=0.2", "min-male-xf=0.8",
  "max-female-ycount=100", "min-male-ycount=1000", "--out", report))
# 2. Remove the samples whose status is not OK.
sexcheck <- guided_table(paste0(report, ".sexcheck"))
print(sexcheck[sexcheck$STATUS != "OK", ])
remove_file <- guided_list(sexcheck$IID[sexcheck$STATUS != "OK"], guided_path(cfg, "3.3", "remove.txt"), TRUE)
run_plink(cfg, c("--pfile", split, "___", remove_file, "--make-pgen", "--out", guided_path(cfg, "3.3")))
practice_record(cfg, "3.3", guided_path(cfg, "3.3"), sex_problems = sum(sexcheck$STATUS != "OK"))
