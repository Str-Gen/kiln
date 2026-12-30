# D93 · Min–max heap

[Example](../../examples/min_max_heap.mojo) · [Native contracts](../../tests/test_min_max_heap.mojo)

`MinMaxHeap[T]()` starts empty. `MinMaxHeap(values^)` takes a List and
arranges it bottom-up in O(n), sinking each internal node after its
subtrees. `insert`, `minimum`, `maximum`, `extract_min` and `extract_max`
are the textbook names for the operations below.
The optional second compile-time argument is a strict weak ordering
(default <). Keep it stable. Equal values are distinct and ties
are unstable. `push` consumes a value. `peek_min` and `peek_max`
lend read-only references. Finish borrows before mutation, moving
or dropping the owner. `pop_min` and `pop_max` transfer a value
out. All four endpoint operations raise on empty before mutation.

## Alternating levels

Use the complete binary tree representation of CLRS fourth
edition chapter 6. Every even-depth node is a minimum of its
subtree. Every odd-depth node is a maximum. Consequently the
root gives a minimum and the greater of its existing children
gives a maximum, using the root itself for a singleton.

A new leaf may violate the relation to its parent. In that case
swap first. The displaced parent already satisfies its ancestors
and has no descendants in the new position. In either case the
new key can now rise through grandparents on its own level type.
Each displaced ancestor still dominates its smaller subtree.

On deletion replace the selected endpoint by the last leaf.
A replacement under the root still respects the root. For a
minimum position choose the least among it, its children and
grandchildren. Deeper values cannot be smaller than their
minimum-level ancestor among the grandchildren. A child exchange
finishes because the old child dominated its descendants as a
maximum. After a grandchild exchange, swap the displaced value
with the intervening parent if too large. Continue at the
grandchild. This repairs the opposite level and leaves just one
possible violation. Reverse comparisons for a maximum position.

With unit-cost moves and comparisons, length and peeks cost O(1).
Both removals cost O(log(n+1)) worst case. Insertion takes
O(log(n+2)) amortized and O(n+1) worst case on growth. Scratch
is O(1), retained storage O(1+peak length). Require representable
List storage and successful allocation. No payload copies.

Tests compare all 9,841 ternary sequences through eight entries
and 3,072 seeded edits with sorted Lists. They check every
ancestor relation, alternating drains, reversed string ordering,
integer extrema and the maximum side against pinned BinaryHeap.
See [comparison](horizon.md#d93).
