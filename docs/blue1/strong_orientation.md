# D119 · Strong orientation or bridge witness

[Example](../../examples/strong_orientation.mojo) · [Native contracts](../../tests/test_strong_orientation.mojo)

Borrow an undirected multigraph. Reject invalid dimensions and
endpoints, preserve parallel edges and loops. Disconnected inputs
(including zero vertices) return connected false, bridge ID −1,
and no arcs. On a connected graph with a bridge, return its least
input ID and no arcs. Otherwise success() is true and the owned
arcs list gives one (source,destination) per input position.
A singleton qualifies even with no edges. Copies cost O(1+E).

Use iterative depth-first traversal from zero. Orient an edge
at its first incidence. Tree edges then point away from the root,
and remaining nonloops point from descendant to ancestor. A
second parallel edge can return to the parent. Count discoveries
to check connectivity. Consult [B21 low links](graph_blocks.md)
on the same original graph to identify bridge IDs.

A bridge would need both directions across its cut. In its
absence every tree edge has a return route from its child,
downward within that subtree to a back edge reaching the parent
or higher and then downward to the parent. Thus every vertex
can reach the root and the root can reach every vertex.

O(1+V+E) time and space. Both passes examine at most 2E incidences
each and keep at most V stack frames. Peak logical storage includes
at most two incidence tables (4E entries), E directed pairs, the
low-link edge stack and labels and O(V) vertex arrays. Tests
compare removal of every edge on small connected graphs, check
forward and reverse reachability through six vertices and exercise
65,537 vertices in a cycle. [External checks](horizon.md#d119).
