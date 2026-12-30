# B15 · dag paths

dag_shortest_paths(n, edges, source), also available as dag_paths,
borrows directed WeightedEdges. Return an
owned BellmanFordResult with has_negative_cycle false, reachable flags,
zero for unreachable distances and −1 for absent parent and edge IDs.
Signed weights and parallel arcs are valid. Invalid sizes or endpoints,
missing source (including n=0), any cycle even outside source reachability,
or any optimal distance outside Int64 raise. No input mutation.

Each indegree counts unprocessed incoming edges. Pop a zero
indegree vertex (LIFO) and scan outgoing edges in input order. All
predecessors are final so strict relaxation keeps an optimal first
witness (CLRS fourth edition chapter 22). A nonempty residual has
a cycle by following predecessor links. Each edge and vertex takes
constant work including amortized List growth. O(V+E+1) total time
and space, O(V+1) result and copy. Simple paths have fewer than V
signed 64-bit terms, so int128 suffices until final narrowing shared
with Bellman–Ford. Indexed scatter dependencies favor scalar execution.
Tests enumerate paths on all 729 increasing four-vertex ternary DAGs
using List and check Bellman–Ford, reachability and parent edges.

[Boost replay and timings](references.md#b15)
