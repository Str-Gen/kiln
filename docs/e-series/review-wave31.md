# E121–E124 · Radii and extreme values

[API and formulas](../extreme-distributions.md) · [Reference procedure](../references.md#extreme-and-radial-panels) · [Driver](../../benchmarks/extreme_distributions.mojo)

## Numerical checks

Reuse the standard library's `log1p`, `expm1`, `sqrt` and fused
multiply-add. Kiln supplies scaled exponentials, paired hazard
tails and a compensated sum. Subtraction residuals retain distances
close to a support limit. For example, with location −1, scale 1
and shape −1, directly computing the standardized quantile and
adding the location gave zero at upper probability 1e−100.
Recovering the distance from the finite endpoint returns −1e−100.

Native checks include Pareto powers, the two-degree chi-squared
identity for Rayleigh, Gumbel limits, a reflected exponential and
off-support results. At x = 113 and scale 3, a direct standard
library exponential in the Rayleigh test flushed a subnormal factor
to zero. Splitting it across two half exponents recovered the
reference density 1.0355139791432175e−307, confirmed at 113 bits.

Quantile accuracy and the error on reapplying a CDF differ near a
finite endpoint. At location −2, scale 3, shape 1.5 and p = 1e−300,
the 113-bit quantile rounds to −3.9998898398342919. One step down
changes the lower probability by about 1.86e−309. Test the rounded
quantile and the bracketing probabilities on adjacent floats.

On 8,224 rows and four widths require error at most 2e−11 times the
absolute reference plus eight minimum subnormals. For inverses use
the larger of scale and absolute reference as the multiplier.
Require exact signs for infinities. All 164,480 comparisons against
113-bit Boost passed, using at most 0.92% of the budget. The outputs
agreed bit for bit across widths on these inputs.

Against Boost double, 250 of 41,120 width-one results differed beyond
that budget. These were 97 Pareto densities, 20 Pareto upper inverses,
32 Rayleigh densities, 87 Rayleigh CDFs and 14 Gumbel densities. At a
Pareto minimum of 1e105 with shape 2.25, Boost double gave zero
density at the minimum. The endpoint ratio and wide evaluation give
2.25e−105. At minimum 1e−105 and shape 0.25, a survivor probability
of 7.075207079946607e−90 gave infinity in double. The scaled power
and wide result are about 3.991e251. These are sample bounds.
Very steep laws and near-cancellation of a location with a quantile
can limit accuracy.

## AMD timing

Use Mojo 1.3.0 (`421b1046`) with `--fp-mode contract=off` and
g++ 13.3 C++20 with `-O3 -march=x86-64-v3 -ffp-contract=off -DNDEBUG`.
Pin a logical CPU on a Threadripper PRO 9955WX. The [shared
driver](../../benchmarks/law_timing.mojo) rotates widths over groups
0, 1, 3 and 7 at lengths 13, 67 and 1,027. Take two warmups and
seven measurements in each of three processes, with max(2,512//n)
batches per measurement. All 16,128 Mojo and 4,032 Boost checksums
passed. Medians ± MAD in µs below include allocation and consumption
for a group 0 batch of 1,027.

| Query | Width 1 | Width 8 | Boost double |
|---|---:|---:|---:|
| Pareto density | 25.31 ± 0.01 | 3.48 ± 0.01 | 14.43 ± 0.04 |
| Pareto tails | 24.50 ± 0.01 | 4.23 ± 0.01 | 16.95 ± 0.01 |
| Pareto lower inverse | 29.01 ± 0.02 | 2.41 ± 0.01 | 8.65 ± 0.01 |
| Pareto upper inverse | 28.62 ± 0.03 | 2.26 ± 0.01 | 8.60 ± 0.01 |
| Rayleigh density | 20.92 ± 0.01 | 2.12 ± 0.01 | 4.01 ± 0.01 |
| Rayleigh tails | 11.65 ± 0.01 | 2.46 ± 0.01 | 9.16 ± 0.01 |
| Rayleigh lower inverse | 8.53 ± 0.04 | 1.50 ± 0.01 | 5.95 ± 0.01 |
| Rayleigh upper inverse | 6.86 ± 0.01 | 1.32 ± 0.01 | 4.30 ± 0.01 |
| Gumbel density | 26.00 ± 0.08 | 2.63 ± 0.01 | 10.14 ± 0.02 |
| Gumbel tails | 33.40 ± 0.01 | 3.95 ± 0.01 | 15.26 ± 0.01 |
| Gumbel lower inverse | 27.46 ± 0.02 | 2.43 ± 0.01 | 6.74 ± 0.01 |
| Gumbel upper inverse | 28.47 ± 0.04 | 2.58 ± 0.01 | 8.99 ± 0.01 |
| Generalized maximum density | 53.94 ± 0.03 | 6.28 ± 0.01 | 17.08 ± 0.01 |
| Generalized maximum tails | 61.84 ± 0.01 | 8.22 ± 0.01 | 41.99 ± 0.01 |
| Generalized maximum lower inverse | 70.81 ± 0.04 | 5.77 ± 0.01 | 14.96 ± 0.01 |
| Generalized maximum upper inverse | 72.14 ± 0.03 | 5.82 ± 0.01 | 17.29 ± 0.02 |

Scalar checks and range recovery cost time on these inputs. At
width eight, all sixteen measured operations beat the scalar times
on this group. The driver text measured 200,216 bytes. These
measurements use one compiler pair and one CPU.

## Package checks

The eight source tasks ran in 4.8 seconds with four workers. Eight
package clients ran in 5.1 seconds with five workers. The package
measured 5,214,213 bytes. Formatting left 1,336 files unchanged.
The lock stayed unchanged. Invalid-width probes rejected zero at
stdlib and widths 16 and 32 at the shared distribution check.

All 388 AMD test runners and 386 examples passed. The 385 summaries
reported 1,928 cases and three assertion programs also passed.
Generic x86-64 ran all nine focused cases. All eight clients and
the benchmark compiled for generic Linux AArch64. Intel and ARM
execution are pending.
