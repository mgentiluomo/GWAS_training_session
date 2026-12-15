# Hint for step 2.3: replace each ___ with the right option or threshold.
# 1. Read the sample and variant tables of the converted files and check the sample IDs.
samples <- guided_table(paste0(guided_path(cfg, "2.2"), ".psam"))
variants <- guided_table(paste0(guided_path(cfg, "2.2"), ".pvar"))
head(samples); head(variants)
check_ids(samples, "Laboratory samples", verbose = TRUE)
practice_record(cfg, "2.3", chromosomes = length(unique(variants$CHROM)),
  replicate_wells = sum(endsWith(samples$IID, "_R2")))
