# F173–F176 · Borrowed ranges

[API](../borrowed.md) · [Reference cases](../references.md#boostrange-joins-and-projections) · [Driver](../../benchmarks/borrowed.mojo)

## Position and lifetime

Let n be the left length. A window [i, j) maps to
[min(i,n), min(j,n)) on the left and
[max(0,i−n), max(0,j−n)) on the right. Their lengths sum to j−i.
Each part can be empty, so a bulk consumer can process both without
a special case. A reference from the joined view carries both origins.

A nonempty strided window starts at the old first physical offset
plus i times the signed stride. That position was already in range.
The empty case keeps the old first offset, avoiding a potentially
overflowing multiplication by a one-past-end logical index.

A projected cursor advances over the pairs and lends exactly one
field per step. The field type, mutability and position are known
at compile time. The copyable iterator interface constrains only the
chosen field. A noncopyable companion never needs to move.

## Verification

Boost and Kiln agreed on 982,870 joined updates, 35,811 slice values
and 1,048,210 key and value fields in 8,192 records. Entire outputs
were byte-identical. Native comparisons check `std.iter.chain` over
400 pairs of input lengths. Other tests cover every window on a small
join and multiple strides in both directions, including `Int.max`,
checked index failures, repeated mutable cells, packed slice reads
and move-only fields.

Seven negative probes rejected mutable access through keys, immutable
values, mixed joins and read-only segments, as well as use after
resizing either joined source or the value projection's owner.

## Timing

Median microseconds per traversal on AMD Threadripper PRO 9955WX
CPU 3. Use a source length of 65,539. The slice visits the last
three quarters of a reversed stride-two view. Other operations
consume that full length. The sum of observed values is retained.
All 1,365 checksums agreed across five lengths, three runs and
seven timed samples per run after two warmup batches.

| Operation | Boost | First | Final |
|---|---:|---:|---:|
| Joined iteration | 12.08 | 18.96 | 17.66 |
| Joined segments | 12.08 | — | 12.15 |
| Reversed window | 4.57 | 4.82 | 4.66 |
| Keys | 6.50 | 14.39 | 12.17 |
| Values | 6.43 | 14.26 | 12.36 |

The two join rows compare with the same Boost join loop. Returning
the spans allows separate contiguous reductions. A second attempt
to branch on the left length before checking for exhaustion slowed
ordinary iteration. Keep the original cursor order. Inlining the
projection cursor helped both fields. Boost still led those cases.
