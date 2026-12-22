# Range operations

Use [the public example](../examples/range_operations.mojo) and run
`pixi run --locked test-range-operations`. The cost model counts moves and
comparisons separately from work inside user operations. All indices are
relative to the borrowed span. No operation retains a reference.

## C01 · Rotate a window

`rotate(window, pivot)` moves the prefix of length `pivot` after the suffix,
preserving order within both parts. Zero and the length are no-ops, so
zero is valid on empty input. A negative or oversized pivot raises
`RangeError.invalid_pivot` before changing anything. Supply a mutable span
of movable elements. Its allocation and length stay fixed. A position may
refer to a different element afterward. Values can own resources and need
no copy operation.

Split the sequence as AB. Reverse A and B independently, then reverse the
whole window. Each pair swap puts the two outermost outstanding elements
in their final reversed positions. Reversing the concatenation exchanges
the blocks and restores order within each, giving BA. This uses the
loop-invariant method of CLRS fourth edition §2.1. With n elements and an
interior pivot p there are ⌊p/2⌋ + ⌊(n−p)/2⌋ + ⌊n/2⌋ ≤ n swaps, no comparisons
of elements, no copies and O(1) temporary elements. Endpoints take O(1)
time. Nontrivial rotations take Θ(n) time, optimal for distinct elements
as every position changes. Generic swaps preserve move semantics where
raw vector stores would need extra representation guarantees.

The scalar path uses the pinned stdlib's `Span.unsafe_swap_elements`
inside the proven bounds. Only for `Int` and n ≥ 16w, where w is
`simd_width_of[Int]()`, use the pinned `Span.reverse` on all three ranges.
It exchanges reversed groups from opposite ends with ordinary element
alignment and handles tails, including a one-element half. This keeps
O(w) scratch at a fixed target width. The length test amortizes three
vector loop setups. We have no measurements for other element types.
`List.reverse` also handles generic elements but requires the whole owner.

Tests compare all 33,411 valid (length, pivot) pairs through length 257
with copied slice concatenation, a forced scalar rotation and an inverse
rotation. They reject four invalid pivots at every length, sweep starting
offsets and tails near 16w, and check 153 move-only placements through
length 16 with a destruction counter per payload. Seed 20261222 generates
the integer fixtures. See the [external protocol](references.md#c01--rotation).

### Rotation measurements

Use [the clean build and CPUs](horizon.md#verification-method) and
[external flags](references.md#c01--rotation). The [driver](../benchmarks/range_operations.mojo)
uses 12 lengths from 3 to 1,048,579 and pivots 1, ⌊n/2⌋ and n−1. For
each, fill guarded rows with (17i + 7row) mod 65521. Restore all rows
before each batch of clamp(⌊262144/n⌋, 2, 8192) calls. Time rotation
and consumption of the first element with the mutated window kept live.
The source and work lists each use (n+2) × batch length integers outside
the operation. Both hosts matched the external output on every small
window and all 36 timing checksums. The table shows median ns per
midpoint rotation (median absolute deviation) over seven batches after
two warmups. The scalar build disables the explicit vector path.

| CPU | n | Scalar | Selected | Boost.Range |
|---|---:|---:|---:|---:|
| Intel | 3 | 6.92 (0.02) | 7.31 (0.013) | 1.85 (0.00085) |
| Intel | 128 | 54.4 (0.042) | 27.9 (0.096) | 15.8 (0.12) |
| Intel | 65,539 | 29,400 (14) | 15,200 (15) | 9,880 (17) |
| Intel | 1,048,579 | 566,000 (5,800) | 410,000 (11,000) | 684,000 (15,000) |
| AMD | 3 | 2.59 (0.0012) | 2.53 (0.0012) | 2.29 (0.0024) |
| AMD | 128 | 40.3 (0.42) | 18.5 (0.0098) | 12.9 (0.063) |
| AMD | 65,539 | 15,000 (30) | 8,680 (90) | 5,480 (13) |
| AMD | 1,048,579 | 243,000 (450) | 141,000 (1,600) | 113,000 (1,700) |

A separate sweep forcing vector reversals on short spans showed losses
at small sizes. At 16w the selected path improved on the scalar baseline
on both hosts. Below the threshold the dispatch itself can cost time.
Boost was faster on most of these midpoint cases. The result at the
largest size changed with CPU. These observations apply to contiguous
64-bit integers on the tested machines, with no speed guarantee.

## C02 · Lexicographic permutations

On a mutable span, `next_permutation(values)` advances to the least
arrangement strictly greater than the current one. `prev_permutation`
does the same with the order reversed. Either returns `True` for a step
and `False` for wraparound. On wrap, next produces the first arrangement
and previous the last. Empty and singleton inputs wrap unchanged. Pass
`less` as a second argument to replace `<`. Both require a consistent
strict weak order. Equivalence means neither key precedes the other.
Equivalent keys can trade places, including on wrap. Positions can
change while the original allocation and object ownership are preserved.

The longest nonincreasing suffix already realizes its greatest ordering.
Any advance must change the prefix. If none remains, reversing the whole
sequence wraps. Otherwise the element just before the suffix has a strict
successor in it. Swap with the rightmost such element. This chooses the
smallest increase at the latest possible position and leaves the suffix
nonincreasing, including ties. Reversal then gives the smallest possible
completion. The reverse comparator gives the same proof for a step back.

For a proper suffix of length s the pivot scan uses s comparisons and
the successor search at most s−1, since the first suffix element was
already compared. There are 1 + ⌊s/2⌋ swaps. A wrap for n ≥ 1 uses n−1
comparisons and ⌊n/2⌋ swaps. This gives O(1) scratch elements, no
allocation or copies, a constant best case and optimal Θ(n) worst-case
time since a wrap can move every element. The two early-exit searches
can inspect a single pair and use arbitrary comparators. They stay scalar.

The pinned stdlib supplies lists, spans and swaps. It has no matching
step operation. For every composition of lengths through seven, recurse
over remaining symbol counts in increasing order and compare guarded
results against circular neighbors. This covers all 52,610 distinct
normalized words, each in both directions and both orders. Additional
tests use a move-only record, equivalent keys and worst-case comparison
counts through n = 4,099. See [the trace](references.md#c02--permutations).

### Permutation measurements

On the [same two hosts and builds](horizon.md#verification-method), compare
a pair of steps, next followed by previous. Inputs are increasing integers
from zero (short step), decreasing integers (wrap) and n−2, n−1 followed
by decreasing n−3 through zero (long successful suffix). For lengths
3, 17, 257, 4,099 and 65,539 use 65,536 short pairs per sample. For
the other patterns clamp ⌊262144/n⌋ to [4, 65536]. Preflight the full
arrangements and compare flags, restoration and checksums as in the
[external protocol](references.md#c02--permutations). Both hosts agreed
on all traces and checksums. Median ns per pair (MAD) after two warmups
and seven measured samples, using three n-element lists outside timing.

| Input | Intel Mojo | Intel Boost | AMD Mojo | AMD Boost |
|---|---:|---:|---:|---:|
| Short, n = 3 | 2.77 (0.014) | 2.64 (0.001) | 3.46 (0.004) | 2.04 (0.0002) |
| Short, n = 4,099 | 2.77 (0.016) | 2.95 (0.00008) | 3.45 (0.006) | 2.22 (0.0005) |
| Wrap, n = 4,099 | 4,170 (0.22) | 1,900 (1.5) | 3,000 (2.9) | 1,890 (0.49) |
| Long, n = 4,099 | 5,140 (13) | 2,250 (5.3) | 4,100 (13) | 2,650 (1.6) |

Boost was faster on long suffixes. An experiment using `Span.reverse`
for integer suffixes of at least 16 native vector widths helped some
long AMD cases. A short step at n = 4,099 cost 7.85 (0.00064) ns with
the branch versus 6.15 (0.018) ns without it on Intel in that repeat.
Absolute Intel times varied across sessions by over a factor of two.
Treat within-session comparisons as observations for this workload.
Keep the scalar reversal for the common short step.

## C03 · Mismatch indices

`first_mismatch(left, right)` and `last_mismatch(left, right)` borrow
possibly overlapping spans. A position i differs if exactly one side has
an element or if the two elements there compare unequal. Return its
lowest or highest index respectively, or `None` if no positions differ,
including two empty inputs. A missing position may lie beyond one input.
An optional binary predicate receives the left and right elements, which
can have different types. There is no mutation, copying or allocation.

The scan maintains equality over all positions already passed in its
direction. A custom predicate visits each such pair once and stops at
the first false result. For lengths m ≠ n the last difference is always
max(m,n)−1 and needs zero calls. A common prefix that exhausts just one
side implies a first difference at min(m,n). Worst-case work is
Θ(min(m,n)+1) with constant-cost comparisons, optimal for equal inputs
because any unseen position could differ. Scratch is O(1).

The default is scalar. For bytes only, a positive power-of-two width
such as `first_mismatch[simd_width_of[UInt8]()](a, b)` can skip equal
blocks. Each load lies within the remaining overlap and needs only
byte alignment. A failed block or partial tail is scanned in order.
At width w the cost is O(⌊min(m,n)/w⌋ + w) operations with O(w)
temporary bytes, constant for a fixed target.

Check the equality decision against pinned `Span.__eq__` on integers.
Check indices by enumerating unequal zipped positions and appending
every missing position, over 16,129 pairs of binary words through length
six and 121 pairs of overlapping suffixes. A heterogeneous predicate
counts early exits. Sweep all byte starting offsets, lengths 0…2w+1
and single differences at every position at widths one, four and native.
Check empty inputs, proper prefixes and simultaneous end differences.
The [Boost comparison](references.md#c03--mismatch) is partial for
unequal lengths.

### Mismatch measurements

Use [the CPU and build protocol](horizon.md#verification-method).
The [driver](../benchmarks/range_operations.mojo) stores 2n+4 bytes
outside timing, checks both expected indices and times one pair of
queries, consuming their sum with −1 for absent. It uses eight lengths
from 3 through 1,048,579. Run 65,536 pairs for two differing ends,
otherwise clamp ⌊1048576/n⌋ to [4, 65536]. Median ns per pair (MAD)
over seven samples after two warmups. All 24 checksums agreed per host.

| CPU | Bytes | Differences | Scalar | Native width | Boost |
|---|---:|---|---:|---:|---:|
| Intel | 3 | None | 1.50 (0.003) | 1.98 (0.003) | 2.95 (0.001) |
| Intel | 65,539 | None | 26,595 (388) | 2,030 (1.1) | 25,900 (4.7) |
| Intel | 65,539 | Middle | 13,771 (326) | 1,220 (29) | 12,900 (2.9) |
| Intel | 65,539 | Both ends | 0.90 (0.006) | 1.83 (0.001) | 2.16 (0.0002) |
| AMD | 3 | None | 1.26 (0.0005) | 1.83 (0.001) | 2.96 (0.001) |
| AMD | 65,539 | None | 24,250 (18) | 940 (15) | 37,000 (21) |
| AMD | 65,539 | Middle | 12,143 (1.3) | 556 (11) | 18,500 (24) |
| AMD | 65,539 | Both ends | 0.92 (0.00002) | 1.92 (0.001) | 1.29 (0.0005) |

Long matching runs benefited from native width on both CPUs. A first-byte
check before vector scanning still left a cost on short inputs in an AMD
trial. Use the explicit width only when substantial agreement is likely.

## C04 · Two extrema in one pass

`minmax_indices(values)` borrows a span and returns the first minimum
and the last maximum as a pair of indices. An empty span returns
`None`, a singleton returns (0, 0), and a constant sequence of length
n > 0 returns (0, n−1). Pass a strict weak ordering in place of the
default `<` as the second argument. For example, use a comparator with
an explicit NaN policy when ordinary floating-point order would fail.
No input changes, references escape, elements are copied or heap space
is used.

Use the simultaneous minimum and maximum algorithm of CLRS fourth
edition §9.1. Seed both indices from the first element for odd lengths,
or order the first pair with one comparison for even lengths. Process
the remaining elements in pairs. A tie directs the earlier element to
the low comparison and the later to the high comparison. Replace the
minimum only on strict improvement. Replace the maximum on improvement
or equivalence. After each pair the indices therefore satisfy both tie
rules for the whole visited prefix.

For n > 0 there are exactly ⌊3(n−1)/2⌋ comparisons, one per initial
even pair and three per subsequent pair. The comparison model lower
bound holds already for distinct elements. All but the minimum must
lose candidacy for minimum and all but the maximum for maximum. An
adversary can limit comparisons eliminating two candidates to the
⌊n/2⌋ meetings of two previously unseen elements by ranking previous
winners above unseen elements and previous losers below them. The
remaining comparisons each eliminate at most one candidate. This gives
2n−2−⌊n/2⌋ comparisons, matching the implementation. Time is Θ(n+1)
and scratch is O(1). The scalar pairing preserves the exact comparator
call budget for arbitrary borrowed records.

The pinned stdlib's pairwise `min` and `max` check values. Independent
scans from opposite ends check ties. Count every comparator call in
both orders over all 29,524 ternary words of lengths zero through nine,
plus extreme integers, long constant and nearly constant inputs and
a move-only record ordered by a projected group. The [external
trace](references.md#c04--extrema) checks both indices.

### Extrema measurements

Follow [the build and CPU protocol](horizon.md#verification-method)
and use the [four distributions](references.md#c04--extrema) at lengths
2, 17, 256, 4,099 and 65,539. The driver reuses one n-integer list,
checking both indices before timing. Each batch contains ⌊262144/n⌋
queries clamped to [4, 65536]. Median ns per query (MAD), seven batches
after two warmups. All 20 workload checksums agreed per host.

| CPU | Keys | n | Two scans | Pairwise | Boost |
|---|---|---:|---:|---:|---:|
| Intel | Tied | 2 | 0.786 (0.0002) | 0.891 (0.006) | 1.36 (0.045) |
| Intel | Tied | 65,539 | 31,965 (99) | 22,700 (31) | 38,800 (32) |
| Intel | Mixed | 65,539 | 30,695 (64) | 22,600 (21) | 83,600 (370) |
| AMD | Tied | 2 | 0.740 (0.0002) | 0.962 (0) | 1.85 (0.0003) |
| AMD | Tied | 65,539 | 42,396 (5.3) | 21,500 (5) | 42,300 (7.5) |
| AMD | Mixed | 65,539 | 44,705 (5) | 24,200 (7.5) | 51,800 (3,500) |

The two scans were cheaper at n = 2. A first pairwise implementation
branched to exchange the two candidate indices. On mixed keys it lost
to two scans. In a separate same-executable trial with the mixed
65,539-key case and 15 queries per batch, using complementary Boolean
offsets reduced the median from 220,057 (555) to 50,006 (61) ns on
Intel and from 49,168 (2,508) to 24,776 (461) ns on AMD. Ordered inputs
did not consistently benefit. Both versions use one ordering comparison
per pair and the same two comparisons against the running extrema.
