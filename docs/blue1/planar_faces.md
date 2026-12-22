# D48 · Walking a planar embedding

[Example](../../examples/planar_faces.mojo) · [Native checks](../../tests/test_planar_faces.mojo)

`planar_faces(n, edges, rotation)` accepts [D47 dart orders](planarity.md)
on a connected undirected multigraph. A rotation may also be
supplied directly. The graph must be nonempty. Check the graph,
connectivity, every dart occurrence and genus before returning any
output. Invalid input raises. The one isolated vertex has one
face with no darts.

Return an owned List of boundary walks. Each is a List of outgoing
darts with the last followed by the first. Dart 2i traverses the
original edge i from u to v and 2i+1 traverses it from v to u,
including loops. After traversing a dart take the cyclic successor
of its twin in the destination row. Each walk starts at its least
dart and the walks are in increasing start order. A bridge occurs
twice in one walk in opposite directions. A face may repeat vertices.
All inputs are borrowed. Subsequent mutation of the order does not
change a returned walk. Interpret the IDs relative to the original
edge list. The outer face has no special status.

## Proof and review

Use the cyclic order and Euler checks of D47. Both row successor
and dart reversal are permutations. Their composition has disjoint
cycles, so marking a visited successor as −1 cannot interrupt any
other walk. The first unmarked index is the minimum of its cycle.
Each dart is emitted once. The two sides of a bridge belong to
the same boundary since there is no other route back. Nonbridges
lie on cycles separating the two sides in the sphere.

D47 validates in O(1+V+E) time and storage. The new pass is linear
even at a high-degree vertex because no arrival scans for the
twin. It uses the successor array as scratch. Euler gives exactly
E+2−V rows with 2E dart entries in all. B21 sizes cover the outer
List and growth below twice a walk's length. Copying is independent
and linear. Allocation follows List. No vertex or edge references
are retained. The traversal depends on previous dart positions.

Check 5,964 connected logs through five edges on three labelled
vertices with their mirrored rotations. Use a Set, direct row
searches and B21 low-link bridge flags from `graph_blocks`.
Try all 40,320 permutations of the incidences of four loops on
one vertex. A non-interleaving pairing test accepts 5,376, exactly
the 14 noncrossing pairings times 4! labels times 16 directions.
Check singleton, disconnected and malformed inputs, ownership,
an explicit triangle with a bridge and a 65,536-leaf star.
See the [external replay](horizon.md#d48).
