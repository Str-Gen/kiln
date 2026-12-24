# Streaming algorithms

Run `pixi run test-streaming` or `pixi run example-streaming`.
See [source](../src/datastructures/streaming.mojo), [tests](../tests/test_streaming.mojo),
[example](../examples/streaming.mojo) and [driver](../benchmarks/streaming.mojo).
Use the [verification protocol](horizon.md#verification-method). Report median
ns per call (MAD), seven repetitions after two warmup batches, CPU 3.
All spans may be empty and require only scalar alignment. Input spans
are borrowed and remain valid. Equal-length rules are checked before
any callback, scan or write. All payload counts omit descriptors,
allocator rounding and caller-owned data.

## C57 · Segmented inclusive scan

`segmented_inclusive_scan[M, width](values, flags, initial)` takes
equal-length spans and an optional seed, defaulting to the monoid
identity. A nonzero UInt8 starts a new segment **at** that element.
The first value starts one regardless of its flag. Own one result
per input, none on empty. Mismatch raises `StreamError.length_mismatch()`.
Supply a pure associative monoid with independent copy semantics
and representable seeded prefixes. Only `IntSum` uses vector widths
above one. Width defaults to one and must be a positive power of two.

The scalar accumulator is the left fold from the most recent start
through the previous value. Reset before combining, then copy the
new fold to output. This preserves order for strings and other
noncommutative operations. The pinned stdlib supplies List, Span,
sort and SIMD shifts, with no corresponding segmented scan in the
algorithm or iterator modules. Compare ordinary scans to Kiln's
`inclusive_scan` when no flags are set and maxima to sorted copies
of each segment prefix.

For each full vector block, a lane summarizes a suffix ending there.
Initially it holds one value and one flag. After each doubling step,
the flag is the bitwise OR across the doubled window, clipped at the
block start. The value sums from the last reset in the window, or
the whole window if absent. This follows by adding the preceding
window only when the nearer one has no reset. Once the window spans
the block, add the seed if a reset is present, otherwise the incoming
carry. Broadcast the final lane as the next carry. Blocks with zero
flags use plain prefix addition. All-reset blocks need only the seed.
Unsigned intermediate arithmetic preserves the low Int bits even
when a partial sum overflows before adding the seed. The contract
ensures the low bits decode the desired result. Full blocks and a
scalar tail initialize each owned output slot once.

At fixed width and constant-cost values time is O(n+1), output
O(n) and scratch O(1). The integer variant owns 8n payload bytes,
uses O(w) scratch lanes and takes O(log w) vector steps per mixed
block of w elements. A string result can require quadratic total
bytes. Pinned tests use an independent backward search and fresh
fold per prefix on all 8,191 flag masks through length 12. They
cover widths 1, 2, 4, 8 and 16, offsets and tails through length
127, distinct flag bits, extreme signed operands, empty input,
length mismatch and independent owned strings.

[Compare each segment](references.md#c57--segmented-prefixes)
and time result allocation, scan and release. Each driver validates
all outputs on both offsets against an independent streaming fold,
including the largest case. The four schedules have no resets, all
resets, periodic resets and irregular resets. The external adapter
must identify segment boundaries.

AMD matched all 657,801 trace lines. Scalar had the lower median
in 17 of 28 paired groups. For widths 2, 4, 8 and 16 the vector
path beat scalar in 9, 15, 20 and 21 groups respectively. Width 16
took 191,000 (1,400) on the largest irregular fixture, while width
2 took 1,120,000. For a single unflagged element width 16 took
18.3 (0.047). The scalar path remains the default.

| Fixture | AMD scalar | AMD Boost |
|---|---:|---:|
| No resets, 1 | 16.9 (0.025) | 7.87 (0.0073) |
| No resets, 1,048,579 | 4.08e+05 (4.7e+02) | 5.26e+05 (3.3e+02) |
| All, 1,048,579 | 3.91e+05 (1.7e+02) | 9.1e+05 (1.8e+03) |
| Irregular, 1,048,579 | 3.9e+05 (2.2e+02) | 1.33e+06 (4.8e+02) |

## C58 · Paired transform and reduction

`transform_reduce(left, right, initial, transform, combine)` takes
ownership of the initial accumulator. For i in increasing order it
calls `transform(left[i], right[i])`, then `combine(accumulator, term)`.
Both callbacks borrow arguments and return owned values. They can
use distinct element, term and accumulator types. They must be
non-raising, with valid arithmetic and compatible captures. The
pinned compiler enforces exclusive mutable access to captures.
The library neither copies input elements nor retains references.
On a length mismatch, raise `StreamError.length_mismatch()` before
either callback. Empty returns the initial value unchanged.

After k pairs, the accumulator is exactly the left fold of the
first k transformed terms, since each step substitutes the next
term once. No associativity is required. Compared with collecting
a mapped zip, this avoids the temporary list and interleaves calls.
The length check rejects a mismatch before pinned `zip` would truncate.
Time is O(n+1) and scratch O(1) with constant-cost values and
operations. A callback repeatedly copying a growing string costs
more. Tests use materialized terms from `zip` at 258 lengths,
a shared call log, different operand types, noncommutative string
operations and both early exits.

### Floating-point order

`dot_product[width](a,b,initial)` specializes this operation on
binary64. The seed defaults to zero. Width one uses the ordered
fold, with a product then an addition rounded separately under
`--fp-mode contract=off`. NaNs, infinities and overflow follow
ordinary floating-point operations. No tolerance or validation
is applied. Both spans can refer to the same input.

Explicit power-of-two widths w>1 accumulate all complete blocks in
w zeroed lanes. After k blocks lane j is the rounded sum of products
at indices j, w+j, …, (k−1)w+j. Add lanes to the seed in lane
order, then append remaining products in order. With no complete
blocks skip the lane fold entirely, preserving even an empty −0 seed.
Time is O(n+1), scratch O(w) and each input is loaded once.
Every load is in bounds on scalar-aligned subspans. The tests
compare bits to materialized products and independent strided
loops for 259 lengths at five widths. They include a product tie
which would change under contraction.

For [1e16, 1, −1e16, 1] dotted with ones, the ordered result is
1, width two gives 2 and width four gives 1. Severe cancellation
can give unbounded relative error. On the [1,025 non-dyadic
fixtures](references.md#c58--paired-transform-reduce), the following
drift is relative to the **ordered result**, with scaled difference
defined as absolute difference divided by max(1, |ordered|).
These are observed discrepancies, without an accuracy ranking.

| Width | Different numeric values | Max absolute, rounded up | Max scaled, rounded up |
|---:|---:|---:|---:|
| 2 | 946 | 1.34×10⁻⁵ | 4.64×10⁻¹³ |
| 4 | 922 | 1.24×10⁻⁵ | 6.49×10⁻¹³ |
| 8 | 905 | 1.44×10⁻⁵ | 5.15×10⁻¹³ |
| 16 | 883 | 1.34×10⁻⁵ | 6.43×10⁻¹³ |

Time only exact dyadic workloads, including an explicit native
materialization with 8n bytes of temporary products and the same
ordered fold. All paths check complete answers before timing. Each
scaled partial has magnitude at most 384+16,384n, below 2⁵³.

On AMD the external trace matched all 6,240 rows. Ordered
reduction beat the native temporary at all seven sizes and the
external adapter at 4,095 and 65,539. The two latter margins
are small. Width 16 lost to ordered reduction at n=1 and 7
and had lower medians for the remaining five sizes. At 1,048,579
it took 102,000 (660) versus 753,000 (710) with temporary storage.
Keep width one for ordered semantics.

| Fixture | AMD ordered | AMD Boost |
|---|---:|---:|
| 7 | 3.96 (0.0049) | 1.68 (0) |
| 65,539 | 2.44e+04 (49) | 2.46e+04 (82) |
| 1,048,579 | 4e+05 (4.5e+02) | 3.95e+05 (5.1e+02) |

## C59 · Bounded mask compaction

Call `compact_masked[width](values, flags, output, start)` with
initialized, disjoint mutable output. Check equal input lengths
first, then start in [0,n] (default zero). Raise
`StreamError.length_mismatch()` or `invalid_start()` before
writing. Select each nonzero UInt8 flag. The result is
`(next, written)` with next the **first selected input that
would not fit**, or n. Resume on the same input and flags from
next. Empty input yields (0,0). Even when capacity is zero the
cursor skips zeros. An unchanged cursor with more work requires
a nonempty destination to make progress.

Invariant before each decision is that the written prefix owns exactly
the selected values from start up to but excluding the cursor,
in input order. A zero flag extends that interval without a write.
Each nonzero flag either stops the call before that element or
overwrites the next slot with one value copy. Unused slots and
both inputs stay unchanged. No resize or reference escapes.
References to replaced **contents** expire. Copy semantics for
nested references follow the element type.

With mask width 8, 16, 32 or 64, load complete blocks at the
current cursor. On an all-selected block with capacity, copy the
whole interval in order. Otherwise use stdlib `pack_bits` on
nonzero lanes. Each low set bit found by `count_trailing_zeros`
is the next selected lane. Clear only that bit. A scalar tail
uses the width-one rule. Time is O(1+n−start) worst case and
scratch is O(1) at fixed width and constant copy/destruction cost.
Exactly written copies replace as many old values. Block reads
may inspect up to w−1 flags beyond a stopping point. Repeated
positive-capacity calls process n inputs in O(n+1) total at fixed w.

Test `filter` on indices, guards, exact stopping point and a second
call on all masks of length 0 through 10 and capacities 0 through
n+1, with all five widths. Also check 259 offset and tail lengths,
eight capacities, opaque strings, invalid requests and copy/drop
counts through mixed blocks. Separate compiler probes reject
aliased output and invalid width.

[Measure](references.md#c59--copying-selected-elements) compaction
into reused n-slot storage and a second native pass with successive
windows of at most 31 slots. Check all values and counts before
timing. Output payload for k Int values is 8k bytes. Reading a
flag does not require copying an unselected element.

AMD matched 481,399 trace rows, including partial outputs. Scalar
had lower medians than the external adapter in four of 35 groups.
Widths 8, 16, 32 and 64 beat the native scalar median in 26, 26,
26 and 21 groups respectively. At n=1,048,579 with half selected,
width 32 took 435,000 (200). With 31-slot windows it took
424,000 (190) versus scalar 2,850,000 (240). Across those
windowed groups width 32 won 21, lost 13 and tied once.
These results include copy assignment of Int, with little
predictive value for costly user-defined copies.

| Fixture | AMD scalar | AMD Boost |
|---|---:|---:|
| None, 7 | 7.21 (0.0027) | 2.5 (0.00024) |
| All, 1,048,579 | 4.67e+05 (2.3e+02) | 4.06e+05 (2.8e+02) |
| Random, 1,048,579 | 1.01e+06 (3.8e+02) | 1.11e+06 (3.8e+02) |
| Half, 1,048,579 | 2.75e+06 (9.3e+03) | 3.07e+06 (7.5e+03) |

## C60 · Reusable byte membership

Build `ByteSet(needles)` from any m bytes in O(m+1) time with
constant scratch. It owns 32 inline table bytes and an Int count.
No allocation or retained borrow. Copy and move are constant time.
As in direct addressing (CLRS fourth edition §11.1), each byte
has a unique position. For b, use table byte b mod 32 and bit
⌊b/32⌋. Only a clear-to-set transition increments the count.
Thus `len` is the distinct count including zero for an empty set,
and `b in query` tests exactly that position. Both take O(1).

Use `query.matches[width](block)` to classify a UInt8 SIMD value
without allocating or mutating. At widths 1, 8, 16, 32 or 64 each
Boolean lane equals scalar membership. The empty set gives all
false. This takes constant work for fixed width. The same operation
serves [character tokenization](tokenization.md#retained-and-dropped-separators)
and the full groups in the following search. The table is one
32-byte SIMD value. Its two 16-byte halves require no pointer load.

`query.find_first[width](data, start)` returns the first matching
index at or after start as `Optional[Int]`. Start defaults to 0.
Require 0≤start≤n, otherwise raise `StreamError.invalid_start()`
even when the set is empty. No match, empty suffix and empty set
all return `None`. Results are byte positions. No input changes,
resizing or retained references. Worst-case O(1+n−start) time and
O(1) scratch with fixed widths.

The scalar default tests each byte. At widths 8, 16, 32 and 64,
the low nibble selects one byte from each half of the same table,
bit 4 selects the half, and the top three bits select a one-hot
mask. All dynamic shuffle indices are in range. This path depends
on the pinned stdlib's private `SIMD._dynamic_shuffle` operation.
Recheck its contract on upgrades. Only full blocks are loaded,
starting at any byte offset. The lowest set bit of a packed hit
mask gives the earliest match in the first nonempty block.
Finish any tail in scalar order. The algorithm may read up to
w−1 bytes beyond a hit while staying within the span.

Compare the table to pinned `Set[UInt8]`, all 65,536 singleton
membership pairs, singleton first positions at every start via
`List.try_index`, and nested scans on offset windows at 322 lengths
for sixteen input sizes through 512. Test first and last lanes,
NUL, byte 255, source mutation, duplicates and invalid starts.

[Time](references.md#c60--finding-any-byte) a fresh build,
a reused lookup and lookup including rebuilding separately.
Compare complete positions to list membership before timing.
The external range search takes the original needles directly.

AMD matched 131,901 trace rows. Scalar beat direct external
search in five of 30 groups. Medians were lower with a reused
table than with a rebuilt table in all 30, though the differences
on long misses are small relative to spread. Constructing sets of
1 and 64 needles took 3.89 (0.0024) and 37.1 (0.0073). Each
explicit width had a lower median than scalar in these groups,
including some trials too short to enter a vector loop. Such
differences include compiler layout effects. Width 64 took
611 (3.3) on the largest absent-32 case, but 13.9 (0.0098)
on the largest first-64 case where direct search took 7.03.
Keep the portable scalar default.

| Fixture | AMD scalar | AMD Boost |
|---|---:|---:|
| Absent 1, n=1 | 16.2 (0.0046) | 1.12 (0) |
| Absent 1, n=65,539 | 1.94e+05 (70) | 3.64e+04 (51) |
| Absent 32, n=65,539 | 1.94e+05 (53) | 4.01e+05 (2.5e+02) |
| First 64, n=65,539 | 16.3 (0.015) | 7.03 (0.0024) |

## Intel verification

The shared Intel machine completed the archived C57–C60 inputs
under the CPU lock. The component and sanitizer runs passed.
The full C60 command passed 609 tests plus the three additional
runners. The Intel trace files matched their AMD counterparts
for all four assignments, including the floating-point pilot.

| ID | Trace rows | Scalar faster than Boost | Selected native comparison |
|---|---:|---:|---|
| C57 | 657,801 | 23/28 | Width 16 beat scalar in 27/28 |
| C58 | 6,240 | 0/7 | Width 8 beat ordered scalar in 6/7 |
| C59 | 481,399 | 16/35 | Width 16 beat scalar in 25/35 |
| C60 | 131,901 | 5/30 | Width 16 beat scalar in 30/30 |

On the 1,048,579-element irregular C57 fixture, scalar on
Intel took 413,618 (253) ns and width 16 took 982,300 (10,928).
Width 16 won the corresponding AMD fixture. This reversal and
C58's different reduction order both matter when selecting
a width. C60 scalar reuse beat rebuilding in 29 of 30 groups.
