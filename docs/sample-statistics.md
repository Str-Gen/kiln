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
