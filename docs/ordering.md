# Ordering and selection

[Source](../src/datastructures/ordering.mojo) ·
[example](../examples/ordering.mojo) ·
[tests](../tests/test_ordering.mojo) ·
[driver](../benchmarks/ordering.mojo)

Run `pixi run test-ordering` and `pixi run example-ordering`.
Follow the [verification protocol](horizon.md#verification-method).
Median ns per call (MAD), seven batches after two warmups on
CPU 3. Alternate two fixtures prepared before timing. Keep
results and validate before measurement. Memory figures exclude
allocator overhead. Assume constant-cost values and comparisons.

## C89 · Reusable signed radix sort

The existing [integer sort](integer-sort.md) handles 32-bit keys.
`SignedRadixScratch.sort` accepts signed 64-bit Int values or a
nonthrowing Int projection of movable records. Empty or singleton
input skips projection. Otherwise project once per record in
input order. Flip the sign bit to convert signed ordering to
unsigned. Retain the keys and two index tables without retaining
payloads or input references. The initial capacity is zero.
`reserve` checks 24n bytes before growth and rejects negative
capacities. Smaller requests preserve storage. Release discards
the three buffers. Moves, capacity queries, release and reserving
already available space cost O(1).

Use stable counting sort from low to high byte (CLRS fourth
edition, §8.2–8.3). Histogram totals give disjoint bucket
intervals. Scatter indices in their current order, so after
pass p they are sorted by the low p+1 bytes. Every pass is a
permutation. Destination i now needs the source at order[i].
Follow each cycle, swapping each needed source into the current
slot. The displaced initial value reaches the last destination.
Mark processed indices fixed. Each swap involves two distinct
live positions in that cycle. No record copies, at most n−1
swaps and no outstanding holes. Existing positions may change.
Time O(8(n+256)) with 256 counters plus the reusable arrays.

Test each byte pass against pinned stable sorting, signed
extremes, projection counts, ties, guarded spans, growing and
shrinking requests and movable-only tickets. [Boost.Sort](references.md#c89--signed-radix)
matched 699,200 AMD rows for keys and stable indices.

At n=65,539 the scratch retains 1,572,936 bytes. Fresh radix
beat Boost in 7/20 groups and pinned stable sorting in 8/20.
Reusing scratch beat fresh allocation in 12/20. On sorted
input the full eight passes were expensive relative to Boost.
Intel is pending.

| Fixture | AMD native | AMD Boost |
|---|---:|---:|
| Random | 1.38e+06 (2e+03) | 2.63e+06 (1.8e+03) |
| Ties | 9.71e+05 (2.4e+03) | 1e+06 (4.6e+03) |
| Extremes | 9.82e+05 (1.6e+03) | 4.57e+05 (2.3e+03) |
| Sorted | 5.3e+05 (1.5e+03) | 1.75e+04 (15) |

## C90 · Inversion counts

`count_inversions(data[,less],limit=...)` returns a UInt64 count
and original indices in stable sorted order. Default to ascending
strict weak order and the full UInt64 range. Empty gives zero
and no indices. Keep the input unchanged without copying elements.
Reject unrepresentable buffers or excessive counts without a
partial result.

Merge adjacent runs of doubling size as in CLRS fourth edition,
§2.3. If the next right value strictly precedes the left head
it precedes every remaining left value. Add that remaining
length after checking against limit minus total. Otherwise take
the left head, preserving ties. Every inverted pair contributes
at its first common merge. Two index arrays use 16n bytes, one
retained as the result. Their size check also bounds doubled
run arithmetic. At most n comparisons per level imply
O(1+n log(n+1)) work.

Check all pairs on 29,524 ternary words through length nine,
including exact and smaller limits, stable index order against
pinned sorting, descending strings and 65,539 ascending and
descending integers. [Boost.Range](references.md#c90--inversions)
matched all 699,200 AMD count and index rows.

At 4,097 elements the merge won all four groups. It won
13/20 overall. Small inputs can favor enumeration. Intel
verification is pending.

| Fixture | AMD native | AMD all pairs and sort |
|---|---:|---:|
| Random | 2.53e+05 (7.3e+02) | 2.53e+06 (3.8e+03) |
| Ties | 1.74e+05 (3e+03) | 2.52e+06 (3.9e+03) |
| Descending | 9.59e+04 (2.3e+02) | 2.48e+06 (5.7e+02) |
| Ascending | 1.05e+05 (3.6e+02) | 2.47e+06 (2.6e+02) |

## C91 · Several stable ranks

`select_rank_indices(data,ranks[,less])` returns the original
index at each requested zero-based rank, in request order and
with repetitions. Resolve equivalent values by original index.
Check all ranks before comparing. Report `invalid_rank(i)` at
the first bad request, including any rank on empty data. Empty
requests return immediately. Neither input changes. No values
are copied or borrowed beyond the call.

Stable-sort a copy of q requests, compact duplicates and choose
the median distinct requested rank. Apply the existing scalar
[selector](selection.md) to the current interval of indices.
It spends at most four interval lengths on heuristic partition
scans before falling back to groups of five (CLRS fourth edition,
§9.3). The selected index is final and the remaining ranks
belong to disjoint left and right intervals. Recurse only into
requested sides. Gather by original rank requests into the same
q slots. Each level processes at most n positions. With u unique
requests, cost O(1+q log(q+1)+n log(u+1)) worst case, O(n+q)
storage and logarithmic stack depth.

Test against pinned stable sorting through 65,539 elements and
compare duplicate and scrambled requests, ties, reverse string
order, bad ranks and exact comparator counts before and after
adding 4,096 identical requests. [Boost.Range](references.md#c91--several-ranks)
matched 1,260 AMD index and value pairs.

At 65,539 elements, the largest gain was for a few ranks.
Selection won 7/15 groups. Sorting the requests can cost more
than sorting a short input. Intel verification is pending.

| Fixture | AMD native | AMD full sort |
|---|---:|---:|
| Five requests | 1.02e+06 (5.7e+03) | 3.34e+06 (1.7e+03) |
| 65 requests | 2.36e+06 (1.4e+04) | 3.34e+06 (2.5e+03) |
| 65 requests with ties | 2.48e+06 (1.7e+03) | 2.52e+06 (8.9e+02) |
