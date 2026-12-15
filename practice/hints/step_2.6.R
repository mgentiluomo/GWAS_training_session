# Hint for step 2.6: replace each ___ with the right option or threshold.
# 1. Read the separate GRCh37 exercise file and the supplied lift-over chain.
legacy <- file.path(cfg$data_dir, "grch37_exercise", "legacy_grch37")
bim37 <- read_ws(paste0(legacy, ".bim"), header = FALSE)
chain <- file.path(cfg$data_dir, "grch37_exercise", "hg19ToHg38.over.chain.gz")
require_files(chain)
# 2. Convert the positions and keep the sites that stay on the same chromosome.
lifted <- guided_liftover(paste0("chr", bim37[[1]]), bim37[[4]], chain)
keep <- !is.na(lifted$position) & lifted$chromosome == paste0("chr", bim37[[1]])
map <- data.frame(ID = bim37[[2]][keep], POS = lifted$position[keep])
map_file <- guided_path(cfg, "2.6", "update_map.tsv")
write.table(map, map_file, sep = "\t", quote = FALSE, row.names = FALSE, col.names = FALSE)
keep_file <- guided_list(map$ID, guided_path(cfg, "2.6", "mapped.txt"))
args <- c("--bfile", legacy, "___", keep_file, "___", map_file)
reverse <- bim37[[2]][keep & lifted$strand == "-"]
if (length(reverse)) args <- c(args, "___", guided_list(reverse, guided_path(cfg, "2.6", "reverse.txt")))
run_plink(cfg, c(args, "--make-pgen", "--out", guided_path(cfg, "2.6", "grch38")))
# 3. Compare the new positions with the GRCh38 positions of the array annotation.
ann <- guided_table(file.path(cfg$data_dir, "array", "sim2026_array_annotation.tsv"))
k <- match(map$ID, ann$Name)
practice_record(cfg, "2.6", guided_path(cfg, "2.6", "grch38"), input_sites = nrow(bim37), mapped = sum(keep),
  reverse_strand = length(reverse), position_disagreements = sum(map$POS[!is.na(k)] != as.numeric(ann$Position_GRCh38[k[!is.na(k)]])))
