# Hint for step 2.7: replace each ___ with the right option or threshold.
# 1. Match the sample sheet with disease status, age and recorded sex.
metadata <- guided_metadata(cfg)
pheno <- metadata[c("FID", "IID", "SEX", "Age", "Disease")]
names(pheno)[1] <- "#FID"
pheno_file <- guided_path(cfg, "2.7", "phenotypes.tsv")
guided_write(pheno, pheno_file)
# 2. Add recorded sex and disease status to a new copy of the files.
run_plink(cfg, c("--pfile", guided_path(cfg, "2.5"), "___", pheno_file,
  "___", pheno_file, "___", "Disease", "--make-pgen", "--out", guided_path(cfg, "2.7")))
practice_record(cfg, "2.7", guided_path(cfg, "2.7"), cases = sum(metadata$Disease == "2"),
  controls = sum(metadata$Disease == "1"))
