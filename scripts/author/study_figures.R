# study_figures.R
# Copyright (c) 2026 Manuel Gentiluomo. Released under the MIT licence.
#
# Draws the study figures of the GWAS practical course from a finished reference run.
# The script only reads its inputs; it writes PNG files to the output folder and nothing else.
#
# Usage (from any folder):
#   Rscript study_figures.R <reference_run> [--out=<folder>] [--data=<folder>]
#                           [--module-a=<folder>] [--module-p=<folder>]
#
#   <reference_run>  folder holding the s2-2_... to s7-8_... files of the guided path
#   --out            folder for the PNG files (default: the folder of this script)
#   --data           course data folder holding array/, lab_export/, pca_reference/ (data release 2026.1)
#   --module-a       folder holding sA-8_quality_chr22.tsv
#   --module-p       folder holding the sP-1_..., sP-2_... and sP-3_... files
#
# Style: white background, sans font, Okabe-Ito colours, meaning never by colour alone,
# 300 dpi, 6.5 inches wide, no title inside the plot (captions belong in the guide).
# A figure whose input files are missing is skipped and reported at the end.

# ---------------------------------------------------------------------------------------------
# Arguments and paths
# ---------------------------------------------------------------------------------------------
args <- commandArgs(trailingOnly = TRUE)
script_dir <- local({
  a <- grep("^--file=", commandArgs(FALSE), value = TRUE)
  if (length(a)) dirname(normalizePath(sub("^--file=", "", a[1]))) else getwd()
})
named <- function(key, default) {
  hit <- grep(paste0("^--", key, "="), args, value = TRUE)
  if (length(hit)) sub(paste0("^--", key, "="), "", hit[1]) else default
}
positional <- args[!startsWith(args, "--")]
if (!length(positional)) stop("Give the reference run folder as the first argument.", call. = FALSE)
ref_run <- normalizePath(positional[1], winslash = "/", mustWork = TRUE)
build_dir <- dirname(ref_run)
out_dir <- named("out", script_dir)
data_dir <- named("data", "C:/Users/Public/GWAS_training_session/data/course")
module_a <- named("module-a", file.path(build_dir, "render_output"))
module_p <- named("module-p", "C:/WEB_site/data_sources/codex_work/module-p-20261210/guided")
dir.create(out_dir, showWarnings = FALSE, recursive = TRUE)

run_file <- function(name) file.path(ref_run, name)

# ---------------------------------------------------------------------------------------------
# Plotting set-up
# ---------------------------------------------------------------------------------------------
use_gg <- requireNamespace("ggplot2", quietly = TRUE)
if (!use_gg) stop("This version of the script needs ggplot2: install.packages(\"ggplot2\").", call. = FALSE)
library(ggplot2)
library(grid)

# Okabe-Ito palette (colour-blind safe).
oi <- c(black = "#000000", orange = "#E69F00", sky = "#56B4E9", green = "#009E73",
        yellow = "#F0E442", blue = "#0072B2", vermillion = "#D55E00", purple = "#CC79A7",
        grey = "#999999")

base_pt <- 9      # body text size in points
small_pt <- 8     # the smallest text allowed at print size
text_mm <- small_pt / ggplot2::.pt   # geom_text size equal to 8 pt

theme_course <- function() {
  theme_bw(base_size = base_pt, base_family = "sans") +
    theme(panel.grid.minor = element_blank(),
          panel.grid.major = element_line(colour = "grey90", linewidth = 0.3),
          axis.text = element_text(size = small_pt, colour = "black"),
          axis.title = element_text(size = base_pt),
          legend.text = element_text(size = small_pt),
          legend.title = element_text(size = small_pt),
          legend.key.size = unit(0.35, "cm"),
          strip.text = element_text(size = small_pt),
          strip.background = element_rect(fill = "grey95", colour = "grey60"),
          plot.tag = element_text(size = base_pt + 1, face = "bold"),
          plot.background = element_rect(fill = "white", colour = NA),
          legend.background = element_rect(fill = "white", colour = NA))
}

made <- character(); skipped <- character()

# Writes one or more ggplots side by side (or stacked) into a 300 dpi PNG.
save_png <- function(file, plots, height, widths = NULL, ncol = length(plots)) {
  path <- file.path(out_dir, file)
  nrow <- ceiling(length(plots) / ncol)
  if (is.null(widths)) widths <- rep(1, ncol)
  png(path, width = 6.5, height = height, units = "in", res = 300, type = "cairo", bg = "white")
  grid.newpage()
  pushViewport(viewport(layout = grid.layout(nrow, ncol, widths = unit(widths, "null"))))
  for (i in seq_along(plots)) {
    r <- (i - 1L) %/% ncol + 1L; c <- (i - 1L) %% ncol + 1L
    print(plots[[i]], vp = viewport(layout.pos.row = r, layout.pos.col = c))
  }
  invisible(dev.off())
  made <<- c(made, file)
  cat("Saved ", file, "\n", sep = "")
}

# Runs one figure; a missing input or an error skips the figure and records why.
figure <- function(name, inputs, body) {
  missing <- inputs[!file.exists(inputs)]
  if (length(missing)) {
    skipped <<- c(skipped, paste0(name, ": missing ", paste(basename(missing), collapse = ", ")))
    cat("Skipped ", name, " (missing input)\n", sep = "")
    return(invisible(FALSE))
  }
  ok <- tryCatch({ body(); TRUE }, error = function(e) {
    skipped <<- c(skipped, paste0(name, ": error: ", conditionMessage(e)))
    cat("Skipped ", name, " (error: ", conditionMessage(e), ")\n", sep = "")
    FALSE
  })
  invisible(ok)
}

# Reads a whitespace or tab table as text and drops the leading # from the header.
read_tab <- function(path) {
  x <- read.table(path, header = TRUE, sep = "", quote = "", comment.char = "", check.names = FALSE,
                  colClasses = "character", na.strings = c("NA", "NaN"))
  names(x) <- sub("^#", "", names(x))
  x
}
read_ids <- function(path) {
  if (!file.exists(path)) return(character())
  x <- readLines(path, warn = FALSE)
  x <- x[nzchar(x) & !startsWith(x, "#")]
  vapply(strsplit(x, "[\t ]+"), function(v) v[length(v)], character(1))
}
valid_p <- function(p) is.finite(p) & p > 0 & p <= 1
lambda_gc <- function(p) {
  p <- p[valid_p(p)]
  median(qchisq(p, df = 1, lower.tail = FALSE)) / qchisq(0.5, df = 1)
}
comma <- function(x) format(x, big.mark = ",", scientific = FALSE, trim = TRUE)

# Thin the dense, uninformative part of a QQ plot: keep every point above 2 on the -log10 scale
# and an evenly spaced subset below. The plotted shape does not change at print size.
qq_frame <- function(p, keep_below = 4000L) {
  p <- sort(p[valid_p(p)])
  n <- length(p)
  i <- seq_len(n)
  d <- data.frame(i = i, expected = -log10(ppoints(n)), observed = -log10(p),
                  low = -log10(qbeta(0.975, i, n - i + 1)), high = -log10(qbeta(0.025, i, n - i + 1)))
  dense <- which(d$expected < 2)
  if (length(dense) > keep_below) {
    keep <- unique(c(setdiff(i, dense), dense[unique(round(seq(1, length(dense), length.out = keep_below)))]))
    d <- d[sort(keep), ]
  }
  attr(d, "n") <- n
  d
}

# ---------------------------------------------------------------------------------------------
# Shared inputs
# ---------------------------------------------------------------------------------------------
sheet_file <- file.path(data_dir, "lab_export", "sample_sheet.csv")
ann_file <- file.path(data_dir, "array", "sim2026_array_annotation.tsv")
ref_psam_file <- file.path(data_dir, "pca_reference", "ref1000g_grch38.psam")
sheet <- if (file.exists(sheet_file)) read.csv(sheet_file, colClasses = "character", na.strings = "") else NULL

# ---------------------------------------------------------------------------------------------
# a. Plate map (step 1.4)
# ---------------------------------------------------------------------------------------------
figure("fig_1-4_plate_map", sheet_file, function() {
  d <- sheet
  d$row <- match(substr(d$Well, 1, 1), LETTERS[1:8])
  d$col <- as.integer(substr(d$Well, 2, 3))
  d$type <- ifelse(!is.na(d$Replicate_of) & nzchar(d$Replicate_of), "Labelled replicate well", "Single sample well")
  d$type <- factor(d$type, c("Single sample well", "Labelled replicate well"))
  plates <- sort(unique(d$Plate))
  d$panel <- factor(ifelse(d$Plate == "P14", "P14 removed", d$Plate),
                    levels = ifelse(plates == "P14", "P14 removed", plates))
  box <- data.frame(panel = factor("P14 removed", levels = levels(d$panel)))
  p <- ggplot(d, aes(col, row)) +
    geom_rect(data = box, aes(xmin = 0.3, xmax = 12.7, ymin = 0.3, ymax = 8.7), inherit.aes = FALSE,
              fill = NA, colour = oi["vermillion"], linewidth = 1.1, linetype = "solid") +
    geom_point(aes(shape = type, size = type, colour = type)) +
    scale_shape_manual(values = c(16, 17), name = NULL) +
    scale_size_manual(values = c(0.35, 1.3), name = NULL) +
    guides(size = guide_legend(override.aes = list(size = c(1, 1.8)))) +
    scale_colour_manual(values = unname(c(oi["grey"], oi["blue"])), name = NULL) +
    scale_y_reverse(breaks = c(1, 8), labels = c("A", "H"), expand = expansion(add = 0.6)) +
    scale_x_continuous(breaks = c(1, 12), expand = expansion(add = 0.6)) +
    facet_wrap(~panel, ncol = 7) +
    labs(x = "Plate column (1 to 12)", y = "Plate row (A to H)") +
    theme_course() +
    theme(panel.grid.major = element_blank(), legend.position = "bottom",
          panel.spacing = unit(0.12, "cm"), strip.text = element_text(size = small_pt, margin = margin(1, 0, 1, 0)))
  save_png("fig_1-4_plate_map.png", list(p), height = 4.3)
})

# ---------------------------------------------------------------------------------------------
# b. Array entries per chromosome (step 1.3)
# ---------------------------------------------------------------------------------------------
figure("fig_1-3_array_by_chr", ann_file, function() {
  ann <- read.delim(ann_file, colClasses = "character")
  # GRCh38 primary assembly lengths (bp). XY: the two pseudo-autosomal regions together (PAR1 + PAR2).
  len <- c(`1` = 248956422, `2` = 242193529, `3` = 198295559, `4` = 190214555, `5` = 181538259,
           `6` = 170805979, `7` = 159345973, `8` = 145138636, `9` = 138394717, `10` = 133797422,
           `11` = 135086622, `12` = 133275309, `13` = 114364328, `14` = 107043718, `15` = 101991189,
           `16` = 90338345, `17` = 83257441, `18` = 80373285, `19` = 58617616, `20` = 64444167,
           `21` = 46709983, `22` = 50818468, X = 156040895, XY = 2771479 + 329513, Y = 57227415, MT = 16569)
  tab <- table(ann$Chr)
  order <- intersect(names(len), names(tab))
  d <- data.frame(chr = factor(order, levels = order), entries = as.numeric(tab[order]))
  d$per_mb <- d$entries / (len[order] / 1e6)
  d$kind <- factor(ifelse(d$chr %in% as.character(1:22), "Autosome", "Sex chromosome, PAR or mitochondrion"),
                   c("Autosome", "Sex chromosome, PAR or mitochondrion"))
  pa <- ggplot(d, aes(chr, entries / 1000, fill = kind, linetype = kind)) +
    geom_col(colour = "black", linewidth = 0.25, width = 0.75) +
    scale_fill_manual(values = unname(c(oi["sky"], oi["orange"])), name = NULL) +
    scale_linetype_manual(values = c("solid", "dashed"), name = NULL) +
    labs(x = NULL, y = "Array entries\n(thousands)", tag = "A") +
    theme_course() + theme(legend.position = "top", legend.margin = margin(0, 0, 0, 0))
  pb <- ggplot(d, aes(chr, per_mb, fill = kind, linetype = kind)) +
    geom_col(colour = "black", linewidth = 0.25, width = 0.75) +
    geom_text(aes(label = comma(round(per_mb))), vjust = -0.3, size = text_mm) +
    scale_y_log10(expand = expansion(mult = c(0, 0.3))) +
    scale_fill_manual(values = unname(c(oi["sky"], oi["orange"])), guide = "none") +
    scale_linetype_manual(values = c("solid", "dashed"), guide = "none") +
    labs(x = "Chromosome (XY = pseudo-autosomal regions, MT = mitochondrial DNA)",
         y = "Entries per million\nbase pairs (log scale)", tag = "B") +
    coord_cartesian(clip = "off") +
    theme_course() + theme(plot.margin = margin(5.5, 16, 5.5, 5.5))
  save_png("fig_1-3_array_by_chr.png", list(pa, pb), height = 4.5, ncol = 1)
})

# ---------------------------------------------------------------------------------------------
# c. Missing calls at step 2.4
# ---------------------------------------------------------------------------------------------
figure("fig_2-4_missingness", run_file(c("s2-4_missing.smiss", "s2-4_missing.vmiss")), function() {
  sm <- read_tab(run_file("s2-4_missing.smiss")); vm <- read_tab(run_file("s2-4_missing.vmiss"))
  panel <- function(x, what, tag, ymax_label) {
    f <- as.numeric(x$F_MISS)
    shown <- f[!is.na(f) & f > 0]
    note <- paste0(comma(length(shown)), " ", what, "s shown")
    if (sum(!is.na(f) & f == 0)) note <- paste0(note, "\nnot shown: ", comma(sum(!is.na(f) & f == 0)), " with no missing call")
    if (sum(is.na(f))) note <- paste0(note, ",\n", comma(sum(is.na(f))), " chromosome Y variants with no value")
    above <- c(sum(shown > 0.02), sum(shown > 0.10))
    ggplot(data.frame(f = shown), aes(f)) +
      geom_histogram(bins = 50, fill = oi["sky"], colour = "black", linewidth = 0.15) +
      geom_vline(xintercept = c(0.02, 0.10), linetype = "dashed", linewidth = 0.5) +
      annotate("text", x = c(0.02, 0.10), y = Inf, vjust = 1.3, hjust = c(1.08, -0.08), size = text_mm,
               label = paste0(c("2%", "10%"), "\n", comma(above), " above")) +
      scale_x_log10(breaks = c(1e-4, 1e-3, 0.01, 0.1), labels = c("0.01%", "0.1%", "1%", "10%")) +
      labs(x = paste0("Share of calls missing per ", what, "\n(log scale)"), y = paste0("Number of ", ymax_label),
           tag = tag, caption = note) +
      theme_course() + theme(plot.caption = element_text(size = small_pt, hjust = 0))
  }
  save_png("fig_2-4_missingness.png",
           list(panel(sm, "well", "A", "wells"), panel(vm, "variant", "B", "variants")), height = 3.8)
})

# ---------------------------------------------------------------------------------------------
# d. Sample call rate by plate (steps 2.4 and 3.7)
# ---------------------------------------------------------------------------------------------
figure("fig_3-7_plates", c(run_file(c("s2-4_missing.smiss", "s3-7_missing.smiss")), sheet_file), function() {
  plate_of <- setNames(sheet$Plate, sheet$Sample_ID)
  make <- function(x, tag, subtitle) {
    d <- data.frame(plate = plate_of[x$IID], rate = 100 * (1 - as.numeric(x$F_MISS)))
    med <- sort(tapply(d$rate, d$plate, median))
    d$plate <- factor(d$plate, levels = names(med))
    d$faulty <- factor(ifelse(d$plate == "P14", "P14", "Other plates"), c("Other plates", "P14"))
    lowest <- min(d$rate)
    clip <- 96
    off <- sum(d$rate < clip)
    d$shown <- pmax(d$rate, clip)
    p <- ggplot(d, aes(shown, plate)) +
      geom_vline(xintercept = 98, linetype = "dashed", linewidth = 0.5) +
      geom_boxplot(aes(fill = faulty, linewidth = faulty, colour = faulty), outlier.size = 0.5, outlier.shape = 1,
                   width = 0.7) +
      scale_fill_manual(values = unname(c("white", oi["vermillion"])), name = NULL) +
      scale_colour_manual(values = c("grey30", "black"), name = NULL) +
      scale_discrete_manual("linewidth", values = c(0.3, 0.9), name = NULL) +
      scale_x_continuous(limits = c(clip, 100), breaks = c(96, 97, 98, 99, 100)) +
      labs(x = "Sample call rate (%)", y = "Plate (sorted by median call rate)", tag = tag,
           caption = paste0(subtitle, if (off) paste0("\n", off, " wells below 96% drawn at 96% (lowest ",
                                                     sprintf("%.1f", lowest), "%)") else "")) +
      theme_course() + theme(legend.position = "none", plot.caption = element_text(size = small_pt, hjust = 0))
    p + annotate("label", x = 96.05, y = which(levels(d$plate) == "P14"), label = "faulty plate P14", hjust = 0,
                 size = text_mm, fontface = "bold", fill = "white")
  }
  a <- make(read_tab(run_file("s2-4_missing.smiss")), "A", "All 2,016 wells, step 2.4")
  b <- make(read_tab(run_file("s3-7_missing.smiss")), "B", paste0("All ", comma(nrow(read_tab(run_file("s3-7_missing.smiss")))), " wells entering step 3.7"))
  save_png("fig_3-7_plates.png", list(a, b), height = 4.5)
})

# ---------------------------------------------------------------------------------------------
# e. Heterozygosity (step 3.5)
# ---------------------------------------------------------------------------------------------
figure("fig_3-5_het", run_file(c("s3-5_het.het", "s2-4_missing.smiss")), function() {
  het <- read_tab(run_file("s3-5_het.het"))
  f <- as.numeric(het$F)
  mean_f <- mean(f); sd_f <- sqrt(mean((f - mean_f)^2))   # as in the lesson: population SD
  lo <- mean_f - 3 * sd_f; hi <- mean_f + 3 * sd_f
  n_lo <- sum(f < lo); n_hi <- sum(f > hi)
  pa <- ggplot(data.frame(f = f), aes(f)) +
    geom_histogram(bins = 60, fill = oi["sky"], colour = "black", linewidth = 0.15) +
    geom_vline(xintercept = c(lo, hi), linetype = "dashed", linewidth = 0.5) +
    annotate("text", x = c(lo, hi), y = Inf, vjust = 1.2, hjust = c(1.05, -0.05), size = text_mm,
             label = c(paste0("mean - 3 SD\n= ", sprintf("%.3f", lo), "\n", n_lo, " below"),
                       paste0("mean + 3 SD\n= ", sprintf("%.3f", hi), "\n", n_hi, " above"))) +
    coord_cartesian(xlim = c(min(f) - 0.02, hi + 0.36)) +
    scale_y_sqrt() +
    labs(x = "Inbreeding coefficient F", y = "Number of wells\n(square-root scale)", tag = "A") +
    theme_course()
  sm <- read_tab(run_file("s2-4_missing.smiss"))
  d <- data.frame(f = f, miss = 100 * as.numeric(sm$F_MISS[match(het$IID, sm$IID)]))
  d$status <- factor(ifelse(f < lo, "Removed (low F)", ifelse(f > hi, "Flagged (high F)", "Kept")),
                     c("Kept", "Removed (low F)", "Flagged (high F)"))
  d <- d[order(d$status), ]
  pb <- ggplot(d, aes(f, miss, shape = status, colour = status, size = status)) +
    geom_vline(xintercept = c(lo, hi), linetype = "dashed", linewidth = 0.4) +
    geom_point() +
    scale_shape_manual(values = c(1, 17, 15), name = NULL) +
    scale_size_manual(values = c(0.6, 1.6, 1.6), name = NULL) +
    guides(size = guide_legend(override.aes = list(size = c(1.5, 2, 2)))) +
    scale_colour_manual(values = unname(c(oi["grey"], oi["vermillion"], oi["blue"])), name = NULL) +
    labs(x = "Inbreeding coefficient F", y = "Missing calls at step 2.4 (%)", tag = "B") +
    theme_course() + theme(legend.position = c(0.02, 0.98), legend.justification = c(0, 1),
                           legend.box.background = element_rect(colour = "grey70"))
  save_png("fig_3-5_het.png", list(pa, pb), height = 3.6)
})

# ---------------------------------------------------------------------------------------------
# f. Recorded and genetic sex (step 3.3)
# ---------------------------------------------------------------------------------------------
figure("fig_3-3_sexcheck", run_file(c("s3-3_sexcheck.sexcheck", "s3-3_sexcheck.log")), function() {
  sx <- read_tab(run_file("s3-3_sexcheck.sexcheck"))
  log <- readLines(run_file("s3-3_sexcheck.log"))
  # PLINK reports YRATE (share of Y calls present). The ycount limits of the lesson are counts,
  # so the rate is turned back into a count with the number of Y variants scanned (from the log).
  n_y <- as.numeric(sub(".* and ([0-9]+) variants scanned.*", "\\1", grep("variants scanned", log, value = TRUE)[1]))
  if (is.na(n_y) && "YCOUNT" %in% names(sx)) n_y <- 1
  ycount <- if ("YCOUNT" %in% names(sx)) as.numeric(sx$YCOUNT) else as.numeric(sx$YRATE) * n_y
  d <- data.frame(id = sx$IID, xf = as.numeric(sx$F), y = ycount,
                  sex = factor(c(`1` = "Recorded male", `2` = "Recorded female")[sx$PEDSEX],
                               c("Recorded female", "Recorded male")),
                  flag = sx$STATUS != "OK")
  d$flag_lab <- factor(ifelse(d$flag, "Flagged (PROBLEM)", "OK"), c("OK", "Flagged (PROBLEM)"))
  lab <- d[d$flag, ]
  # Place the labels in stacks away from the points, with a leader line to each point.
  lab <- lab[order(lab$xf > 0.5, lab$y > 500, lab$id), ]
  grp <- ifelse(lab$xf > 0.5, "right", ifelse(lab$y > 500, "topleft", "bottom"))
  lab$lx <- c(right = 0.75, topleft = -0.22, bottom = 0.3)[grp]
  lab$ly <- NA_real_
  for (g in unique(grp)) {
    k <- which(grp == g)
    start <- c(right = 1550, topleft = 1450, bottom = 680)[g]
    lab$ly[k] <- start - (seq_along(k) - 1) * 140
  }
  lab$hj <- ifelse(grp == "right", 1, 0)
  p <- ggplot(d, aes(xf, y)) +
    geom_vline(xintercept = c(0.2, 0.8), linetype = "dashed", linewidth = 0.4) +
    geom_hline(yintercept = c(100, 1000), linetype = "dotted", linewidth = 0.5) +
    geom_point(aes(shape = sex, colour = flag_lab, size = flag_lab), stroke = 0.6) +
    geom_segment(data = lab, aes(x = lx, y = ly, xend = xf, yend = y), linewidth = 0.25, colour = "grey40") +
    geom_label(data = lab, aes(x = lx, y = ly, label = id, hjust = hj), size = text_mm, label.padding = unit(0.08, "cm"),
               fill = "white") +
    annotate("text", x = c(0.2, 0.8), y = Inf, vjust = 1.4, hjust = c(-0.05, 1.05), size = text_mm,
             label = c("max female\nX F = 0.2", "min male\nX F = 0.8")) +
    annotate("text", x = 0.5, y = c(100, 1000), vjust = -0.4, size = text_mm,
             label = c("max female Y count = 100", "min male Y count = 1,000")) +
    scale_shape_manual(values = c(1, 2), name = NULL) +
    scale_colour_manual(values = unname(c(oi["grey"], oi["vermillion"])), name = NULL) +
    scale_size_manual(values = c(1, 2), name = NULL) +
    guides(colour = guide_legend(override.aes = list(shape = 1, size = 2))) +
    scale_y_continuous(labels = comma, limits = c(-30, 2050)) +
    labs(x = "X chromosome inbreeding coefficient F",
         y = paste0("Chromosome Y calls present\n(count of ", comma(n_y), " Y variants)")) +
    theme_course() + theme(legend.position = "right")
  save_png("fig_3-3_sexcheck.png", list(p), height = 4.2)
})

# ---------------------------------------------------------------------------------------------
# g. Relatedness (step 3.6)
# ---------------------------------------------------------------------------------------------
figure("fig_3-6_king", run_file("s3-6_king.kin0"), function() {
  k <- read_tab(run_file("s3-6_king.kin0"))
  d <- data.frame(kin = as.numeric(k$KINSHIP), ibs0 = as.numeric(k$IBS0),
                  r2 = endsWith(k$IID1, "_R2") | endsWith(k$IID2, "_R2"))
  d$class <- ifelse(d$kin > 0.354, ifelse(d$r2, "Duplicate: labelled replicate", "Duplicate: unlabelled"),
                    ifelse(d$kin > 0.177, "First degree", ifelse(d$kin > 0.0884, "Second degree", "Third degree or below")))
  lev <- c("Duplicate: labelled replicate", "Duplicate: unlabelled", "First degree", "Second degree", "Third degree or below")
  d$class <- factor(d$class, intersect(lev, d$class))
  counts <- table(d$class)
  levels(d$class) <- paste0(levels(d$class), " (", counts[levels(d$class)], ")")
  shapes <- c(15, 0, 17, 1, 4)[match(sub(" \\(.*", "", levels(d$class)), lev)]
  cols <- unname(c(oi["blue"], oi["vermillion"], oi["green"], oi["orange"], oi["grey"]))[match(sub(" \\(.*", "", levels(d$class)), lev)]
  p <- ggplot(d, aes(ibs0, kin)) +
    geom_hline(yintercept = c(0.354, 0.177, 0.0884), linetype = c("solid", "dashed", "dotted"), linewidth = 0.4) +
    annotate("text", x = Inf, y = c(0.354, 0.177, 0.0884), hjust = 1.05, vjust = -0.4, size = text_mm,
             label = c("0.354 duplicate", "0.177 first degree", "0.0884 second degree")) +
    geom_point(aes(shape = class, colour = class), size = 2, stroke = 0.8) +
    scale_shape_manual(values = shapes, name = "Pair class (count)") +
    scale_colour_manual(values = cols, name = "Pair class (count)") +
    scale_y_continuous(limits = c(0, 0.52)) +
    labs(x = "Share of sites with no shared allele (IBS0)", y = "KING kinship coefficient") +
    theme_course() + theme(legend.position = "right")
  save_png("fig_3-6_king.png", list(p), height = 3.8)
})

# ---------------------------------------------------------------------------------------------
# h. Hardy-Weinberg in controls (step 4.4)
# ---------------------------------------------------------------------------------------------
figure("fig_4-4_hwe", run_file(c("s4-4_hardy.hardy", "s4-4_exclude.txt")), function() {
  h <- read_tab(run_file("s4-4_hardy.hardy"))
  n <- as.numeric(h$HOM_A1_CT) + as.numeric(h$HET_A1_CT) + as.numeric(h$TWO_AX_CT)
  cutoff <- 10^(-6 - 0.001 * pmax(0, n - 1000))
  p <- as.numeric(h$MIDP)
  fail <- h$ID %in% read_ids(run_file("s4-4_exclude.txt"))
  d <- data.frame(obs = as.numeric(h$HET_A1_CT), exp = as.numeric(h$`E(HET_A1)`) * n,
                  status = factor(ifelse(fail, "Removed at 4.4", "Kept"), c("Kept", "Removed at 4.4")))
  d <- d[order(d$status), ]
  pa <- ggplot(d, aes(exp, obs, shape = status, colour = status, size = status)) +
    geom_point(alpha = 0.6) +
    geom_abline(slope = 1, intercept = 0, linetype = "dashed", linewidth = 0.4) +
    scale_shape_manual(values = c(16, 17), name = NULL) +
    scale_colour_manual(values = unname(c(oi["grey"], oi["vermillion"])), name = NULL) +
    scale_size_manual(values = c(0.2, 1.2), name = NULL) +
    labs(x = "Expected heterozygous controls\n(count)", y = "Observed heterozygous controls (count)", tag = "A") +
    theme_course() + theme(legend.position = c(0.02, 0.98), legend.justification = c(0, 1),
                           legend.box.background = element_rect(colour = "grey70"))
  q <- qq_frame(p)
  pp <- sort(p[valid_p(p)])
  fail_sorted <- rep(FALSE, length(pp))
  thr <- unique(signif(cutoff, 3))
  thr_line <- -log10(max(cutoff))
  q$status <- factor(ifelse(q$observed > thr_line, "Removed at 4.4", "Kept"), c("Kept", "Removed at 4.4"))
  pb <- ggplot(q, aes(expected, observed)) +
    geom_abline(slope = 1, intercept = 0, linetype = "dashed", linewidth = 0.4) +
    geom_hline(yintercept = thr_line, linetype = "dotted", linewidth = 0.5) +
    annotate("text", x = 0, y = thr_line, hjust = 0, vjust = -0.4, size = text_mm,
             label = paste0("course threshold p = ", format(max(cutoff), scientific = TRUE))) +
    geom_point(aes(shape = status, colour = status), size = 0.8) +
    scale_shape_manual(values = c(16, 17), name = NULL) +
    scale_colour_manual(values = unname(c(oi["grey"], oi["vermillion"])), name = NULL) +
    labs(x = "Expected -log10(p)", y = "Observed -log10(mid-p)", tag = "B") +
    theme_course() + theme(legend.position = "none")
  save_png("fig_4-4_hwe.png", list(pa, pb), height = 3.6)
})

# ---------------------------------------------------------------------------------------------
# i. Differential missingness (step 4.2)
# ---------------------------------------------------------------------------------------------
figure("fig_4-2_diffmiss", run_file("s4-2_missing.missing"), function() {
  x <- read_tab(run_file("s4-2_missing.missing"))
  p <- as.numeric(x$P)
  q <- qq_frame(p)
  q$status <- factor(ifelse(q$observed > 5, "Removed (p < 1e-5)", "Kept"), c("Kept", "Removed (p < 1e-5)"))
  n_rm <- sum(!is.na(p) & p < 1e-5)
  g <- ggplot(q, aes(expected, observed)) +
    geom_abline(slope = 1, intercept = 0, linetype = "dashed", linewidth = 0.4) +
    geom_hline(yintercept = 5, linetype = "dotted", linewidth = 0.5) +
    annotate("text", x = 0, y = 5, hjust = 0, vjust = -0.4, size = text_mm,
             label = paste0("p = 1e-5: ", n_rm, " variants removed")) +
    geom_point(aes(shape = status, colour = status, size = status)) +
    scale_shape_manual(values = c(16, 17), name = NULL) +
    scale_colour_manual(values = unname(c(oi["grey"], oi["vermillion"])), name = NULL) +
    scale_size_manual(values = c(0.6, 1.4), name = NULL) +
    labs(x = "Expected -log10(p)", y = "Observed -log10(p), case-control\ndifference in missing calls") +
    theme_course() + theme(legend.position = c(0.02, 0.98), legend.justification = c(0, 1),
                           legend.box.background = element_rect(colour = "grey70"))
  save_png("fig_4-2_diffmiss.png", list(g), height = 3.8)
})

# ---------------------------------------------------------------------------------------------
# j. Reference projection by population (steps 5.4 and 5.5)
# ---------------------------------------------------------------------------------------------
figure("fig_5-5_ref_by_population", c(run_file(c("s5-4_ref_scores.sscore", "s5-4_study_scores.sscore")), ref_psam_file), function() {
  r <- read_tab(run_file("s5-4_ref_scores.sscore")); s <- read_tab(run_file("s5-4_study_scores.sscore"))
  meta <- read_tab(ref_psam_file)
  sp <- meta$SuperPop[match(r$IID, meta$IID)]; pop <- meta$Population[match(r$IID, meta$IID)]
  grp <- ifelse(sp == "AFR", ifelse(pop %in% c("ASW", "ACB"), "AFR: ASW and ACB", "AFR: other"), sp)
  lev <- c("AFR: other", "AFR: ASW and ACB", "AMR", "EAS", "EUR", "SAS")
  counts <- table(factor(grp, lev))
  labs_g <- paste0(lev, " (", counts, ")")
  d <- data.frame(pc1 = as.numeric(r$PC1_AVG), pc2 = as.numeric(r$PC2_AVG), g = factor(grp, lev, labs_g))
  st <- data.frame(pc1 = as.numeric(s$PC1_AVG), pc2 = as.numeric(s$PC2_AVG))
  p <- ggplot(d, aes(pc1, pc2)) +
    geom_point(aes(colour = g, shape = g), size = 1.3, stroke = 0.6) +
    geom_point(data = st, aes(pc1, pc2, alpha = paste0("Study samples (", comma(nrow(st)), "), small grey dots")),
               shape = 16, size = 0.4, colour = "grey45") +
    scale_alpha_manual(values = 0.7, name = NULL) +
    scale_colour_manual(values = unname(c(oi["orange"], oi["vermillion"], oi["purple"], oi["green"], oi["blue"], oi["black"])),
                        name = "Reference group (count)") +
    scale_shape_manual(values = c(1, 8, 2, 0, 3, 5), name = "Reference group (count)") +
    guides(alpha = guide_legend(override.aes = list(size = 1.5), order = 2), colour = guide_legend(order = 1),
           shape = guide_legend(order = 1)) +
    labs(x = "Reference PC1 score", y = "Reference PC2 score") +
    theme_course() + theme(legend.position = "right")
  save_png("fig_5-5_ref_by_population.png", list(p), height = 4.2)
})

# ---------------------------------------------------------------------------------------------
# k. Ancestry outliers (step 5.6)
# ---------------------------------------------------------------------------------------------
z_scores <- function() {
  r <- read_tab(run_file("s5-4_ref_scores.sscore")); s <- read_tab(run_file("s5-4_study_scores.sscore"))
  meta <- read_tab(ref_psam_file)
  eur <- meta$SuperPop[match(r$IID, meta$IID)] == "EUR"
  columns <- paste0("PC", 1:4, "_AVG")
  rr <- sapply(r[eur, columns, drop = FALSE], as.numeric)
  ss <- sapply(s[columns], as.numeric)
  centre <- colMeans(rr)
  spread <- sqrt(colMeans(sweep(rr, 2, centre, "-")^2))
  z <- sweep(sweep(ss, 2, centre, "-"), 2, spread, "/")
  list(study = s, z = z, max = apply(abs(z), 1, max))
}
figure("fig_5-6_outliers", c(run_file(c("s5-4_ref_scores.sscore", "s5-4_study_scores.sscore")), ref_psam_file), function() {
  zz <- z_scores()
  d <- data.frame(m = zz$max, case = factor(ifelse(zz$study$Disease == "2", "Case", "Control"), c("Control", "Case")))
  d$flag <- factor(ifelse(d$m > 6, "Removed (max |z| > 6)", "Kept"), c("Kept", "Removed (max |z| > 6)"))
  tab <- table(d$case, d$flag)
  d$lab <- factor(paste0(d$case, "\n", tab[cbind(as.character(d$case), "Removed (max |z| > 6)")], " removed of ",
                         rowSums(tab)[as.character(d$case)]))
  set.seed(20261216)
  p <- ggplot(d, aes(lab, m)) +
    geom_hline(yintercept = 6, linetype = "dashed", linewidth = 0.5) +
    geom_jitter(aes(shape = flag, fill = case), width = 0.3, height = 0, size = 1.3, stroke = 0.3) +
    annotate("text", x = 2.5, y = 6, hjust = 1, vjust = -0.4, size = text_mm, label = "|z| = 6") +
    scale_shape_manual(values = c(21, 24), name = NULL) +
    scale_fill_manual(values = c(Control = "white", Case = unname(oi["vermillion"])), name = NULL) +
    guides(fill = guide_legend(override.aes = list(shape = 21, size = 2.5)),
           shape = guide_legend(override.aes = list(size = 2.5))) +
    scale_y_log10() +
    labs(x = NULL, y = "Largest absolute z over PC1 to PC4\n(log scale)") +
    theme_course() + theme(legend.position = "right")
  save_png("fig_5-6_outliers.png", list(p), height = 3.8)
})

# ---------------------------------------------------------------------------------------------
# l. Cohort PCs (step 5.7)
# ---------------------------------------------------------------------------------------------
figure("fig_5-7_cohort_pcs", run_file(c("s5-7_pca.eigenvec", "s5-7_state.psam")), function() {
  e <- read_tab(run_file("s5-7_pca.eigenvec")); ps <- read_tab(run_file("s5-7_state.psam"))
  d <- data.frame(pc1 = as.numeric(e$PC1), pc2 = as.numeric(e$PC2),
                  case = factor(ifelse(ps$Disease[match(e$IID, ps$IID)] == "2", "Case", "Control"), c("Control", "Case")))
  pa <- ggplot(d, aes(pc1, pc2, shape = case, colour = case)) +
    geom_point(size = 0.8, stroke = 0.4) +
    scale_shape_manual(values = c(1, 17), name = NULL) +
    scale_colour_manual(values = unname(c(oi["blue"], oi["vermillion"])), name = NULL) +
    scale_x_continuous(breaks = c(-0.02, 0, 0.02)) +
    labs(x = "Cohort PC1", y = "Cohort PC2", tag = "A") +
    theme_course() + theme(legend.position = "top")
  pb <- ggplot(d, aes(case, pc1, fill = case)) +
    geom_boxplot(aes(linetype = case), outlier.size = 0.5, width = 0.6) +
    scale_fill_manual(values = unname(c(oi["sky"], oi["orange"])), guide = "none") +
    scale_linetype_manual(values = c("solid", "dashed"), guide = "none") +
    labs(x = NULL, y = "Cohort PC1", tag = "B") +
    theme_course()
  save_png("fig_5-7_cohort_pcs.png", list(pa, pb), height = 3.6, widths = c(1.6, 1))
})

# ---------------------------------------------------------------------------------------------
# m. One variant by hand (steps 6.1 and 6.2)
# ---------------------------------------------------------------------------------------------
figure("fig_6-1_genotype_risk", run_file(c("s6-1_example.raw", "s5-7_state.psam")), function() {
  x <- read.table(run_file("s6-1_example.raw"), header = TRUE, check.names = FALSE)
  ps <- read_tab(run_file("s5-7_state.psam"))
  allele <- sub("^.*_", "", names(x)[7])
  dose <- as.numeric(x[[7]]); case <- ps$Disease[match(x$IID, ps$IID)] == "2"
  ok <- !is.na(dose)
  fit <- glm(case ~ dose, family = binomial(), subset = ok)
  g <- do.call(rbind, lapply(0:2, function(k) {
    n <- sum(ok & dose == k); y <- sum(ok & dose == k & case)
    ci <- binom.test(y, n)$conf.int
    data.frame(dose = k, prop = y / n, lo = ci[1], hi = ci[2], n = n, y = y)
  }))
  curve <- data.frame(dose = seq(0, 2, length.out = 101))
  curve$prop <- predict(fit, newdata = curve, type = "response")
  p <- ggplot(g, aes(dose, prop)) +
    geom_line(data = curve, aes(linetype = "Fitted additive logistic model"), linewidth = 0.6, colour = oi["blue"]) +
    geom_errorbar(aes(ymin = lo, ymax = hi), width = 0.08, linewidth = 0.5) +
    geom_point(aes(shape = "Observed share of cases (95% interval)"), size = 2.4, fill = oi["orange"]) +
    geom_text(aes(y = lo, label = paste0(y, " cases of ", n)), vjust = 1.6, size = text_mm) +
    scale_shape_manual(values = 21, name = NULL) + scale_linetype_manual(values = "solid", name = NULL) +
    scale_x_continuous(breaks = 0:2, labels = paste0(0:2, c(" copies", " copy", " copies"), " of ", allele), expand = expansion(add = 0.25)) +
    scale_y_continuous(labels = function(v) paste0(round(100 * v), "%"), expand = expansion(mult = c(0.12, 0.05))) +
    labs(x = "Genotype at 9:96426973:A:G (copies of the counted allele)", y = "Share of samples that are cases") +
    theme_course() + theme(legend.position = "top", legend.box = "vertical", legend.spacing.y = unit(0, "cm"))
  save_png("fig_6-1_genotype_risk.png", list(p), height = 3.8)
})

# ---------------------------------------------------------------------------------------------
# n. Effect size against standard error (steps 6.4 and 6.8)
# ---------------------------------------------------------------------------------------------
figure("fig_6-5_or_se", run_file("s6-8_gwas_summary_statistics.tsv"), function() {
  st <- read.delim(run_file("s6-8_gwas_summary_statistics.tsv"), colClasses = c(chromosome = "character"))
  d <- st[valid_p(st$p_value) & is.finite(st$beta) & is.finite(st$standard_error), ]
  d$sig <- factor(ifelse(d$p_value < 5e-8, "p < 5e-8", "p >= 5e-8"), c("p >= 5e-8", "p < 5e-8"))
  d <- d[order(d$sig), ]
  se <- seq(0, max(d$standard_error), length.out = 100)
  funnel <- rbind(data.frame(se = se, b = 5.45 * se, side = "up"), data.frame(se = se, b = -5.45 * se, side = "down"))
  n_sig <- sum(d$sig == "p < 5e-8")
  p <- ggplot(d, aes(standard_error, beta)) +
    geom_point(aes(shape = sig, colour = sig, size = sig, alpha = sig)) +
    geom_line(data = funnel, aes(se, b, group = side, linetype = "|z| = 5.45 (p = 5e-8)"), linewidth = 0.5) +
    scale_shape_manual(values = c(16, 17), name = NULL,
                       labels = c(paste0("p >= 5e-8 (", comma(nrow(d) - n_sig), ")"), paste0("p < 5e-8 (", n_sig, ")"))) +
    scale_colour_manual(values = unname(c(oi["grey"], oi["vermillion"])), name = NULL,
                        labels = c(paste0("p >= 5e-8 (", comma(nrow(d) - n_sig), ")"), paste0("p < 5e-8 (", n_sig, ")"))) +
    scale_size_manual(values = c(0.25, 1.8), guide = "none") +
    scale_alpha_manual(values = c(0.15, 1), guide = "none") +
    scale_linetype_manual(values = "dashed", name = NULL) +
    guides(shape = guide_legend(override.aes = list(size = 2, alpha = 1))) +
    labs(x = "Standard error of ln(odds ratio)", y = "ln(odds ratio) per copy of the effect allele") +
    theme_course() + theme(legend.position = "right")
  save_png("fig_6-5_or_se.png", list(p), height = 3.8)
})

# ---------------------------------------------------------------------------------------------
# o. QQ plot with 95% band (step 7.1)
# ---------------------------------------------------------------------------------------------
qq_plot <- function(p, tag = NULL, ylim = NULL, label = NULL) {
  q <- qq_frame(p)
  lam <- lambda_gc(p)
  ggplot(q, aes(expected, observed)) +
    geom_ribbon(aes(ymin = low, ymax = high, fill = "Pointwise 95% band under the null"), alpha = 0.5) +
    geom_abline(slope = 1, intercept = 0, linetype = "dashed", linewidth = 0.4) +
    geom_point(aes(shape = "Observed test"), size = 0.6) +
    annotate("text", x = 0, y = if (is.null(ylim)) Inf else ylim[2], hjust = 0, vjust = 1.3, size = text_mm,
             label = paste0(if (!is.null(label)) paste0(label, "\n") else "", "lambda = ", sprintf("%.3f", lam),
                            "\n", comma(attr(q, "n")), " tests")) +
    scale_fill_manual(values = unname(oi["sky"]), name = NULL) +
    scale_shape_manual(values = 16, name = NULL) +
    coord_cartesian(ylim = ylim) +
    labs(x = "Expected -log10(p)", y = "Observed -log10(p)", tag = tag) +
    theme_course()
}
figure("fig_7-1_qq_band", run_file("s6-8_gwas_summary_statistics.tsv"), function() {
  st <- read.delim(run_file("s6-8_gwas_summary_statistics.tsv"), colClasses = c(chromosome = "character"))
  p <- st$p_value[st$chromosome %in% as.character(1:22)]
  g <- qq_plot(p) + theme(legend.position = c(0.98, 0.02), legend.justification = c(1, 0),
                          legend.box.background = element_rect(colour = "grey70"), legend.spacing.y = unit(0, "cm"))
  save_png("fig_7-1_qq_band.png", list(g), height = 4)
})

# ---------------------------------------------------------------------------------------------
# p. Three QQ plots (step 7.7)
# ---------------------------------------------------------------------------------------------
figure("fig_7-7_qq_three", run_file(c("s7-7_no_qc_no_pcs.Disease.glm.logistic.hybrid", "s7-7_no_pcs.Disease.glm.logistic.hybrid",
                                      "s6-8_gwas_summary_statistics.tsv")), function() {
  auto_p <- function(file) {
    x <- read_tab(run_file(file)); x <- x[x$TEST == "ADD", ]
    as.numeric(x$P[x$CHROM %in% as.character(1:22)])
  }
  b <- auto_p("s7-7_no_qc_no_pcs.Disease.glm.logistic.hybrid")
  a <- auto_p("s7-7_no_pcs.Disease.glm.logistic.hybrid")
  st <- read.delim(run_file("s6-8_gwas_summary_statistics.tsv"), colClasses = c(chromosome = "character"))
  m <- st$p_value[st$chromosome %in% as.character(1:22)]
  top <- max(-log10(c(a, b, m)[valid_p(c(a, b, m))])) * 1.12
  lim <- c(0, top)
  th <- theme(legend.position = "none", axis.title = element_text(size = small_pt))
  save_png("fig_7-7_qq_three.png", list(
    qq_plot(b, "A", lim, "No QC, no PCs") + th,
    qq_plot(a, "B", lim, "QC, no PCs") + th,
    qq_plot(m, "C", lim, "QC and ten PCs (main)") + th), height = 3.5)
})

# ---------------------------------------------------------------------------------------------
# q. Forest plot of the three leads (step 7.8)
# ---------------------------------------------------------------------------------------------
figure("fig_7-8_forest", run_file(c("s7-8_leads.tsv", "s7-7_no_pcs.Disease.glm.logistic.hybrid")), function() {
  leads <- read.delim(run_file("s7-8_leads.tsv"), colClasses = c(chromosome = "character"))
  np <- read_tab(run_file("s7-7_no_pcs.Disease.glm.logistic.hybrid"))
  np <- np[np$TEST == "ADD", ]
  k <- match(leads$variant_id, np$ID)
  if (any(np$A1[k] != leads$effect_allele)) stop("The effect alleles of the two analyses differ.")
  locus <- c(`3` = "L1", `9` = "L2", `12` = "L3")[leads$chromosome]
  lab <- paste0(locus, "  ", leads$variant_id, "\neffect allele ", leads$effect_allele)
  or_np <- as.numeric(np$OR[k]); se_np <- as.numeric(np$`LOG(OR)_SE`[k])
  d <- rbind(
    data.frame(lab = lab, model = "Main: age, sex, ten PCs", or = leads$odds_ratio, lo = leads$ci_low, hi = leads$ci_high),
    data.frame(lab = lab, model = "Without PCs: age, sex", or = or_np, lo = exp(log(or_np) - 1.96 * se_np),
               hi = exp(log(or_np) + 1.96 * se_np)))
  d$lab <- factor(d$lab, rev(lab[order(locus)]))
  d$model <- factor(d$model, c("Main: age, sex, ten PCs", "Without PCs: age, sex"))
  d$txt <- sprintf("%.2f (%.2f-%.2f)", d$or, d$lo, d$hi)
  pd <- position_dodge(width = 0.55)
  p <- ggplot(d, aes(or, lab, shape = model, colour = model, group = model)) +
    geom_vline(xintercept = 1, linetype = "dashed", linewidth = 0.4) +
    geom_errorbar(aes(xmin = lo, xmax = hi, linetype = model), width = 0.2, position = pd, linewidth = 0.5, orientation = "y") +
    geom_point(size = 2.2, position = pd, fill = "white") +
    geom_text(aes(x = 3.4, label = txt), position = pd, size = text_mm, hjust = 0, show.legend = FALSE) +
    scale_x_log10(breaks = c(0.5, 0.75, 1, 1.5, 2, 3), limits = c(0.45, 5.2)) +
    scale_shape_manual(values = c(16, 22), name = NULL) +
    scale_colour_manual(values = unname(c(oi["blue"], oi["vermillion"])), name = NULL) +
    scale_linetype_manual(values = c("solid", "dashed"), name = NULL) +
    labs(x = "Odds ratio per copy of the effect allele (95% CI, log scale)", y = NULL) +
    theme_course() + theme(legend.position = "top")
  save_png("fig_7-8_forest.png", list(p), height = 3.5)
})

# ---------------------------------------------------------------------------------------------
# r. Imputation quality on chromosome 22 (step A.8)
# ---------------------------------------------------------------------------------------------
figure("fig_A-8_info", file.path(module_a, "sA-8_quality_chr22.tsv"), function() {
  x <- read.delim(file.path(module_a, "sA-8_quality_chr22.tsv"), colClasses = "character")
  x <- x[x$imputed == "TRUE" & !is.na(x$R2) & x$R2 != "NA", ]
  x$R2 <- as.numeric(x$R2)
  # The two rarest classes (MAC 1 and MAC 2-4) are part of the variants below 0.5%, as in the lesson figure.
  x$cls <- ifelse(x$class %in% c("MAC 1", "MAC 2-4"), "<0.5%", x$class)
  lev <- c("<0.5%", "0.5-1%", "1-5%", ">=5%")
  x$cls <- factor(x$cls, lev)
  lab <- vapply(lev, function(l) {
    r <- x$R2[x$cls == l]
    sprintf("%s: %s imputed; R2 >= 0.3: %s; R2 >= 0.8: %s", sub("-", " to ", l), comma(length(r)),
            comma(sum(r >= 0.3)), comma(sum(r >= 0.8)))
  }, character(1))
  levels(x$cls) <- lab
  p <- ggplot(x, aes(R2, colour = cls, linetype = cls)) +
    geom_freqpoly(binwidth = 0.025, boundary = 0, linewidth = 0.6) +
    geom_vline(xintercept = c(0.3, 0.8), linetype = "dotted", linewidth = 0.5) +
    annotate("text", x = c(0.3, 0.8), y = Inf, vjust = 1.4, hjust = -0.08, size = text_mm,
             label = c("R2 = 0.3", "R2 = 0.8")) +
    scale_colour_manual(values = unname(c(oi["vermillion"], oi["orange"], oi["sky"], oi["blue"])), name = "Frequency class") +
    scale_linetype_manual(values = c("solid", "dashed", "dotdash", "longdash"), name = "Frequency class") +
    scale_y_sqrt() +
    labs(x = "Imputation quality R2 reported by Minimac4", y = "Number of imputed variants\n(square-root scale)") +
    theme_course() + theme(legend.position = "bottom", legend.direction = "vertical",
                           legend.key.width = unit(1.2, "cm"))
  save_png("fig_A-8_info.png", list(p), height = 4.3)
})

# ---------------------------------------------------------------------------------------------
# s. Module P: L3 conditional analysis and fine-mapping (steps P.2 and P.3)
# ---------------------------------------------------------------------------------------------
p_file <- function(name) file.path(module_p, name)
figure("fig_P-2_l3_conditional", c(p_file(c("sP-1_loci.tsv", "sP-2_conditional_chr12.Disease.glm.logistic.hybrid")),
                                   run_file("s6-8_gwas_summary_statistics.tsv")), function() {
  loci <- read.delim(p_file("sP-1_loci.tsv"), colClasses = c(chromosome = "character"))
  l3 <- loci[loci$locus == "L3", ]
  st <- read.delim(run_file("s6-8_gwas_summary_statistics.tsv"), colClasses = c(chromosome = "character"))
  cond <- read_tab(p_file("sP-2_conditional_chr12.Disease.glm.logistic.hybrid")); cond <- cond[cond$TEST == "ADD", ]
  reg <- st[st$chromosome == "12" & st$base_pair_location >= l3$start & st$base_pair_location <= l3$end & valid_p(st$p_value), ]
  d <- data.frame(pos = reg$base_pair_location / 1e6, id = reg$variant_id,
                  marginal = -log10(reg$p_value), conditional = -log10(as.numeric(cond$P[match(reg$variant_id, cond$ID)])))
  d <- d[d$id != l3$lead, ]
  long <- rbind(data.frame(pos = d$pos, y = d$marginal, a = "Marginal (step 6.4)"),
                data.frame(pos = d$pos, y = d$conditional, a = paste0("Conditional on the lead ", l3$lead)))
  long <- long[is.finite(long$y), ]
  long$a <- factor(long$a, unique(long$a))
  lead_pos <- as.numeric(sub("^[^:]+:([0-9]+):.*$", "\\1", l3$lead)) / 1e6
  p <- ggplot(long, aes(pos, y, shape = a, colour = a)) +
    geom_hline(yintercept = -log10(5e-8), linetype = "dashed", linewidth = 0.4) +
    geom_vline(xintercept = lead_pos, linetype = "dotted", linewidth = 0.4) +
    annotate("text", x = lead_pos, y = Inf, vjust = 1.3, hjust = 1.05, size = text_mm, label = "lead variant\n(not plotted)") +
    annotate("text", x = min(long$pos), y = -log10(5e-8), hjust = 0, vjust = -0.4, size = text_mm, label = "p = 5e-8") +
    geom_point(size = 1, stroke = 0.5) +
    scale_shape_manual(values = c(1, 17), name = NULL) +
    scale_colour_manual(values = unname(c(oi["grey"], oi["vermillion"])), name = NULL) +
    scale_x_continuous(limits = c(l3$start, l3$end) / 1e6) +
    labs(x = "Chromosome 12 position (Mb, GRCh38)", y = "-log10(p), other variants of L3") +
    theme_course() + theme(legend.position = "top", legend.direction = "vertical", plot.margin = margin(5.5, 16, 5.5, 5.5))
  save_png("fig_P-2_l3_conditional.png", list(p), height = 3.8)
})

figure("fig_P-3_l3_pip", c(p_file("sP-1_loci.tsv"), run_file("s6-8_gwas_summary_statistics.tsv")), function() {
  loci <- read.delim(p_file("sP-1_loci.tsv"), colClasses = c(chromosome = "character"))
  l3 <- loci[loci$locus == "L3", ]
  st <- read.delim(run_file("s6-8_gwas_summary_statistics.tsv"), colClasses = c(chromosome = "character"))
  reg <- st[st$chromosome == "12" & st$base_pair_location >= l3$start & st$base_pair_location <= l3$end &
              valid_p(st$p_value) & !is.na(st$standard_error), ]
  # Wakefield approximate Bayes factor with prior SD 0.2, as in the lesson.
  v <- reg$standard_error^2; r <- 0.2^2 / (0.2^2 + v)
  labf <- 0.5 * log(1 - r) + 0.5 * (reg$beta / reg$standard_error)^2 * r
  reg$pip <- exp(labf - max(labf)) / sum(exp(labf - max(labf)))
  o <- order(-reg$pip); keep <- o[seq_len(which(cumsum(reg$pip[o]) >= 0.95)[1])]
  reg$set <- factor(ifelse(seq_len(nrow(reg)) %in% keep, "In the 95% credible set", "Outside the set"),
                    c("Outside the set", "In the 95% credible set"))
  reg$pos <- reg$base_pair_location / 1e6
  lab <- reg[reg$set == "In the 95% credible set", ]
  p <- ggplot(reg, aes(pos, pip)) +
    geom_segment(aes(xend = pos, yend = 0, linetype = set, colour = set), linewidth = 0.5) +
    geom_point(data = lab, aes(shape = set), size = 2.4, colour = oi["vermillion"]) +
    geom_text(data = lab, aes(y = pip + 0.03, label = paste0(variant_id, "\nPIP ", sprintf("%.3f", pip))), size = text_mm,
              hjust = -0.08, vjust = 0) +
    scale_x_continuous(limits = c(l3$start, l3$end) / 1e6) +
    scale_colour_manual(values = unname(c(oi["grey"], oi["vermillion"])), name = NULL) +
    scale_linetype_manual(values = c("solid", "solid"), name = NULL) +
    scale_shape_manual(values = 17, name = NULL, guide = "none") +
    scale_y_continuous(limits = c(0, 1.12), breaks = seq(0, 1, 0.25), expand = expansion(mult = c(0, 0.02))) +
    labs(x = "Chromosome 12 position (Mb, GRCh38)", y = "Posterior inclusion probability",
         caption = paste0(nrow(reg), " tested variants in L3; ", nrow(lab), " in the 95% credible set (triangle)")) +
    theme_course() + theme(legend.position = "top", plot.caption = element_text(size = small_pt, hjust = 0),
                           plot.margin = margin(5.5, 16, 5.5, 5.5))
  save_png("fig_P-3_l3_pip.png", list(p), height = 3.6)
})

# ---------------------------------------------------------------------------------------------
cat("\nFigures made (", length(made), "): ", paste(made, collapse = ", "), "\n", sep = "")
cat("Figures skipped (", length(skipped), "):", if (length(skipped)) paste0("\n  ", skipped, collapse = "") else " none", "\n", sep = "")
