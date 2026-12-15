# Hint for step 3.8: replace each ___ with the right option or threshold.
practice_record(cfg, "3.8", guided_path(cfg, "3.7"))
log <- read.delim(file.path(cfg$out, "practice_log.tsv"), colClasses = "character")
print(log[log$item == "samples", c("step", "value")], row.names = FALSE)
