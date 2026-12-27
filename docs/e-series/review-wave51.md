# E201–E204 · Weighted moments

[API](../weighted-moments.md) · [Panel](../references.md#boostaccumulators-weighted-moments) · [Driver](../../benchmarks/weighted_moments.mojo)

## Combining summaries

Represent each mean by an anchor and a displacement. Subtract the
anchors and displacements separately to find the difference d of the
right and left means. With weights a and b the new center displaces
the left residuals by −db/(a+b) and the right residuals by da/(a+b).
The centered cross sum gains ab/(a+b) times the product of the
two mean differences. For a group of mass w and residual shift t,
expand powers before combining the groups. The first residual sum
vanishes, so add 3tM₂ + wt³ to M₃ and 4tM₃ + 6t²M₂ + wt⁴ to M₄.
Use the old values of M₂ and M₃. An individual row is a group with
zero residual sums. Batches compute the center first and accumulate
centered products with compensated lane sums in a second pass.

The separate raw estimator uses repeated squaring and normalizes
weights before multiplication. For a subnormal or vanished positive
fraction and a power larger than one in magnitude it rescales the
product to keep contributions such as a tiny weight times a large x.
The inspected standard library supplies SIMD, square root and floating
classification. The new state extends Kiln's existing weighted summary.

## Checks

Across 4,096 streams the 28,672 directly comparable unshifted Boost
values agreed within 7.55 × 10⁻¹⁵ using absolute error divided by
max(1, |reference|), with a limit of 10⁻¹⁰. An independent model
accumulated exact integer sums of the scaled powers and cross terms,
then formed rational moments before taking the final square roots.
All 135,168 values across original and translated streams, merges and
four batch widths agreed within 1.13 × 10⁻¹⁴ against a 4 × 10⁻¹² limit.

The translated Boost results illustrate loss of significance. All
4,096 covariance results exceeded the direct comparison tolerance.
For skewness 1,750 exceeded it and 2,346 were nonfinite. For excess
the counts were 3,506 and 590. The rational check covers all translated
cases. No claim of agreement on these direct Boost outputs is made.
Compile probes rejected both out-of-range raw degrees, an unsupported
central degree and a bad vector width.

## Timing

Median microseconds over three runs of two warmups and seven timed
batches, CPU 3 on AMD Threadripper PRO 9955WX, contraction disabled,
4,099 observations. All 2,415 timed checksums were stable across the
five lengths and implementations checked.

| Operation | Boost | Kiln per row loop | Batch 1 | Batch 2 | Batch 4 | Batch 8 |
|---|---:|---:|---:|---:|---:|---:|
| Covariance | 15.46 | 37.33 | 68.09 | 10.66 | 5.80 | 3.18 |
| Shape pair | 2.18 | 24.53 | 36.52 | 8.14 | 4.36 | 2.37 |
| Fourth raw moment | 1.54 | — | 14.14 | 5.49 | 3.00 | 1.62 |

Each cell times all 4,099 observations. For 13 pairs, the single-row
loop took 123 ns and width eight took 249 ns. The packed paths amortize
their fixed work over larger inputs. The raw fourth moment took 1.29
microseconds at width eight before guarding tiny weight fractions.
The wider input domain accounts for the slower final result.
