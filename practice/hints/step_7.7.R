# Hint for step 7.7: replace each ___ with the right option or threshold.
no_pc <- guided_path(cfg, "7.7", "no_pcs")
run_plink(cfg, c("--pfile", final, "___", "0.01", "___", guided_path(cfg, "6.3", "covariates.tsv"),
  "___", "Age", "___", "___", "sex", "hide-covar", "firth-fallback", "--out", no_pc))
metadata <- guided_metadata(cfg)
all_covar <- metadata[c("FID", "IID", "Age")]; names(all_covar)[1] <- "#FID"
all_file <- guided_path(cfg, "7.7", "all_ages.tsv"); guided_write(all_covar, all_file)
no_qc <- guided_path(cfg, "7.7", "no_qc_no_pcs")
run_plink(cfg, c("--pfile", guided_path(cfg, "2.7"), "___", "0.01", "___", all_file,
  "___", "Age", "___", "___", "sex", "hide-covar", "firth-fallback", "--out", no_qc))
a <- guided_standardise_scan(guided_association(no_pc))
b <- guided_standardise_scan(guided_association(no_qc))
autosomal_p <- function(x) x$p_value[x$chromosome %in% as.character(1:22)]
summarise <- function(x) c(finite_tests = sum(valid_p(x$p_value)), hits = sum(x$p_value[valid_p(x$p_value)] < 5e-8),
  lambda = lambda_gc(autosomal_p(x)))
comparison <- rbind(main = summarise(stats), no_PCs = summarise(a), no_QC_no_PCs = summarise(b))
print(comparison)
save_plot(guided_path(cfg, "7.7", "qq_comparison.png"), function() {
  par(mfrow = c(1, 3))
  limits <- c(0, max(-log10(c(autosomal_p(b), autosomal_p(a), autosomal_p(stats)))))
  plot_qq(autosomal_p(b), "No QC, no PCs", ylim = limits)
  plot_qq(autosomal_p(a), "QC, no PCs", ylim = limits)
  plot_qq(autosomal_p(stats), "QC + ten PCs", ylim = limits)
}, width = 2100, height = 750)
practice_record(cfg, "7.7", hits_no_pcs = comparison["no_PCs", "hits"], lambda_no_pcs = comparison["no_PCs", "lambda"],
  hits_no_qc_no_pcs = comparison["no_QC_no_PCs", "hits"], lambda_no_qc_no_pcs = comparison["no_QC_no_PCs", "lambda"])
