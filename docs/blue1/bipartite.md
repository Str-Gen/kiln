# B14 · bipartite

bipartite(n,edges) borrows the [undirected input](undirected_components.md)
with the same size and endpoint checks. Return owned BipartiteResult.
An empty odd_cycle signals success with one 0/1 color per vertex,
including [] for an empty graph. Failure returns empty colors and a
closed odd walk with no repeated interior vertices. A loop gives [u,u].
Parallel edges are allowed.

BFS (CLRS fourth edition chapter 20) colors by depth parity.
Edges span at most one level, so a same-color edge joins equal depths.
Walk both parent chains to their first common ancestor. Their disjoint
equal-length arms plus the conflict edge form an odd cycle. Otherwise
each scanned edge joins opposite colors. Each vertex is queued once
and each incidence inspected at most once. Worst-case O(V+E+1) time
and space including adjacency, O(V+1) output, copy and queue. Frontier
updates depend on discoveries, so traversal stays scalar. List-based
tests exhaust all loop-inclusive four-vertex graphs and all colorings,
independently checking returned witnesses.

[Boost replay and timings](references.md#b14)
