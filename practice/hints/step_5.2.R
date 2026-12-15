# Hint for step 5.2: replace each ___ with the right option or threshold.
# 1. Keep the sites shared by the study and the 1000 Genomes reference, and check that they agree.
reference <- file.path(cfg$data_dir, "pca_reference", "ref1000g_grch38")
study <- guided_table(paste0(guided_path(cfg, "4.5"), ".pvar"))
ref <- guided_table(paste0(reference, ".pvar"))
common <- sort(intersect(study$ID, ref$ID))
guided_list(common, guided_path(cfg, "5.2", "common.txt"))
a <- match(common, study$ID); b <- match(common, ref$ID)
pair <- function(a, b) ifelse(a < b, paste0(a, b), paste0(b, a))
stopifnot(all(sub("^chr", "", study$CHROM[a]) == sub("^chr", "", ref$CHROM[b])),
  all(study$POS[a] == ref$POS[b]), all(pair(study$REF[a], study$ALT[a]) == pair(ref$REF[b], ref$ALT[b])))
practice_record(cfg, "5.2", shared_sites = length(common))
