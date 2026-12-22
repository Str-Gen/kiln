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
