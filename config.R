# Change settings here, rather than editing paths inside the lessons.
course_settings <- list(
  # "demo" = reproducible, simulated practice data; "course" = original class data.
  mode = "demo",
  # Published classroom data release data-2026.2. Never store a password here.
  data_release = list(
    archive_url = "https://github.com/mgentiluomo/GWAS_training_session/releases/download/data-2026.2/course-data-2026.2.zip",
    manifest_url = "https://github.com/mgentiluomo/GWAS_training_session/releases/download/data-2026.2/MANIFEST.tsv",
    archive_sha256 = "633a3f38bddad3bd8983151e20bb5f84c0293bae07c543f0388cfbb565d53c3b",
    manifest_sha256 = "a93c0f8ee2d0ed04bcf6d31466b41e4bbeffd7e9956d6e5c940779a7ecb9b9da"
  ),
  # Module A data release module-a-2026.2 (step A.1, download_module_a_data()). Never store a password here.
  # The two checksums are set when the release is published; until then the download stops before any request.
  module_a_release = list(
    archive_url = "https://github.com/mgentiluomo/GWAS_training_session/releases/download/module-a-2026.2/module-a-data-2026.2.zip",
    manifest_url = "https://github.com/mgentiluomo/GWAS_training_session/releases/download/module-a-2026.2/MANIFEST.tsv",
    archive_sha256 = "9f49c80784161fa092c04375eba6b32d07c9410307fe60a6c5dbf2de2b157c35",
    manifest_sha256 = "593a12a8b08750c5d4ef45d0df1664998ce9e2f9fe47dd435c5811ab08657f45"
  ),
  plink2 = Sys.getenv("PLINK2_BIN", unset = ""),
  tested_plink_version = "PLINK v2.0.0-b.1.4 (7 Nov 2026)",
  threads = 2L,
  memory_mb = 2048L,
  maf = 0.01,
  geno = 0.05,
  mind = 0.10,
  kinship = 0.0884,
  n_pcs = 10L,
  # Optional instructor-reviewed FID/IID file, e.g. "data/analysis_samples.tsv".
  # Empty means all post-QC samples; no ancestry labels are assigned automatically.
  analysis_keep = ""
)
