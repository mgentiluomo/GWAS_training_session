# Hint for step 7.8: replace each ___ with the right option or threshold.
clumps <- guided_table(paste0(guided_path(cfg, "7.5", "clump"), ".clumps"))
lead <- stats[match(clumps$ID, stats$variant_id), c("chromosome", "base_pair_location", "variant_id", "effect_allele", "odds_ratio", "beta", "standard_error", "p_value", "n")]
lead$ci_low <- exp(lead$beta - 1.96 * lead$standard_error)
lead$ci_high <- exp(lead$beta + 1.96 * lead$standard_error)
lead$label <- guided_variant_labels(cfg, lead$chromosome, lead$base_pair_location, lead$variant_id)
guided_write(lead, guided_path(cfg, "7.8", "leads.tsv"))
practice_record(cfg, "7.8", leads = nrow(lead),
  check = list(table = paste(lead$variant_id, lead$effect_allele, sprintf("%.3f", lead$odds_ratio), collapse = "\n")))
print(lead)
# 2. See which steps match the reference run.
practice_check_summary(cfg)
# 3. Your progress codes for the badge (record your email first, see "Progress codes and badge").
if (file.exists(file.path(practice_results_root, "identity.txt"))) practice_codes(cfg)
cat("Send your tutor these files:", file.path(cfg$out, "practice_log.tsv"), "and", file.path(cfg$out, "practice_check.tsv"), "\n")
