# Test yourself: the practice datasets (author notes)

"Test yourself" comes after the course. Each student receives one of three simulated datasets, A, B or C, at random, and runs the main path (modules 2 to 7, without imputation) on it with `practice/test_yourself.qmd`. The notebook gives no expected results. A self-check after each step says "OK" or "CHECK AGAIN", with a hint.

## What differs between the datasets

The design of each dataset is in `scripts/author/practice_scenarios.py`. All three have the size and difficulty of the course dataset: 2,000 people, 2,016 wells, 1,000 cases and 1,000 controls, and the same kinds of planted problems. They differ in the causal loci, the faulty plate, the ancestry outliers and the numbers of relatives, sex errors, contaminated and low-quality samples. Sample IDs start with PRA, PRB or PRC. File names are those of the course release, so the course helpers read them unchanged.

## Thresholds and self-check

The thresholds are set once, in the start chunk, as `cfg$thr`. Three profiles have a reference run: `course`, `strict` and `lenient` (`practice_profiles` in `R/practice.R`). A student is compared with the profile that matches the most steps. From the first step that uses a value of no profile, the check is suspended and the choice is written to the log at step 0.1.

The reference runs write `practice_key.tsv` (environment variable `PRACTICE_WRITE_KEY=1`). It holds SHA-256 fingerprints, never values. Filesets are fingerprinted from their exact sample and variant IDs. Whole tables (summary statistics, lead variants) are fingerprinted from rounded values.

## Build, author side only

1. `python -I scripts/author/make_sim2026.py --scenario practice_<l> --out C:/WEB_site/data_sources/practice2026/practice_<l>`
2. `python -I scripts/author/verify_sim2026.py --data C:/WEB_site/data_sources/practice2026/practice_<l> --threads 8`
3. Run every chunk of the notebook on each dataset three times, once per profile, with `PRACTICE_WRITE_KEY=1`.
4. `python -I scripts/author/stage_practice.py --letter <l> --data ... --key .../practice_key.tsv`
5. `python -I scripts/package_release.py --package practice-<l> --source .../practice-stage-<l>-2026.1` with `COURSE_RELEASE_PASSWORD` set in the process only.
6. Publish the ZIPs and manifests as release `practice-2026.1` and put their SHA-256 checksums in `config.R` (`practice_release`).

## Tutor material

The tutor registers (expected results of every step for the three profiles, planted problems, model answers) are private. They are never committed and never published.

## Class word

Tutors can give the whole class the same dataset. They choose a word and students run `practice_download(class_word = "...")`. The dataset is derived from the SHA-256 of the normalised word (lower case, trimmed), so no table is published. Before class, `practice_class_word("...")` prints the dataset that a word gives, so tutors can pick a word for A, B or C. The word is stored in `data/practice/class_word.txt`. A student who already has another dataset is moved to the class dataset; earlier work stays in `results/practice/<letter>/`.

## Progress codes

Four milestones (25% at 3.8, 50% at 4.6, 75% at 6.7, 100% at 7.2) give personal codes such as `T25-XXXX-XXXX`. When a step is checked, `practice_check_values()` also writes `practice_proof.tsv`: SHA-256 values of the student's own result texts with the prefix `gwas-practice-proof`, which cannot be derived from `practice_key.tsv`. The fingerprint of a milestone is the SHA-256 of the sorted `step, item, proof` lines of every key item up to the milestone for the matching profile. The code is the SHA-256 of `edition|T<set><milestone>|fingerprint|email`, written with eight Crockford base-32 characters, exactly like `badge_code()`. The email must end in `unipi.it`.

Author side: a reference run with `PRACTICE_WRITE_KEY=1` writes the proofs, and `practice_expected_fingerprints(cfg)` gives the expected fingerprints (dataset, profile, milestone) for the website. They are never committed or published.
