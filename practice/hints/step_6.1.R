# Hint for step 6.1: replace each ___ with the right option or threshold.
# 1. Export the number of copies of the counted allele at the best variant of 6.4.
best <- results$ID[which.min(results$P)]
report <- guided_path(cfg, "6.1", "example")
run_plink(cfg, c("--pfile", final, "___", best, "___", "A", "--out", report))
x <- read.table(paste0(report, ".raw"), header = TRUE, check.names = FALSE)
psam <- guided_table(paste0(final, ".psam"))
example <- data.frame(case = as.numeric(psam$Disease[match(x$IID, psam$IID)] == "2"), dosage = as.numeric(x[[7]]))
# 2. Compare the odds of disease in carriers and non-carriers.
tab <- table(case = example$case == 1, carrier = example$dosage > 0)
print(tab)
carrier_or <- tab["TRUE", "TRUE"] * tab["FALSE", "FALSE"] / (tab["FALSE", "TRUE"] * tab["TRUE", "FALSE"])
# 3. Fit the additive logistic model without covariates.
fit <- glm(case ~ dosage, data = example, family = binomial())
print(summary(fit)$coefficients)
practice_record(cfg, "6.1", variant = best, counted_allele = names(x)[7], carrier_odds_ratio = carrier_or,
  per_copy_odds_ratio = unname(exp(coef(fit)["dosage"])))
