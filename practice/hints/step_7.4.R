# Hint for step 7.4: replace each ___ with the right option or threshold.
p <- stats$p_value[valid_p(stats$p_value)]
threshold <- data.frame(rule = c("Conventional GWAS", "Bonferroni for this scan", "BH adjusted p at 0.05"),
  threshold = c(5e-8, 0.05 / length(p), 0.05),
  discoveries = c(sum(p < 5e-8), sum(p < 0.05 / length(p)), sum(p.adjust(p, method = "BH") < 0.05)))
print(threshold)
practice_record(cfg, "7.4", bonferroni = threshold$discoveries[2], bh = threshold$discoveries[3])
