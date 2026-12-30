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
both parts of the incoming sum. The stored total is
bounded by twice the observation count, apart from
rounding. Apply the opposite power to the final quotient
in bounded steps. Terms negligible relative to the
largest may underflow during alignment. This is a
binary64 estimate. The observed range bounds the
returned result.

[Equal distances](../examples/harmonic_mean.mojo) · [Tests](../tests/test_harmonic_mean.mojo)
