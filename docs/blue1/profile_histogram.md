# D19 · Mergeable profile statistics

[Example](../../examples/profile_histogram.mojo) · [Native contracts](../../tests/test_profile_histogram.mojo)

`ProfileHistogram(edges)` groups finite Float64 samples by finite
Float64 coordinate. It shares the edge, indexing, flow and ownership
rules of [WeightedHistogram](weighted_histogram.md). `fill(x, sample)`
adds one observation. `merge(other)` borrows a compatible histogram and
combines corresponding populations, including both flow bins. Require
identical numeric edges. Reject nonfinite data, nonfinite intermediate
arithmetic and a bin count above 2⁵³ before publishing any change.
The count limit keeps each count exactly representable in Float64.

`h[i]` reads a regular bin or raises outside [0,len(h)). `underflow()`
and `overflow()` read the flow bins. Each is an independent `ProfileBin`
snapshot. `count()` gives the number of samples. `mean()` and
`population_variance()` return None when empty. `sample_variance()`
returns None with fewer than two observations. A singleton has zero
population variance. `ProfileBin()` starts empty.

For B regular bins, construction and independent copy take O(B) time
and space. `len(h)`, snapshot access and all snapshot operations take
O(1) time and space. `index(x)` and fill need O(log(B+1)) worst-case
time with O(1) scratch. Merge takes O(B) time and O(B) temporary space
for the replacement. The operations are scalar.

## Invariant and error policy

Store n, the mean and M₂ = Σ(x−mean)². Empty is the merge identity.
For populations of sizes a and b with mean difference δ (second
minus first), the pooled mean is the first mean plus δb/(a+b).
Expanding deviations about the two means cancels both linear sums.
The pooled M₂ is therefore the two old M₂ values plus δ²ab/(a+b).
One fill merges a singleton. Dividing by n or n−1 gives population
or sample variance.

Use the D18 compensated sums for mean and M₂. Include both low terms
in the mean difference. Evaluate the between-group term by multiplying
one δ by a(b/(a+b)) first, avoiding an unnecessary square overflow
for opposite singleton values. Compute the mean increment with the
product and division residuals from stdlib fma. This reduces loss of
low bits, especially for large offsets. It does not imply exact or
associative rounding. Underflow may lose tiny squared deviations.
An unrepresentable intermediate raises even if rescaling the whole
calculation could produce a finite variance. Do not reassociate
floating-point operations.

## Review and evidence

Group 6,000 values at each of offsets 0, 1e12 and −1e15 with
seed 1901. Independently subtract the known offset before a two-pass
computation in each bucket. Compare direct accumulation and two merge
orders. Mean tolerance is max(1e−13, two ulps) to cover rounding the
final offset. For variances use 2e−12 times max(1, reference), allowing
rounding in up to 6,000 positive additions in the two-pass model.
These are test limits on this bounded domain. They are not general
error guarantees.

Two adjacent samples at 1e16 must give sample variance 2. Opposite
8e153 singletons exercise finite M₂ with an overflowing naive square.
Equal 1e308 values have zero variance. Check a mean of one third
after near cancellation, both empty merge directions, a final
overflowing bin and 53 doublings up to the exact count bound.
See the [comparison domain](horizon.md#d19).
