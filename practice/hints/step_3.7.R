# Hint for step 3.7: replace each ___ with the right option or threshold.
# 1. Calculate the median call rate of each plate.
report <- guided_path(cfg, "3.7", "missing")
run_plink(cfg, c("--pfile", guided_path(cfg, "3.6"), "___", "sample-only", "--out", report))
missing <- guided_table(paste0(report, ".smiss"))
metadata <- guided_metadata(cfg)
plate <- metadata$Plate[match(missing$IID, metadata$IID)]
median_missing <- tapply(as.numeric(missing$F_MISS), plate, median)
print(sort(1 - median_missing))
# 2. Find the plate with the most missing calls. Remove it only if it stands out: its median call rate is
#    more than 0.5 percentage points below the typical plate. Otherwise remove nothing.
worst <- names(which.max(median_missing))
gap <- median_missing[[worst]] - median(median_missing)
faulty <- gap > 0.005
cat("Worst plate:", worst, "- its median missing rate is", signif(gap, 3), "above the typical plate.",
  if (faulty) "It stands out and is removed.\n" else "It does not stand out, so no plate is removed.\n")
removed_ids <- if (faulty) missing$IID[plate == worst] else character()
remove_file <- guided_list(removed_ids, guided_path(cfg, "3.7", "remove.txt"), TRUE)
run_plink(cfg, c("--pfile", guided_path(cfg, "3.6"), if (faulty) c("___", remove_file), "--make-pgen", "--out", guided_path(cfg, "3.7")))
practice_record(cfg, "3.7", guided_path(cfg, "3.7"), worst_plate = worst, plate_removed = faulty,
  samples_removed = length(removed_ids))
