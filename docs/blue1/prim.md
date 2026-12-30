# B16 · prim

prim(n, edges) borrows WeightedEdges as undirected and returns an
owned MinimumSpanningForest with original edge positions in discovery
order. Empty returns zero components and cost. Ignore loops and allow
signed weights and parallel candidates. Size, endpoint and final Int64
sum errors raise. Start each component at its smallest vertex. Equal
queue costs favor smaller vertex IDs. Retain the first minimum incoming
arc seen, scanning incident edges in input order.

Incoming IDs name the lightest crossing edge per frontier vertex.
The queue minimum therefore selects a safe edge by the cut property
(CLRS fourth edition chapter 21). Exhaustion finishes that component.
Inspect at most 2E incidences, insert and pop each vertex once and
perform at most E decreases. O(E+V log(V+1)+1) worst-case work
including geometric growth with the default Fibonacci queue.
prim[IndexedDijkstraQueue](n, edges) uses a binary heap instead, in
O((V+E) log(V+1)+1), and returns the same forest. Both take O(V+E+1) space with O(V+1) heap and
output. Signed int128 covers every intermediate sum of fewer than
2^63 Int64 terms. Frontier edits depend on previous minima and stay
scalar. List subset enumeration and Kruskal check optimum and spanning
witnesses on tiny signed graphs.

[Boost replay and timings](references.md#b16). The timings predate the Fibonacci default and describe the indexed binary heap.
