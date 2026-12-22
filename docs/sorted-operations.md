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
