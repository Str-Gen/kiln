# Numerical stability

[Source](../src/datastructures/numerical_stability.mojo) ·
[example](../examples/numerical_stability.mojo) ·
[tests](../tests/test_numerical_stability.mojo) ·
[driver](../benchmarks/numerical_stability.mojo)

Run `pixi run test-numerical-stability` and `pixi run example-numerical-stability`.
Follow the [verification protocol](horizon.md#verification-method).
Tables give median nanoseconds per call (MAD) on AMD CPU 3,
seven batches after two warmups. Prepare fixtures and validate
results outside timing. Byte counts exclude allocator overhead.
Intel verification is pending under the shared lock.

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
matched all 419,466 prefix bit patterns on AMD.

Serial accumulation had lower medians than the external adapter
and native 32-term chunks in all ten groups. At n=65,539 with
cancellation the chunked path took 1,090,000 (460) ns.
The two implementations perform different residual arithmetic.

| Fixture | AMD native | AMD Boost |
|---|---:|---:|
| Small 17 | 42.1 (0.016) | 57 (0.031) |
| Cancellation 257 | 639 (0.16) | 875 (0.16) |
| Cancellation 65,539 | 1.63e+05 (76) | 2.23e+05 (1e+02) |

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
infinities and NaNs. [External comparison](references.md#c102--normalization)
is deferred.

Direct normalization had the lower median in all ten groups.
The alternative evaluates the shifted exponential twice on most entries.

| Fixture | AMD direct | AMD via log |
|---|---:|---:|
| Base 17 | 113 (0.31) | 165 (0.23) |
| Base 65,539 | 3.68e+05 (4e+02) | 4.94e+05 (2.1e+02) |
| Shifted 65,539 | 3.68e+05 (2e+02) | 4.94e+05 (2.8e+02) |
