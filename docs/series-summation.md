# Adaptive sums and alternating series

[Summation](../src/datastructures/series_sum.mojo) ·
[Acceleration](../src/datastructures/cohen_acceleration.mojo) ·
[Example sums](../examples/series_sum.mojo) and [alternating magnitudes](../examples/cohen_acceleration.mojo) ·
[Tests](../tests/test_series_sum.mojo) and [transform checks](../tests/test_cohen_acceleration.mojo)

## Results and stopping

`sum_series(term, max_terms)` visits a borrowed callback once per index
from zero. The initial sum defaults to zero. A term qualifies when its
magnitude is at most `absolute + relative * abs(value)` after addition.
Defaults are zero absolute tolerance, 10⁻¹⁴ relative tolerance and
`consecutive=2`. A larger term resets the run. With both tolerances zero,
the evaluator uses the full budget. Set `consecutive=1` for a single-hit
test. Check the returned status before relying on early termination.

The result is an owned `SeriesResult`. Its fields are the current
estimate `value`, actual count `terms`, a nonnegative `indicator` and
`status`. For ordinary sums the indicator is the magnitude of the last
term. [Fractions](continued-fractions.md) use the change in successive
estimates. `SeriesStatus.tolerance_met` takes precedence if the criterion
is met on the last allowed term. Otherwise the status at the limit is
`budget_exhausted`. Neither status certifies the remaining tail.
An isolated zero can stop a single-hit test. Multiple consecutive small
terms still cannot rule out a later large term.

## Accumulators and columns

`sum_series[PlainSeries]` uses one rounded addition per step. The
default `CompensatedSeries` shares Neumaier correction with
`CompensatedSum` and the numerical kernels. For a running sum s, term x
and rounded t = s+x, the correction is (s−t)+x if |s| ≥ |x|, otherwise
(x−t)+s. Add the correction to a separate carry. The estimate is the
rounded sum of the updated total and carry. This can recover small
terms lost between two large terms of opposite sign. It cannot
represent an intermediate total outside the floating range.

A user `SeriesAccumulator` supplies static `add[width]` on three Float64
SIMD vectors (total, carry, term), returning the two new state vectors.
Each lane processes its own terms in order. The same scalar arithmetic
must apply at every width, including width one. The state starts at
(initial, 0). Preserve the additive convention for carry, and make no
assumptions about the number of inactive lanes or invocation order across
columns. The tests include an alternative Kahan policy. Use
`--fp-mode contract=off` for the comparisons. Reassociation can remove
a correction entirely.

`sum_series_columns[width, Policy](data, columns)` borrows a row-major
table. Each column has a separate accumulator, counter and stop row.
Specify one or more complete rows, or an empty table with zero columns.
Widths 1 (default), 2, 4 and 8 work with scalar tails. Each load stays in
one row and needs only scalar alignment. Completed lanes keep their
written result. Further input in these lanes has no effect, even when
nonfinite. The fixed-length path omits the per-lane counters.

The loop invariant (CLRS, fourth edition, chapter 2) is that each live
lane contains the policy state for its visited prefix and the length
of its current qualifying suffix. An inactive lane has the result from
the first completed suffix. On a group failure the first failing flat
index is retained. A subsequent group may discover an earlier row. The
smallest failing index over all groups determines the error. The scalar
operation uses O(k) fixed-cost steps and O(1) scratch for k visited terms.
The table takes O(len(data)) worst-case work, O(width) scratch and
O(columns) owned output. Neither retains a borrow or modifies input.
Callback side effects on visited terms remain visible.

## Cohen acceleration

Use `cohen_acceleration[terms, width](magnitudes)` on one alternating
series x₀ − x₁ + x₂ − … supplied as nonnegative magnitudes. Use
`cohen_acceleration_columns[terms, width](magnitudes)` on a row-major
table of independent series. The number of rows is `terms`. The number
of columns follows from the span length. A single input must have
exactly that many terms. A table must have complete columns and may
be empty. The defaults are 22 terms and width one. Valid lengths
are 1 through 40 and widths are 1, 2, 4 and 8. Both calls borrow
without mutation and return owned estimates.

This is a fixed linear transform for smooth alternating tails. An
arbitrary nonnegative sequence is accepted, with no error bound.
For n terms, let

    Aₖ = 4ᵏ n binomial(n+k, 2k) / (n+k),   0 ≤ k ≤ n
    Dₙ = Σ Aₖ
    wᵢ = (−1)ⁱ (Aᵢ₊₁ + … + Aₙ) / Dₙ

The estimate is the dot product of w and x. The test suite checks
individual weights using unit inputs and the binomial formula.
The implementation instead generates the signed coefficients by a
ratio recurrence. Expanding the Chebyshev polynomial Tₙ(1+2x)
gives the Aₖ. At x = 1, Dₙ = Tₙ(3). Thus D₀ = 1, D₁ = 3 and
Dₙ = 6Dₙ₋₁ − Dₙ₋₂. Starting with b = −1, c = −Dₙ, each step sets
c to b−c. This gives the signed suffix numerator above. Then multiply
b by 2(k+n)(k−n) and divide by (2k+1)(k+1), exactly, to advance to
the next signed coefficient.

Since every Aₖ is nonnegative, |c| and |b| are bounded by Dₙ,
which is below 6⁴⁰ < 2¹⁰⁴. The largest multiplier magnitude is
at most 2n² ≤ 3,200. The signed integer work fits in 128 bits.
Convert numerator and denominator separately to Float64 and divide
at compile time. The resulting read-only table uses 8n bytes per
distinct length, shared across widths.

Single-series SIMD checks and multiplies complete blocks, then feeds
products to the compensated sum in order. The batch path evaluates
one independent series per lane with a common coefficient at each
row. Scalar tails handle incomplete groups. If an intermediate result
overflows, repeat that series with all magnitudes scaled down by 64
and rescale its sum. Since |wᵢ| ≤ 1 and n ≤ 40, this leaves headroom
through cancellation. Ordinary floating rounding and underflow remain
possible. Each path takes O(number of inputs) work and O(width) scratch.
The batch returns a list of one Float64 per column.

## Failures

All three numerical families use `SeriesError`. Indices start at zero.

| Case | Meaning |
|---|---|
| `invalid_budget()` | A budget or consecutive run length is nonpositive |
| `invalid_tolerance()` | A tolerance is negative or nonfinite |
| `nonfinite_initial()` | The supplied starting sum is nonfinite |
| `invalid_shape()` | Incorrect number of rows, columns or magnitudes |
| `nonfinite_term(i)` | A required term or coefficient at i is nonfinite |
| `negative_magnitude(i)` | A Cohen input is finite and negative |
| `arithmetic_range(i)` | A fraction lost range, a sum overflowed or the scaled transform still overflowed |
| `singular_fraction(i)` | A pair collapsed to zero or the last denominator vanished |

Table operations report flat row-major indices. For the Cohen table
the first invalid magnitude takes precedence over arithmetic errors.
An unrepresentable result refers to the last row of the earliest
overflowing column. No partial output escapes.

See the [comparison domain](references.md#fraction-and-series-panels)
and [wave report](e-series/review-wave11.md).
