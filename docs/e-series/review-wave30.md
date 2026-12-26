# E117–E120 · Count laws

[API and cost](../count-distributions.md) · [Reference procedure](../references.md#discrete-count-panels) · [Driver](../../benchmarks/count_distributions.mojo)

## Checking jumps and tails

The four laws use the standard library's `log1p`, `expm1` and
integer and floating-point lanes. Kiln supplies the regularized beta
and the compensated sums. Native tests enumerate every urn through
13 objects using integer combinations. They also check individual
waiting-count probabilities, degenerate laws, probabilities down
to the minimum subnormal, a user-supplied four-point law, offset
inputs, rejected arguments and the inequalities on either side of
each integer inverse.

Use 2e−11 times the reference magnitude plus eight minimum
subnormals for masses and tails. Compare inverse integers exactly
and inspect both sides of any ambiguous jump. At widths 1, 2, 4
and 8 on 4,384 rows all 52,608 floating-point comparisons passed
against 113-bit Boost. The peak used less than 0.44% of the budget.
All 35,072 inverse integers agreed with both the upward rounding
policy and an independent search on the reference tails. All widths
agreed exactly.

At width one the double comparison missed four negative binomial
survivors with r = 2.25 and success probability 0.999999999999.
The double values were zero at 25 and 26 failures, where the wide
results round to 5.4602685348971955e−311 and 5.9287877500949585e−323.

## Counts above 2⁵³

A second panel tested 3,361 negative binomial rows with shapes
from the smallest subnormal through the largest finite binary64 and
thresholds through `Int.max`. Initially 32 tail values missed the
tolerance. Rounding the integer k+1 before computing the beta
displacement can shift a quantile. At r = 10¹⁶ and p = 1/2, the
median came out one below the exact r−1. Recover the low part of k
by splitting at bit 32, then correct the displacement. Require zero
displacement before returning the symmetric beta shortcut.

Four values on two central rows still differed. For r = 10¹⁶,
p = 1/4, k = 3 × 10¹⁶ the 113-bit beta survivor rounded to
0.49999999884835283 and Kiln gave 0.4999999980805892. Integrating
the standardized density over ±44 standard deviations in panels
of width at most two with a 32-point Gauss rule gave
0.49999999808058804. Use 113-bit log ratios relative to the mean
for the integrand and long-double accumulation. The integration
also agreed with Kiln on the other disputed row at p = 3/4. Across
10,083 values including 120 independent integral checks, all met
the thresholds using the integral on disputed rows. These panels
do not establish uniform accuracy or exact real quantiles near
rounded probability steps.

## AMD timing

Use Mojo 1.3.0 (`421b1046`) with `--fp-mode contract=off` and
g++ 13.3 C++20 with `-O3 -march=x86-64-v3 -ffp-contract=off -DNDEBUG`
on one pinned Threadripper PRO 9955WX logical CPU. Rotate widths
over groups 0, 1, 3 and 7 at lengths 13, 67 and 1,027, with two
warmups and seven measurements in three processes and max(2,512//n)
batches per measurement. All 16,128 final Mojo and 4,032 Boost
checksums agreed within the timing check. Medians ± MAD in µs
below include allocation and consumption on group 0, length 1,027.

| Query | Width 1 | Width 8 | Boost double |
|---|---:|---:|---:|
| Bernoulli mass | 1.07 ± 0.00 | 0.60 ± 0.01 | 0.88 ± 0.01 |
| Bernoulli tails | 1.20 ± 0.00 | 0.89 ± 0.01 | 1.07 ± 0.01 |
| Bernoulli lower inverse | 2.51 ± 0.01 | 0.61 ± 0.01 | 0.89 ± 0.00 |
| Bernoulli upper inverse | 2.48 ± 0.01 | 0.60 ± 0.01 | 0.80 ± 0.01 |
| Geometric mass | 7.76 ± 0.01 | 1.29 ± 0.01 | 7.76 ± 0.01 |
| Geometric tails | 9.44 ± 0.01 | 2.10 ± 0.01 | 22.45 ± 0.03 |
| Geometric lower inverse | 28.82 ± 0.02 | 7.51 ± 0.02 | 26.79 ± 0.04 |
| Geometric upper inverse | 24.93 ± 0.01 | 3.29 ± 0.01 | 30.13 ± 0.25 |
| Negative binomial mass | 80.81 ± 0.04 | 12.83 ± 0.01 | 50.93 ± 0.03 |
| Negative binomial tails | 124.73 ± 0.03 | 22.20 ± 0.03 | 41.79 ± 0.03 |
| Negative binomial lower inverse | 922.23 ± 5.83 | 192.88 ± 0.43 | 516.50 ± 0.61 |
| Negative binomial upper inverse | 921.20 ± 0.42 | 191.14 ± 2.17 | 520.35 ± 0.54 |
| Hypergeometric mass | 31.51 ± 0.05 | 4.74 ± 0.01 | 7.47 ± 0.02 |
| Hypergeometric tails | 30.78 ± 0.06 | 5.16 ± 0.01 | 33.04 ± 0.01 |
| Hypergeometric lower inverse | 137.54 ± 0.12 | 20.29 ± 0.01 | 22.79 ± 0.02 |
| Hypergeometric upper inverse | 137.99 ± 0.07 | 20.16 ± 0.04 | 23.02 ± 0.01 |

For the geometric law, the width-eight lower inverse took 19.42 µs
with integer bracketing alone. A logarithmic candidate with both
neighbor checks cut that to 7.51 µs. That approach cost 57.26 µs
at width one and lost at p = 0.875. Keep integer search for widths
one and two or success probability at least 3/4. The batch timings
depend on the longest active searches. The hypergeometric scalar
inverse is particularly sensitive to repeated scans of the support.

## Package checks

The driver text measured 327,004 bytes. Eight source tasks ran in
5.4 seconds with four workers and fourteen package clients in
9.1 seconds with five workers. The package measured 5,200,235 bytes.
Formatting left 1,325 files unchanged. The lock stayed unchanged.
Negative probes rejected zero width in stdlib and widths 16 and 32
at the distribution check.

On AMD, 384 test runners and 382 examples passed, with 1,919 cases
in 381 summaries and three assertion programs. Generic x86-64 ran
all 24 focused cases. The fourteen clients and benchmark compiled for
generic Linux AArch64. Intel and ARM execution are pending.
