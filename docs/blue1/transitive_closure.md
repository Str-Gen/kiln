# B22 · transitive closure

transitive_closure(graph, reflexive=False) borrows a DirectedGraph with built-in size bounds and returns independent DynamicBitSet rows. A set bit j in row i means a positive-length walk i→j. Set reflexive to include empty walks too. Empty graphs give no rows, loops and repeated arcs are legal. Graph errors propagate.

Initially only direct arcs and requested diagonal entries hold. After pivot k each row additionally includes walks with internal IDs through k, since any new walk splits at k and cycling through k again adds nothing. With W=ceil(V/64), initialization and pivot scans plus U successful unions cost O(1+E+V²+UW), U≤V². Storage O(1+V+VW) plus one temporary row. Keep scalar UInt64 unions for short rows and conditional probes. BFS and reachability of incoming neighbors check every ordered pair including diagonal on List and CSR graphs.

Before traversal, the combined byte count of the row directory and packed
words must fit in Int. The check divides the limit by the stride of a
row, avoiding overflow. Allocation failure for representable sizes follows
stdlib List.

[Boost replay and timings](references.md#b22)
