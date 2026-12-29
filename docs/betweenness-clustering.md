# F207 · Edge betweenness clustering

[Example](../examples/betweenness_clustering.mojo) ·
[Tests](../tests/test_betweenness_clustering.mojo)

`betweenness_clustering(n, edges, threshold=t)` removes one edge of
maximum [unnormalized betweenness](blue1/edge_betweenness.md) at a
time. Stop when no edge remains or the maximum is **strictly below** t.
Use a finite nonnegative threshold. Equality removes the edge. For
example, a threshold of zero also removes loops. IDs always refer to
positions in the borrowed original undirected multigraph. Each round
recomputes scores from scratch on survivors in original order. Break
exact Float64 ties by least input ID. Near ties may reflect rounding.

Alternatively pass `stop_when=decide`. Before each possible removal,
`decide(candidate, active)` receives an `BetweennessCut` with `edge_id` and
`score` and an immutable list of all active IDs including the candidate.
It returns true to keep that edge and finish. The list is borrowed only
for that call. The predicate can capture mutable state. A raised error
ends the call immediately. Earlier callback effects are retained. The
algorithm never edits caller inputs. Invalid graphs and UInt64 shortest
path count overflow raise before the affected round's callback.

The owned `BetweennessClusters` result holds accepted removals in
`cuts`, surviving IDs in `remaining` and dense component `labels`
ordered by least vertex. No callbacks run for an edgeless graph.
Isolates form singleton clusters. Zero vertices and no edges give
three empty lists.

## Why recompute

A four-cycle has four equal edges. Remove one and the opposite
edge becomes the central edge of a path. Retaining the initial ranking
would give a different split. The active IDs and working edges stay in
one-to-one order because both undergo the same stable deletion. A
strict-maximum scan therefore chooses the first current maximum.
Deleting one edge per accepted step guarantees termination.

For r removals there are at most min(E, r + 1) score computations.
Each costs O(1 + V(V + E)) by breadth-first counting and reverse
credit propagation (CLRS, fourth edition §20.2 for BFS). Scanning
and deletion cost O(E) per round. Add O(1 + V + E) for setup and final
components and the predicate's own cost. Peak storage including output
is O(1 + V + E) plus predicate state. Ties and floating-point reduction
order use the scalar traversal. The pinned standard library supplies
list operations but no graph scoring or clustering routine.
