# Hint for step 6.8: replace each ___ with the right option or threshold.
results <- guided_association(guided_path(cfg, "6.4", "association"))
stats <- guided_standardise_scan(results)
guided_check_summary(stats, rows = nrow(results))
guided_write_summary(stats, guided_summary_path(cfg))
stats <- guided_summary_stats(cfg)
# The check compares the content of your file (variants, alleles, odds ratios and p-values) with the reference.
content <- paste(stats$variant_id, stats$effect_allele, sprintf("%.3f", stats$odds_ratio), sprintf("%.2e", stats$p_value), collapse = "\n")
practice_record(cfg, "6.8", rows = nrow(stats), check = list(content = content))
