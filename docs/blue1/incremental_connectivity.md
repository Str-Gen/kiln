# D29 · Incremental undirected connectivity

[Example](../../examples/incremental_connectivity.mojo) · [Native contracts](../../tests/test_incremental_connectivity.mojo)

Use the existing `DisjointSet(n)` as the insertion-only connectivity
state. Start with n singleton vertices, rejecting negative n and
nonrepresentable storage. `merge(u,v)` inserts an undirected edge
and returns the current leader. `leader(v)`, `size(v)`,
`same(u,v)` and `component_count()` report the current partition.
Queries taking vertices compress paths and need a mutable borrow.
Representatives can change after a merge. Loops, reversed duplicates
and parallel edges never inflate sizes. All IDs must be in [0,n).

`connect_edges(sets, edges)` applies a borrowed span of UndirectedEdge
in order and returns the number of joins between distinct components.
It checks both endpoints of every edge before the first merge. Invalid
batches leave even the path structure intact. An empty span returns
zero even for n=0. No edges are retained and no views escape. Copies
of the state are independent. There is no deletion operation.

## Proof and review

Use union by size with path compression (CLRS 4th ed., §19.3).
Roots store negative cardinalities. Every other slot holds its
parent. Linking distinct roots adds their sizes and reduces the
component count by one. A redundant edge leaves the partition
unchanged. Path compression changes only parents within the same
component. Thus the batch answer is the difference of the component
counts. Validate all IDs in a separate pass so errors cannot be
preceded even by path compression. Reject a vertex buffer larger
than Int.max bytes before allocation. The initial filled List uses
exactly n Int slots. Allocation failure follows List.

Construction and independent copy take O(n+1) time and space. Length
and component count take O(1). Since the smaller component at least
doubles when its root becomes a child, each individual vertex operation
takes O(log(n+2)) worst case. With compression these operations cost
O(α(n)) amortized. A batch of M edges takes O(1+M log(n+2)) worst
case and O(1+M α(n)) amortized with O(1) scratch. The dependent
parent accesses are scalar.

The tests rebuild components with B13 and count sizes with stdlib
Counter at every insertion of 1,296 four-edge logs on four vertices,
including an isolate. Check all five chunk boundaries for every log.
On 43 vertices replay 257 more insertions (seed 2901) and test
copy independence. Check a late bad endpoint against a saved parent
array. See the [external replay](horizon.md#d29).
