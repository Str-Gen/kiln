# Rolling analytics

[Source](../src/datastructures/rolling.mojo) ·
[example](../examples/rolling.mojo) ·
[tests](../tests/test_rolling.mojo) ·
[driver](../benchmarks/rolling.mojo)

Run `pixi run test-rolling` and `pixi run example-rolling`.
Follow the [verification protocol](horizon.md#verification-method).
Tables give median nanoseconds per call (MAD) on CPU 3 of each host,
seven batches after two warmups. Prepare fixtures and validate
results outside timing. Byte counts exclude allocator overhead.
The lower-median method agreed across CPUs in every group.
Counts of wins below apply separately to each CPU.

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
matched all 65,600 rows on each CPU.

The online version was faster in 9 of 20 groups. Scans won
at width one and both smallest sizes. Selected n=65,539 results follow.

| Fixture at n=65,539 | AMD online | AMD scan | Intel online | Intel scan |
|---|---:|---:|---:|---:|
| Random, w=1 | 8.98e+05 (3.2e+02) | 4.85e+04 (5) | 9.93e+05 (4.1e+02) | 5.36e+04 (1.7e+03) |
| Ties, w=31 | 1.3e+06 (9.3e+02) | 1.89e+06 (3.4e+03) | 1.28e+06 (1.1e+04) | 1.98e+06 (1.2e+04) |
| Random, w=255 | 1.12e+06 (2e+03) | 9.61e+06 (1.1e+04) | 1.19e+06 (1.6e+04) | 1.01e+07 (1.1e+04) |
| Sorted, w=255 | 9.22e+05 (2.2e+02) | 6.82e+06 (8.4e+03) | 2.18e+06 (5.8e+03) | 1.54e+07 (3.4e+03) |

## C94 · Exact central pair

`SlidingMedian[T]` reserves a ring for w samples. Store one
(value, slot) occurrence per live slot in a Kiln
[order statistic tree](order-statistic-tree.md). Compare values
by strict weak order and break ties with slot index. Before
overwriting a full slot remove that exact occurrence. Thus equal
neighbors survive, each rank names one occurrence and the cursor
always points to the next vacant or oldest slot.

For m current values select ranks ⌊(m−1)/2⌋ and ⌊m/2⌋. Return
both values. No averaging or rounding occurs, even for the full
signed range. An insertion, at most one removal and two selections
each follow O(log(w+1)) tree paths, worst case under constant-time
node allocation. A value comparison uses at most two less-than
calls per occurrence comparison. Retain w ring slots (8w bytes
for Int) and at most w tree nodes. Reset clears nodes, retaining
ring capacity.

Check each pair against pinned sorting, including Strings, duplicate
expiration and alternating signed limits. The [Boost.Math check](references.md#c94--central-pairs)
matched 65,600 doubled medians on bounded integers on each CPU.

The tree won 6 of 16 groups and lost all width-one groups.
At n=4,097 the three wider windows benefited from incremental updates.

| Fixture at n=4,097 | AMD online | AMD sort | Intel online | Intel sort |
|---|---:|---:|---:|---:|
| Random, w=1 | 6.22e+04 (15) | 8.33e+03 (5) | 6.14e+04 (1.2e+03) | 7.71e+03 (11) |
| Ties, w=31 | 3.44e+05 (1.2e+03) | 9.99e+05 (1e+03) | 3.96e+05 (1.6e+03) | 9.8e+05 (2.9e+03) |
| Random, w=256 | 4.97e+05 (1.3e+03) | 1.58e+07 (2e+04) | 5.36e+05 (2.2e+03) | 1.71e+07 (3.2e+04) |
| Sorted, w=256 | 2.07e+05 (1.1e+03) | 1.33e+06 (1.4e+03) | 4.26e+05 (7.7e+03) | 2.44e+06 (5.5e+03) |

## C95 · Distinct counts

`SlidingDistinct[T]` reserves a ring of w items and a Kiln HashMap.
Keys must have stable equality and equal keys must have equal
hashes. Decrement the departing key, removing it at zero, before
incrementing the incoming key. This preserves exactly the positive
frequencies, including when both keys are equal. Map length gives
the distinct count in O(1). Absent keys have frequency zero.

The slot count C is the smallest power of two at least max(8,2w).
Live load stays at or below half. A same-size rebuild when occupied
slots would exceed three quarters needs Ω(C) new occupied slots
since the last rebuild. Thus expected amortized constant work with
well-distributed hashes, worst O(w) for lookup and O(w²) per
update with a pathological collision cluster during cleanup.
Space includes the w ring elements and at most two C-slot arrays
during replacement. Reset keeps capacity.

Check against fresh pinned Sets and direct counts, including
65,539 distinct insertions with bounded capacity and vanished keys.
[Boost.Unordered](references.md#c95--frequencies) agreed on 65,600
pairs of distinct count and latest key frequency per CPU.

The bounded table won 13 of 16 groups. All three losses were
one-item streams with wider reservations. Selected n=4,097 results follow.

| Fixture at n=4,097 | AMD online | AMD rebuild | Intel online | Intel rebuild |
|---|---:|---:|---:|---:|
| Random, w=1 | 7.54e+04 (1.4e+02) | 1.76e+05 (1.7e+03) | 2.17e+05 (5e+03) | 3.56e+05 (7.8e+02) |
| Ties, w=31 | 4.82e+04 (15) | 8.85e+05 (1.2e+03) | 1.37e+05 (1e+02) | 2.17e+06 (9.3e+03) |
| Random, w=256 | 1.79e+05 (2.5e+03) | 1.6e+07 (8.5e+03) | 5.14e+05 (4.5e+03) | 4.38e+07 (8.7e+04) |
| Sorted, w=256 | 1.26e+05 (1.8e+04) | 1.59e+07 (1.3e+04) | 4.97e+05 (3.1e+03) | 4.38e+07 (2e+04) |

## C96 · Inclusive time windows

`TimeWindowSum(duration)` requires a nonnegative Int duration.
`advance(now)` rejects backward moves before mutation and
expires the prefix strictly older than now−duration. `push`
advances before inserting. Equal timestamps remain distinct,
even for duration zero. Empty totals are zero and reset allows
any timestamp again. Nondecreasing arrival order makes the
expired set a prefix. Removing each expired value once from
the sum leaves precisely the closed interval.

Widen both timestamp subtraction and value accumulation to
signed 128 bits. Even Int.max copies of Int.min fit. The pinned
Deque uses 16 bytes per event slot, retaining O(1+peak live
events) until reset. Each event enters and leaves at most once.
Amortized O(1) updates, worst O(1+peak) on growth or bulk
expiration. Total and current length take O(1).

Replay every interval using direct filtering over the original
timestamps. Check duration zero, exact endpoints, signed limits,
large gaps and rollback after a typed late-event error.
On Intel the [Boost.Range and Multiprecision check](references.md#c96--time-windows)
matched all 41,020 counts and signed totals, including full
64-bit endpoints and repeated arrivals. The complete-prefix
comparison is pending on AMD.

The online sum won 8 of 15 groups and lost all duration-zero
groups. Both full suites passed 692 cases plus three custom runners.
Results for n=65,539 follow.

| Duration at n=65,539 | AMD online | AMD scan | Intel online | Intel scan |
|---|---:|---:|---:|---:|
| Zero | 1.79e+05 (1.3e+02) | 1.36e+05 (1.4e+02) | 3.74e+05 (30) | 3.7e+05 (1.3e+02) |
| 17 | 1.96e+05 (1.8e+02) | 2.13e+06 (2e+03) | 3.96e+05 (1e+02) | 5.15e+06 (1.7e+03) |
| 100 | 1.92e+05 (1e+02) | 5.79e+06 (3.1e+03) | 3.9e+05 (7.6e+02) | 1.36e+07 (3.9e+03) |
