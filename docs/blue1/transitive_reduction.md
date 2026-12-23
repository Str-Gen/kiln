# B23 · transitive reduction

transitive_reduction borrows a DirectedGraph within built-in size bounds. Returns a new AdjacencyListGraph on the same IDs with a single copy of each indispensable arc. No ordering promise. Empty input works. Cycles including loops raise, as do invalid graph accesses.

Tests start with O(E(V+E)) per-edge deletion and BFS on all 1024 five-vertex DAGs in one order. The library buckets destinations by topological rank through reverse adjacency. In reverse order, each successor already has its reflexive reachability row. A covered destination has a path through earlier choices. An uncovered one is necessary because no later neighbor can reach backwards. Thus the retained arcs preserve all paths and are minimal. With W=ceil(V/64) and R retained arcs, time O(1+E+V+(V+R)W), storage O(1+E+V+VW). Short conditional unions use scalar words.

Before traversal, the combined byte count of the row directory and packed
words must fit in Int. The check divides the limit by the stride of a
row, avoiding overflow. Allocation failure for representable sizes follows
stdlib List.

[Boost replay and timings](references.md#b23)
