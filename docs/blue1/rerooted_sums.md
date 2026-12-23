# D98 · Rerooted subtree sums

[Example](../../examples/rerooted_sums.mojo) · [Native contracts](../../tests/test_rerooted_sums.mojo)

Pass two equal-length Lists to `RerootedSums(parents, values)`.
Length reports the vertex count. Roots use −1. Invalid parents,
cycles, mismatched lengths and unrepresentable buffers raise.
The empty index has no valid query. Construction, storage and
independent copy take O(n+1). The inputs can be released at once.

`query(vertex, root)` includes the vertex, requires both IDs in
one component and raises otherwise. No rerooting is persisted.
The result is a signed 128-bit scalar. Every prefix, range and
final sum uses at most n signed Int terms, so even Int.min values
fit the accumulator. The query takes O(1+log(n+1)) worst-case
time and O(1) space. No references escape.

## Why two ranges suffice

Store prefix sums in [heavy-first preorder](../tree-queries.md).
Each component and each ordinary subtree is contiguous. A query
at the new root reads the entire component. If the root lies
outside the vertex's old subtree, the parent edge is unchanged,
so that ordinary subtree suffices. Otherwise the new parent is
the child toward the root. Removing that child's old interval
leaves exactly the two outer portions of the component. Compute
each by prefix difference and add.

Jump from the root toward the vertex by chain heads. A direct
light child is its own head. Once both positions are in the same
chain, the heavy child follows the vertex immediately. A light
edge at least doubles the subtree size going up, so the number
of jumps is logarithmic.

The tests rebuild parents by undirected traversal for every root
of all increasing forests through six vertices. Powers of two
encode descendant sets without collisions. Signed limits, a
relabelled forest, bad IDs, snapshots and a 65,537-vertex path
and binary tree cover the remaining boundaries. The pinned
stdlib supplies List storage. No matching Boost operation was
identified.
