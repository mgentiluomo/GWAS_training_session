# Hint for step 5.6: replace each ___ with the right option or threshold.
eur <- metadata$SuperPop[match(ref$IID, metadata$IID)] == "EUR"
columns <- paste0("PC", 1:4, "_AVG")
r <- sapply(ref[eur, columns, drop = FALSE], as.numeric)
s <- sapply(study[columns], as.numeric)
centre <- colMeans(r)
spread <- sqrt(colMeans(sweep(r, 2, centre, "-")^2))
z <- sweep(sweep(s, 2, centre, "-"), 2, spread, "/")
bad <- study$IID[apply(abs(z), 1, max) > ___]
remove <- guided_list(bad, guided_path(cfg, "5.6", "remove.txt"), TRUE)
run_plink(cfg, c("--pfile", guided_path(cfg, "4.5"), "___", remove, "--make-pgen", "--out", guided_path(cfg, "5.6")))
psam <- guided_table(paste0(guided_path(cfg, "5.6"), ".psam"))
outlier_status <- guided_table(paste0(guided_path(cfg, "4.5"), ".psam"))
outlier_status <- outlier_status$Disease[match(bad, outlier_status$IID)]
practice_record(cfg, "5.6", guided_path(cfg, "5.6"), outliers = length(bad), outlier_cases = sum(outlier_status == "2"),
  final_cases = sum(psam$Disease == "2"), final_controls = sum(psam$Disease == "1"))
