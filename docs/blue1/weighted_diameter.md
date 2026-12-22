# D101 · Maximum-weight path in a forest

[Example](../../examples/weighted_diameter.mojo) · [Native contracts](../../tests/test_weighted_diameter.mojo)

Call `weighted_diameter(parents, weights)` with one signed Int
per vertex, the weight of the edge to its parent. Require zero
for roots (−1). Reject invalid parents, cycles, unequal lengths
and oversized buffers. Empty gives None. The owned `TreeDiameter`
stores the smallest sorted endpoint pair `first, second` among
maximizers and the exact signed 128-bit `weight`. Follow parents
to the common ancestor to recover the edges. A singleton is a
valid zero-edge path, so all-negative forests return (0,0) with
weight zero. No path crosses components.

Traverse the [validated preorder](../tree-queries.md) backwards.
Each vertex starts with the empty arm ending at itself. At a
child's completion, add the parent edge to its best arm. Pair
that candidate with the best arm among the parent's already
processed children or the parent itself. Only then update the
parent. Each such pair is a simple path. Every nontrivial optimal
path has a highest vertex, where its last processed child arm
is compared with a best compatible arm. This handles negative
bridges that make two independent sweeps insufficient. For equal
weight, reducing either endpoint cannot increase the sorted pair
lexicographically. Keep the smaller tip even for zero gains.

A path contains fewer than n Int edges. Widen before addition
so every intermediate fits. O(n+1) worst time and auxiliary space,
iterative and input-preserving. Tests walk every path on all
increasing forests through six vertices with weights −1, 0, 1.
Also check relabelled stars, signed limits, malformed inputs
and a 65,537-vertex path. The pinned stdlib supplies List.
See [comparison](horizon.md#d101).
