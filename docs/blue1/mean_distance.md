# D116 · Mean geodesic distance

[Example](../../examples/mean_distance.mojo) · [Native contracts](../../tests/test_mean_distance.mojo)

Borrow a DirectedGraph for ordered distinct pairs or a
[SimpleUndirectedGraph](core_numbers.md) for unordered distinct
pairs. In particular symmetric directed arcs count in both
directions. The default omits unreachable pairs. With strict
enabled, any missing pair makes the mean absent. With zero
reachable pairs the mean is always absent, including empty and
singleton graphs. The scalar result always gives exact total
distance, reachable and possible counts. Copy in constant time.

Run [BFS](../graph-algorithms.md) from every source. Visit each
reachable endpoint once and omit the source. In the undirected
case use the [D115 workspace](eccentricities.md) and include
only increasing pairs by symmetry. Divide the sum by the count
of included pairs. This weights a component by its reachable
pairs. Under the graph bounds V(V−1) fits UInt128. Check every
distance addition for overflow, which raises without exposing
partial results. The only floating operations are two conversions
and one positive-denominator division, with finite Float64 range.
Tests allow 1e−14 absolute error for distances of at most four
hops, well above the rounding of one small integer quotient.

Directed time O(1+V(V+E)), undirected O(1+Σ Vc(Vc+Ec)).
Peak scratch O(1+V), three V-entry lists for directed BFS and
two for undirected. At most V(V−1) candidate distinct ordered
pairs and VE directed or 2VE undirected adjacency inspections.
Compare matrices on every directed mask through four vertices
with loops and duplicates and every simple mask through five.
Use both [graph representations](../graph-storage.md).
See [connected comparison](horizon.md#d116).
