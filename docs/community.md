# Weighted graph communities

[Score a partition](../examples/modularity.mojo) · [Try a move](../examples/community_move.mojo) · [Contract groups](../examples/community_contract.mojo) · [Cluster a graph](../examples/louvain.mojo)

## Graph and partition

`CommunityGraph(n, edges)` copies a span of [WeightedEdge](weighted-graph-algorithms.md)
records. Use vertices 0 through n−1. Every edge is undirected.
Store each parallel edge separately. A loop of weight w adds w
to the total and 2w to the vertex strength. A zero-weight edge
must have valid endpoints and is then discarded. Negative weights
are rejected. Total weight m must fit in `Int64.max // 2`.

The graph shares immutable storage across O(1) copies. Use
`vertex_count()`, `edge_count()`, `total_weight()` and `strength(v)`
for O(1) queries. `edges()` borrows the positive-weight records
in input order. For n vertices and e input edges construction
takes O(n+e+1) time and space. Require both counts at most
`Int.max // 64` to reserve arithmetic headroom for array sizes.

Provide one integer label per vertex, each in [0,n). Labels
can have gaps. `graph.modularity(labels)` returns Newman–Girvan
modularity in O(n+e+1) time and O(n+1) scratch. For community c,
write Lᶜ for the total weight of edges internal to it and Kᶜ for
the sum of member strengths. Kiln computes

    Q = Σᶜ [ Lᶜ/m − (Kᶜ/(2m))² ].

For m = 0 choose zero for every partition. The numerator over a
common denominator (2m)² uses signed 128-bit arithmetic. Queries
return binary64 approximations.

## Repeated changes

`CommunityPartition(graph, labels)` copies the assignment, shares
the graph and caches group strengths and the numerator. The
initial scan takes O(n+e+1). Storage and copying cost O(n+1)
beyond the graph. Copies evolve independently. `quality()` takes
O(1). `labels()` borrows the current assignment. End this view
before changing the partition.

`move_gain(v, destination)` reports Q after the move minus Q
before it. `move(v, destination)` applies the change, returning
the same gain. Both scan just v's incident non-loop edges.
An unused label can start a new community. A manual move can
lower the score. A positive gain can be too small to change
the rounded result of `quality()`.

`contract()` returns a `CommunityContraction`. Its `graph` has
one vertex per occupied group including isolated ones. IDs follow
first appearance in original vertex order. `mapping()` borrows
the correspondence. Each unordered pair has at most one edge
and all internal weight becomes a loop. `expand(coarse_labels)`
returns a fresh list of original vertex labels in O(n+1) time.
An expanded partition has exactly the same score on the original
graph. Contraction takes O(n+e+1) time and storage.

## Automatic clustering

`louvain_clustering(graph, max_passes=64, max_levels=32)` starts
with singletons and visits vertices in ascending order. Consider
the current group and groups of positive-weight neighbors. Move
only for a strictly positive gain. For equal positive gains take
the smaller group ID. After a sweep without a change, merge
each group into one vertex and repeat on the smaller graph.
No random state is required. The heuristic can stop at a local
solution and does not guarantee connected communities.

The owned `LouvainResult` gives dense `labels` in first-occurrence
order, group `count`, final `quality` and total `moves`, `passes`
and `levels`. Its `trace` contains the initial score followed by
one score per sweep. Zero total weight gives the singleton
assignment with no sweeps. Inspect `status` before assuming the
search finished.

| Status | Meaning |
|---|---|
| `stable` | No further contraction is needed or possible |
| `pass_limit` | The global sweep budget ended before stability |
| `level_limit` | Another contraction would exceed the level budget |

Budget exits keep a valid assignment and score. Passes take
O(n+e+1) time each using the original sizes as upper bounds.
Storage is O(n+e+passes+1), including history. Both budgets must
be positive. The worst-case move count and the growing trace
must fit in `Int`. Invalid inputs raise `CommunityError` without
changing an existing assignment. See [the review](f-series/review-wave42.md)
and [reference protocol](references.md#boostgraph-community-detection).
