# Hint for step 6.8: replace each ___ with the right option or threshold.
results <- guided_association(guided_path(cfg, "6.4", "association"))
stats <- guided_standardise_scan(results)
guided_check_summary(stats, rows = nrow(results))
guided_write_summary(stats, guided_summary_path(cfg))
stats <- guided_summary_stats(cfg)
# The check compares the content of your file (variants, alleles, sample size, direction and significance)
# with the reference. practice_summary_content() reads the file written above.
practice_record(cfg, "6.8", rows = nrow(stats), check = list(content = practice_summary_content(cfg)))
