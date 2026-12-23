# D59 · Batch box relocation

[Example](../../examples/box_relocation.mojo) · [Native contracts](../../tests/test_box_relocation.mojo)

`tree.relocate(changes)` borrows a List of BoxMove[D] values.
Each specifies a live `id` and a valid closed replacement `box`.
The empty batch succeeds even on an empty [R-tree](../r-tree.md).
Order is immaterial. Reject unknown, negative, removed or repeated
IDs, even identical duplicate updates, and invalid geometry.
Every such error leaves the tree unchanged. Successful updates
copy only the new boxes. Record IDs, payloads, future ID state,
arena slots, free list and node membership remain unchanged.
Copies of earlier query results keep their prior geometry.

The scalar target for b nonempty changes on n records is
O(n(D+log(b+1))) worst-case time with O(b+h) indexing and
traversal storage at height h, plus temporary box storage.
Unchanged node membership makes batch position changes cheap
in payload copies. Large moves can damage locality and increase
later query work up to a full scan.

## Argument and review

The tree has no ID index. Validate all replacement boxes and
ID bounds, then stable-sort a temporary List of targets by ID.
Reject equal adjacent targets. Each target remembers its request
index and starts with an absent location. Traverse reachable
nodes, looking up each live ID in the targets with the pinned
`Span.binary_search_by`. All IDs are nonnegative, so signed
subtraction in its comparator cannot overflow. By ID uniqueness
a live target has one leaf and slot. Reject any remaining absent
target before the first write. This catches stale IDs below
the high-water mark, including IDs removed by clear.

For each verified location update both the leaf cover and the
box inside the record. Then visit each child before recomputing
its parent entry from the child's exact bounds. Induction on
level reestablishes all covers. No node is detached, inserted
or reallocated during this pass. It has no fallible operation.
Equal leaf depth and occupancy are unchanged. Copies or moves
of payloads are unnecessary even at ID exhaustion.

For b > 0 reject b > n or a target array beyond the signed
byte limit before allocating. Validation and writes take O(bD),
sorting O(b log(b+1)), lookup O(n log(b+1)), and refitting
O(nD). Total worst-case O(n(D+log(b+1))) with O(b+hD) extra
space including merge storage and recursion. Occupancy gives
logarithmic depth. Free slots are never scanned. An empty
batch takes O(1). The caller must provide allocatable storage.

Tests compare all slots, covers, payload IDs, the free list and
the next ID after rejected batches, including a bad final box.
The structural audit checks the copies inside records and exact
covers. Seed 5901 drives 96 batches at each of capacities 4, 7
and 16 with deletions and free-slot reuse. Compare closed-box
queries with scans and incremental rebuilds, and nearest ranks
with the rebuild in ascending original ID order. A counted
payload also checks zero copies when fresh IDs are exhausted.

See [comparison](horizon.md#d59).
