# Change settings here, rather than editing paths inside the lessons.
course_settings <- list(
  # "demo" = reproducible, simulated practice data; "course" = original class data.
  mode = "demo",
  # Published classroom data release data-2026.1. Never store a password here.
  data_release = list(
    archive_url = "https://github.com/mgentiluomo/GWAS_training_session/releases/download/data-2026.1/course-data-2026.1.zip",
    manifest_url = "https://github.com/mgentiluomo/GWAS_training_session/releases/download/data-2026.1/MANIFEST.tsv",
    archive_sha256 = "56d79a5b4c33b7f94b3ae1661ca0e3ee3bda3a51a458ce09e02ecfef490eb04d",
    manifest_sha256 = "50cba1db8927314bdf4443a4ddf8730fdaff82c1e895c409ff1da9e36c45ec1c"
  ),
  # "Test yourself" practice datasets A, B and C (release practice-2026.1). Never store a password here.
  # The checksums are filled in when the release is published; until then practice_download() stops.
  practice_release = list(
    A = list(
      archive_url = "https://github.com/mgentiluomo/GWAS_training_session/releases/download/practice-2026.1/practice-a-2026.1.zip",
      manifest_url = "https://github.com/mgentiluomo/GWAS_training_session/releases/download/practice-2026.1/practice-a-2026.1-MANIFEST.tsv",
      archive_sha256 = "f06f8fffe71852b13996d0c10cddacc091dd351c74cf22b85f9afbaacc981d1c",
      manifest_sha256 = "5ed23050ed6c6ebf37f029b1cb6f8e06918dfd1ee9784b00b6d2105d2c7fb73c"
    ),
    B = list(
      archive_url = "https://github.com/mgentiluomo/GWAS_training_session/releases/download/practice-2026.1/practice-b-2026.1.zip",
      manifest_url = "https://github.com/mgentiluomo/GWAS_training_session/releases/download/practice-2026.1/practice-b-2026.1-MANIFEST.tsv",
      archive_sha256 = "0075b9536a08b4c1deba45623057d6d53307a58628c658e440cfa35e5f435b68",
      manifest_sha256 = "cba3c193daa005c3deec4db48df2175bd167672fc623a2bda34f2e90d63cc42e"
    ),
    C = list(
      archive_url = "https://github.com/mgentiluomo/GWAS_training_session/releases/download/practice-2026.1/practice-c-2026.1.zip",
      manifest_url = "https://github.com/mgentiluomo/GWAS_training_session/releases/download/practice-2026.1/practice-c-2026.1-MANIFEST.tsv",
      archive_sha256 = "8835e63e44f05570c07bf9d3d7bf71250fb2998dbbc97056e1b5268caae86c3e",
      manifest_sha256 = "b770e318362706ab9fee815752477b1577d4852e4bbe0c2857d3fe67e7084115"
    )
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
