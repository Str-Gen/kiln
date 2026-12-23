# D38 · Resource-constrained shortest paths

[Example](../../examples/budgeted_shortest_path.mojo) · [Native contracts](../../tests/test_budgeted_shortest_path.mojo)

`budgeted_shortest_path(n, edges, resource, source, target, budget)`
borrows directed WeightedEdges with nonnegative Int64 costs and one
nonnegative Int consumption per original edge. Require both endpoints
and every edge endpoint in [0,n), and a nonnegative Int budget B.
Reject malformed input even for source equal to target. A zero-vertex
graph admits no query. Loops, parallel edges, zero increments and
zero budgets are valid.

Minimize cost over paths using at most B. Among minimum costs,
minimize consumption. Return a BudgetedPath with `reachable`,
`cost`, `used` and an owned List `edge_indices` in traversal order.
Source equal to target uses the empty path with both totals zero.
If unreachable, the flag is false and the other fields have those
same empty values. If an optimal feasible cost exceeds Int64.max,
raise instead. No input changes and no references escape. Snapshot
indices still refer to the original input after edits.

`settled_labels` counts accepted labels including the source and,
on success, the target. `peak_pending` counts the largest number
of labels simultaneously queued, including pending duplicates.

## Dominance and cost

Apply CLRS fourth edition §22.3 to an implicit state (vertex,
spent). Queue labels lexicographically by (cost, spent), then
vertex ID, last edge ID and predecessor label number for stable
ties. Nonnegative increments preserve this order on the first two
fields. A path reaching a vertex with no greater cost or usage
can take every feasible suffix of the other path. The earlier
labels settled there all cost at most the current candidate.
Thus a **single minimum settled usage** per vertex suffices to
recognize a dominated candidate. Test on generation and on
extraction, since a queued label can become redundant. A new
accepted label strictly reduces that minimum. Equal labels and
zero cycles cannot cause unbounded work. Returning the first
accepted target gives the minimum cost then minimum usage.
Emptying the heap proves infeasibility.

Keep predecessor label IDs and original edge IDs for accepted
labels. Every link points backward. Revisiting a vertex on a
path would fail dominance against its earlier occurrence. Hence
a candidate path contains fewer than V edges. A signed 128-bit
scalar covers even V times Int64.max under the graph bound.
Narrow only the optimum. Check resource against remaining budget
before adding, so Int.max itself is usable. Check label and heap
growth in bytes including doubled List capacity. There is no
allocation proportional to the numerical budget alone.

Reuse D37's weighted input checks and adjacency builder. Let L
be accepted labels, W their summed outdegrees and P the number
of candidates pushed, counting the source. Then L ≤ V(B+1),
W ≤ E(B+1), P ≤ W+1. Worst-case time is
O(V+E+W+P log(P+1)) including heap growth. Space is
O(V+E+L+peak_pending) with a witness of at most V−1 edges.
The frontier can still be large for binary-encoded budgets.
Allocation requires sufficient memory. Copying an answer costs
O(1+path length).

## Review

The tests use [D37](multi_source_dijkstra.md) on an explicit
vertex-budget graph, with no dominance pruning. Compare costs
and resource minima on 144 seeded multigraphs (3801), every
start and budgets 0–6. Independently walk returned edge IDs
and check simplicity and both totals. Test 256 incomparable
prefixes then a modified input reducing them to one. Cover
zero cycles, equal-cost paths, late overflow beyond Int64,
an infeasible over-budget extension at Int.max, invalid unused
edges and a 30,000-arc path. The pinned BinaryHeap under
PriorityQueue supplies queue ordering only. See
[measurements](horizon.md#d38).
