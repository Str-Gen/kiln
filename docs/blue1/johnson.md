# B24 · johnson

johnson(n, edges) borrows directed WeightedEdge records and returns an owned FloydWarshallResult with its usual query and invalidation rules. Empty graphs work, endpoints, matrix storage and Int64 shortest distances are checked. Negative cycles anywhere return the flagged empty result before distance conversion. Parallel arcs and loops are allowed.

Following CLRS fourth edition §23.3, initialize potentials to zero (implicit super-source). Synchronous pass k permits k arcs, so improvement at V implies a negative cycle. Otherwise w+h[u]−h[v] ≥ 0. Reweighting telescopes and preserves optima. Reverse Dijkstra per destination sets next hops only toward already settled vertices, preventing cycles even on ties. The matrix bound implies V<2³⁰, so signed 128 bits cover V original weights plus potential differences. One O(V(V+E)) potential pass sequence and V Fibonacci queue searches cost O(1+V² log(V+1)+VE) total with O(1+V²+E) storage. johnson[IndexedDijkstraQueue](n, edges) uses binary heaps in O(1+V(V+E) log(V+2)) and returns the same tables. Recorded timings predate the Fibonacci default and describe the indexed binary heap. Scalar heap updates are dependent. Native tests generate feasible weights by adding potential differences to nonnegative costs, compare Floyd tables and follow original edge IDs.

[Boost replay and timings](references.md#b24)
