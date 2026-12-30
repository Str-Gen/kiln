# Scapegoat tree

`ScapegoatTree[T]` is a scalar owning ordered set with read-only lookup and
partial rebuilding. It extends the BST foundation in CLRS, *Introduction to
Algorithms*, fourth edition, Chapter 12, using §16.3's potential-method framework
for amortized analysis. Scapegoat rebuilding is an extension of that curriculum,
not a claim that CLRS presents this algorithm. The external implementation
reference is [Boost.Intrusive sgtree](references.md#boostintrusive-scapegoat-tree).

## Contract

`T: Copyable & Deinitable & Comparable` must provide a stable strict weak ordering
through `<`. Two keys are equivalent when neither precedes the other, even if
`==` compares additional fields. NaNs and changes to ordering-relevant external
state violate this precondition. Inserting an equivalent key preserves the
original key and topology. Comparisons, copies, moves and destruction are
assumed constant-time below; account separately for expensive keys.

| Operation | Behavior | Time |
|---|---|---|
| `ScapegoatTree[T]()` | Construct empty | O(1) |
| `len(tree)` | Unique key count | O(1) |
| `key in tree` | Borrow key; read-only membership; False if empty | O(log(n+1)) worst case |
| `tree.insert(key)` | Consume key; True iff inserted; duplicates retain the original | O(log(n+1)) amortized, O(n+1) worst case |
| `tree.remove(key)` | Borrow key; True iff removed; absent/empty is a no-op | O(log(n+1)) amortized, O(n+1) worst case |
| `tree.minimum()`, `maximum()` | Read-only owned copy; Error if empty | O(log(n+1)) worst case |
| `successor(key)`, `predecessor(key)` | Owned copy of the nearest strictly greater or smaller key, or None; key need not be stored | O(log(n+1)) worst case |
| `search(key)`, `delete(key)` | Textbook names for `in` and `remove` | Same as those |
| `tree.to_list()` | Independent sorted snapshot; empty list if empty | O(n) time/output, O(1) extra space |
| `tree.copy()` | Independent keys, topology and rebuild counter | O(n) time/storage |
| `tree^` | Transfer ownership | O(1) |
| `tree.clear()` | Destroy all keys, release capacity, reset counter | O(n+1) |

Pass `.copy()` or `^` when inserting a non-implicitly-copyable value. Returned
values are copies; snapshot edits do not affect the tree. No handles, iterators
or views escape, so mutations invalidate no public references. The tree has no
internal synchronization. Unlike SplayTree, reads do not change its topology.

The balance setting is fixed at alpha=1/sqrt(2). Runtime or compile-time tuning
is not exposed in this first implementation. The fixed setting permits an
exact integer height test, consistent with Boost's `floating_point<false>`
configuration. There is no floating-point rounding at rebuild boundaries.

## Representation and invariants

A dense owning stdlib List stores keys and parent/left/right indices; -1 means
no link. Nodes have no stored size, color or balance factor. Each live node is
reachable exactly once; links agree in both directions; the root has no parent;
every left subtree strictly precedes its root and every right subtree follows it.

The tree also stores q, the maximum live size since its last whole-tree rebuild
or clear. For nonempty trees, `n <= q` and `n >= floor(3q/4)`. Empty trees reset
q to zero. Define `H(q) = floor(log2(q*q)) = floor(2 log2(q))` for q>0, with
root depth zero. Tree height is at most H(q). Because q < 4(n+1)/3, this is
O(log(n+1)), including after deletions.

The implementation widens q to scalar UInt128 **before** squaring, then takes
`bit_width(q*q)-1`. Positive 64-bit Int values square without overflow in this
type. This is constant word work, not a loop computing logarithms per ancestor.
The deletion threshold is `(q//4)*3 + ((q%4)*3)//4`, avoiding overflow in 3q.
The supported Pixi target is Linux x86-64 with Mojo 1.1.0. UInt128 is scalar
integer bookkeeping, not a vectorized data-structure implementation.

Live storage is O(n); allocated List capacity may retain the historical peak
until clear, even after a whole-tree rebuild. Rebuilding relinks nodes without
moving or copying keys and uses O(s) temporary indices for a subtree of size s.
Collecting sorted indices is iterative. Median reconstruction recurses on
halved index intervals, using O(log(s+1)) stack regardless of the old shape.
Search, size counting, snapshots, copying and destruction are iterative.

## Correctness and complexity arguments

Insertion first performs ordinary BST insertion at a missing child. If the new
leaf's depth exceeds H(q), ascend from that leaf, accumulating subtree sizes
by traversing only each ancestor's disjoint sibling subtree. Select the first
ancestor whose distance d to the leaf exceeds H(s), where s is its subtree
size. An ancestor exists: at the root, the triggering depth exceeds H(q),
and H(n) <= H(q).

Collect this subtree's indices in sorted order and recursively choose the upper
median of each interval. Each left/right partition therefore preserves strict
ordering and differs in size by at most one. Repair the external parent link
(or root); keys stay in their original slots. The rebuilt subtree has height
floor(log2(s)), strictly below d. Before insertion every old path was within
H(q); only the inserted leaf could exceed it, by at most one. The rebuilt
subtree's deepest path is now shorter than that leaf's old path, restoring the
height bound globally. A whole-tree rebuild also resets q=n.

Finding the scapegoat costs O(s): sibling traversals are disjoint and their sizes
sum to s minus the ancestor path. Packing and median reconstruction are also
O(s). For the amortized bound, the selected ancestor has a child c on the leaf
path satisfying `d-1 <= 2 log2(c)` but `d > 2 log2(s)`. Consequently
`c > s/sqrt(2)`: it is weight-unbalanced by a constant fraction. Consider the
potential sum over nodes of `max(abs(left_size-right_size)-1, 0)`. A single
insertion or physical deletion changes this potential by O(log(n+1)) along its
ancestor path. Rebuilding a scapegoat resets all its subtree imbalances to zero
and drops potential by Omega(s), paying for size counting and reconstruction.
There is no per-node size metadata; these sizes are for the proof.

Deletion uses the usual successor-key replacement for two children, then
unlinks a node with at most one child. This preserves ordering and cannot
increase height. The final arena node fills the hole; repair its incoming link
and its children's parent links in O(1). If n drops **strictly below**
floor(3q/4), rebuild the entire surviving tree and reset q=n. At least a constant
fraction of q net deletions separates such a shrink rebuild from the event
establishing q; constant credits per deletion pay for its O(n) cost. q may
increase as insertions establish new peaks. Emptying the tree simply resets q.

These potential and deletion-credit arguments give O(log(n+1)) amortized update
cost, while an individual rebuild can cost O(n). From empty, m updates with
maximum size N cost O(m log(N+1)). A sequence starting from an existing or copied
shape includes its initial potential (at most O(n log(n+1))) and deletion
credits; the actual copy still costs O(n). List doubling adds amortized O(1)
append cost and occasional O(n) allocation/moves. Last-slot pop does not shrink
the buffer or shift nodes. Lookup and extrema traverse a height-bounded path.
Snapshot traversal crosses every edge a bounded number of times, so it is O(n)
without a recursive walk.

## Standard-library overlap and validation

Inspected Modular revision `c6fa49f712fe15c99d0461ad2baaf2a15cbc58ce`
(`mojo/v1.1.0`), files `Mojo/stdlib/std/collections/__init__.mojo`,
`collections/list.mojo`, and `bit/bit.mojo`. Collection exports include hash
Set/Dict and owning List but no scapegoat set. The specialized interval tree
has a different contract. This is a bounded inventory check. List supplies
ownership and geometric growth; `std.bit.bit_width` supplies the integer height
calculation. Inspection copies retain Apache 2.0 with LLVM Exceptions notices.
The [metaprogramming manual](https://mojolang.org/docs/manual/metaprogramming/)
and [conceptual article](https://www.modular.com/blog/metaprogramming) inform the
generic interface; Mojo 1.1.0 (`8189361e`) validates the actual syntax.

Eleven native tests include all 576 four-key insertion/deletion permutation
pairs, 3,000 deterministic operations against a Boolean membership model,
ascending/descending and alternating-extreme workloads, repeated shrink/regrow
cycles, exact deletion-threshold equality and crossing, integer height thresholds
through Int.MAX, empty/singleton cases, owned records, strings, ordering
equivalence distinct from equality, copy/move/clear and independent snapshots.
Structural audits independently check reachability, reciprocal links, globally
sorted contents, q bounds, and `2**depth <= q*q`; query tests verify that reads,
duplicate insertions and absent deletions preserve topology. Owned-key tests
force both partial and whole-tree rebuilds.

Run `pixi run test-scapegoat-tree` and `pixi run example-scapegoat-tree`;
both are integrated into aggregate tasks. The pinned Boost comparison matched
3,335 operations; see [protocol and evidence](references.md#boostintrusive-scapegoat-tree).
No speedup, timing or comparative memory-efficiency claim is made.
