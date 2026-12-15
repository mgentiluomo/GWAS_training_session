<!-- reading: {"module": "5", "title": "Lecture notes: principal component analysis", "credit": "Based on the lecture by Riccardo Farinella, Department of Biology, University of Pisa, for the GWAS practical course 2026."} -->

These notes follow the lecture on principal component analysis given in the course. They add the theory behind module 5 and the reasons for the PCs used in modules 6 and 7. You can read them before step 5.1 or after the module.

## 1. What PCA is

Principal component analysis ([PCA](../docs/glossary.md#pca-pc)) is a method that reduces the number of dimensions of a data table. It replaces many measured variables with a few new variables, the principal components (PCs). The PCs are easier to plot and to analyse.

Each PC is a weighted sum of the original variables. The PCs are uncorrelated with each other. They are ordered by how much of the variation in the data they capture: PC1 captures the most, PC2 the second most, and so on.

PCA is useful for three reasons. First, it turns many correlated variables into a few uncorrelated ones. Second, a plot of the first PCs shows groups, gradients and outliers that are hidden in the full table. Third, the first PCs are compact summary variables that later analyses can reuse. In a GWAS they enter the association model as covariates.

The mathematical roots of the method are older, but Karl Pearson formulated it in statistics in 1901. He described it as finding the lines and planes of closest fit to a cloud of points. Harold Hotelling developed it further in 1933 and gave it the name principal components.

## 2. The geometric view

### Each observation is a point

The data form a matrix X with N rows (observations) and K columns (variables). Each variable is one axis. Together the K axes span a space with K dimensions. Each observation is one point in that space, so the N observations form a cloud of points.

In a GWAS the observations are people and the variables are variants. Each genotype is coded as 0, 1 or 2, the number of copies of one allele that the person carries.

### Centring

First we compute the mean of each variable. The vector of means is the centre of the cloud. Then we subtract the means from every value. The centre of the cloud becomes the new origin of the axes. Usually each variable is also divided by its standard deviation, so that every variable counts equally.

### PC1 is the line that best fits the cloud

PC1 is the straight line through the centre of the cloud that comes closest to all the points. Closest means that the sum of the squared perpendicular distances from the points to the line is as small as possible (the least-squares criterion). The same line is also the direction along which the points spread the most.

Each point can be projected onto PC1. Its position along the line is its score on PC1. Every observation gets one score.

### PC2 and the score plot

PC2 also passes through the centre. It is at right angles to PC1 (orthogonal) and follows the largest variation that is left after PC1. PC3, PC4 and the next components follow the same rule. PC1 and PC2 define a plane. When we project the points onto this plane and plot their scores, we obtain the score plot, a map of the data in two dimensions.

## 3. How PCA is computed

The geometric picture corresponds to four steps of calculation.

**Step 1. Standardise the variables.** Each value x is centred on the mean of its variable and divided by its standard deviation (SD):

z = (x − mean) / SD

For example, a value of 56 in a variable with mean 48 and SD 7 becomes (56 − 48) / 7 = 1.14. After this step every variable has mean 0 and SD 1. No variable dominates the PCs because of its units. The mean and the SD are computed over all N observations.

**Step 2. Compute the covariance matrix.** The covariance of two variables tells whether they tend to change in the same direction (positive covariance) or in opposite directions (negative covariance):

cov(X, Y) = Σ (xᵢ − x̄)(yᵢ − ȳ) / (N − 1)

The covariance matrix has K rows and K columns and holds the covariance of every pair of variables. It is symmetric, because cov(A, B) equals cov(B, A). The diagonal holds the variance of each variable. After standardisation every variance is 1, so the covariance matrix is the correlation matrix.

**Step 3. Find the eigenvectors and the eigenvalues.** They are the solutions of

C · v = λ · v

where C is the covariance matrix, v is an eigenvector and λ is its [eigenvalue](../docs/glossary.md#eigenvalue). An eigenvector gives the direction of one PC. It is a set of weights (loadings), one for each original variable:

PC = w₁·Var 1 + w₂·Var 2 + … + w<sub>K</sub>·Var K

The eigenvalue is the variance of the data along that direction. Sorted from the largest to the smallest, the eigenvalues define PC1, PC2, PC3 and the following components. A covariance matrix with K rows has K eigenvectors, all orthogonal to each other.

**Step 4. Project the data.** Each observation gets a score on every PC, its coordinates on the new axes. The result is a much smaller table: N observations and a few PCs. Genetics software often calls these per-person scores eigenvectors. The `.eigenvec` file written by `plink2 --pca` holds them.

### How much variation each PC explains

The share of variation explained by one PC is its eigenvalue divided by the sum of all eigenvalues. A [scree plot](../docs/glossary.md#scree-plot) shows the eigenvalues in order. Usually the first PCs explain most of the variation and then the curve becomes flat. Only the first PCs are kept for plots and later analyses. With genetic data, the PCs are continuous axes of genetic variation.

<!-- reading_figure: {"asset": "Figures/results/s5-7_scree.png", "alt_text": "Scree plot of the first ten PCs of the retained course cohort. PC1 has an eigenvalue of about 14; from PC2 to PC10 the eigenvalues stay almost flat at about 1.4.", "caption": "Scree plot of the course cohort (step 5.7). One component stands out and the others are flat."} -->

In the 1000 Genomes data, a plot of PC1 against PC2 separates the continental groups. In the example of Meisner and Albrechtsen (2018), PC1 separates the Yoruba samples from Nigeria (YRI) from the other groups. PC2 separates the Han Chinese samples from Beijing (CHB) from the samples of European ancestry from Utah (CEU). Samples of Mexican ancestry from Los Angeles (MXL), who have admixed ancestry, spread between CEU and CHB. The course shows the same kind of picture at step 5.5.

<!-- reading_figure: {"asset": "Figures/results/s5-5_reference_projection.png", "alt_text": "PC1 against PC2 of the 1000 Genomes reference subset, with AFR, EAS, SAS and EUR samples in separate clusters marked by different symbols. Nearly all projected study samples lie on the EUR cluster.", "caption": "Reference PCA with the course samples projected onto it (step 5.5). Each point is one person."} -->

## 4. Why PCA is needed in genetic epidemiology

PCA has two uses in a GWAS. First, it finds people whose genetic ancestry differs from the rest of the sample (ancestry outliers). Second, it adjusts the association tests for [population stratification](../docs/glossary.md#population-stratification). Both uses rest on the fact that human populations differ in allele frequencies and in linkage disequilibrium.

### Populations differ in allele frequencies

The same allele can be common in one population and rare in another. At rs713598, a variant in the bitter-taste receptor gene *TAS2R38*, the frequency of the C allele in the 1000 Genomes Project Phase 3 is:

| Continental group | Frequency of the C allele |
| --- | --- |
| African (AFR) | 52% |
| Admixed American (AMR) | 34% |
| East Asian (EAS) | 32% |
| European (EUR) | 58% |
| South Asian (SAS) | 66% |

Among the 26 populations the frequency ranges from 14% in the Peruvians from Lima (PEL) to 70% in the Sri Lankan Tamils in the UK (STU). The values are those reported by Ensembl for the 1000 Genomes Project Phase 3. PCA combines thousands of such differences into a few axes of ancestry.

### Populations differ in linkage disequilibrium

[Linkage disequilibrium](../docs/glossary.md#ld) (LD) is the non-random association between alleles at nearby variants, which tend to be inherited together. Recombination breaks it down over the generations. LD patterns differ between populations. In the same regions of the genome, samples of European ancestry and samples from sub-Saharan Africa show different LD, and LD usually extends over shorter distances in African populations (Wall and Pritchard, 2003).

This matters for PCA. Variants in regions of strong LD are highly correlated with each other. A large region of this kind can dominate a PC, which then describes one region instead of ancestry. For this reason PCA for ancestry is run on an [LD-pruned](../docs/glossary.md#ld-pruning) set of variants, as at step 5.2.

### Genes mirror geography

Luigi Luca Cavalli-Sforza and his colleagues pioneered PCA in human population genetics. In 1978 Menozzi, Piazza and Cavalli-Sforza applied PCA to 38 alleles at ten loci across Europe and the Near East and drew "synthetic maps" of the PCs. PC1 summarised close to 30% of the variation. It formed a gradient centred on the Near East that matched the dates of the earliest farming sites. The authors read it as a sign of the spread of early farmers into Europe. In 1994 *The History and Geography of Human Genes* extended these maps to the whole world.

In 2008 Novembre and colleagues analysed genome-wide data from about 3,000 Europeans. The plot of PC1 against PC2 reproduced the map of Europe. The same year, Novembre and Stephens showed that PCA of spatially structured data produces gradients and waves even when no specific migration took place. PC maps must therefore be interpreted with care.

## 5. Ancestry outliers in practice

A common procedure has four steps:

1. Merge the study genotypes with a reference panel of known ancestry, such as 1000 Genomes, using shared and LD-pruned variants.
2. Run the PCA and see where each study sample falls relative to the reference groups.
3. Flag the samples that lie far from the main cluster. By default, the smartpca program of EIGENSOFT removes samples more than six standard deviations from the mean on any of the top ten PCs, and repeats the check up to five times (Price et al., 2006).
4. Decide how to handle the flagged samples, then compute the PCs again on the samples you keep.

The course follows the same logic with a different rule. At step 5.6 a study sample is removed if it lies more than six standard deviations from the European reference mean on any of the first four PCs. At step 5.7 the PCs are computed again within the retained cohort. A fixed rule can flag many people in a very large sample, so the threshold is a study decision that must be reported.

When study samples are projected onto PCs computed in a reference panel, they sit slightly closer to the origin than the reference group they belong to. This shrinkage is a known property of [projection](../docs/glossary.md#projection) and grows on the later PCs (step 5.4).

### What an outlier can mean

- A genetic ancestry that differs from the rest of the sample, or a mixed (admixed) ancestry.
- A sample mix-up: the genetic ancestry contradicts self-reported ancestry or other records.
- A technical problem, such as low-quality or contaminated DNA or a genotyping batch effect. Check the call rate and the heterozygosity of the sample as well (module 3).

### What to do

- Exclude the outliers. This is common in GWAS of a single ancestry and it is simple, but data and diversity are lost.
- Analyse each ancestry group separately, then combine the results by meta-analysis.
- Keep everyone and model ancestry with PCs or with linear mixed models. This is possible, but harder when a group is small.

A few people of different ancestry can dominate the first PCs and inflate the test statistics. Whatever the choice, report how ancestry was assessed and how the outliers were handled.

## 6. Population stratification and confounding

Population stratification means that the study population contains subpopulations whose allele frequencies differ systematically. Suppose that cases come mostly from one subpopulation and controls mostly from another. Then any variant whose frequency differs between the subpopulations will look associated with the disease. Such a spurious association reflects ancestry, not a causal effect.

Genetic ancestry is a [confounder](../docs/glossary.md#confounding). It influences the genotype, because allele frequencies differ between subpopulations. It also influences the disease, because the baseline risk differs through environment, lifestyle and other genes. The effect that we want to estimate is the direct one, from the genotype to the disease.

### A worked example

Take two subpopulations of 10,000 people each. The variant has no effect in either of them, but its allele frequency and the prevalence of the disease differ:

| | Subpopulation A | Subpopulation B | A and B pooled |
| --- | --- | --- | --- |
| Disease prevalence | 5% | 15% | 10% |
| Allele frequency in cases | 0.20 | 0.60 | 0.50 |
| Allele frequency in controls | 0.20 | 0.60 | 0.39 |
| Allelic odds ratio | 1.00 | 1.00 | 1.57 |

Subpopulation A has 500 cases and 9,500 controls. Subpopulation B has 1,500 cases and 8,500 controls. Each person carries two alleles. In the cases, 200 of the 1,000 alleles of A and 1,800 of the 3,000 alleles of B are the tested allele. In the controls, the numbers are 3,800 of 19,000 in A and 10,200 of 17,000 in B.

Within each subpopulation the frequency is the same in cases and controls, so the [odds ratio](../docs/glossary.md#or) is 1. After pooling, the cases carry the allele 2,000 times out of 4,000 (frequency 0.50) and the controls 14,000 times out of 36,000 (frequency 0.39). The pooled odds ratio is (2,000 / 2,000) ÷ (14,000 / 22,000) ≈ 1.57. The association appears from nothing, because the cases come mostly from B, where the allele is more common. Adjusting for PCs, which estimate ancestry, blocks the path from genotype to disease through ancestry.

### The first corrections

Before PCA, genomic control (Devlin and Roeder, 1999) rescaled every test by one inflation factor, and structured association (Pritchard et al., 2000) assigned people to discrete clusters with the program STRUCTURE. In 2002 Zhu and colleagues computed PCs from independent markers and used a mixture model on them to infer the subpopulations. In 2003 Zhang, Zhu and Zhao used PCs of the marker genotypes as covariates for quantitative traits. In 2006 the EIGENSTRAT method of Price and colleagues applied PCA to genome-wide data. It made PCs as covariates the standard correction in GWAS.

## 7. PCs as covariates

The usual pipeline is: genotypes after QC, LD pruning, PCA, flagging of ancestry outliers, and the top PCs as [covariates](../docs/glossary.md#covariate). For a case-control study the [logistic](../docs/glossary.md#logistic-regression) model is:

logit P(case) = β₀ + β·G + γ₁·PC1 + γ₂·PC2 + … + γ<sub>k</sub>·PCk (+ age, sex and other covariates)

G is the genotype at the tested variant (0, 1 or 2), β is the effect of the variant and the γ terms are the effects of the PCs. Because the PCs capture each person's ancestry, β is estimated after adjusting for it. For a quantitative trait the same covariates enter a linear regression.

The number of PCs is decided from the scree plot and the PC plots, before the association is run. The course fixes ten PCs at step 5.7 and does not change the number to obtain attractive p-values.

## 8. Did the adjustment work?

The genomic inflation factor, [lambda](../docs/glossary.md#lambda-gc), compares the median test statistic with its value under the null hypothesis. A lambda close to 1 means no overall inflation. In the [QQ plot](../docs/glossary.md#qq-plot), points on the diagonal mean no inflation. If the whole cloud of points rises early, the tests are inflated, for example by stratification, cryptic relatedness or technical artefacts. If only the tail rises, the departure comes from a few true signals.

In a simulated study shown in the lecture, 1,000 cases and 1,000 controls were drawn in different proportions from two subpopulations. Without adjustment lambda was 1.77 and eleven variants with no effect reached p < 10⁻⁵. After adjustment for ten PCs, lambda was 1.01 and none did. The course data show the same contrast at steps 7.2 and 7.7.

In very large GWAS a true polygenic signal, many small effects spread across the genome, also raises lambda. LD score regression separates this signal from confounding (Bulik-Sullivan et al., 2015).

## References

1. Pearson K (1901) On lines and planes of closest fit to systems of points in space. Philos Mag 2:559-572. doi:10.1080/14786440109462720.
2. Hotelling H (1933) Analysis of a complex of statistical variables into principal components. J Educ Psychol 24:417-441. doi:10.1037/h0071325.
3. Menozzi P, Piazza A, Cavalli-Sforza L (1978) Synthetic maps of human gene frequencies in Europeans. Science 201:786-792. PMID 356262.
4. Cavalli-Sforza LL, Menozzi P, Piazza A (1994) The History and Geography of Human Genes. Princeton University Press.
5. Novembre J et al. (2008) Genes mirror geography within Europe. Nature 456:98-101. PMID 18758442.
6. Novembre J, Stephens M (2008) Interpreting principal component analyses of spatial population genetic variation. Nat Genet 40:646-649. PMID 18425127.
7. Wall JD, Pritchard JK (2003) Haplotype blocks and linkage disequilibrium in the human genome. Nat Rev Genet 4:587-597. PMID 12897771.
8. Meisner J, Albrechtsen A (2018) Inferring population structure and admixture proportions in low-depth NGS data. Genetics 210:719-731. PMID 30131346.
9. Devlin B, Roeder K (1999) Genomic control for association studies. Biometrics 55:997-1004. PMID 11315092.
10. Pritchard JK et al. (2000) Association mapping in structured populations. Am J Hum Genet 67:170-181. PMID 10827107.
11. Zhu X et al. (2002) Association mapping, using a mixture model for complex traits. Genet Epidemiol 23:181-196. PMID 12214310.
12. Zhang S, Zhu X, Zhao H (2003) On a semiparametric test to detect associations between quantitative traits and candidate genes using unrelated individuals. Genet Epidemiol 24:44-56. PMID 12508255.
13. Price AL et al. (2006) Principal components analysis corrects for stratification in genome-wide association studies. Nat Genet 38:904-909. PMID 16862161.
14. Bulik-Sullivan BK et al. (2015) LD Score regression distinguishes confounding from polygenicity in genome-wide association studies. Nat Genet 47:291-295. PMID 25642630.
15. Ensembl, variant rs713598, population frequencies of the 1000 Genomes Project Phase 3 (retrieved 15 December 2026).
