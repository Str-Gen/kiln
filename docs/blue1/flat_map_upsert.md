# D10 · Sorted flat-map upsert

[Example](../../examples/flat_map_upsert.mojo) · [Native contracts](../../tests/test_flat_map_upsert.mojo)

`map.upsert_sorted(changes^)` takes an owned List of MapEntry rows in
nondecreasing key order. It returns the number of **new distinct keys**.
The result matches sequential `insert_or_assign` under the strict weak
ordering of [FlatMap](../flat-containers.md). Keep the original key
representative, or the first incoming representative for a new key.
Use the final value in each group. Destroy superseded values and unused
keys. Empty changes return zero unchanged. An empty map accepts any
sorted input. Release existing views or borrows before the call.

Check ordering and count new keys in a forward scan before changing
the map. Descending changes and a result too large for a representable
List allocation raise unchanged, consuming the input. Allocation failure
follows the stdlib. A nonempty successful batch replaces the old buffer.

A second scan works backwards, popping larger existing keys and gathering
each equal-key run of changes. Start with its final value, exchanging
only keys as the run is consumed, so the first representative wins.
If a stored key is equivalent, take it instead. Emit one entry and
continue with strictly smaller keys. Thus the output is strictly
descending until one final reversal. This is the two-way merge argument
from CLRS 4th ed., chapter 2, with equal-key reduction.

For n old entries and m changes time and element moves are O(n+m+1)
including the final reversal. Charge separately for comparisons and
destruction. Successful merging requests one result buffer of exactly
the final length, with O(1) scratch beyond inputs and output. All
pops are from the tail. No key or value copy is needed in the merge.
This scalar path supports arbitrary owners and comparisons.

## Review and evidence

Check every batch against a sorted snapshot of a Dict over 512 batches
(seed 1001, 0 to 66 changes). Descending final neighbors leave an old
String binding intact. For 1,024 stored keys plus 8,192 tagged changes
check all representatives, new count, zero element copies, a linear
comparison bound and exactly 2,048 output slots. A separate probe
exposed a divide by zero in the first capacity bound for zero-byte
entries. The corrected bound uses at least one byte for arithmetic so
that the count itself always fits. A regression uses two fieldless
types and one equivalence class. See the [sequential replay](horizon.md#d10).
