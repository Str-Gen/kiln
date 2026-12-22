# Sorted and grouped data

Run `pixi run --offline --locked test-sorted-operations` and see the
[public example](../examples/sorted_operations.mojo). All indices refer
to the supplied span and intervals exclude their right endpoint.
Comparators must define a consistent strict weak ordering for the duration
of a call. Element operations count as unit work unless specified.
No function retains references after the call.

## C05 · Shortest repair interval

`unsorted_interval(values)` borrows a span without mutation. It returns
the shortest interval [lo, hi) whose stable sort would produce a stable
sort of the whole span. Sorted input, including empty and singleton,
gives (0, 0). Pass a second argument to replace `<`. No copies or
allocation are needed, even for an ordering on noncopyable records.

Consider an inversion, a pair of elements in the wrong relative order
(CLRS fourth edition, problem 2-4). A successful repair must include
both endpoints of every inversion. Sorting a single window cannot
change the relative order of a pair unless both elements lie inside.
Locate the first and last adjacent inversions by scanning inwards. If
there are none, the order is already correct. Otherwise the span from
the left endpoint of the first to the right endpoint of the last is
mandatory. Both exterior pieces are individually sorted.

Use [C04](range-operations.md#c04--two-extrema-in-one-pass) to bound the
mandatory span's values. Extend left up to the first element greater
than its minimum and right up to the first element at least its maximum
using [upper and lower bounds](bounds.md). These added elements form
inversions with those extrema and must move inside the repair. Values
added on the left cannot increase the maximum because they precede the
left endpoint in sorted order. Symmetrically, values on the right cannot
decrease the minimum. The remaining prefix and suffix therefore join
the sorted middle without another inversion. Equivalence at either
boundary stays outside, preserving stable ties.

The two scans examine at most n−1 adjacent pairs for positive n, the
extrema cost at most ⌊3(n−1)/2⌋ comparisons and the two boundary searches
cost O(log(n+1)). The overall worst case is optimal Θ(n+1), since even
recognizing sorted input requires linear work. Scratch is O(1). For
ascending `Int` input, `unsorted_interval[width=w](values)` accepts
a positive power-of-two w. Two loads one position apart test w adjacent
pairs, including the boundary between successive groups. Advance only
when every pair is ordered. Resolve failed groups and tails in scalar
order, loading only complete blocks with element alignment. Width one
is the default. Scratch for vector scans is O(w) bytes at fixed word size.

The pinned stdlib supplies `sort[stable=True]`. For each of 5,914
permutations through length seven and 1,093 ternary sequences through
length six in both orders, sort every possible interval and compare
against a full stable sort. Additional cases check projected records
with equal keys at the boundaries and count comparisons. Check scalar
and vector agreement at widths one, two, four and native for all starting
offsets through w−1, lengths through 3w+2 and all pairs of positions
replaced by the extreme integers. Seed 20261222 covers larger mixed
arrays. See the [partial comparison](references.md#c05--shortest-repair).

### Repair measurements

Use [the CPU and build protocol](horizon.md#verification-method).
The [native driver](../benchmarks/sorted_operations.mojo) borrows
n integers starting at offset one. It verifies both bounds against
the first and last differences from a full stable sort outside timing.
Use seven sizes from 3 to 1,048,579, increasing integers, a central pair
swapped, descending order and repeated keys from the C04 generator.
Preflight uses a separate n+1 element list and stdlib sorting scratch.
Time only the lookup and consumption of 3lo+hi. Use ⌊1048576/n⌋
iterations clamped to [4, 65536] per batch and two warmups.
Median ns per call (MAD) over seven batches follow. All 28 paired
workloads agreed in checksums on both machines.

| Input | Intel scalar | Intel native | AMD scalar | AMD native |
|---|---:|---:|---:|---:|
| Sorted, n = 3 | 2.58 (0.0003) | 3.90 (0.001) | 0.975 (0.015) | 1.48 (0.0002) |
| Sorted, n = 65,539 | 17,300 (17) | 9,320 (1.4) | 12,900 (11) | 3,090 (11) |
| Adjacent swap, n = 65,539 | 17,300 (3.6) | 8,550 (5.9) | 13,100 (28) | 3,190 (11) |
| Reverse, n = 65,539 | 20,300 (27) | 20,400 (120) | 24,200 (27) | 24,200 (4) |

Use native width for long ordered stretches. When the entire window
requires repair, extrema dominate and the scans can stop at the very
first comparison. Small sorted inputs also paid for the extra checks.
Keep scalar as the default. Boost provides only a correctness check for
the resulting order.

## C06 · Sort a rank interval

`sort_subrange(values, start, end)` places the keys that would occupy
[start, end) in a complete ascending sort into those positions in order.
Supply a strict weak ordering as a fourth argument for other orders.
Require 0 ≤ start ≤ end ≤ n. A violation raises
`SelectionError.invalid_interval` before any comparison or move.
Empty intervals cost O(1) and leave every position unchanged, including
the only valid interval on empty input. A nonempty interval can permute
the entire span. Positions outside the interval on each side have keys
bounded by the adjacent selected extreme. Within each side their order
is unspecified. Equivalent payloads can trade places. The allocation
and length remain fixed. Movable elements need no copying.

For a prefix, use the [ordered smallest-k operation](selection.md).
Otherwise establish the first requested rank using `nth_element`,
leaving exactly start elements on the low side. In the remaining suffix,
the first k−1 ranks, for k = end−start, now fill out the interval.
An ordered prefix there suffices. For k = 1 there is no second selection.
The two disjoint rank boundaries and the ordered selected keys imply
the full contract even with equivalent keys crossing a boundary.
This uses the selection argument of CLRS fourth edition chapter 9 and
Kiln's bounded fast selection with a deterministic fallback.

At most two linear selections plus a depth-limited sort of at most k
elements cost O(n + k log(k+1)) worst-case comparisons and moves,
O(log(n+1)) stack and no auxiliary heap space. For nonempty requests,
comparison selection requires Ω(n) work and distinguishing all selected
orders requires Ω(k log k). The sum matches their maximum within a
constant factor. The comparator and element moves remain scalar.

The initial baseline sorts the entire span with
`smallest_k[sorted=True](values, n)` for any nonempty interval. Tests
compare against the pinned stable sort and, for single ranks, stdlib
`partition`. Enumerate 27,064 (ternary word, interval) pairs through
length six per ordering. Validate each projected key, unique original
ID, partition inequality, empty no-op and guard. Also check six bad
intervals without a predicate call, seed 20261222 through length 4,099,
140 move-only payloads and the one-pass comparison budget on the edge
ranks. See [the comparison rule](references.md#c06--rank-intervals).

### Rank interval measurements

Use [the CPU and build protocol](horizon.md#verification-method)
and [rank fixtures](references.md#c06--rank-intervals) at n = 17,
257, 4,099 and 65,539. Request 16 items at the head, middle or tail
or all n items on mixed keys. Also use a central window on decreasing
keys and four-valued keys. The middle begins at ⌊(n−16)/2⌋. Batch
⌊32768/n⌋ rows clamped to [2, 2048], using n integers per row in
each of two reusable lists. Restore outside timing. All 24 workload
checksums agreed on each host. Median ns per query (MAD) over seven
samples after two warmups.

| CPU | n | Window, keys | Full sort | Rank interval | Boost |
|---|---:|---|---:|---:|---:|
| Intel | 17 | Middle, mixed | 138 (0.14) | 122 (0.19) | 412 (1.4) |
| Intel | 65,539 | Middle, mixed | 6,009,240 (10,843) | 1,030,000 (500) | 799,000 (13,000) |
| Intel | 65,539 | Middle, four keys | 829,530 (3,741) | 834,000 (850) | 716,000 (6,100) |
| AMD | 17 | Middle, mixed | 135 (0.28) | 117 (0.16) | 220 (0.4) |
| AMD | 65,539 | Middle, mixed | 2,656,881 (6,545) | 450,000 (1,500) | 298,000 (1,300) |
| AMD | 65,539 | Middle, four keys | 369,097 (1,257) | 372,000 (880) | 259,000 (780) |

Selection saved work for a small requested fraction of many distinct
keys. Four distinct values let three-way full sorting finish in very
few partitions. A full sort was competitive there and was faster on
the 17-value decreasing input. Boost was faster on both large central
windows above. The full-window request uses the baseline sorter itself.

## C07 · Stable gather around a gap

`gather(values, pivot, selected)` keeps each record on its original
side of the gap. It places selected left records last on the left,
and selected right records first on the right. Return [lo, hi), the
combined selected block, with lo ≤ pivot ≤ hi. Both classes keep
their original relative order. No matches give (pivot, pivot), all
matches give (0, n) and empty input gives (0, 0). A pivot outside
[0, n] raises `RangeError.invalid_pivot` before any predicate call
or mutation. Evaluate the predicate once per record from left to right.
Positions can change. Elements are movable and need no copy operation.

Apply the rank argument from stable counting sort (CLRS fourth
edition §8.2) separately to each half. The first class stores its
zero-based ranks. The second stores their bitwise complements, which
are negative. When the first class size is known, decode the second
ranks and add that size. The resulting destinations are disjoint,
cover every position exactly once and increase within each class.
Each swap fixes the destination of at least one misplaced element.
Move the other destination with its element. No later swap can
disturb a fixed position, since it is the only one with that address
as destination. The algorithm therefore terminates in at most n swaps.
A uniform half is already ordered.

Time is Θ(n+1), optimal for arbitrary predicates. One reusable list
reserves max(pivot, n−pivot) indices, eight bytes each on these hosts,
independent of the size of the record. Empty input allocates nothing.
For each nonuniform half of length s there are s rank writes, one
rewrite per second-class member and two index writes per swap.
There is no payload buffer. The tradeoff is extra index traffic and
potentially scattered swaps. Sequential predicate evaluation and
dependent swaps favor a scalar implementation.

Pinned stdlib `partition` selects by rank and has no corresponding
stability contract. Its SIMD gather intrinsic reads indexed lanes.
Filtered lists model the operation over all 20,481 membership-mask
and pivot combinations through length ten. Tests check guards, visit
order and every original index. Four invalid pivots leave values and
the predicate counter unchanged. A move-only payload test checks
release exactly once. The [external comparison](references.md#c07--gather)
also checks every returned index and complete arrangement.

### Gather measurements

Use [the CPU and build protocol](horizon.md#verification-method).
The driver times 3, 32, 257, 4,099 and 65,539 signed 64-bit integers.
At a central gap select none, all, alternating members or a seeded
subset. Also test both endpoint gaps on the seeded data. Batch
⌊65536/n⌋ rows clamped to [2, 4096], restoring input outside timing.
Two n × batch lists hold the source and work rows. Timing includes
scratch allocation and release, plus consumption of the bounds and
middle item. Validate whole arrangements before timing. All 30 checksums
agreed per host. Median ns (MAD), seven batches after two warmups.

| Members | n | Intel Mojo | Intel Boost | AMD Mojo | AMD Boost |
|---|---:|---:|---:|---:|---:|
| Seeded | 3 | 58 (0.24) | 42 (0.37) | 28.6 (0.078) | 21.8 (0.024) |
| None | 65,539 | 74,200 (110) | 83,000 (30) | 42,200 (10) | 58,300 (20) |
| Alternating | 65,539 | 653,000 (12,000) | 132,000 (46) | 332,000 (4,300) | 69,200 (200) |
| Seeded | 65,539 | 1,530,000 (2,900) | 491,000 (1,100) | 668,000 (7,600) | 205,000 (320) |

The index approach avoids the permutation pass when nothing matches.
Boost's stable partitions were considerably faster on the large
alternating and mixed integer workloads. This result leaves the
performance of large move-only payloads open.
