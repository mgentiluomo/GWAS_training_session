# Hint for step 3.6: replace each ___ with the right option or threshold.
# 1. Compare pairs of samples with KING on the pruned variants.
report <- guided_path(cfg, "3.6", "king")
run_plink(cfg, c("--pfile", guided_path(cfg, "3.5"), "___", paste0(guided_path(cfg, "3.4", "prune"), ".prune.in"),
  "___", "___", "0.0442", "--out", report))
kin <- guided_table(paste0(report, ".kin0"))
kin <- kin[order(-as.numeric(kin$KINSHIP)), ]
print(kin[, c("IID1", "IID2", "KINSHIP")])
# 2. Apply the course rules: labelled repeats, unlabelled duplicates, then close relatives.
metadata <- guided_metadata(cfg)
remove <- character()
for (i in seq_len(nrow(kin))) {
  a <- kin$IID1[i]; b <- kin$IID2[i]; value <- as.numeric(kin$KINSHIP[i])
  if (value > 0.354) {
    if (endsWith(a, "_R2") || endsWith(b, "_R2")) {
      remove <- union(remove, if (endsWith(a, "_R2")) a else b)
    } else {
      ai <- match(a, metadata$IID); bi <- match(b, metadata$IID)
      same <- identical(unname(unlist(metadata[ai, c("SEX", "Age", "Disease")])),
                        unname(unlist(metadata[bi, c("SEX", "Age", "Disease")])))
      remove <- union(remove, if (same) max(a, b) else c(a, b))
    }
  } else if (value > ___ && !a %in% remove && !b %in% remove) remove <- union(remove, max(a, b))
}
remove_file <- guided_list(remove, guided_path(cfg, "3.6", "remove.txt"), TRUE)
run_plink(cfg, c("--pfile", guided_path(cfg, "3.5"), "___", remove_file, "--make-pgen", "--out", guided_path(cfg, "3.6")))
practice_record(cfg, "3.6", guided_path(cfg, "3.6"), pairs_above_0.0442 = nrow(kin),
  pairs_above_0.354 = sum(as.numeric(kin$KINSHIP) > 0.354), removed = length(remove))
