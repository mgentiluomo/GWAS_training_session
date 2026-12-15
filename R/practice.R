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

# Record one result in the practice log (results/practice/<set>/practice_log.tsv) and print it.
# With a fileset prefix, the numbers of samples and variants are recorded too. A step run again
# replaces its earlier rows, so the log always shows the latest run.
practice_record <- function(cfg, step, prefix = NULL, ...) {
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
  invisible(path)
}
