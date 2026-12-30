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
argmin on depths. Query the closed range between the two entries.
Subtract the shared root path twice to get distance.

Split the tour into blocks of 64 entries. A
[sparse table](../range-queries.md) over the block minima has n/32
entries on at most 64 levels, so it is linear in n. For each entry keep
a word marking the block entries smaller than everything after them up
to that entry. Each entry joins and leaves this stack at most once. The
lowest mark not before the start of a range is its minimum. A query
combines at most two such words with one table query. Build, storage
and independent copy take O(n+1). The walk also takes linear time and
scratch, without recursion. All reads cost
O(1) with O(1) scratch. No borrowed views escape. Tests compare all
pairs with independent parent walks and BinaryLiftingLCA on every
increasing parent forest through seven vertices and reversed labels.
They also cover a 65,537-vertex path, forests spanning several
blocks and all ranges of tours around the block size. The pinned stdlib supplies
List and Span. No matching Boost operation was identified. The
[query timings](horizon.md#d97) predate the block index.

During review, an initial fused constructor hung or failed a
bounds check on the pinned build. The replacement explicitly keeps
the active path and constructs the tour in a separate non-inlined
function. The parent-walk checks cover the original failing forest.
The root cause of the earlier build failure has not been isolated.
