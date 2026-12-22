# Rolling analytics

[Source](../src/datastructures/rolling.mojo) ·
[example](../examples/rolling.mojo) ·
[tests](../tests/test_rolling.mojo) ·
[driver](../benchmarks/rolling.mojo)

Run `pixi run test-rolling` and `pixi run example-rolling`.
Follow the [verification protocol](horizon.md#verification-method).
Tables give median nanoseconds per call (MAD) on AMD CPU 3,
seven batches after two warmups. Prepare fixtures and validate
results outside timing. Byte counts exclude allocator overhead.
Intel verification is pending under the shared lock.

All count windows start empty, require positive width w and
include the new value and up to w−1 preceding values. Reset
clears history. Returned snapshots use element copy semantics.
No borrowed element or mutable handle escapes. Costs assume
constant-time key operations and stable ordering or hashing.

## C93 · Earliest extrema

`SlidingExtrema[T].push` returns the earliest minimum and maximum
as owned values with zero-based absolute indices. Reset restarts
the index. Reject pushes past Int.max observations before mutation.
Require a strict weak order under less-than, excluding unordered NaN.

Store candidates in two pinned Deques, one nondecreasing and one
nonincreasing. Remove a stale head before inserting. Discard only
strictly worse tails because the newer value outlives each of them.
Retaining equals preserves the earliest tie. The heads are therefore
the required pair, including for the first observation. Each point
enters and leaves each deque at most once, so fewer than four value
comparisons per observation in aggregate suffice. O(1) amortized,
O(w) worst per push and O(w) space including spare capacity. At
most 2w live Int points of 16 bytes each. A constant stream reaches
that bound.

Test every width against direct scans, including 4,097 equal samples,
expiration, reset and owned Strings. [Range](references.md#c93--earliest-extrema)
matched all 65,600 rows on AMD.

The online version was faster in 9 of 20 groups. Scans won
at width one and both smallest sizes. Selected n=65,539 results follow.

| Fixture | AMD online | AMD scan |
|---|---:|---:|
| Random, w=1 | 8.98e+05 (3.2e+02) | 4.85e+04 (5) |
| Ties, w=31 | 1.3e+06 (9.3e+02) | 1.89e+06 (3.4e+03) |
| Random, w=255 | 1.12e+06 (2e+03) | 9.61e+06 (1.1e+04) |
| Sorted, w=255 | 9.22e+05 (2.2e+02) | 6.82e+06 (8.4e+03) |
