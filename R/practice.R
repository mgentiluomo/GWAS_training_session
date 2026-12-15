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

practice_class_word_file <- file.path(practice_data_root, "class_word.txt")

practice_normalise_word <- function(word) {
  if (!is.character(word) || length(word) != 1L || is.na(word) || !nzchar(trimws(word))) {
    stop("Give the class word in quotes, for example class_word = \"pisa-december\".", call. = FALSE)
  }
  tolower(trimws(enc2utf8(word)))
}

# The dataset that a class word gives. The same word gives the same dataset on every computer.
# Tutors run it before class to choose a word that gives the dataset they want.
practice_class_word <- function(word, quiet = FALSE) {
  word <- practice_normalise_word(word)
  if (!requireNamespace("digest", quietly = TRUE)) stop("Install the digest course package first (step 0.5).", call. = FALSE)
  hash <- digest::digest(paste0("gwas-practice-class|", word), algo = "sha256", serialize = FALSE)
  set <- practice_sets[strtoi(substr(hash, 1L, 7L), base = 16L) %% length(practice_sets) + 1L]
  if (!quiet) cat("The class word \"", word, "\" gives practice dataset ", set, ".\n", sep = "")
  invisible(set)
}

# Download and verify one practice dataset. Without arguments it is chosen at random the first time and
# kept afterwards. With class_word = "..." every student who types the same word gets the same dataset.
# Tutors may also choose a dataset directly with set = "A", "B" or "C".
# The password is the course data password.
practice_download <- function(password = NULL, set = NULL, class_word = NULL, zip_path = NULL, manifest_path = NULL) {
  guided_check_project_root()
  settings <- new.env(parent = baseenv())
  sys.source("config.R", envir = settings)
  releases <- settings$course_settings$practice_release
  if (is.null(releases)) stop("The practice datasets are not configured in config.R yet. Ask your tutor.", call. = FALSE)
  assigned <- practice_assigned()
  if (!is.null(class_word)) {
    if (!is.null(set)) stop("Give either set or class_word, not both.", call. = FALSE)
    class_word <- practice_normalise_word(class_word)
    set <- practice_class_word(class_word, quiet = TRUE)
  }
  if (is.null(set)) {
    if (is.null(assigned)) {
      set.seed(NULL)                                   # a fresh random start, whatever the session did before
      set <- sample(practice_sets, 1L)
    } else set <- assigned
  }
  set <- toupper(set)
  if (!set %in% practice_sets) stop("Choose set = \"A\", \"B\" or \"C\".", call. = FALSE)
  if (!is.null(assigned) && assigned != set) {
    if (is.null(class_word) && interactive()) {
      answer <- readline(paste0("This project has practice dataset ", assigned, ". Switch to dataset ", set, "? (y/n) "))
      if (!tolower(trimws(answer)) %in% c("y", "yes")) stop("Nothing changed. You keep dataset ", assigned, ".", call. = FALSE)
    } else if (is.null(class_word)) {
      stop("This project already has practice dataset ", assigned, ". Use class_word or a new copy of the project.", call. = FALSE)
    }
    cat("Switching from dataset ", assigned, " to dataset ", set, ". Your work on dataset ", assigned,
        " stays in ", file.path(practice_results_root, tolower(assigned)), ".\n", sep = "")
  }
  destination <- file.path(practice_data_root, tolower(set))
  download_course_data(password = password, destination = destination, release = releases[[set]],
                       zip_path = zip_path, manifest_path = manifest_path)
  dir.create(practice_data_root, recursive = TRUE, showWarnings = FALSE)
  writeLines(set, practice_assigned_file)
  if (!is.null(class_word)) {
    writeLines(class_word, practice_class_word_file, useBytes = TRUE)
  } else if (file.exists(practice_class_word_file)) {
    unlink(practice_class_word_file)
  }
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

# The key ships with the project (practice/keys/practice_key_<letter>.tsv). The copy inside the data package
# is used only when the project has none: it was built before the sort order and step 6.8 changes below.
practice_key_dir <- file.path("practice", "keys")
practice_key_file <- function(cfg) {
  project <- file.path(practice_key_dir, paste0("practice_key_", tolower(cfg$practice_set), ".tsv"))
  if (file.exists(project) || Sys.getenv("PRACTICE_WRITE_KEY") == "1") return(project)
  file.path(cfg$data_dir, "practice_key.tsv")
}

practice_hash <- function(text) digest::digest(text, algo = "sha256", serialize = FALSE)

practice_value_text <- function(x) {
  if (is.numeric(x)) {
    if (isTRUE(all.equal(x, round(x)))) return(format(round(x), scientific = FALSE, trim = TRUE))
    return(sprintf("%.3f", x))
  }
  as.character(x)
}

practice_state_text <- function(prefix) {
  # method = "radix" sorts byte by byte, so the order is the same in every system language (locale).
  samples <- sort(guided_table(paste0(prefix, ".psam"))$IID, method = "radix")
  variants <- sort(guided_table(paste0(prefix, ".pvar"))$ID, method = "radix")
  paste(c(samples, "|", variants), collapse = "\n")
}

# Content of the summary statistics file of step 6.8 for the self-check. Odds ratios and p-values can differ
# in the last digits between PLINK builds (Windows, macOS, Linux), so the check uses what must not differ:
# variants, alleles, sample size, the direction of each effect and genome-wide significance.
practice_summary_content <- function(cfg) {
  stats <- guided_summary_stats(cfg)
  direction <- ifelse(is.na(stats$odds_ratio), "NA", ifelse(stats$odds_ratio > 1, "+", "-"))
  significant <- ifelse(is.na(stats$p_value), "NA", ifelse(stats$p_value < 5e-8, "S", "."))
  paste(stats$variant_id, stats$effect_allele, stats$other_allele, stats$n, direction, significant, collapse = "\n")
}

practice_fingerprint <- function(set, step, item, text) practice_hash(paste(set, step, item, text, sep = "\t"))

# What to look at again when a step does not match. Short and general: it never gives the answer.
practice_hints <- c(
  "2.2" = "Convert the laboratory BED, BIM and FAM files of your dataset, with no other option.",
  "2.4" = "Measure missingness with --missing on the output of 2.2 and count values above 0.02, leaving out missing values.",
  "2.6" = "Lift over the GRCh37 exercise file with the supplied chain, keep sites that stay on the same chromosome and flip the reverse-strand ones.",
  "2.5" = "Compare with the plus-strand alleles of the annotation. Flip complemented sites; remove palindromic and incompatible ones.",
  "2.7" = "Start from the output of 2.5 and add sex and disease status from the phenotype table.",
  "3.1" = "Use --mind cfg$thr$mind_rough first, then --geno cfg$thr$geno_rough on the result.",
  "3.2" = "Use --mind cfg$thr$mind on the output of 3.1.",
  "3.3" = "Run --split-par b38 before --check-sex and remove every sample whose STATUS is not OK.",
  "3.4" = "Prune on chromosomes 1 to 22 with --maf 0.05, --geno 0.02, the long-range LD regions excluded and --indep-pairwise 200kb 0.2.",
  "3.5" = "Use the pruned variants. Remove only samples below mean - cfg$thr$het_sd SD of F; high F samples are kept.",
  "3.6" = "Check the order of the rules: labelled repeats (_R2), then unlabelled duplicates (compare sex, age and status), then pairs above cfg$thr$kinship.",
  "3.7" = "Compare the median call rate of each plate on the output of 3.6. Remove the whole worst plate only if it stands out by more than 0.5 percentage points.",
  "4.1" = "Use --geno cfg$thr$geno on the output of 3.7.",
  "4.2" = "Test missingness in cases against controls and remove variants with p < cfg$thr$missing_p.",
  "4.3" = "Use --maf cfg$thr$maf on the output of 4.2.",
  "4.4" = "Test HWE in controls only, on chromosomes 1 to 22, with the sample-size-aware cutoff built on cfg$thr$hwe_p, then remove the failures from everyone.",
  "4.5" = "Remove X, Y and MT variants with impossible calls in more than 1% of people, then rename the variants and remove duplicates.",
  "5.2" = "Intersect the variant IDs of the output of 4.5 with the reference variant IDs.",
  "5.6" = "Use the European reference samples, the first four PCs and a limit of cfg$thr$outlier_sd SD; remove from the output of 4.5.",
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
    profile <- practice_profile_match(cfg)
    if (!identical(profile$until, Inf)) stop("A reference run must use one threshold profile exactly.", call. = FALSE)
    rows <- data.frame(profile = profile$profile, step = step, item = names(texts),
      sha256 = vapply(names(texts), function(n) practice_fingerprint(cfg$practice_set, step, n, texts[[n]]), character(1)))
    old <- if (file.exists(key_path)) read.delim(key_path, colClasses = "character") else rows[0, ]
    key <- rbind(old[!(old$profile == profile$profile & old$step == step & old$item %in% rows$item), , drop = FALSE], rows)
    dir.create(dirname(key_path), recursive = TRUE, showWarnings = FALSE)
    write.table(key, key_path, sep = "\t", quote = FALSE, row.names = FALSE)
    practice_save_proofs(cfg, profile$profile, step, texts)
    return(invisible(NULL))
  }
  if (!file.exists(key_path)) return(invisible(NULL))
  match <- practice_profile_match(cfg)
  changed <- practice_changed_thresholds(cfg)
  base <- sub("^(\\d+\\.\\d+).*$", "\\1", step)
  active <- changed[numeric_version(changed) <= numeric_version(base)]
  if (length(active)) {
    note <- paste0(names(active), " = ", vapply(names(active), function(n) format(cfg$thr[[n]]), character(1)), collapse = ", ")
    results <- data.frame(step = step, item = "all", result = paste0("NOT CHECKED (", note, ")"))
    path <- file.path(cfg$out, "practice_check.tsv")
    old <- if (file.exists(path)) read.delim(path, colClasses = "character") else results[0, ]
    write.table(rbind(old[old$step != step, , drop = FALSE], results), path, sep = "\t", quote = FALSE, row.names = FALSE)
    cat("Self-check ", step, ": suspended. Your thresholds match no prepared profile from here (", note,
        "), so there is no reference result to compare. Explain your choice in your report.\n", sep = "")
    return(invisible(NULL))
  }
  key <- read.delim(key_path, colClasses = "character")
  key <- key[key$profile == match$profile & key$step == step & key$item %in% names(texts), , drop = FALSE]
  if (!nrow(key)) return(invisible(NULL))
  mine <- vapply(key$item, function(n) practice_fingerprint(cfg$practice_set, step, n, texts[[n]]), character(1))
  ok <- mine == key$sha256
  practice_save_proofs(cfg, match$profile, step, texts[key$item])
  results <- data.frame(step = step, item = key$item, result = ifelse(ok, "OK", "CHECK AGAIN"))
  path <- file.path(cfg$out, "practice_check.tsv")
  old <- if (file.exists(path)) read.delim(path, colClasses = "character") else results[0, ]
  write.table(rbind(old[!(old$step == step & old$item %in% results$item), , drop = FALSE], results), path,
    sep = "\t", quote = FALSE, row.names = FALSE)
  if (all(ok)) {
    cat("Self-check ", step, ": OK. Your result matches the reference run (", match$profile, " thresholds).\n", sep = "")
  } else {
    cat("Self-check ", step, ": CHECK AGAIN (", paste(key$item[!ok], collapse = ", "), ").\n", sep = "")
    hint <- practice_hints[sub("^(\\d+\\.\\d+).*$", "\\1", step)]
    if (!is.na(hint)) cat("Hint: ", hint, "\n", sep = "")
    cat("Compared with the reference run with the ", match$profile, " thresholds.\n", sep = "")
    cat("Fix the step, then run its chunk again. Later steps depend on it.\n")
  }
  invisible(ok)
}

# Threshold profiles. "course" holds the values of the course; "strict" and "lenient" are plausible
# alternatives used in published protocols. Each profile has its own reference run in practice_key.tsv,
# so a student who uses one of them exactly is checked at every step. A student who mixes values is
# checked with the profile that matches the longest, up to the first step that uses a value of no profile;
# from there the check is suspended and the log records the choice for the tutor.
practice_profiles <- list(
  course = list(mind_rough = 0.10, geno_rough = 0.10, mind = 0.02, het_sd = 3, kinship = 0.177, geno = 0.02,
                missing_p = 1e-5, maf = 0.01, hwe_p = 1e-6, outlier_sd = 6),
  strict = list(mind_rough = 0.10, geno_rough = 0.10, mind = 0.01, het_sd = 3, kinship = 0.0884, geno = 0.01,
                missing_p = 1e-4, maf = 0.05, hwe_p = 1e-4, outlier_sd = 4),
  lenient = list(mind_rough = 0.10, geno_rough = 0.10, mind = 0.05, het_sd = 4, kinship = 0.177, geno = 0.05,
                 missing_p = 1e-6, maf = 0.005, hwe_p = 1e-10, outlier_sd = 8))
practice_threshold_steps <- c(mind_rough = "3.1", geno_rough = "3.1", mind = "3.2", het_sd = "3.5",
  kinship = "3.6", geno = "4.1", missing_p = "4.2", maf = "4.3", hwe_p = "4.4", outlier_sd = "5.6")

practice_thresholds <- function(profile = c("course", "strict", "lenient")) practice_profiles[[match.arg(profile)]]

# For one profile: the first step that uses a value different from it (Inf when all values match).
practice_first_difference <- function(thr, profile) {
  ref <- practice_profiles[[profile]]
  differs <- names(ref)[!vapply(names(ref), function(n) isTRUE(all.equal(as.numeric(thr[[n]]), ref[[n]])), logical(1))]
  if (!length(differs)) return(Inf)
  min(as.numeric_version(practice_threshold_steps[differs]))
}

# The profile that matches the student's thresholds for the most steps, and the step where it stops matching.
practice_profile_match <- function(cfg) {
  thr <- if (is.null(cfg$thr)) practice_profiles$course else cfg$thr
  limits <- lapply(names(practice_profiles), function(p) practice_first_difference(thr, p))
  full <- vapply(limits, function(x) identical(x, Inf), logical(1))
  if (any(full)) return(list(profile = names(practice_profiles)[which(full)[1]], until = Inf))
  best <- 1L
  for (i in seq_along(limits)[-1]) if (limits[[i]] > limits[[best]]) best <- i
  list(profile = names(practice_profiles)[best], until = limits[[best]])
}

# The thresholds that differ from the matched profile, with the step where each starts to act.
practice_changed_thresholds <- function(cfg) {
  m <- practice_profile_match(cfg)
  ref <- practice_profiles[[m$profile]]
  thr <- if (is.null(cfg$thr)) ref else cfg$thr
  changed <- names(ref)[!vapply(names(ref), function(n) isTRUE(all.equal(as.numeric(thr[[n]]), ref[[n]])), logical(1))]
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
  m <- practice_profile_match(cfg)
  rows2 <- data.frame(dataset = cfg$practice_set, step = "0.1", item = "threshold_profile",
    value = if (identical(m$until, Inf)) m$profile else paste0(m$profile, " until step ", format(m$until)))
  write.table(rbind(rows2, read.delim(path, colClasses = "character")), path, sep = "\t", quote = FALSE, row.names = FALSE)
  if (identical(m$until, Inf)) {
    cat("Your thresholds are the ", m$profile, " profile. The self-check is active for every step.\n", sep = "")
  } else {
    cat("Your thresholds follow the ", m$profile, " profile until step ", format(m$until),
        ". From there the self-check is suspended.\n", sep = "")
  }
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

# --- progress codes ---------------------------------------------------------------------------------------
# Four milestones give four personal codes for the "Test yourself" badge on manuelgentiluomo.it.
# Each code proves that every checked step up to the milestone matched the reference run. It is built from
# "proofs": SHA-256 values of the student's own results with a different prefix from practice_key.tsv,
# so they cannot be computed from the key. The code also carries the dataset, the milestone and the
# student's email address, so it is personal. The website knows the expected values; they are never published.

practice_milestones <- c(`25` = "3.8", `50` = "4.6", `75` = "6.7", `100` = "7.2")
practice_milestone_names <- c(`25` = "sample QC", `50` = "variant QC", `75` = "population structure and association",
                              `100` = "summary statistics and lambda")

practice_proof <- function(set, step, item, text) {
  practice_hash(paste("gwas-practice-proof", set, step, item, text, sep = "\t"))
}

practice_save_proofs <- function(cfg, profile, step, texts) {
  if (!length(texts)) return(invisible(NULL))
  rows <- data.frame(profile = profile, step = step, item = names(texts),
    proof = vapply(names(texts), function(n) practice_proof(cfg$practice_set, step, n, texts[[n]]), character(1)))
  path <- file.path(cfg$out, "practice_proof.tsv")
  old <- if (file.exists(path)) read.delim(path, colClasses = "character") else rows[0, ]
  old <- old[!(old$profile == profile & old$step == step & old$item %in% rows$item), , drop = FALSE]
  write.table(rbind(old, rows), path, sep = "\t", quote = FALSE, row.names = FALSE)
  invisible(path)
}

practice_step_number <- function(step) numeric_version(sub("^(\\d+\\.\\d+).*$", "\\1", step))

# The fingerprint of one milestone: every key item up to the milestone for one profile, with its proof.
# Returns NULL and the list of missing items when the proofs are incomplete.
practice_milestone_fingerprint <- function(key, proofs, profile, milestone) {
  limit <- numeric_version(practice_milestones[[milestone]])
  need <- key[key$profile == profile & practice_step_number(key$step) <= limit, c("step", "item"), drop = FALSE]
  have <- proofs[proofs$profile == profile, , drop = FALSE]
  merged <- merge(need, have, by = c("step", "item"), all.x = TRUE)
  if (!nrow(merged)) return(list(fingerprint = NULL, missing = character(0)))
  if (anyNA(merged$proof)) {
    return(list(fingerprint = NULL, missing = unique(merged$step[is.na(merged$proof)])))
  }
  lines <- sort(paste(merged$step, merged$item, merged$proof, sep = "\t"), method = "radix")
  list(fingerprint = practice_hash(paste(lines, collapse = "\n")), missing = character(0))
}

practice_edition <- function() {
  settings <- new.env(parent = baseenv())
  sys.source("config.R", envir = settings)
  basename(dirname(settings$course_settings$practice_release$A$archive_url))
}

# Code: SHA-256 of "edition|T<set><milestone>|fingerprint|email", eight Crockford characters, written
# T25-XXXX-XXXX. The website computes exactly the same.
practice_badge_code <- function(edition, set, milestone, fingerprint, email) {
  source("R/badge.R", local = TRUE)
  hash <- badge_sha256(paste(edition, paste0("T", set, milestone), tolower(fingerprint), badge_normalise_email(email), sep = "|"))
  bits <- unlist(lapply(strsplit(substr(hash, 1L, 10L), "")[[1]], function(h) rev(as.integer(intToBits(strtoi(h, 16L)))[1:4])))
  symbols <- vapply(0:7, function(i) {
    value <- sum(bits[i * 5L + 1:5] * c(16L, 8L, 4L, 2L, 1L))
    substr(badge_crockford, value + 1L, value + 1L)
  }, character(1))
  paste0("T", milestone, "-", paste(symbols[1:4], collapse = ""), "-", paste(symbols[5:8], collapse = ""))
}

# Records the University of Pisa email address used for the badge. It stays on this computer.
practice_identity <- function(email) {
  source("R/badge.R", local = TRUE)
  email <- badge_normalise_email(email)
  if (!grepl("(^|[.@])unipi[.]it$", sub("^[^@]*", "", email))) {
    stop("Use your University of Pisa address (ending in unipi.it).", call. = FALSE)
  }
  dir.create(practice_results_root, recursive = TRUE, showWarnings = FALSE)
  writeLines(email, file.path(practice_results_root, "identity.txt"), useBytes = TRUE)
  cat("Saved. Your progress codes will be personal to ", email, ".\n", sep = "")
  invisible(email)
}

# Prints the progress codes reached so far. Paste them on the badge page to receive each quarter of the badge.
practice_codes <- function(cfg) {
  source("R/badge.R", local = TRUE)
  id_path <- file.path(practice_results_root, "identity.txt")
  if (!file.exists(id_path)) stop("Record your email first: practice_identity(\"name.surname@studenti.unipi.it\")", call. = FALSE)
  email <- badge_normalise_email(readLines(id_path, n = 1L, warn = FALSE))
  key_path <- practice_key_file(cfg)
  proof_path <- file.path(cfg$out, "practice_proof.tsv")
  check_path <- file.path(cfg$out, "practice_check.tsv")
  if (!file.exists(key_path) || !file.exists(proof_path) || !file.exists(check_path)) {
    cat("No progress code yet. Run the steps of the practice first.\n"); return(invisible(NULL))
  }
  key <- read.delim(key_path, colClasses = "character")
  proofs <- read.delim(proof_path, colClasses = "character")
  checks <- read.delim(check_path, colClasses = "character")
  profile <- practice_profile_match(cfg)$profile
  edition <- practice_edition()
  codes <- character(0)
  for (m in names(practice_milestones)) {
    limit <- numeric_version(practice_milestones[[m]])
    mine <- checks[practice_step_number(checks$step) <= limit, , drop = FALSE]
    bad <- unique(mine$step[mine$result != "OK"])
    fp <- practice_milestone_fingerprint(key, proofs, profile, m)
    label <- paste0(m, "% (", practice_milestone_names[[m]], ", up to step ", practice_milestones[[m]], ")")
    if (length(bad)) {
      cat(label, ": not yet. Check again step ", paste(bad, collapse = ", "), ".\n", sep = ""); break
    }
    if (is.null(fp$fingerprint)) {
      todo <- if (length(fp$missing)) paste0(" Run step ", paste(fp$missing, collapse = ", "), ".") else ""
      cat(label, ": not yet.", todo, "\n", sep = ""); break
    }
    code <- practice_badge_code(edition, cfg$practice_set, m, fp$fingerprint, email)
    codes[m] <- code
    cat(label, ": ", code, "\n", sep = "")
  }
  if (length(codes)) {
    cat("\nPaste these codes on https://www.manuelgentiluomo.it/teaching/gwas/practice-badge\n")
    write.table(data.frame(milestone = names(codes), code = unname(codes), date = format(Sys.Date())),
      file.path(cfg$out, "practice_codes.tsv"), sep = "\t", quote = FALSE, row.names = FALSE)
  }
  invisible(codes)
}

# Author side: the expected milestone fingerprints of one reference run (one dataset, one profile),
# for the website. Never commit or publish the result.
practice_expected_fingerprints <- function(cfg) {
  key <- read.delim(practice_key_file(cfg), colClasses = "character")
  proofs <- read.delim(file.path(cfg$out, "practice_proof.tsv"), colClasses = "character")
  out <- list()
  for (profile in unique(proofs$profile)) for (m in names(practice_milestones)) {
    fp <- practice_milestone_fingerprint(key, proofs, profile, m)
    if (!is.null(fp$fingerprint)) out[[length(out) + 1L]] <- data.frame(set = cfg$practice_set, profile = profile,
      milestone = m, fingerprint = fp$fingerprint)
  }
  do.call(rbind, out)
}

# Prints the code of one step with the key options and thresholds left as ___. Use it only when you are stuck.
practice_hint <- function(step) {
  path <- file.path("practice", "hints", paste0("step_", step, ".R"))
  if (!file.exists(path)) {
    steps <- sub("^step_(.*)[.]R$", "\\1", list.files(file.path("practice", "hints"), pattern = "^step_.*[.]R$"))
    stop("There is no hint for step ", step, ". Steps with a hint: ", paste(steps, collapse = ", "), call. = FALSE)
  }
  cat(readLines(path, warn = FALSE, encoding = "UTF-8"), sep = "\n")
  cat("\nThe course step linked in the notebook explains these options and thresholds.\n")
  invisible(path)
}
