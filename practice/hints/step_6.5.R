# Hint for step 6.5: replace each ___ with the right option or threshold.
results <- guided_association(guided_path(cfg, "6.4", "association"))
valid <- results[valid_p(results$P), ]
valid$CI_LOW <- exp(log(valid$OR) - 1.96 * valid[["LOG(OR)_SE"]])
valid$CI_HIGH <- exp(log(valid$OR) + 1.96 * valid[["LOG(OR)_SE"]])
top <- valid[order(valid$P), c("CHROM", "POS", "ID", "A1", "OBS_CT", "OR", "CI_LOW", "CI_HIGH", "P")]
print(head(top, 15))
guided_write(head(top, 20), guided_path(cfg, "6.5", "top20.tsv"))
