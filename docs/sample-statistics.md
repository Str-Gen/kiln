# Finite sample statistics

Use [sample_statistics.mojo](../src/datastructures/sample_statistics.mojo)
via `pixi run example-sample-statistics` and
`pixi run test-sample-statistics`. All operations borrow immutable
Float64 spans without retention. Errors are typed `StatisticsError`
values. Empty input and nonfinite observations are outside the domain.
Use round-to-nearest-even, gradual underflow and `--fp-mode contract=off`
without reassociation for the numerical arguments below. The pinned
stdlib offers sorting and elementary functions, with no matching
general sample summaries found. [RunningStats](statistics.md) remains
the streaming first and second moment API.

## C29 · Median and median absolute deviation

`sample_median` returns the middle order statistic, averaging the
middle two for even sizes. `median_absolute_deviation` returns the
median of the absolute deviations from that exact center, without a
scale multiplier. `sample_median_mad` returns both in that order.
Round each final answer once, with either zero sign mapped to +0.
A singleton has zero MAD, as does a constant sample.

Use one n-element working copy. Select position ⌊n/2⌋ with
[Kiln selection](selection.md) and, for even n, take the maximum of
its prefix. The selection partition puts the lower middle there.
The same reasoning applies to a second selection by distance. Two
selections and linear scans cost O(n) worst case, with O(log(n+1))
stack and a constant number of additional words for binary64
arithmetic. Inspecting all observations is necessary just to detect
invalid input. See CLRS, fourth edition, §§9.2–9.3 for selection.

### Rounding and comparison

Let l and h be the two middle observations and μ their exact mean.
Halving the rounded sum is exact except near underflow, where the sum
itself is exact in subnormal units. If the sum overflows, halve the
large operands before addition. Do not form rounded deviations from
the rounded mean. For example, the center of the two smallest
positive subnormals is halfway between them. The rounded center is
the second value, while the exact MAD rounds to zero.

Every observation satisfies x ≤ l or x ≥ h. Its distance from μ
is the common offset (h−l)/2 plus either l−x or x−h. Compare observations
on one side directly in order away from the center. For opposite
sides, compare those gaps, using the residual of an ordered two-term
sum (FastTwoSum) for equal rounded gaps. At most one gap can overflow
since overflow on the left requires l positive and overflow on the
right requires h negative. This is a strict weak ordering by exact
distance, including equal ties and signed zeros.

For odd n the selected deviation is one subtraction in magnitude.
For even n, central-distance observations on opposite sides have
average distance equal to half their separation. When both lie below
the center, average l−x and h−y. Above the center, average x−l and
y−h. If the gaps are not represented exactly, accumulate the four
signed terms in units of 2⁻¹⁰⁷⁴ using 66 base-2³² digits. A binary64
significand starts at offset at most 2045 and spans at most three
digits. Four contributions per digit fit a signed 64-bit accumulator
before propagating carries.

The final MAD is finite. If μ ≥ 0 and M is the largest input magnitude,
the upper half and the lower middle are within M−μ of μ. For odd n
the center itself and the upper half suffice. Reflect the argument
when μ < 0. Thus the exact sum of the two selected distances is at
most 2M, fitting 2,112 bits. Discard at least one bit for the division
and enough further bits to leave at most 53 significant bits. Use
the high discarded bit, remaining sticky bits and retained parity to
round once, including a possible carry into the next exponent.

Check stdlib sorted copies of 9,840 small samples, equal and mountain
inputs, unaligned subslices, opposite extremes and subnormal ties.
A separate Int128 model checks 8,192 scaled integer samples by keeping
twice the center and four times the MAD. Further exponent coverage
comes from the [external integer model](references.md#c29--median-and-median-absolute-deviation).

## Sample measurements

Use the [driver](../benchmarks/sample_statistics.mojo) and [Horizon
protocol](horizon.md#verification-method). All timings are median
ns/call (MAD), native / Boost unless annotated. Run two warmups and
seven measurements. C29 uses max(4, min(2048, ⌊32768/n⌋)) calls per
sample on the four distributions and six sizes in the [appendix](references.md#c29--median-and-median-absolute-deviation).
Check both answers against sorted copies before timing. Include the
scratch copy and release in every operation.

| Operation at 65,536 | Intel | AMD |
|---|---:|---:|
| Median uniform | 525000 (2000) / 512000 (6300) | 507000 (930) / 494000 (410) |
| MAD uniform | 1640000 (790) / 864000 (6800) | 1850000 (650) / 898000 (660) |
| Median mountain | 347000 (1300) / 225000 (500) | 146000 (440) / 225000 (50) |
| MAD mountain | 1470000 (3500) / 273000 (1600) | 758000 (1000) / 275000 (180) |
| MAD ties | 1030000 (1900) / 762000 (4000) | 1160000 (1700) / 759000 (2100) |
| MAD equal | 392000 (1400) / 106000 (750) | 496000 (1900) / 133000 (290) |

The median ordering on the mountain reverses by CPU. The native MAD
costs appreciably more on all four large workloads. Its second selection
uses a branch-heavy exact comparator. A vector transform to rounded
absolute differences could change the order near ties and is excluded.

## C30 · Population shape

`population_shape(x)` returns skewness and excess kurtosis. The
`population_skewness` and `population_excess_kurtosis` accessors
compute the corresponding component. Use the pair to avoid duplicate
work. For central moments mⱼ averaged over all n observations the
convention is m₃/m₂^(3/2) and m₄/m₂²−3. There is no sample-size or
bias adjustment. Reject a constant sample (including a singleton)
with `constant_sample` after checking every value for finiteness.

Three scalar passes use O(n) time and O(1) scratch. First find the
minimum and maximum. Subtract their safe midpoint and divide by the
larger endpoint distance. That radius is positive, finite and no
larger than the greatest observed magnitude. Perform the subtraction
first to retain small variations against large offsets. Dividing by
the radius directly also handles the least positive subnormal, whose
reciprocal would overflow. The scaled values lie in [−1,1] and span
at least one unit. Compute their mean, then sum the second, third
and fourth powers of deviations, all bounded in magnitude by about
16. At least one endpoint stays at least half a unit from the mean.
The second moment therefore remains positive. Translation cancels
and a positive scale cancels from each final ratio.

Each sum maintains a high part plus an accumulated correction. Adding
the smaller-magnitude term after the larger one allows recovery of
the local rounding error by subtraction. Summing the corrections
still rounds. The odd moment can cancel to nearly zero. Use absolute
error there and avoid claims of correct rounding or order independence.
Lane reassociation would change the residual sequence, so the scalar
implementation is retained.

For 9,840 words over −1, 0, 2 up to length eight expand the centered
sums from integer raw powers through degree four. Check signs and
invariance under x ↦ 2⁵²−x on nonconstant words. Include equal signed
zeros, opposite extremes, subnormal pairs and one differing observation
up to n = 65,537. Native tolerance is 5×10⁻¹⁴ times max(1, |expected|).

The [comparison](references.md#c30--population-shape) calculates
both results per call using C29's method. A pair of Boost calls
runs separate moment recurrences. The paired native call was faster
at n = 65,536. The smallest AMD case favors Boost.

| Distribution | Intel | AMD |
|---|---:|---:|
| Uniform, 8 | 53.9 (0.043) / 66 (0.020) | 43.8 (0.015) / 34.3 (0.010) |
| Uniform, 65,536 | 768000 (330) / 920000 (260) | 273000 (160) / 453000 (2000) |
| Ties, 65,536 | 769000 (250) / 919000 (1300) | 273000 (250) / 451000 (1900) |
| Mountain, 65,536 | 770000 (340) / 920000 (490) | 273000 (200) / 451000 (890) |

## C31 · Lagged autocorrelation

`autocorrelation(data,k)` returns a new list for lags 0…k. Reject
empty input first, then k outside 0…n−1, then nonfinite and constant
samples, in that order. For centered values dᵢ compute

```text
D    = sum dᵢ² for 0 ≤ i < n
r(h) = sum dᵢ dᵢ₊ₕ for 0 ≤ i < n−h, divided by D
```

Mean and denominator always use the full series. The C30 scale
cancels from numerator and denominator. For valid inputs r(0) = 1.
Cauchy–Schwarz on the overlapping spans bounds the exact result by
one in magnitude. Clamp roundoff at this boundary. This definition
differs from correlating pairs after recomputing two truncated means.

Compute each deviation once for k > 0, storing n temporary floats.
The k nonzero lags visit exactly kn−k(k+1)/2 products. Direct evaluation
costs O(n(k+1)) time and k+1 outputs. At k=0 validation still scans
the input, with no deviation buffer. This direct method prioritizes
short lag prefixes. Computing all lags can be faster asymptotically
via convolution, with different numerical and scratch requirements.

Width one compensates each product accumulation. The [inference
work](inference.md) extends SIMD to the extrema scan, compensated
scaled mean and stored deviations. At a positive power-of-two width
w > 1, each lane compensates the mean independently. Fold sums and
corrections in lane order and include the scalar tail. Both the
denominator and nonzero lags then reduce at most 32 products per
lane between compensated updates. Each full load starts at i or i+h and ends by
i+w+h ≤ n, using only scalar alignment. The loop advances by at least
w and a scalar tail covers the remainder. Lane storage is O(w).
Rounding varies with width. Force 1, 2, 4, 8, 16 and the compilation
target's width on guarded inputs, lengths through 4,097 including
either side of full blocks, and empty input. Compare to the scalar
implementation within 5×10⁻¹⁴. Independently enumerate all ordered
pairs using exact centered integers n xᵢ−Σx. Exercise alternating
signals, every impulse location through n = 33, invalid lags, extreme
scales and 1,024 seeded shifted inputs.

The original table below predates the SIMD centering pass. For its
effect on [Ljung–Box tests](e-series/review-wave16.md#lag-preparation)
see the paired measurements. For the original
[measurements](references.md#c31--lagged-autocorrelation) check
all output positions against a direct two-pass model. Time centering,
allocation, evaluation and release. Keep the output and sum a scaled
combination of lags 1 and k. The table gives median **µs** (MAD)
at n = 65,536. The external column is a Boost primitive adapter.

| Host and signal | Scalar | Target width | External |
|---|---:|---:|---:|
| Intel random k=1 | 747 (2.7) | 652 (17) | 218 (0.15) |
| Intel alternating k=32 | 4420 (1.6) | 1130 (2.4) | 2000 (5.5) |
| Intel impulse k=32 | 4430 (4.4) | 1120 (6.4) | 2010 (3) |
| Intel random k=256 | 31000 (2.2) | 4150 (7) | 14900 (56) |
| AMD random k=1 | 244 (0.11) | 201 (0.45) | 125 (0.05) |
| AMD alternating k=32 | 1700 (0.26) | 309 (0.61) | 887 (1.4) |
| AMD impulse k=32 | 1700 (1.5) | 310 (0.2) | 887 (0.21) |
| AMD random k=256 | 12200 (1.2) | 1190 (1.6) | 6370 (1.4) |

A single lag spends much of its time in setup. Vectors help on these
longer prefixes and have little effect at n = 8. The compensated
default preserves the scalar reduction order. Select
`autocorrelation[simd_width_of[Float64]()]` explicitly for the measured
target-width variant.

## C32 · Spearman rank correlation

`spearman_correlation(x, y)` computes Pearson correlation of average
ranks. Reject unequal lengths, emptiness, nonfinite observations and
then constant samples in that order. The latter includes a singleton.
Either span can overlap the other. Values and positions stay intact.

Sort a permutation of positions by observation. A tie occupies a
contiguous interval [a,b) including both signs of zero. Assign each
original position twice the centered one-based average rank, which is
(a+1+b)−(n+1) = a−(n−b). The subtraction avoids overflowing an Int.
Replacing ranks with their block mean preserves their sum. Thus the
scores have zero mean, and the factor of two cancels when dividing
the dot product by the product of the lengths. A nonconstant sample
has positive squared norm. Cauchy–Schwarz bounds the exact result by
one in magnitude, so project rounding excursions onto that interval.
Scores are exact through magnitude 2⁵³. Larger scores and products
may round. Each sum of squares is bounded by n³, and the product
by n⁶ < 2³⁷⁸ on these hosts. Compensated reductions help with
cancellation. Expect absolute error to be more meaningful than
relative error near zero. Small perturbations that create or break
ties can change the statistic discontinuously.

The shared [rank ordering](model-checks.md#e066--directional-rank-dependence)
uses `sort[stable=True]` below 256 observations. Larger inputs use
two stable [integer sorts](integer-sort.md), low word before high word.
For fixed binary64 keys these sorts and the scans take O(n) worst-case
time with O(n) temporary storage for indices, sorting scratch and two
score arrays. See CLRS, fourth edition, §§2.3 and 8.3. The timings
below used the earlier comparison sort. One comparison method is
to sort sample copies and find each observation's lower and upper
bounds independently, as in the maintained timing preflight.

The native tests use the identity 1−6Σd²/(n(n²−1)) for every
permutation at lengths 2…8 without ties, and count smaller and
equal elements directly for all pairs of length-four ternary
words and another 150 seeded series. They check offset subspans,
constant samples, ordering of errors, symmetry, nonmutation and
finite extremes.

The [external adapter](references.md#c32--spearman-rank-correlation)
includes ranking and allocation in both timings. Keep the result and
accumulate the rounded (ρ+2)×65536. Median **µs** (MAD) follow.

| Host and pair | n | Native | Adapter |
|---|---:|---:|---:|
| Intel uniform | 256 | 8.32 (0.043) | 9.44 (0.023) |
| Intel uniform | 65,536 | 23,900 (11) | 20,400 (57) |
| Intel tied | 65,536 | 16,400 (19) | 9,100 (45) |
| Intel reversed | 65,536 | 7,600 (43) | 3,910 (18) |
| AMD uniform | 256 | 7.93 (0.012) | 4.27 (0.0038) |
| AMD uniform | 65,536 | 7,930 (2.7) | 8,150 (4.7) |
| AMD tied | 65,536 | 6,270 (0.73) | 3,350 (2) |
| AMD reversed | 65,536 | 3,280 (4.2) | 1,320 (1.4) |

The adapter wins the largest tied and reverse cases on both hosts.
The uniform comparison changes direction with CPU and size. Intel
frequency variation also affects comparisons across batches.
