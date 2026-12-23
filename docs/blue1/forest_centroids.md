# D102 · Centroids of all forest components

[Example](../../examples/forest_centroids.mojo) · [Native contracts](../../tests/test_forest_centroids.mojo)

`forest_centroids(parents)` returns a detached List of original
IDs, increasing across all components. Each component contributes
every vertex whose removal leaves no piece larger than half the
component. A singleton qualifies and an even path has two central
vertices. Empty input gives an empty List. Roots use −1. Invalid
parents, cycles and unrepresentable buffers raise. No input change.

[RootedForest](../tree-queries.md) validates and computes component
roots and subtree sizes iteratively. Accumulate the largest child
subtree size for each parent in one pass. Removing v leaves exactly
those child pieces and one piece outside the subtree, of size
component size minus subtree size. Test the maximum against half
rounded down, avoiding multiplication. In a tree, walking toward
an oversized neighbor piece strictly decreases that oversized
size until none remains. This proves existence and the half-size
bound used by [centroid decomposition](centroid_marks.md).

Construction and both passes together take O(n+1) worst time
and space. The native tests remove every vertex and count pieces
by direct traversal on increasing forests through seven vertices
and a relabelled forest. Also check isolated vertices, even paths,
stars and cycles. The pinned stdlib supplies List.
See [comparison](horizon.md#d102).
