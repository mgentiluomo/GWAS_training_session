# "Test yourself": helpers for the practice datasets A, B and C.
# The practice comes after the course. Each student receives one of three simulated datasets at random and
# runs the main path of the course on it without expected results. Tutors compare the student's log with
# the private register of the dataset.
source("R/guided.R")

practice_sets <- c("A", "B", "C")
practice_data_root <- "data/practice"
practice_results_root <- "results/practice"
practice_assigned_file <- file.path(practice_data_root, "assigned_dataset.txt")

# The dataset given to this project, or NULL before the download.
practice_assigned <- function() {
  if (!file.exists(practice_assigned_file)) return(NULL)
  set <- toupper(trimws(readLines(practice_assigned_file, n = 1L, warn = FALSE)))
  if (!set %in% practice_sets) stop("The file ", practice_assigned_file, " is damaged. Ask your tutor for help.", call. = FALSE)
  set
}

# Download and verify one practice dataset, chosen at random the first time and kept afterwards.
# The password is the course data password. Tutors may choose a dataset with set = "A", "B" or "C".
practice_download <- function(password = NULL, set = NULL, zip_path = NULL, manifest_path = NULL) {
  guided_check_project_root()
  settings <- new.env(parent = baseenv())
  sys.source("config.R", envir = settings)
  releases <- settings$course_settings$practice_release
  if (is.null(releases)) stop("The practice datasets are not configured in config.R yet. Ask your tutor.", call. = FALSE)
  assigned <- practice_assigned()
  if (is.null(set)) {
    if (is.null(assigned)) {
      set.seed(NULL)                                   # a fresh random start, whatever the session did before
      set <- sample(practice_sets, 1L)
    } else set <- assigned
  }
  set <- toupper(set)
  if (!set %in% practice_sets) stop("Choose set = \"A\", \"B\" or \"C\".", call. = FALSE)
  if (!is.null(assigned) && assigned != set) {
    stop("This project already has practice dataset ", assigned, ". Use a new copy of the project for another dataset.", call. = FALSE)
  }
  destination <- file.path(practice_data_root, tolower(set))
  download_course_data(password = password, destination = destination, release = releases[[set]],
                       zip_path = zip_path, manifest_path = manifest_path)
  dir.create(practice_data_root, recursive = TRUE, showWarnings = FALSE)
  writeLines(set, practice_assigned_file)
  cat("Your practice dataset is ", set, ". Tell your tutor this letter.\n", sep = "")
  invisible(set)
}

# The configuration for the practice: the same helpers as the course, with the practice folders.
practice_init <- function() {
  guided_check_project_root()
  source("R/session_locale.R")
  normalise_course_locale()
  set <- practice_assigned()
  if (is.null(set)) stop("Download your practice dataset first: practice_download()", call. = FALSE)
  output <- file.path(practice_results_root, tolower(set))
  dir.create(output, recursive = TRUE, showWarnings = FALSE)
  cfg <- course_config(".", data_dir = file.path(practice_data_root, tolower(set)), output_dir = output)
  cfg$practice_set <- set
  cat("Practice dataset ", set, ". Results are saved in ", output, ".\n", sep = "")
  cfg
}

# --- self-check -------------------------------------------------------------------------------------------
# Each dataset package holds practice_key.tsv: SHA-256 fingerprints of the reference run, never the values.
# A fileset is fingerprinted from its exact sample and variant IDs, so the answer cannot be guessed by trial.
# Numbers are fingerprinted after rounding (whole numbers as they are, others to three decimals).

practice_key_file <- function(cfg) file.path(cfg$data_dir, "practice_key.tsv")

practice_hash <- function(text) digest::digest(text, algo = "sha256", serialize = FALSE)

practice_value_text <- function(x) {
  if (is.numeric(x)) {
    if (isTRUE(all.equal(x, round(x)))) return(format(round(x), scientific = FALSE, trim = TRUE))
    return(sprintf("%.3f", x))
  }
  as.character(x)
}

practice_state_text <- function(prefix) {
  samples <- sort(guided_table(paste0(prefix, ".psam"))$IID)
  variants <- sort(guided_table(paste0(prefix, ".pvar"))$ID)
  paste(c(samples, "|", variants), collapse = "\n")
}

practice_fingerprint <- function(set, step, item, text) practice_hash(paste(set, step, item, text, sep = "\t"))

# What to look at again when a step does not match. Short and general: it never gives the answer.
practice_hints <- c(
  "2.2" = "Convert the laboratory BED, BIM and FAM files of your dataset, with no other option.",
  "2.4" = "Measure missingness with --missing on the output of 2.2 and count values above 0.02, leaving out missing values.",
  "2.6" = "Lift over the GRCh37 exercise file with the supplied chain, keep sites that stay on the same chromosome and flip the reverse-strand ones.",
  "2.5" = "Compare with the plus-strand alleles of the annotation. Flip complemented sites; remove palindromic and incompatible ones.",
  "2.7" = "Start from the output of 2.5 and add sex and disease status from the phenotype table.",
  "3.1" = "Use --mind 0.10 first, then --geno 0.10 on the result.",
  "3.2" = "Use --mind 0.02 on the output of 3.1.",
  "3.3" = "Run --split-par b38 before --check-sex and remove every sample whose STATUS is not OK.",
  "3.4" = "Prune on chromosomes 1 to 22 with --maf 0.05, --geno 0.02, the long-range LD regions excluded and --indep-pairwise 200kb 0.2.",
  "3.5" = "Use the pruned variants. Remove only samples below mean - 3 SD of F; high F samples are kept.",
  "3.6" = "Check the order of the rules: labelled repeats (_R2), then unlabelled duplicates (compare sex, age and status), then pairs above 0.177.",
  "3.7" = "Compare the median call rate of each plate on the output of 3.6 and remove the whole worst plate.",
  "4.1" = "Use --geno 0.02 on the output of 3.7.",
  "4.2" = "Test missingness in cases against controls and remove variants with p < 1e-5.",
  "4.3" = "Use --maf 0.01 on the output of 4.2.",
  "4.4" = "Test HWE in controls only, on chromosomes 1 to 22, with the sample-size-aware cutoff, then remove the failures from everyone.",
  "4.5" = "Remove X, Y and MT variants with impossible calls in more than 1% of people, then rename the variants and remove duplicates.",
  "5.2" = "Intersect the variant IDs of the output of 4.5 with the reference variant IDs.",
  "5.6" = "Use the European reference samples, the first four PCs and a limit of 6 SD; remove from the output of 4.5.",
  "5.7" = "Prune the output of 5.6 (chromosomes 1 to 22, MAF 0.05, LD regions excluded) before --pca 10.",
  "6.1" = "Export the lead variant of 6.4 from the output of 5.6 with --export A and count carriers (one or two copies) in cases and controls.",
  "6.2" = "Fit glm(case ~ dosage, family = binomial()) on the exported variant and take exp() of the dosage coefficient.",
  "6.3" = "One row per sample of the output of 5.6, with age and PC1 to PC10.",
  "6.4" = "Test the output of 5.6 with --maf 0.01, age, sex and ten PCs, --covar-variance-standardize and firth-fallback.",
  "6.6" = "Choose the autosomal valid test with the smallest minor allele frequency and force --glm firth at that variant.",
  "6.7" = "Summarise the results of 6.4: valid tests, p < 5e-8 and autosomal lambda.",
  "6.8" = "Standardise the results of 6.4 and write every row to the summary statistics file.",
  "7.1" = "Use only the autosomal p-values of the summary statistics file of 6.8.",
  "7.3" = "Use the summary statistics file of 6.8 and region_leads() with the default threshold and window.",
  "7.2" = "Compute lambda on the autosomal p-values of the summary statistics file.",
  "7.4" = "Count p < 5e-8, p < 0.05 divided by the number of valid tests, and BH-adjusted p < 0.05.",
  "7.5" = "Clump with p1 5e-8, p2 1e-5, r2 0.1 and 250 kb on the output of 5.6.",
  "7.6" = "Draw one plot per clump lead of 7.5, in the order of the clumps file, with a window of 500 kb on each side.",
  "7.8" = "Take the lead variant of every clump of 7.5 from the summary statistics file.",
  "7.7" = "Without PCs: same model with age only. Without QC: the output of 2.7 with all ages.")

practice_check_values <- function(cfg, step, texts) {
  key_path <- practice_key_file(cfg)
  if (Sys.getenv("PRACTICE_WRITE_KEY") == "1") {            # author side only: the reference run writes the key
    rows <- data.frame(step = step, item = names(texts),
      sha256 = vapply(names(texts), function(n) practice_fingerprint(cfg$practice_set, step, n, texts[[n]]), character(1)))
    old <- if (file.exists(key_path)) read.delim(key_path, colClasses = "character") else rows[0, ]
    key <- rbind(old[!(old$step == step & old$item %in% rows$item), , drop = FALSE], rows)
    write.table(key, key_path, sep = "\t", quote = FALSE, row.names = FALSE)
    return(invisible(NULL))
  }
  if (!file.exists(key_path)) return(invisible(NULL))
  changed <- practice_changed_thresholds(cfg)
  base <- sub("^(\\d+\\.\\d+).*$", "\\1", step)
  active <- changed[numeric_version(changed) <= numeric_version(base)]
  if (length(active)) {
    note <- paste0(names(active), " = ", vapply(names(active), function(n) format(cfg$thr[[n]]), character(1)), collapse = ", ")
    results <- data.frame(step = step, item = "all", result = paste0("NOT CHECKED (", note, ")"))
    path <- file.path(cfg$out, "practice_check.tsv")
    old <- if (file.exists(path)) read.delim(path, colClasses = "character") else results[0, ]
    write.table(rbind(old[old$step != step, , drop = FALSE], results), path, sep = "\t", quote = FALSE, row.names = FALSE)
    cat("Self-check ", step, ": suspended. You use a threshold that differs from the course (", note,
        "), so there is no reference result to compare. Explain your choice in your report.\n", sep = "")
    return(invisible(NULL))
  }
  key <- read.delim(key_path, colClasses = "character")
  key <- key[key$step == step & key$item %in% names(texts), , drop = FALSE]
  if (!nrow(key)) return(invisible(NULL))
  mine <- vapply(key$item, function(n) practice_fingerprint(cfg$practice_set, step, n, texts[[n]]), character(1))
  ok <- mine == key$sha256
  results <- data.frame(step = step, item = key$item, result = ifelse(ok, "OK", "CHECK AGAIN"))
  path <- file.path(cfg$out, "practice_check.tsv")
  old <- if (file.exists(path)) read.delim(path, colClasses = "character") else results[0, ]
  write.table(rbind(old[!(old$step == step & old$item %in% results$item), , drop = FALSE], results), path,
    sep = "\t", quote = FALSE, row.names = FALSE)
  if (all(ok)) {
    cat("Self-check ", step, ": OK. Your result matches the reference run.\n", sep = "")
  } else {
    cat("Self-check ", step, ": CHECK AGAIN (", paste(key$item[!ok], collapse = ", "), ").\n", sep = "")
    hint <- practice_hints[sub("^(\\d+\\.\\d+).*$", "\\1", step)]
    if (!is.na(hint)) cat("Hint: ", hint, "\n", sep = "")
    cat("Fix the step, then run its chunk again. Later steps depend on it.\n")
  }
  invisible(ok)
}

# The thresholds of the course, and the first step that each one changes. The self-check compares a
# student with the reference run only while these values are used; from the first step that uses another
# value, the check is suspended and the log records the choice for the tutor.
practice_reference_thresholds <- list(mind_rough = 0.10, geno_rough = 0.10, mind = 0.02, het_sd = 3,
  kinship = 0.177, geno = 0.02, missing_p = 1e-5, maf = 0.01, hwe_p = 1e-6, outlier_sd = 6)
practice_threshold_steps <- c(mind_rough = "3.1", geno_rough = "3.1", mind = "3.2", het_sd = "3.5",
  kinship = "3.6", geno = "4.1", missing_p = "4.2", maf = "4.3", hwe_p = "4.4", outlier_sd = "5.6")

practice_thresholds <- function() practice_reference_thresholds

# The thresholds that differ from the course, with the step where each starts to act.
practice_changed_thresholds <- function(cfg) {
  thr <- cfg$thr
  if (is.null(thr)) return(character())
  changed <- names(practice_reference_thresholds)[!vapply(names(practice_reference_thresholds), function(n)
    isTRUE(all.equal(as.numeric(thr[[n]]), practice_reference_thresholds[[n]])), logical(1))]
  stats::setNames(practice_threshold_steps[changed], changed)
}

# Write the thresholds in use to the practice log (step 0.1), without a self-check, and say which differ.
practice_log_thresholds <- function(cfg) {
  thr <- cfg$thr
  rows <- data.frame(dataset = cfg$practice_set, step = "0.1", item = paste0("threshold_", names(thr)),
    value = vapply(thr, function(x) format(x, scientific = FALSE, trim = TRUE), character(1)), stringsAsFactors = FALSE)
  path <- file.path(cfg$out, "practice_log.tsv")
  old <- if (file.exists(path)) read.delim(path, colClasses = "character") else rows[0, ]
  log <- rbind(rows, old[old$step != "0.1", , drop = FALSE])
  write.table(log, path, sep = "\t", quote = FALSE, row.names = FALSE)
  changed <- practice_changed_thresholds(cfg)
  if (length(changed)) {
    cat("Thresholds different from the course: ", paste(names(changed), collapse = ", "),
        ". The self-check stops at step ", as.character(min(numeric_version(changed))), ".\n", sep = "")
  } else cat("All thresholds are those of the course. The self-check is active for every step.\n")
  invisible(path)
}

# A summary of the self-checks run so far.
practice_check_summary <- function(cfg) {
  path <- file.path(cfg$out, "practice_check.tsv")
  if (!file.exists(path)) { cat("No self-check has run yet.\n"); return(invisible(NULL)) }
  x <- read.delim(path, colClasses = "character")
  x <- x[order(numeric_version(sub("^(\\d+\\.\\d+).*$", "\\1", x$step))), ]
  f <- factor(x$step, levels = unique(x$step))
  steps <- tapply(x$result == "OK", f, all)
  skipped <- tapply(startsWith(x$result, "NOT CHECKED"), f, any)
  print(data.frame(step = names(steps), result = ifelse(skipped, "NOT CHECKED", ifelse(steps, "OK", "CHECK AGAIN"))), row.names = FALSE)
  cat(sum(steps & !skipped), " of ", sum(!skipped), " checked steps match the reference run.", sep = "")
  if (any(skipped)) cat(" ", sum(skipped), " steps were not checked because of your own thresholds.", sep = "")
  cat("\n")
  invisible(steps)
}

# Record one result in the practice log (results/practice/<set>/practice_log.tsv), print it and run the
# self-check against the fingerprints of the reference run.
# With a fileset prefix, the numbers of samples and variants are recorded too. Items in check are only
# compared with the reference run (for example the content of a whole table), never written to the log. A step run again
# replaces its earlier rows, so the log always shows the latest run.
practice_record <- function(cfg, step, prefix = NULL, ..., check = NULL) {
  values <- list(...)
  if (!is.null(prefix)) values <- c(as.list(guided_counts(prefix)), values)
  if (!length(values)) stop("Nothing to record.", call. = FALSE)
  rows <- data.frame(dataset = cfg$practice_set, step = step, item = names(values),
    value = vapply(values, function(x) format(x, digits = 6, scientific = FALSE, trim = TRUE), character(1)),
    stringsAsFactors = FALSE)
  path <- file.path(cfg$out, "practice_log.tsv")
  old <- if (file.exists(path)) read.delim(path, colClasses = "character") else rows[0, ]
  log <- rbind(old[!(old$step == step & old$item %in% rows$item), , drop = FALSE], rows)
  log <- log[order(as.numeric_version(log$step)), , drop = FALSE]
  write.table(log, path, sep = "\t", quote = FALSE, row.names = FALSE)
  print(rows[, c("step", "item", "value")], row.names = FALSE)
  texts <- lapply(values, practice_value_text)
  if (!is.null(prefix)) texts$state <- practice_state_text(prefix)
  if (!is.null(check)) texts[names(check)] <- lapply(check, practice_value_text)
  practice_check_values(cfg, step, texts)
  invisible(path)
}
