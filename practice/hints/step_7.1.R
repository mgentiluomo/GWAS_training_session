# Hint for step 7.1: replace each ___ with the right option or threshold.
stats <- guided_summary_stats(cfg)
autosomal <- stats$chromosome %in% as.character(1:22)
save_plot(guided_path(cfg, "7.1", "qq.png"), function() plot_qq(stats$p_value[autosomal], "Practice GWAS: autosomal QQ plot"))
plot_data <- data.frame(CHROM = suppressWarnings(as.numeric(stats$chromosome)), POS = stats$base_pair_location, P = stats$p_value)
leads <- region_leads(plot_data$CHROM, plot_data$POS, plot_data$P)
plot_data$LABEL <- NA_character_
plot_data$LABEL[leads$index] <- guided_variant_labels(cfg, leads$chromosome, leads$position, stats$variant_id[leads$index])
save_plot(guided_path(cfg, "7.3", "manhattan.png"), function() plot_manhattan(plot_data, "Practice GWAS: age, sex and ten PCs",
  suggestive = TRUE, label_leads = TRUE, max_labels = 6))
practice_record(cfg, "7.1", qq_points = sum(valid_p(stats$p_value[autosomal])),
  qq_max_minus_log10_p = max(-log10(stats$p_value[autosomal][valid_p(stats$p_value[autosomal])])))
practice_record(cfg, "7.2", lambda_autosomes = lambda_gc(stats$p_value[autosomal]))
practice_record(cfg, "7.3", `regions_below_5e-8` = nrow(leads),
  labels = paste(sort(plot_data$LABEL[leads$index]), collapse = ","))
