# F181–F184 · Bounded construction

[API](../sequence-builder.md) · [Reference cases](../references.md#boostassign-bounded-construction) · [Driver](../../benchmarks/sequence_builder.mojo)

## Ownership and bounds

Store one list and a checked bound. Testing each count against the
remaining space before addition prevents a signed wrap. Consult an
iterator's lower bound only for reservation. The loop checks room
before each pull. This preserves the next unread element for another
consumer, even with a stateful generator.

The standard library handles the storage, resizing, span copies,
owned list iterator and fixed-array initialization. A first generated
batch can use `List(fill_with=...)` directly. Repeated batches reserve
geometrically within the logical limit before appending. Finishing
as an array checks length once and feeds the consuming iterator to
`Array(fill_with=...)`. No element requires default construction.
The builder adds the common bound, advancement policy and exact
extent check to these standard operations.

## Comparisons

All 645,499 fields across 8,192 cases matched Boost.Assign and
explicit integer sequences. The reference receives the fitting
prefix chosen by the size model. Kiln receives the entire cursor.
Boost checks excessive length for an array and pads short arrays
with default values. Kiln requires an exact fit, including for a
zero-length array.

Tests include deep copies of nested lists, exact callback counts,
resuming a partially consumed cursor, destruction on both array
mismatches and transfer of move-only payloads. The compiler rejected
repetition of a move-only value, mismatched source and generator
types, and a second use after consuming the builder.

## Timing

The driver measures construction, consumption of the first and last
element and destruction at 1, 17, 65, 257 and 4,096 elements.
Generation produces 17i + 5. Range inputs are prebuilt. The baseline
constructs a filled list, generates into a reserved list, copies a
whole list or constructs a filled array directly. The fixed builder
case includes the intermediate dynamic sequence.

Median nanoseconds for 4,096 values, AMD Threadripper PRO 9955WX,
CPU 3. Three runs, two warmups and seven timed batches per run.
All 2,205 timed checksums agreed across the reference, direct
operations and both builder versions. The final rerun followed the
concurrent build checks to reduce timing interference.

| Operation | Boost.Assign | Direct Mojo | First builder | Final builder |
|---|---:|---:|---:|---:|
| Repeat | 1,385 | 811 | 826 | 809 |
| Generate | 1,460 | 849 | 1,312 | 808 |
| Extend | 2,030 | 313 | 3,480 | 3,067 by cursor, 316 by span |
| Finish as array | 3,298 | 135 | 1,628 | 1,592 |

Direct array initialization is preferable when the extent and values
are already known. Borrowed spans let standard bulk copying avoid
the per-element exhaustion check. The cursor path also supports
move-only streams and leaves unconsumed values in the source.
