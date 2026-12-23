# D97 · Euler tour lowest common ancestors

[Example](../../examples/euler_lca.mojo) · [Native contracts](../../tests/test_euler_lca.mojo)

`EulerLCA(parents)` snapshots a parent List or immutable Span.
Use −1 for roots. Invalid parents, cycles and unrepresentable
buffers raise. The empty forest is valid. Length counts all
vertices. `depth(v)` counts edges from its root. `lca(u,v)`
and `distance(u,v)` return the lowest shared ancestor and
path length in edges. They return None for distinct components.
Invalid vertices always raise. A self pair gives v and zero.

## Construction and proof

Use the iterative heavy-first preorder of [RootedForest](../tree-queries.md).
As in the depth-first traversal of CLRS fourth edition chapter 20,
record entry into each vertex and each return to a parent. Between
preorder vertices pop the active path to the next depth. At boundaries
finish the old root and enter the new one. This yields exactly
2n−c entries for c components because each nonroot edge is taken
once in each direction. Store the first entry position per vertex.

For vertices of one component, the segment between their first
entries stays in the subtree of their lowest common ancestor
and visits that ancestor at least once. Preorder numbers strictly
increase from ancestor to descendant. Thus the **minimum preorder
number** in the segment identifies the ancestor, without a separate
argmin on depths. Query the inclusive pair by extending the upper
endpoint by one. Subtract the shared root path twice to get distance.

The [sparse table](../range-queries.md) for integer minima takes
O(1+n log(n+1)) build, storage and independent copy. The walk
takes linear time and scratch, without recursion. All reads cost
O(1) with O(1) scratch. No borrowed views escape. Tests compare all
pairs with independent parent walks and BinaryLiftingLCA on every
increasing parent forest through seven vertices and reversed labels.
They also cover a 65,537-vertex path. The pinned stdlib supplies
List and Span. No matching Boost operation was identified.

During review, an initial fused constructor hung or failed a
bounds check on the pinned build. The replacement explicitly keeps
the active path and constructs the tour in a separate non-inlined
function. The parent-walk checks cover the original failing forest.
The root cause of the earlier build failure has not been isolated.
