# D40 · Closeness and incomplete reachability

[Example](../../examples/closeness_centrality.mojo) · [Native contracts](../../tests/test_closeness_centrality.mojo)

`closeness_centrality(graph)` uses **outgoing** unweighted
distances on a stable [DirectedGraph](../graph-storage.md).
For incoming scores use a [transpose](graph_transpose.md).
`closeness_centrality(n, edges)` uses undirected distances on
a List of UndirectedEdge. Neither call changes or retains inputs.
Each returns an owned List of ClosenessScore values in vertex
order. Repeated arcs and loops do not change distances. No
vertices give an empty List.

For each vertex, `reachable` is the number r of **other**
vertices reachable from it. `distance_sum` is their total hop
count S in a signed 128-bit scalar. All four Float64 scores
are zero when r is zero, including singleton graphs.

| Field | Formula for r > 0 |
|---|---|
| reciprocal | 1/S when r = n−1, otherwise zero |
| normalized | (n−1)/S when r = n−1, otherwise zero |
| local | r/S |
| adjusted | (r/S) times r/(n−1) |

The two strict measures require complete reachability. Local
scores compare distances within a reachable set. Adjusted
scores penalize small reachable sets. In a connected clique
all three scaled measures equal one for n > 1.

## Proof and review

Apply CLRS fourth edition §20.2 from each vertex. Mark on first
discovery. The queue visits layers in increasing distance, so
the first recorded distance is final even when another arc has
the same endpoint. Sum only on first discovery after the source.
The remaining queue length minus one counts the other reachable
vertices. Clear marks for exactly the visited set after each run.

Reject a vertex count whose result cannot fit in Int bytes.
Check degrees against the graph storage bound and neighbor IDs
before indexing. Require stable, O(1) graph queries. The
undirected overload validates endpoints and space for two
arcs per pair, then constructs both directions. The output
bound also covers the V distances, queue and adjacency headers.
Distance is at most V−1, and V(V−1) fits signed 128 bits even
at the signed 64-bit index limit. Positive denominators are
converted once to Float64. Integer conversion above 2⁵³ may
round. Each score lies in [0,1] in real arithmetic. There is
no cancellation, no division by zero and no nonfinite input.

For Vᵤ reachable vertices including u and Eᵤ arcs leaving them,
time is O(1+V+Σᵤ(Vᵤ+Eᵤ)), worst case O(1+V(V+E)).
The directed operation uses O(V+1) space. The undirected call
uses O(V+E+1) space. An independent result copy costs O(V+1)
time and storage. Allocation requires available memory.

The pinned stdlib has no matching operation. Compare exact count
and sum and all four scores to a dense all-pairs recurrence on
4,096 directed four-vertex patterns with loops and duplicates
and 1,024 undirected five-vertex patterns. Absolute tolerance
2e−15 on [0,1] allows several binary64 rounding steps since the
oracle can multiply by a reciprocal instead of dividing. Check
a 73-clique, a 73-star, an added isolate, 65,537 mostly isolated
vertices, changing adjacency and invalid user graphs. The
[external replay](horizon.md#d40) covers strict reciprocal
closeness and uses an adapter for the other conventions.
