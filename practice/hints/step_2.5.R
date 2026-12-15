# Hint for step 2.5: replace each ___ with the right option or threshold.
# 1. Compare the laboratory alleles with the plus-strand alleles of the array annotation.
bim <- read_ws(paste0(cfg$input, ".bim"), header = FALSE)
ann <- guided_table(file.path(cfg$data_dir, "array", "sim2026_array_annotation.tsv"))
k <- match(bim[[2]], ann$Name)
stopifnot(!anyNA(k))
pair <- function(a, b) ifelse(a < b, paste0(a, b), paste0(b, a))
observed <- pair(bim[[5]], bim[[6]])
reference <- pair(ann$Ref_Plus[k], ann$Alt_Plus[k])
complement <- chartr("ACGT", "TGCA", reference)
complement <- pair(substr(complement, 1, 1), substr(complement, 2, 2))
# 2. Find the sites to flip and the sites to remove (palindromic or incompatible).
palindromic <- reference %in% c("AT", "CG")
flip <- !palindromic & observed != reference & observed == complement
mismatch <- !palindromic & observed != reference & observed != complement
exclude <- palindromic | mismatch
flip_file <- guided_list(bim[[2]][flip], guided_path(cfg, "2.5", "flip.txt"))
exclude_file <- guided_list(bim[[2]][exclude], guided_path(cfg, "2.5", "exclude.txt"))
# 3. Correct and remove them in a new copy.
run_plink(cfg, c("--pfile", guided_path(cfg, "2.2"), "___", flip_file, "___", exclude_file,
  "--make-pgen", "--out", guided_path(cfg, "2.5")))
practice_record(cfg, "2.5", guided_path(cfg, "2.5"), flipped = sum(flip), palindromic = sum(palindromic),
  incompatible = sum(mismatch))
