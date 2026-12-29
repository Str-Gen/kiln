# Undirected graph augmentation

Use zero-based vertex IDs and [undirected edges](blue1/undirected_components.md).
Input positions identify edges. All results own their storage and leave
the input unchanged.

## F205 · Connecting components

[Example](../examples/connecting_edges.mojo) ·
[Tests](../tests/test_connecting_edges.mojo)

`connecting_edges(n, edges)` returns a list of new edges. It accepts
loops, parallel edges and isolated vertices. The same size and endpoint
checks as `connected_components` apply. An empty graph or a single
component needs no new edges. Order components by least vertex and join
each component's greatest vertex to the next component's least vertex.
Input order and edge orientations cannot change these endpoints.

Use the depth-first forest of CLRS, fourth edition §20.3. Each new root
introduces the next dense label. A forward scan identifies the first
vertex of each component after the first. A second scan keeps the last
vertex of each component with a successor. These edges form a path on
the contracted components. Each reduces the number of components by
one, the most any single edge can achieve. Thus the list has the minimum
size max(0, c − 1) for c components. Incidence construction and traversal
cost O(1 + V + E) time and space, including O(1 + c) output. Scans are
linear, ordered and scalar. The pinned standard library supplies lists
and queues but has no corresponding graph operation.

## F206 · Bypassing articulation vertices

[Example](../examples/planar_augmentation.mojo) ·
[Tests](../tests/test_planar_augmentation.mojo)

`augment_biconnected_planar(n, edges, rotation)` accepts a nonempty,
connected [sphere embedding](blue1/planarity.md). It checks sizes,
endpoints, dart multiplicity and orientation, connectivity and Euler's
identity. Invalid input raises. The owned `PlanarAugmentation` gives
the complete edge list with the original prefix intact, and a valid
rotation including all new darts. Removing any vertex leaves at most
one component. The one- and two-vertex cases already meet this convention.
There is no minimum-edge promise.

Every input row keeps the order of its original nonloop darts.
At articulation vertices only, loops are set aside and returned as
consecutive even/odd pairs in edge order at the end of the row. A loop
can otherwise separate the very branches that need a bypass. No new
edge is a loop or duplicates an existing undirected pair.

Start from the [DFS low-link blocks](blue1/graph_blocks.md) (CLRS,
fourth edition §20.3). The nonloop blocks incident at a cut vertex x
correspond to the components after deleting x. Process cuts by vertex
ID. In the **current** row of x, link each newly encountered block
after the first to its immediate predecessor. The two neighbors a and b
lie on a common face along a–x–b. Splice a–b into its two corners so
that one new face is a triangle. Later cuts see those new corners.
Drawing all shortcuts from the initial rows at once can cross them
when two successive vertices of a face are cuts.

At each endpoint a new dart inherits the local block of the dart toward
x. To see why this works, expand a shortcut into its two older edges.
All internal vertices of the expansion are already processed cuts.
Thus it cannot connect different branches of any unprocessed cut when
that cut is deleted. Every new block encountered at x represents a
branch still separate from all earlier ones, so its shortcut is new.
The shortcuts connect all branches without x. Adding edges cannot
undo a previous repair or create an articulation.

Circular links support constant-time splices. Each cut adds one edge
per incident nonloop block after the first. There are at most 2E
original incidences and each newly created dart is scanned at most
once during repairs. Dense block stamps avoid clearing a table per
vertex. Including validation, reconstruction and output, work and space
are O(1 + V + E). Updates depend on the preceding embedding and use
scalar links. No pinned standard library operation augments embeddings.
