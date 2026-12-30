# B22 · transitive closure

transitive_closure(graph, reflexive=False) borrows a DirectedGraph with built-in size bounds and returns independent DynamicBitSet rows. A set bit j in row i means a positive-length walk i→j. Set reflexive to include empty walks too. Empty graphs give no rows, loops and repeated arcs are legal. Graph errors propagate.

All vertices of a [strongly connected component](../scc-two-sat.md) reach the same set, so compute one row per component and copy it. Component IDs are a topological order (CLRS fourth edition §20.5). Going from sinks to sources, the row of a component is the union of its successors, their finished rows, and its own members if it contains a cycle. Skip a successor whose first member is already in the row, since that bit arrived together with everything it reaches. Visiting nearer successors first makes such skips common. With W=ceil(V/64) and D distinct arcs between components, worst-case time is O(1+E+(V+D)W), where Warshall's method needs O(V²W). Storage is O(1+E+VW). BFS, a Boolean Warshall model and reachability of incoming neighbors check every ordered pair including diagonal on List and CSR graphs.

Before traversal, the combined byte count of the row directory and packed
words must fit in Int. The check divides the limit by the stride of a
row, avoiding overflow. Allocation failure for representable sizes follows
stdlib List.

[Boost replay and timings](references.md#b22). The timings describe the replaced Warshall version.
