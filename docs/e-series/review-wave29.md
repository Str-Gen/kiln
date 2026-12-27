# E113–E116 · Classical inference

[API and formulas](../inference-distributions.md) · [Reference procedure](../references.md#classical-inference-panels) · [Driver](../../benchmarks/inference_distributions.mojo)

## Numerical checks

The pinned standard library supplies `log1p`, `lgamma`, `erf`, `sqrt`
and the other arithmetic primitives. Kiln supplies the gamma and
beta kernels and the paired tails and inverses. Native tests include
Cauchy and normal limits, exponential and reciprocal identities,
t² against F, reflection, support boundaries, invalid arguments,
partial batches and disparate scales.

Compare density, both tails and both inverses on 8,224 rows at
widths 1, 2, 4 and 8. Require absolute error at most 2e−11 times
the reference magnitude plus eight minimum subnormals. Add 2e−15
for the t inverses near zero. Require exact signs on infinities.
All 164,480 comparisons with 113-bit Boost passed, with a peak
below 1% of the budget. At width one, 1,401 of 41,120 results
differed from Boost double beyond that budget. For example, with
0.25 degrees and probability 7.382327935592649e−79 the lower
t quantile was −3.3519519824856493e153 in double. The wide result
rounds to −∞.

An extended panel of 7,500 values through 10¹² degrees exposed
cancellation near the means of F and scaled inverse chi-squared.
For example, at 10¹² degrees, scale 3.125 and x = 3.1249204514996078,
the latter density was 3.9742302920991956e−66 against
3.9742304031428305e−66. Retaining the displacement from the original
observation fixed these cases. On the extended grid 177 nonfinite or
wrong-sign reference answers required a separate check. All passed
among 311 alternate comparisons by integration, exponential identities
and a tail bound. For t with ν = 1/32 integrate the lower bound
C(ν/x²)^((ν+1)/2)(1+ν/M²)^(-(ν+1)/2) above the largest finite M,
where C normalizes the t density. Seven lower probabilities were
below this mass. The largest extended error used 3.69% of the budget.

A second sweep took one F degree up to the largest finite double.
Testing only for a tiny beta coordinate dropped a significant term
from the opposite shape. Requiring that product to be small too
restored agreement within 1e−9 absolute with the limiting chi-squared
and reciprocal laws across 96 settings. Finally, 67 inverse results
changed rounding when a neighboring lane required log recovery.
Selecting the direct quotient per lane restored exact width agreement
on the primary panel. These grids do not establish uniform accuracy.

## AMD timing

Use Mojo 1.3.0 (`421b1046`) with `--fp-mode contract=off` and
g++ 13.3 C++20 with `-O3 -march=x86-64-v3 -ffp-contract=off -DNDEBUG`
on one pinned Threadripper PRO 9955WX logical CPU. The [shared
driver](../../benchmarks/law_timing.mojo) rotates widths over groups
0, 1, 3 and 7 at lengths 13, 67 and 1,027. Take two warmups and
seven measurements in each of three processes, with max(2,512//n)
batches per measurement. The final round checked 16,128 Mojo and
4,032 Boost checksums. Medians ± MAD in µs below include allocation
and consumption for the group 0 batch of 1,027.

| Query | Width 1 | Width 8 | Boost double |
|---|---:|---:|---:|
| Chi-squared density | 25.13 ± 0.06 | 3.06 ± 0.03 | 23.60 ± 0.04 |
| Chi-squared tails | 112.83 ± 0.09 | 29.27 ± 0.06 | 60.05 ± 0.05 |
| Chi-squared lower inverse | 714.63 ± 7.66 | 164.35 ± 0.30 | 179.79 ± 0.22 |
| Chi-squared upper inverse | 704.94 ± 0.35 | 165.64 ± 0.12 | 181.30 ± 0.12 |
| Student’s t density | 60.55 ± 0.10 | 5.19 ± 0.01 | 39.07 ± 0.07 |
| Student’s t tails | 134.21 ± 0.09 | 29.99 ± 0.01 | 233.22 ± 0.40 |
| Student’s t lower inverse | 803.60 ± 0.36 | 193.02 ± 0.81 | 199.82 ± 1.26 |
| Student’s t upper inverse | 804.04 ± 0.30 | 192.59 ± 0.15 | 200.32 ± 1.08 |
| F density | 70.33 ± 0.08 | 7.94 ± 0.01 | 64.23 ± 0.10 |
| F tails | 133.58 ± 0.07 | 20.74 ± 0.02 | 322.81 ± 0.24 |
| F lower inverse | 768.57 ± 0.27 | 134.72 ± 0.09 | 671.23 ± 0.88 |
| F upper inverse | 765.75 ± 0.32 | 135.32 ± 0.12 | 672.20 ± 0.65 |
| Inverse chi-squared density | 30.29 ± 0.03 | 2.99 ± 0.01 | 28.19 ± 0.04 |
| Inverse chi-squared tails | 104.14 ± 0.08 | 29.50 ± 0.02 | 69.93 ± 0.32 |
| Inverse chi-squared lower inverse | 711.06 ± 0.53 | 166.03 ± 0.23 | 181.95 ± 0.19 |
| Inverse chi-squared upper inverse | 724.45 ± 2.49 | 164.47 ± 0.23 | 180.06 ± 0.17 |

Scalar inverses are expensive on these fixtures. Eight lanes improve
throughput, especially for F. This comparison combines different
compiler targets and one set of parameters. The final driver text was
599,120 bytes.

## Package checks

The eight source tasks ran in 2.4 seconds with four workers. Twelve
package consumers including the beta and gamma clients ran in
9.0 seconds with five workers. The package measured 5,161,634 bytes.
Formatting left 1,312 files unchanged. The lock stayed unchanged.
Negative probes rejected zero width in stdlib and 16 and 32 at the
distribution check.

On AMD, 380 test runners and 378 examples passed, with 1,908 cases
in 377 summaries and three assertion programs. Generic x86-64 ran
all 26 focused cases. The twelve clients and benchmark compiled for
generic Linux AArch64. Intel and ARM execution are pending.
