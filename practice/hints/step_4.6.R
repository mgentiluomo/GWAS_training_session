# Hint for step 4.6: replace each ___ with the right option or threshold.
practice_record(cfg, "4.6", guided_path(cfg, "4.5"))
log <- read.delim(file.path(cfg$out, "practice_log.tsv"), colClasses = "character")
print(log[log$item == "variants", c("step", "value")], row.names = FALSE)
