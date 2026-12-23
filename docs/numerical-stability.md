# Numerical stability

[Source](../src/datastructures/numerical_stability.mojo) ·
[example](../examples/numerical_stability.mojo) ·
[tests](../tests/test_numerical_stability.mojo) ·
[driver](../benchmarks/numerical_stability.mojo)

Run `pixi run test-numerical-stability` and `pixi run example-numerical-stability`.
Follow the [verification protocol](horizon.md#verification-method).
Tables give median nanoseconds per call (MAD) on CPU 3 of each host,
seven batches after two warmups. Prepare fixtures and validate
results outside timing. Byte counts exclude allocator overhead.
Native workload checksums agreed across CPUs.

Use Float64 round-to-nearest, gradual underflow and no
reassociation. The test, example and optimized driver disable
implicit contraction. All input spans are borrowed for the call.

## C101 · Mergeable compensated sums

`CompensatedSum` starts at zero and stores a running sum and a
correction (16 bytes). For each finite term compute the rounded
sum and recover the lost part by subtracting it from the larger
magnitude operand before adding the smaller one. This uses Kiln's
existing compensated kernel. In the absence of overflow the
magnitude-ordered two-sum residual recovers the rounding error
of the main addition. Accumulating residuals and reading the
corrected sum still round. There is no exactness or associativity
guarantee. The pinned math module has a private two-sum helper
but no such public accumulator.

Merge another state by appending its main term then its correction
in that order. This retains a contribution too small to affect
the other state's rounded value. Use a temporary state so a
nonfinite term or intermediate overflow leaves the receiver
unchanged. Independent copies, reset, merge, value and add all
take O(1). Record the input partition and reduction order for
reproducibility.

The integer model gave zero absolute error for complete triples
at all tested sizes and chunk widths 1,2,3,7,32,127. For example
adding 1 between 10¹⁰⁰ and −10¹⁰⁰ recovers 1 even when merging
the first two terms as a partial sum. The [Boost.Math adapter](references.md#c101--summation)
matched all 419,466 prefix bit patterns on each CPU.

Serial accumulation had lower medians than 32-term chunks in
all ten groups per CPU. Against Boost the corresponding counts
were ten on AMD and six on Intel. The four Intel groups of
lengths 1 and 17 favored Boost. At n=65,539 with cancellation
the chunked path took 1,090,000 (460) ns on AMD and 232,411
(12.5) on Intel. The two implementations perform different
residual arithmetic.

| Fixture | AMD native | AMD Boost | Intel native | Intel Boost |
|---|---:|---:|---:|---:|
| Small 17 | 42.1 (0.016) | 57 (0.031) | 67.7 (0.03) | 47.3 (0.011) |
| Cancellation 257 | 639 (0.16) | 875 (0.16) | 715 (0.22) | 721 (0.11) |
| Cancellation 65,539 | 1.63e+05 (76) | 2.23e+05 (1e+02) | 1.82e+05 (3.7e+02) | 1.84e+05 (1.2e+02) |

## C102 · Stable exponential weights

`log_sum_exp(x)` and `softmax(x)` scan the full input for NaNs
before accepting an infinite maximum. Any NaN raises. A positive
infinity gives positive infinite log mass and equal weights on
the positive infinities, zero elsewhere. Empty and all-negative-
infinity inputs give negative infinite log mass and a zero-mass
error on normalization. Finite inputs with negative infinities
give those entries zero weight.

Subtracting the largest finite score preserves ratios. Shifted
exponentials are at most one with at least one unit contribution.
A very negative difference can underflow in exp without losing
the denominator. For log mass, exclude one maximum, accumulate
the other terms with compensation and use pinned log1p before
adding back the maximum. This preserves a small tail such as
exp(−50) at zero. The final addition can still lose low bits.
For softmax divide each shifted exponential by the compensated
sum directly. O(n+1) time and constant scratch, plus 8n bytes
of owned output for softmax.

Check against pinned exp and log at moderate scores, translations
by 10,000, equal scores, opposite finite extremes, the tiny tail,
infinities and NaNs. On Intel [Boost.Math](references.md#c102--normalization)
agreed on 1,542 log masses within 1.78 × 10⁻¹⁵ absolute error.
This comparison is pending on AMD. The softmax policy has no
matching reference.

Direct normalization had the lower median in all ten groups
on AMD and nine on Intel. The exception was unshifted n=1.
The alternative evaluates the shifted exponential twice on most entries.

| Fixture | AMD direct | AMD via log | Intel direct | Intel via log |
|---|---:|---:|---:|---:|
| Base 17 | 113 (0.31) | 165 (0.23) | 109 (0.1) | 162 (2.1) |
| Base 65,539 | 3.68e+05 (4e+02) | 4.94e+05 (2.1e+02) | 3.72e+05 (4.1e+02) | 5.03e+05 (4.5e+02) |
| Shifted 65,539 | 3.68e+05 (2e+02) | 4.94e+05 (2.8e+02) | 3.71e+05 (81) | 5.03e+05 (2.1e+02) |

## C103 · Scaled vector norms

`scaled_norm[order]` accepts finite components and returns zero
for empty and all-zero input. The default order is two, with
order one also available. Reject nonfinite components and a
nonfinite rescaled result. Divide by the maximum absolute value
before taking magnitudes or squares. At least one ratio equals
one for a nonzero vector. Each term lies in [0,1], keeping the
compensated sum finite. Take the square root for L2, then scale
back. O(n+1) time with two scans and O(1) scratch. Tiny terms
may round to zero relative to a much larger component.

Check 3-4-5 triples from subnormal scales to 10³⁰⁰, integer
sums and squares, pinned hypot folds, subspans, signed zero,
nonfinite input and final overflow. On each CPU the [Boost.Math check](references.md#c103--norms)
had **1,028 direct L2 discrepancies** at scale 10⁻²⁰⁰. Squaring
first yielded zero and never triggered the overflow recovery
path. Native results remained positive. All 8,224 other checks,
including the separately rescaled reference, met 2×10⁻¹³ relative
tolerance with maximum scaled difference 8.81×10⁻¹⁶ rounded up.

Compared with repeated hypot, the scaled path had lower medians
in all 15 groups on AMD and 12 on Intel. All three singleton
groups favored hypot on Intel. Boost had lower medians in nine
of ten comparable groups on AMD and all ten on Intel. For tiny
inputs at n=65,539 the scaled and hypot medians were 128,000
(70) and 830,000 (410) ns on AMD and 211,611 (3,595) and
688,023 (171) ns on Intel.

| Fixture | AMD native | AMD Boost | Intel native | Intel Boost |
|---|---:|---:|---:|---:|
| Large 1 | 3.27 (0.0051) | 4.41 (0.0049) | 4.46 (0.0076) | 4.12 (0.0078) |
| Base 65,539 | 1.28e+05 (65) | 4.27e+04 (25) | 2.07e+05 (2.3e+02) | 3.07e+04 (2.2e+02) |
| Large 65,539 | 1.28e+05 (50) | 8.93e+04 (5.6e+02) | 2.08e+05 (1.1e+03) | 1.27e+05 (32) |

## C104 · Central differences

`central_difference(f,x)` uses h=ε^(1/3) max(1,|x|) when the
step is zero. This balances an O(h²) truncation term with
O(ε/h) cancellation at unit scale. Supply a finite positive
step for other scales. Require finite x, budget at least four
and distinct finite nodes spanning a representable interval.
Before any callback validate that geometry. Evaluate x+h, x−h,
x+2h, x−2h in order, stopping on nonfinite samples. Callback
effects persist. Reject arithmetic overflow. Four calls at most,
O(1) extra work and storage.

Divide each difference by its actual represented span. For a
smooth function the leading error quadruples on doubling the
step. Return the fine slope and estimate absolute error with
one third the absolute slope difference plus ε times the sum
of the inner sample magnitudes divided by their separation.
This heuristic can miss aliasing, noise or a nonsmooth point.
The result includes nominal h and successful evaluation count.

Check analytic cubic and exponential slopes, the factor of 16
error reduction on quartering a dyadic step, cancellation
against 10¹², the square-root boundary and callback counts.
[Boost.Math](references.md#c104--central-differences) agreed
within 2×10⁻⁸ scaled error on 16,386 derivatives per CPU. The maximum
was 9.75×10⁻¹¹ rounded up. The threshold allows cancellation
and different automatic steps on this bounded smooth corpus.

The two step policies had similar medians. Keep automatic
selection for convenience, with explicit steps near boundaries.

| Points | AMD automatic | AMD fixed | Intel automatic | Intel fixed |
|---|---:|---:|---:|---:|
| 1 | 7.99 (0.027) | 7.97 (0.024) | 16.2 (0.011) | 16.3 (0.039) |
| 257 | 1.91e+03 (1.1) | 1.93e+03 (2.4) | 2.25e+03 (0.43) | 2.25e+03 (0.44) |
| 65,539 | 4.88e+05 (9.4e+02) | 4.9e+05 (7.8e+02) | 5.69e+05 (4.8e+03) | 5.74e+05 (66) |
