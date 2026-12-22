# B13 · undirected components

connected_components(n, edges) returns an owned label per vertex.
Labels are consecutive starting at zero by increasing component
minimum, including isolates. Empty gives []. Each UndirectedEdge(u,v)
declares both directions. Reversed pairs are parallel edges, and
loops contribute two incidences. Endpoint validation occurs at query
time. Invalid counts, oversized storage or IDs outside [0,n) raise.
Inputs are borrowed unchanged and results have no aliases.

Iterative depth-first reachability marks before pushing, visiting each
vertex once and examining all 2E incidences. By induction on path length
every reachable vertex receives the root label, and no search crosses
a component. O(V+E+1) worst-case work and storage, O(V+1) output and
stack (CLRS fourth edition chapter 20). Scalar adjacency walks depend
on visited flags. Tests exhaust five-vertex simple graphs against
DisjointSet and collections/deque.mojo reachability.

[Boost replay and timings](references.md#b13)
