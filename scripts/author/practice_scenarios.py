"""Designs of the three practice datasets (author side only; students never run this).

    python -I scripts/author/make_sim2026.py --scenario practice_a --out C:/WEB_site/data_sources/practice_b026/practice_a

Each practice dataset has the size and the difficulty of the course dataset (2,000 people, 2,016 wells,
1,000 cases and 1,000 controls, the same kinds of planted problems), so the main path of the course works on
it from step 2.1 to step 7.8, including the GRCh37 exercise of step 2.6. Only the imputation files
(module A) are left out. What changes is the answer: other causal loci, another faulty plate, another
mix of ancestry outliers and other numbers of relatives, sex errors, contaminated and low-quality samples.
The file names are those of the course release, so the course helpers read them unchanged; the sample IDs
carry the prefix of the dataset (PRA, PRB, PRC), so a dataset can be recognised from any output file.

Every scenario keeps 1,960 European subjects plus 40 ancestry outliers, and 1,000 cases in total. The
stratification signals come from the real North-South differences of the 1000 Genomes donors (LCT, HERC2,
SLC24A5), as in the course dataset, because the cases have more Southern Europeans than the controls.
The fourth locus is a moderate one on the array: it should stay below the genome-wide threshold or just reach it.
"""

SCENARIOS = {
    "practice_a": dict(
        seed=20261201, id_prefix="PRA", bad_plate=6,
        loci={"L1": dict(chrom="4", freq=0.25, odds_ratio=1.8, on_array=True),
              "L2": dict(chrom="10", freq=0.40, odds_ratio=1.6, on_array=True),
              "L3": dict(chrom="16", freq=0.20, odds_ratio=1.9, on_array=True),
              "L4": dict(chrom="20", freq=0.30, odds_ratio=1.35, on_array=True)},
        outliers={"AFR": 10, "SAS": 14, "EAS": 10, "ADM": 6},
        quota={(2, "S"): 570, (2, "N"): 402, (1, "S"): 410, (1, "N"): 578},
        roster=dict(parent_offspring=5, siblings=3, first_cousins=2, uncle_niece=2, outlier_cases=28, failed=4,
                    low_call_rate=18, sex_female_declared_male=3, sex_male_declared_female=4, sex_xxy=1,
                    contaminated=7, plate_low=18),
        planted=dict(strand_flip=350, allele_mismatch=25, failed_variants=170, low_call_variants=750,
                     differential_missingness=140, hwe_strong=130, duplicate_pairs=280),
    ),
    "practice_b": dict(
        seed=20261202, id_prefix="PRB", bad_plate=18,
        loci={"L1": dict(chrom="1", freq=0.35, odds_ratio=1.7, on_array=True),
              "L2": dict(chrom="7", freq=0.18, odds_ratio=2.0, on_array=True),
              "L3": dict(chrom="13", freq=0.30, odds_ratio=1.75, on_array=True),
              "L4": dict(chrom="19", freq=0.25, odds_ratio=1.35, on_array=True)},
        outliers={"AFR": 12, "SAS": 8, "EAS": 12, "ADM": 8},
        quota={(2, "S"): 581, (2, "N"): 388, (1, "S"): 397, (1, "N"): 594},
        roster=dict(parent_offspring=7, siblings=3, first_cousins=3, uncle_niece=1, outlier_cases=31, failed=2,
                    low_call_rate=25, sex_female_declared_male=5, sex_male_declared_female=2, sex_xxy=1,
                    contaminated=5, plate_low=22),
        planted=dict(strand_flip=450, allele_mismatch=15, failed_variants=130, low_call_variants=900,
                     differential_missingness=100, hwe_strong=170, duplicate_pairs=320),
    ),
    "practice_c": dict(
        seed=20261203, id_prefix="PRC", bad_plate=9,
        loci={"L1": dict(chrom="5", freq=0.22, odds_ratio=1.9, on_array=True),
              "L2": dict(chrom="11", freq=0.40, odds_ratio=1.65, on_array=True),
              "L3": dict(chrom="17", freq=0.28, odds_ratio=1.8, on_array=True),
              "L4": dict(chrom="8", freq=0.30, odds_ratio=1.35, on_array=True)},
        outliers={"AFR": 18, "SAS": 6, "EAS": 6, "ADM": 10},
        quota={(2, "S"): 590, (2, "N"): 378, (1, "S"): 380, (1, "N"): 612},
        roster=dict(parent_offspring=7, siblings=5, first_cousins=4, uncle_niece=1, outlier_cases=32, failed=3,
                    low_call_rate=20, sex_female_declared_male=3, sex_male_declared_female=3, sex_xxy=1,
                    contaminated=8, plate_low=25),
        planted=dict(strand_flip=380, allele_mismatch=20, failed_variants=160, low_call_variants=820,
                     differential_missingness=110, hwe_strong=160, duplicate_pairs=260),
    ),
}
