# Hint for step 5.5: replace each ___ with the right option or threshold.
ref <- guided_table(paste0(guided_path(cfg, "5.4", "ref_scores"), ".sscore"))
study <- guided_table(paste0(guided_path(cfg, "5.4", "study_scores"), ".sscore"))
metadata <- guided_table(file.path(cfg$data_dir, "pca_reference", "ref1000g_grch38.psam"))
group <- metadata$SuperPop[match(ref$IID, metadata$IID)]
levels <- sort(unique(group)); code <- match(group, levels)
colours <- c("#0072B2", "#D55E00", "#009E73", "#CC79A7", "#E69F00")
plot_components <- function(x, y, file) {
  png(file, width = 1400, height = 850, res = 140)
  par(mar = c(5, 4.5, 4, 9))
  plot(as.numeric(ref[[paste0("PC", x, "_AVG")]]), as.numeric(ref[[paste0("PC", y, "_AVG")]]), col = colours[code], pch = code,
    xlab = paste0("Reference PC", x, " score"), ylab = paste0("Reference PC", y, " score"),
    main = paste0("Reference and projected practice study: PC", x, " and PC", y))
  points(as.numeric(study[[paste0("PC", x, "_AVG")]]), as.numeric(study[[paste0("PC", y, "_AVG")]]), pch = 20, cex = 0.4, col = "#333333")
  legend("topright", inset = c(-0.21, 0), xpd = TRUE, legend = c(levels, "Study projection"), col = c(colours[seq_along(levels)], "#333333"), pch = c(seq_along(levels), 20), cex = 0.8)
  invisible(dev.off())
}
files <- c(guided_path(cfg, "5.5", "reference_projection.png"), guided_path(cfg, "5.5", "reference_projection_pc1_pc3.png"))
plot_components(1, 2, files[1]); plot_components(1, 3, files[2])
for (file in files) cat("The plot was saved to ", file, "\n", sep = "")
