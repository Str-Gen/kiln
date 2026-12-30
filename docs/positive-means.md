# Positive stream means

## E389 · Geometric mean

`GeometricMean()` starts empty. Use `add(x)` for a
finite, strictly positive Float64 and `add_all[width](xs)`
for a contiguous span. The summary owns all its state.
It retains no references. The `merge(other)` operation
appends another summary without modifying it. Copies are
independent. An empty batch or merge with an empty
summary changes nothing. `count()` gives the number of
observations. `value()` returns the current mean, raising
`PositiveMeanError.empty` at count zero. Invalid samples
raise `PositiveMeanError.sample`. Count overflow above
Int.max raises `PositiveMeanError.count`. All failed
updates preserve the receiver.

Scalar updates, merges, copies and queries use constant
time and space. For n observations a batch takes O(n+1)
time and O(width) temporary storage. Width is 1, 2, 4
(default), 8 or 16. Load complete groups even at an
unaligned starting offset, process lanes in stream order
and finish with scalar samples. Commit only the completed
local state. Allow ordinary floating differences across
groupings, widths and merge trees.

Sum log(x) with compensated addition and exponentiate
the sum divided by count. This follows by taking logs
of the product, avoiding that product's overflow or
underflow. Each logarithm has magnitude below 745,
so even Int.max terms fit in binary64. Merge the sum
and correction separately. Return a constant stream's
sample exactly. Bound rounded answers by the observed
extrema, since the mean of logarithms lies between the
extreme logarithms and exp is increasing.

[Growth factors](../examples/geometric_mean.mojo) · [Tests](../tests/test_geometric_mean.mojo)

## E390 · Harmonic mean

`HarmonicMean()` has the same sample, count, value,
batch and merge contract and the same bounds as E389.
It computes n divided by the sum of reciprocals. For
x = f·2ᵉ, with 1/2 ≤ f < 1, accumulate (1/f)·2⁻ᵉ
without forming the full reciprocal. This includes
subnormal x whose reciprocal would overflow.

A compensated sum holds a scale equal to the largest
exponent seen and stores both mantissas in that scale.
On increasing the scale, multiply the old sum and
correction by the corresponding nonpositive power of
two. Otherwise align just the new term. A merge aligns
both parts of the incoming sum. With normalized fractions the stored total is
bounded by twice the observation count, apart from
rounding. The block shortcut below has a wider bound. Apply the opposite power to the final quotient
in bounded steps. Terms negligible relative to the
largest may underflow during alignment. This is a
binary64 estimate. The observed range bounds the
returned result.

[Equal distances](../examples/harmonic_mean.mojo) · [Tests](../tests/test_harmonic_mean.mojo)

## E391 · Weighted geometric mean

`WeightedGeometricMean()` pairs each observation with a
finite nonnegative weight. Call `add(x, weight)` or
`add_all[width](xs, weights)`. Both spans must have
the same length. A length mismatch raises
`PositiveMeanError.length`, an invalid weight raises
`PositiveMeanError.weight`. Check the sample even for
zero weight, then ignore zero mass. Count positive
weights only. A zero total weight is empty. The query,
merge, ownership, failure and complexity contracts are
otherwise E389's, including the supported widths.

Compute exp(Σ w log(x)/Σ w). With w = f·2ᵉ accumulate
f log(x) and f at common exponent e using the E390
scaled sums. Their shared maximum exponent cancels on
division. Using normalized weights bounds both mantissas
by 745 times count apart from rounding. This also handles total
weight greater than the largest representable number.
The extrema used for clamping include positive weights
only.

[Annual factors](../examples/weighted_geometric_mean.mojo) · [Tests](../tests/test_weighted_geometric_mean.mojo)

## E392 · Weighted harmonic mean

`WeightedHarmonicMean()` uses the full E391 interface,
domain, errors, empty behavior and cost bounds. It
computes Σw / Σ(w/x). If w = f·2ᵉ and x = g·2ᵈ,
accumulate f at scale e and f/g at scale e−d. The
positive fractional ratio stays between 1/2 and 2
even when the full ratio cannot be represented.
The two sums can have very different common powers.
Divide their normalized totals first and apply the
difference of powers to that quotient. Both scales
are retained through merges. As with E390, very
small relative contributions can round away.

[Unequal distances](../examples/weighted_harmonic_mean.mojo) · [Tests](../tests/test_weighted_harmonic_mean.mojo)

## Bounded blocks

For a complete group with all required operands in
[2⁻⁶⁴,2⁶⁴], take the common exponent zero. Use this
for reciprocal samples in E390, weights in E391
and weights and samples together in E392. Direct
positive ratios stay between 2⁻¹²⁸ and 2¹²⁸. A
weight times a log has magnitude below 745·2⁶⁴.
The two scales need not match in E392. Mixing the
two paths remains safe since alignment can only
scale a mantissa down. Even the wider bound of
2¹²⁸ times Int.max is far below binary64 overflow.
A complete positive-weight group can share one
count check. Fall back to the general path for
zero weights and when capacity is nearly exhausted.
