# Hint for step 6.3: replace each ___ with the right option or threshold.
psam <- guided_table(paste0(final, ".psam"))
pcs <- guided_table(paste0(guided_path(cfg, "5.7", "pca"), ".eigenvec"))
metadata <- guided_metadata(cfg)
a <- match(psam$IID, metadata$IID); b <- match(psam$IID, pcs$IID)
stopifnot(!anyNA(a), !anyNA(b), !anyDuplicated(pcs$IID))
covar <- data.frame(FID = psam$FID, IID = psam$IID, Age = as.numeric(metadata$Age[a]))
for (name in paste0("PC", 1:10)) covar[[name]] <- as.numeric(pcs[[name]][b])
stopifnot(!anyNA(covar))
names(covar)[1] <- "#FID"
guided_write(covar, guided_path(cfg, "6.3", "covariates.tsv"))
practice_record(cfg, "6.3", covariate_rows = nrow(covar))
