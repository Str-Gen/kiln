# Graph metrics, ordering and certificates

These operations borrow their inputs. They return independent snapshots
and leave existing views valid. A copy owns its lists. Editing a snapshot
can invalidate its invariants. All vertex IDs are dense and zero based.

## Directed degrees

[`degree_centrality(g)`](../examples/degree_centrality.mojo) reports
`in_degree` and `out_degree` lists. Out-degree is the default raw
centrality in Boost.Graph. In-degree corresponds to prestige. Each arc
contributes one to each respective endpoint, including parallel copies.
`total_degree(v)` adds the two in O(1), so a loop contributes two.
An invalid v raises. An isolate gives two zeros. Empty graphs give
empty lists.

Accept a [DirectedGraph](graph-storage.md) with stable counts and
neighbors or a [masked CSR view](blue1/filtered_graph.md). Validate
custom counts, representable total arc storage and endpoint IDs while
traversing. The CSR path reads row lengths from offsets and visits the
flat destinations once. The masked overload tests each original arc
once without materializing a new graph. Both lists together occupy
O(1+V) space. Time is O(1+V+E) for constant-time accessors, with E
counted before filtering.

## Sloan ordering

[`sloan_ordering(g)`](../examples/sloan_ordering.mojo) returns
`order[position]` and `inverse[vertex]` on a `SimpleUndirectedGraph`.
Empty graphs return two empty lists. Measure the result with
[`graph_wavefront`](graph-layout.md). A smaller front is a heuristic
goal, with no optimality guarantee.

Use `sloan_ordering(g, endpoints)` with an immutable span of (start, end)
pairs to control component order. Require exactly one pair per connected
component. Reject missing, repeated, out-of-range or disconnected pairs.
Endpoints can coincide. By default visit components in least vertex ID
order. Use `pseudo_peripheral_starts`, then take the first minimum-degree
vertex in each start's farthest BFS layer as its end, breaking that tie
in BFS discovery order.

Initial priority is distance to the end minus twice (degree + 1).
Queue the start. Choose the greatest priority and break ties by least
ID. A vertex first entering the active front gains two. On activation
or on selection directly from the queue, give each unnumbered neighbor
two and queue any newly discovered ones. An active vertex contributes
this neighbor increment just once. The indexed min-heap stores negated
priorities and exactly one entry per candidate. This implements the
same score as recomputing the current front from the numbered prefix.

Each row is examined a bounded number of times. Each change of priority
costs O(log(V+1)) with amortized storage growth. Explicit endpoints use
O(1+(V+E)log(V+1)) total time and O(1+V) space. Add the
[seed searches](graph-layout.md) for automatic endpoints. Optional
width 1, 2, 4, 8 or 16 affects BFS discovery. Default width is 1.

## Proper edge coloring

[`edge_coloring(g)`](../examples/edge_coloring.mojo) uses the same
simple graph. Its constructor rejects loops and folds repeated or
reversed pairs. The result gives one `edges[i]` and one `colors[i]` per
distinct edge. Enumerate by increasing lower endpoint, then by the
higher neighbors in stored order. Labels are zero based. An edgeless
graph has `color_count == 0`. Otherwise the count is between maximum
degree Δ and Δ+1 inclusive. Minimum color count is not guaranteed.

A common missing color handles the easy case. Otherwise build a Misra-Gries
fan around the lower endpoint, starting with the uncolored edge. Keep one
missing color per vertex. The next fan edge has the color missing at the
previous leaf. Let c be missing at the center and d at the last leaf. If
d is missing at the center too, rotate the whole fan and assign d.
Otherwise d repeats, so it is missing at two leaves. Swap c and d on the
alternating path from the center. The path cannot end at both leaves. If
the earlier one still lacks d, it ends a valid fan prefix. If the swap
reached it, c became available there and the whole fan stays valid. Rotate
and assign d. This extends the proper partial coloring by one edge.

The colors present at each center only grow while processing its row.
The algorithm keeps its first available label across edges. A fan has
at most Δ edges and one step per edge, since the center's edges are indexed
by color. Only the leaf of the new edge needs a scan for a new missing
color. Every other affected vertex exchanges one color for another. An
alternating path first scans the rows of its vertices. If that takes more
entries than there are edges of colors c and d, index those two classes by
vertex instead and follow the path directly. A color class has at most V/2
edges, so each extension costs O(1+V) in the worst case. The total is
O(1+V+VE) time and O(1+V+E) storage, without a vertex by color table.

## Extremal mean cycles

[`minimum_mean_cycle(n, edges)` and `maximum_mean_cycle(n, edges)`](../examples/mean_cycle.mojo)
accept an immutable span of directed `WeightedEdge` records. Require
0 ≤ n ≤ 2³¹−1, representable buffers, valid endpoints and signed 64-bit
weights. Loops and parallel arcs keep their input positions. All edges
are validated before searching. A DAG, including an empty graph, gives
`None`. A `MeanCycle` stores original edge indices in circular order
and `total_weight` in signed 128-bit arithmetic. Divide by the number of
edges for the exact mean. `mean()` is a floating approximation. One
deterministic optimum suffices for ties.

For minimization let D(k,v) be the minimum cost of a walk of exactly
k arcs ending at v, starting anywhere. Initialize every D(0,v) to zero.
Use L = min(V,E+1). Every walk of length L contains a cycle. If there
is a cycle, Karp's characterization gives

`min_v max_{0≤k<L} (D(L,v)−D(k,v))/(L−k)`,

ignoring unreachable entries. Removing a cycle from a terminal walk
shows that its maximum slope is at least the minimum cycle mean μ.
Subtract μ from every arc. In this shifted graph all cycles have
nonnegative cost. Shortest distances from the free starts have simple
representatives shorter than L. Every edge on an optimal cycle is
tight for these distances because their inequalities sum to equality.
Extend a shortest walk along such a cycle to length L. Its endpoint
attains the lower bound.

The implementation replays the distance rows to compute the slopes.
A last replay records a predecessor for the longest cheapest shifted
walk of length at most L at each vertex. From a minimizing endpoint
there are at least L steps available. Each predecessor is tight and
loses at most one available step. A vertex must therefore repeat,
yielding a simple optimum cycle. Two earlier exits use the same proof.
A constant difference between consecutive distance rows on a stable
reachable set gives a potential immediately. A candidate from the first
incoming choices also suffices if its potential satisfies every arc
inequality, including in other components.

For maximization negate only after widening. The vertex bound leaves
room for path sums, cross products and shifted costs in signed 128 bits.
Each of a constant number of passes takes at most L scans of vertices
and arcs. Since L ≤ V and L ≤ E+1 this is O(1+V+VE) time and O(1+V)
extra space. No walk table or recursive stack is needed.
